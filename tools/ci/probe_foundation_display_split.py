#!/usr/bin/env python3
"""Separate diagnostics only: original qualification remains unchanged."""
from dataclasses import replace
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import sys
import run_windows_godot_regressions as windows
import run_godot_regressions as runner
import execution_policy

FOUNDATION = "9f5ff7bcc191220c945971708c1643c95df15a2d"
F2 = "ef137144e0f8cfa402c18e11d14dd9fddacddbca"
F3 = "076af7700dfe68e250118196b445bdf61da00e60"
F4 = "cd72696cf560958e88d12083ad8349548fe56699"
P3 = "fdcf4f6ae761a148efed41cd722ab8d75d6922cd"
ROOT = windows.ROOT

def stage_palette_project(output, cache_probe=False, emission_probe=False, sampling_probe=False, history_probe=False):
    """Exact presentation inputs; no extension/native build is involved."""
    staged = output / "standalone-project"
    staged.mkdir()
    source_files = (
        "scripts/material_appearance_lut.gd", "scripts/material_finish.gd", "scripts/palette_shader_selector.gd",
        "scripts/palette_material_domain_variant.gd",
        "scripts/palette_compact_program.gd",
        "shaders/material_palette.gdshader",
    )
    source_files += (("scripts/palette_presentation_cache.gd", "tests/probe_foundation_palette_prepass.gd",
                      "tests/hdr_framebuffer_readback.gd")
                     if cache_probe or sampling_probe or history_probe else ("tests/probe_foundation_palette_hotpath.gd",))
    if sampling_probe:
        source_files += ("tests/probe_foundation_palette_sampling.gd",)
    if history_probe:
        source_files += ("shaders/material_vapour_trail.gdshader", "tests/probe_foundation_viewport_history.gd")
    if emission_probe:
        source_files = ("scripts/material_appearance_lut.gd", "scripts/material_finish.gd", "shaders/material_emission.gdshader",
                        "tests/probe_foundation_emission_hotpath.gd", "tests/hdr_framebuffer_readback.gd")
    inputs = {}
    for relative in source_files:
        source = ROOT / "godot" / relative
        original = windows.git(ROOT, "show", "HEAD:godot/" + relative)
        if source.read_bytes() != original:
            raise RuntimeError("Palette input differs from frozen source: " + relative)
        target = staged / "godot" / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        inputs[relative] = hashlib.sha256(target.read_bytes()).hexdigest()
    (staged / "godot/project.godot").write_text(
        'config_version=5\n[application]\nconfig/name="Foundation palette diagnostic"\n'
        '[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=540\n'
        '[rendering]\nrenderer/rendering_method="gl_compatibility"\n', encoding="utf-8")
    return staged, inputs

def palette_complete(directory, smoke, candidate_only=False, smoke_arm=""):
    text = (directory / "probe_foundation_palette_hotpath.log").read_text(encoding="utf-8", errors="replace")
    marker = "FOUNDATION_PALETTE_HOTPATH "
    rows = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    return (len(rows) == 1 and rows[0].get("failures") == 0
            and rows[0].get("smoke_only") is smoke and rows[0].get("candidate_only") is candidate_only
            and rows[0].get("historical_f4_included") is not candidate_only
            and rows[0].get("smoke_arm", "") == smoke_arm
            and rows[0].get("rows") == (1 if smoke_arm else (2 if smoke else (14 if candidate_only else 19))))


def palette_smoke_arm(directory, arm, candidate_only, shader_sha256):
    """Authenticate one isolated arm; equality is checked across both processes."""
    if not palette_complete(directory, True, candidate_only, arm):
        raise RuntimeError("Incomplete isolated palette smoke: " + arm)
    raw = (directory / "probe_foundation_palette_hotpath.log").read_text(encoding="utf-8", errors="replace")
    marker = "FOUNDATION_PALETTE_HOTPATH_ROW "
    rows = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    footer_marker = "FOUNDATION_PALETTE_HOTPATH "
    footer = next(json.loads(line[len(footer_marker):]) for line in raw.splitlines() if line.startswith(footer_marker))
    if len(rows) != 1:
        raise RuntimeError("Isolated palette smoke must retain exactly one row: " + arm)
    row = rows[0]
    if not (row.get("arm") == arm and row.get("variant") == 0
            and row.get("shader_sha256") == shader_sha256
            and row.get("frame_format") == 11 and row.get("frame_size") == "(960, 540)"
            and footer.get("driver") == "opengl3_angle"
            and len(row.get("usec", [])) == 1 and isinstance(row["usec"][0], int) and row["usec"][0] > 0):
        raise RuntimeError("Isolated palette smoke source, population or framebuffer differs: " + arm)
    frame = directory / "probe_foundation_palette_hotpath-artifacts" / ("variant-0-" + arm + ".bin")
    if not (frame.is_file() and frame.stat().st_size == 960 * 540 * 16
            and runner.sha256(frame) == row.get("frame_sha256")):
        raise RuntimeError("Isolated palette smoke framebuffer custody failed: " + arm)
    return row


def palette_smoke_pair(rows):
    if not (len(rows) == 2 and rows[0].get("arm") in {"F2", "F4"} and rows[1].get("arm") == "Candidate"
            and all(rows[0].get(key) == rows[1].get(key) for key in
                    ("variant", "frame_format", "frame_size", "frame_sha256"))
            and isinstance(rows[0].get("frame_sha256"), str) and len(rows[0]["frame_sha256"]) == 64):
        raise RuntimeError("Isolated reference/candidate palette smoke framebuffers differ")
    return {"arms": [row["arm"] for row in rows], "frame_sha256": rows[0]["frame_sha256"],
            "frame_format": rows[0]["frame_format"], "frame_size": rows[0]["frame_size"], "exact": True}

def hdr_readback_control_complete(text):
    marker = "FOUNDATION_HDR_READBACK_CONTROL "
    controls = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    return (len(controls) == 1 and controls[0].get("ok") is True
            and controls[0].get("pixels") == 10 and controls[0].get("differences") == []
            and controls[0].get("format") == 11 and controls[0].get("error") == "")

def cache_complete(directory, smoke):
    text = (directory / "probe_foundation_palette_prepass.log").read_text(encoding="utf-8", errors="replace")
    marker = "FOUNDATION_PALETTE_PREPASS "
    row_marker = "FOUNDATION_PALETTE_PREPASS_ROW "
    footers = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in text.splitlines() if line.startswith(row_marker)]
    expected = 3 if smoke else 18
    def admissible(row):
        return (row.get("valid") is True and row.get("max_rgba8_code_delta", 256) <= 1
                and row.get("max_relative_rgb", 1.0) <= 1.0 / 512.0
                and row.get("max_alpha", 1.0) <= 1.0 / 1024.0)
    return (hdr_readback_control_complete(text)
            and len(footers) == 1 and footers[0].get("failures") == 0
            and footers[0].get("readback") == "lossless_rgba16f_via_packed_rgba8"
            and footers[0].get("smoke_only") is smoke and footers[0].get("rows") == expected
            and len(rows) == expected and len({row.get("name") for row in rows}) == expected
            and all(admissible(row) and admissible(row.get("first_draw_after_change", {})) for row in rows))

def emission_complete(directory, smoke):
    text = (directory / "probe_foundation_emission_hotpath.log").read_text(encoding="utf-8", errors="replace")
    marker, row_marker = "FOUNDATION_EMISSION_HOTPATH ", "FOUNDATION_EMISSION_HOTPATH_ROW "
    footers = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in text.splitlines() if line.startswith(row_marker)]
    expected_names = ["quiet_default", "quiet_certificate", "architecture_cold", "catalogue"]
    interleaved = {"quiet_default", "quiet_certificate", "architecture_cold",
                   "quiet_live_emission", "quiet_live_zero_colour", "quiet_restored"}
    if not smoke:
        expected_names += ["quiet_live_emission", "quiet_live_zero_colour", "quiet_restored"]
        expected_names += ["single_emitter_" + str(index) for index in range(4)]
        expected_names += ["live_conditions_" + str(index) for index in range(3)]
        expected_names += ["full_resolution_footprint", "world_edge_clamping"]
    if not (hdr_readback_control_complete(text)
            and len(footers) == 1 and footers[0].get("failures") == 0
            and footers[0].get("readback") == "lossless_rgba16f_via_packed_rgba8"
            and footers[0].get("smoke_only") is smoke and footers[0].get("cases") == len(expected_names)
            and footers[0].get("rows") == len(rows) == (8 if smoke else 44)
            and {row.get("name") for row in rows} == set(expected_names)):
        return False
    for name in expected_names:
        group = [row for row in rows if row.get("name") == name]
        order = ["F4", "Candidate", "Candidate", "F4"] if not smoke and name in interleaved else ["F4", "Candidate"]
        if [row.get("arm") for row in group] != order or len({row.get("sha256") for row in group}) != 1:
            return False
        if not all(row.get("sha256") == row.get("first_draw_sha256") and row.get("format") == 11
                   and row.get("natural_drawn_frame_delta", 0) > 0
                   and len(row.get("natural_frame_intervals_usec", [])) == (3 if smoke else 8)
                   and len(row.get("draw_sync_usec", [])) == (1 if smoke else 33) for row in group):
            return False
    return True

def particle_complete(directory, smoke):
    text = (directory / "probe_foundation_particle_bounds.log").read_text(encoding="utf-8", errors="replace")
    marker, row_marker = "FOUNDATION_PARTICLE_BOUNDS ", "FOUNDATION_PARTICLE_BOUNDS_ROW "
    footers = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in text.splitlines() if line.startswith(row_marker)]
    names = ["botanical_no_sources", "active_sources", "below_fuel_threshold"]
    fallback = {"unsupported_format_fallback", "outside_patch_fallback", "dynamic_control_disabled"}
    if not smoke:
        names += ["architecture_full_effects", "rocket_threshold", "fuel_below_threshold", "fuel_threshold",
                  "live_program_and_history", "patch_source_added", "patch_source_erased", "unknown_boundary",
                  "r8_missing_condition", "unsupported_format_fallback", "outside_patch_fallback",
                  "dynamic_control_disabled"]
    if not (hdr_readback_control_complete(text)
            and len(footers) == 1 and footers[0].get("failures") == 0
            and footers[0].get("readback") == "lossless_rgba16f_via_packed_rgba8"
            and footers[0].get("smoke_only") is smoke and footers[0].get("rows") == len(rows) == len(names) * 2
            and [(row.get("name"), row.get("cached")) for row in rows]
                == [(name, cached) for cached in (False, True) for name in names]):
        return False
    def exact(row):
        return (row.get("valid") is True and row.get("exact") is True and row.get("format") == 11
                and row.get("changed_pixels") == 0 and row.get("max_linear_rgb") == 0
                and row.get("max_relative_rgb") == 0 and row.get("max_alpha") == 0
                and row.get("max_rgba8_code_delta") == 0
                and isinstance(row.get("direct_sha256"), str) and len(row["direct_sha256"]) == 64
                and row.get("direct_sha256") == row.get("cached_sha256"))
    return all(exact(row) and exact(row.get("first_draw_after_change", {}))
               and row.get("native_valid") is (row["name"] not in fallback)
               and len(row.get("reference_draw_sync_usec", [])) == (1 if smoke else 9)
               and len(row.get("certified_draw_sync_usec", [])) == (1 if smoke else 9) for row in rows)

def sampling_complete(directory, smoke, candidate_sha256, variant_sha256, control_sha256):
    raw = (directory / "probe_foundation_palette_sampling.log").read_text(encoding="utf-8", errors="replace")
    marker, row_marker = "FOUNDATION_PALETTE_SAMPLING ", "FOUNDATION_PALETTE_SAMPLING_ROW "
    footers = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in raw.splitlines() if line.startswith(row_marker)]
    names = ["transition_%s_%d_%s" % (inverse, water, blend)
             for inverse in ("false", "true") for water in range(3) for blend in ("0.0", "0.375", "1.0")
             if not smoke or (water == 2 and blend != "1.0")]
    if not smoke:
        names += ["extrapolation_-0.25", "extrapolation_1.25", "same_identity", "not_temporal", "live_program_0", "live_program_1"]
    if not hdr_readback_control_complete(raw) or len(footers) != 1:
        return False
    footer = footers[0]
    if not (footer.get("failures") == 0 and footer.get("rows") == len(rows) == len(names)
            and footer.get("smoke_only") is smoke and [row.get("name") for row in rows] == names
            and footer.get("readback") == "lossless_rgba16f_via_packed_rgba8"
            and footer.get("reference_sha256") == "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b"
            and footer.get("candidate_sha256") == candidate_sha256
            and footer.get("selected_variant_sha256") == variant_sha256
            and footer.get("control_shader_sha256") == control_sha256
            and footer.get("control_kind") == "changed_player_colour" and footer.get("forced_angle_path") is True
            and footer.get("adverse_control_rows", 0) == sum(row.get("adverse_control_exact") is False for row in rows)
            and footer.get("adverse_control_rows", 0) > 0):
        return False
    def exact(row):
        return (row.get("valid") is True and row.get("exact") is True and row.get("format") == 11
                and row.get("changed_pixels") == 0 and row.get("max_linear_rgb") == 0
                and row.get("max_relative_rgb") == 0 and row.get("max_alpha") == 0
                and row.get("max_rgba8_code_delta") == 0
                and isinstance(row.get("direct_sha256"), str) and len(row["direct_sha256"]) == 64
                and row.get("direct_sha256") == row.get("cached_sha256"))
    return all(exact(row) and exact(row.get("first_draw", {}))
               and row.get("direct_sha256") == row.get("first_draw", {}).get("direct_sha256")
               and len(row.get("reference_draw_sync_usec", [])) == (1 if smoke else 3)
               and len(row.get("candidate_draw_sync_usec", [])) == (1 if smoke else 3) for row in rows)


def history_complete(directory, smoke, sources):
    raw = (directory / "probe_foundation_viewport_history.log").read_text(encoding="utf-8", errors="replace")
    marker, row_marker = "FOUNDATION_VIEWPORT_HISTORY ", "FOUNDATION_VIEWPORT_HISTORY_ROW "
    footers = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in raw.splitlines() if line.startswith(row_marker)]
    count = 3 if smoke else 12
    if not hdr_readback_control_complete(raw) or len(footers) != 1 or len(rows) != count:
        return False
    footer = footers[0]
    if not (footer.get("failures") == 0 and footer.get("rows") == count and footer.get("smoke_only") is smoke
            and footer.get("readback") == "lossless_rgba16f_via_packed_rgba8"
            and footer.get("main_sha256") == sources["main"]
            and footer.get("palette_sha256") == sources["palette"]
            and footer.get("vapour_sha256") == sources["vapour"]
            and [row.get("phase") for row in rows] == list(range(count))):
        return False
    def admissible(row):
        return (row.get("valid") is True and row.get("format") == 11
                and 0 <= row.get("max_rgba8_code_delta", 999) <= 1
                and 0 <= row.get("max_relative_rgb", 999) <= 1 / 512
                and 0 <= row.get("max_alpha", 999) <= 1 / 1024)
    hashes = [row.get("comparison", {}).get("direct_sha256", "") for row in rows]
    return (all(row.get("drawn_delta") == 1 and admissible(row.get("comparison", {}))
                and row.get("old_order_control", {}).get("valid") is True
                and row.get("old_order_control", {}).get("format") == 11
                and row.get("old_order_control", {}).get("direct_sha256") == row.get("comparison", {}).get("direct_sha256")
                and len(row.get("old_order_control", {}).get("cached_sha256", "")) == 64 for row in rows)
            and all(len(digest) == 64 for digest in hashes)
            and all(hashes[index] != hashes[index + 1] for index in range(count - 1))
            and footer.get("dynamic_rows") == count - 1
            and footer.get("adverse_rows", 0) > 0
            and footer.get("adverse_rows") == sum(not admissible(row.get("old_order_control", {})) for row in rows))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--palette-only", action="store_true", help="Skip both route diagnostic arms")
    parser.add_argument("--standalone-palette", action="store_true", help="Use a four-file presentation project without native runtime; implies --palette-only")
    parser.add_argument("--smoke-only", action="store_true", help="Only the short graphical smoke population; implies --palette-only")
    parser.add_argument("--candidate-palette", action="store_true", help="Qualify Foundation/F2/current including live zero-flair edits; historical F4 stays separately adverse")
    parser.add_argument("--cache-probe", action="store_true", help="Run the independent direct/cache proof in a standalone presentation project, first three smoke rows then all eighteen")
    parser.add_argument("--emission-probe", action="store_true", help="Run exact frozen-F4/current emission comparisons, first eight smoke rows then all forty-four")
    parser.add_argument("--particle-probe", action="store_true", help="Run source-built native particle classification with six smoke and thirty full exact first/steady pixel pairs")
    parser.add_argument("--sampling-probe", action="store_true", help="Compare explicit level-zero sampling to frozen P3: four smoke then twenty-four strict HDR cases")
    parser.add_argument("--history-probe", action="store_true", help="Prove current-draw vapour target ordering: three smoke then twelve dynamic first-frame cases")
    args = parser.parse_args()
    if sum((args.cache_probe, args.emission_probe, args.candidate_palette, args.particle_probe, args.sampling_probe, args.history_probe)) > 1:
        parser.error("Cache, emission, candidate palette, native particle, sampling and history probes are separate populations")
    if args.particle_probe and args.standalone_palette:
        parser.error("The particle probe requires the complete project and source-built native candidate")
    standalone = args.standalone_palette or args.cache_probe or args.emission_probe or args.sampling_probe or args.history_probe
    if not standalone and args.native_candidate is None:
        parser.error("--native-candidate is required unless --standalone-palette is selected")
    palette_only = args.palette_only or standalone or args.smoke_only or args.particle_probe
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    receipt = out / "diagnostics.json"
    report = {"scope":"Diagnostic only; no full qualification", "palette_only":palette_only,
              "standalone_palette":standalone, "smoke_only":args.smoke_only,
              "candidate_palette":args.candidate_palette, "cache_probe":args.cache_probe,
              "emission_probe":args.emission_probe, "particle_probe":args.particle_probe, "sampling_probe":args.sampling_probe,
              "history_probe": args.history_probe,
              "status":"running","cases":[]}
    previous_runner_root = runner.ROOT
    def save():
        runner.write_json(receipt, report)
    save()
    try:
        if sys.platform != "win32": raise RuntimeError("Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            if source != args.expected_source: raise RuntimeError("Source mismatch")
            report["source_commit"] = source
            report["source_tree"] = windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
            if not standalone:
                report.update(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()))
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            before = windows.tested_inputs(ROOT)
            report["frozen_shaders"] = {}
            frozen = () if args.cache_probe or args.emission_probe or args.particle_probe or args.sampling_probe or args.history_probe else (("ORIGINAL", FOUNDATION), ("F2", F2), ("F3", F3), ("F4", F4))
            for label, rev in frozen:
                path = out / (label.lower() + "-palette.gdshader")
                path.write_bytes(windows.git(ROOT, "show", rev + ":godot/shaders/material_palette.gdshader"))
                os.environ["CYBERSAND_FOUNDATION_" + label + "_PALETTE"] = path.as_posix()
                report["frozen_shaders"][label] = {"source_commit":rev, "sha256":runner.sha256(path)}
            if args.emission_probe:
                path = out / "f4-emission.gdshader"
                path.write_bytes(windows.git(ROOT, "show", F4 + ":godot/shaders/material_emission.gdshader"))
                os.environ["CYBERSAND_FOUNDATION_F4_EMISSION"] = path.as_posix()
                os.environ["CYBERSAND_FOUNDATION_EMISSION_FRAME_OUTPUT"] = (out / "emission-frames").as_posix()
                os.environ.pop("CYBERSAND_FOUNDATION_CANDIDATE_EMISSION", None)
                os.environ.pop("CYBERSAND_FOUNDATION_EMISSION_CASE", None)
                report["frozen_shaders"]["F4_emission"] = {"source_commit":F4, "sha256":runner.sha256(path)}
            if args.sampling_probe:
                path = out / "p3-palette.gdshader"
                path.write_bytes(windows.git(ROOT, "show", P3 + ":godot/shaders/material_palette.gdshader"))
                os.environ["CYBERSAND_FOUNDATION_FULL_PALETTE_REFERENCE"] = path.as_posix()
                prefix = b"#define CYBER_BOUNDED_CROSSFADE\n"
                report["frozen_shaders"]["P3_palette"] = {"source_commit": P3, "sha256": runner.sha256(path),
                    "bounded_sha256": hashlib.sha256(prefix + path.read_bytes()).hexdigest()}
                report["candidate_bounded_sha256"] = hashlib.sha256(prefix + (ROOT / "godot/shaders/material_palette.gdshader").read_bytes()).hexdigest()
            if standalone:
                runner.ROOT, report["standalone_inputs"] = stage_palette_project(out, args.cache_probe, args.emission_probe, args.sampling_probe, args.history_probe)
            if args.history_probe:
                path = out / "selected-main.txt"
                path.write_bytes(windows.git(ROOT, "show", "HEAD:godot/scripts/main.gd"))
                if path.read_bytes() != (ROOT / "godot/scripts/main.gd").read_bytes():
                    raise RuntimeError("Main input differs from frozen source")
                os.environ["CYBERSAND_FOUNDATION_MAIN_SOURCE"] = path.as_posix()
                report["history_sources"] = {"main": runner.sha256(path),
                    "palette": report["standalone_inputs"]["shaders/material_palette.gdshader"],
                    "vapour": report["standalone_inputs"]["shaders/material_vapour_trail.gdshader"]}
        os.environ["CYBERSAND_SOURCE_REVISION"] = source
        if not standalone:
            os.environ.update(runner.native_qualification_environment(report["cybersand_runtime"]["sha256"], source))
        os.environ["CYBERSAND_FOUNDATION_TIMING"] = "1"
        os.environ.pop("CYBERSAND_WORKBENCH_EMPTY_EFFECTS", None)
        failed = False
        def execute(case, directory, role="case", **kwargs):
            directory.mkdir(parents=True, exist_ok=True)
            record, bad = runner.run_case(str(godot), case, directory, role, **kwargs)
            report["cases"].append({"directory":str(directory.relative_to(out)),"receipt":record})
            save()
            return record, bad
        imp = runner.Case("import", ("--editor","--quit"), execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        _, bad = execute(imp, out/"import", "preflight")
        if bad: raise RuntimeError("Fresh import failed")
        probe_name = "probe_foundation_palette_prepass" if args.cache_probe else "probe_foundation_palette_hotpath"
        diagnostic = "cache" if args.cache_probe else "palette"
        if args.emission_probe:
            probe_name, diagnostic = "probe_foundation_emission_hotpath", "emission"
        elif args.particle_probe:
            probe_name, diagnostic = "probe_foundation_particle_bounds", "particles"
        elif args.sampling_probe:
            probe_name, diagnostic = "probe_foundation_palette_sampling", "sampling"
        elif args.history_probe:
            probe_name, diagnostic = "probe_foundation_viewport_history", "history"
        micro = runner.Case(probe_name,
                            ("--rendering-driver","opengl3_angle","--script","res://tests/" + probe_name + ".gd"),
                            1200, 30.0, True)
        user_args = ("--foundation-palette-candidate",) if args.candidate_palette else ()
        smoke_flag = "--foundation-cache-smoke" if args.cache_probe else "--foundation-palette-smoke"
        if args.emission_probe:
            smoke_flag = "--foundation-emission-smoke"
        elif args.particle_probe:
            smoke_flag = "--foundation-particle-smoke"
        elif args.sampling_probe:
            smoke_flag = "--foundation-sampling-smoke"
        elif args.history_probe:
            smoke_flag = "--foundation-history-smoke"
        smoke = replace(micro, timeout=180, flags=(*micro.flags,"--",*user_args,smoke_flag))
        if user_args:
            micro = replace(micro, flags=(*micro.flags,"--",*user_args))
        def complete(directory, is_smoke):
            if args.history_probe:
                return history_complete(directory, is_smoke, report["history_sources"])
            if args.sampling_probe:
                return sampling_complete(directory, is_smoke, report["standalone_inputs"]["shaders/material_palette.gdshader"],
                                         report["candidate_bounded_sha256"], report["frozen_shaders"]["P3_palette"]["bounded_sha256"])
            if args.particle_probe:
                return particle_complete(directory, is_smoke)
            if args.emission_probe:
                return emission_complete(directory, is_smoke)
            return (cache_complete(directory, is_smoke) if args.cache_probe else
                    palette_complete(directory, is_smoke, args.candidate_palette))
        if diagnostic == "palette":
            # Compilation is preparation work. Give each original smoke arm its
            # own unchanged 180-second process deadline, then require the same
            # fixed-time pixel equality before the unchanged 1200-second matrix.
            reference_arm = "F2" if args.candidate_palette else "F4"
            smoke_rows = []
            report["palette_smoke_protocol"] = {
                "arms": [reference_arm, "Candidate"], "process_timeout_seconds": 180,
                "fresh_process_per_arm": True, "isolated_profile_per_arm": True,
                "shared_project_import": True, "cold_driver_cache_guaranteed": False,
                "full_matrix_timeout_seconds": 1200,
            }
            for arm in (reference_arm, "Candidate"):
                directory = out / ("palette-smoke-" + arm.lower())
                profile = directory / "profile"
                profile.mkdir(parents=True)
                env = dict(os.environ)
                env.update({key: str(profile.resolve()) for key in
                            ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")})
                arm_case = replace(smoke, flags=(*smoke.flags, "--foundation-palette-smoke-arm=" + arm))
                _, bad = execute(arm_case, directory, "preflight", env=env)
                if bad:
                    raise RuntimeError("Isolated palette smoke failed: " + arm + "; full diagnostics were not started")
                shader = ROOT / "godot/shaders/material_palette.gdshader" if arm == "Candidate" else out / (arm.lower() + "-palette.gdshader")
                variant_hash = hashlib.sha256(b"#define CYBER_BOUNDED_CROSSFADE\n" + shader.read_bytes()).hexdigest()
                smoke_rows.append(palette_smoke_arm(directory, arm, args.candidate_palette, variant_hash))
            report["palette_smoke_comparison"] = palette_smoke_pair(smoke_rows)
            save()
        else:
            _, bad = execute(smoke, out/(diagnostic + "-smoke"), "preflight")
            if bad or not complete(out/(diagnostic + "-smoke"), True):
                raise RuntimeError(diagnostic + " smoke failed; full diagnostics were not started")
        if not args.smoke_only:
            _, bad = execute(micro, out/diagnostic)
            if bad or not complete(out/diagnostic, False):
                raise RuntimeError("Complete " + diagnostic + " diagnostic failed")
        if not palette_only:
            cases = windows.select_architecture_cases(runner.discover_cases(), "original")
            by_name = {case.name:case for case in cases}
            for label, displayed in (("displayed", True), ("headless", False)):
                directory = out / label
                directory.mkdir(parents=True, exist_ok=True)
                contexts = runner.architecture_context.prepare_contexts(cases, directory)
                producer = by_name["test_architecture_flagships_native"]
                record, bad = execute(producer, directory, **runner.context_case_kwargs(producer, contexts, []))
                failed |= bad
                if bad: continue
                case = replace(by_name["test_architecture_gameplay"], requires_display=displayed,
                               flags=("--script","res://tests/probe_cumulative_architecture_recovery.gd"))
                kwargs = runner.context_case_kwargs(case, contexts, [record])
                kwargs["env"]["ARCHITECTURE_GAMEPLAY_FAMILY"] = "orbital-fabrication"
                _, bad = execute(case, directory, **kwargs)
                failed |= bad
        with windows.metadata_budget():
            after = windows.tested_inputs(ROOT)
            report["source_drift"] = sorted(k for k in before.keys() | after.keys() if before.get(k) != after.get(k))
            if report["source_drift"]: raise RuntimeError("Source/runtime drift")
            if standalone:
                report["standalone_source_drift"] = [p for p,h in report["standalone_inputs"].items()
                                                     if runner.sha256(runner.ROOT/"godot"/p) != h]
                if report["standalone_source_drift"]: raise RuntimeError("Staged palette source drift")
        report["status"] = "completed_with_failures" if failed else "completed"
        save()
        return int(failed)
    except Exception as error:
        report["status"] = "incomplete"
        report["error"] = repr(error)
        save()
        print(report["error"], file=sys.stderr)
        return 1
    finally:
        runner.ROOT = previous_runner_root

if __name__ == "__main__":
    raise SystemExit(main())
