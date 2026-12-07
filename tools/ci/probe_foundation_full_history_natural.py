#!/usr/bin/env python3
"""Matched natural-frame component experiment; no application acceptance credit."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import statistics
import sys

import probe_foundation_display_split as staging
import run_godot_regressions as runner
import run_windows_godot_regressions as windows

ROOT = windows.ROOT
PROBE = "tests/probe_foundation_full_history_natural.gd"
REFERENCE = "72cbe312f2dbb7b979719e94571031677084a03c"
Q_SHADER_SHA = "03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f"
Q_HELPER_SHA = "1d50c661d8119fcf643394b979b2fe42e7fdaf8e6bdc2868fc49d024e6667e5d"
PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n"
TRANSPORT_PREFIX = PREFIX + b"#define CYBER_FULL_HISTORY_TRANSPORT\n"


def require(value, message):
    if not value:
        raise RuntimeError(message)


def validate(raw, inputs, smoke, variants):
    marker = "FOUNDATION_FULL_HISTORY_NATURAL "
    row_marker = "FOUNDATION_FULL_HISTORY_NATURAL_ROW "
    summaries = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    rows = [json.loads(line[len(row_marker):]) for line in raw.splitlines() if line.startswith(row_marker)]
    count, samples = (2, 4) if smoke else (6, 64)
    require(staging.hdr_readback_control_complete(raw), "Lossless HDR control failed")
    require(len(summaries) == 1 and len(rows) == count, "Natural population incomplete")
    footer = summaries[0]
    require(footer.get("failures") == 0 and footer.get("rows") == count, "Natural assertions failed")
    require(footer.get("smoke_only") is smoke and footer.get("samples_per_arm_per_case") == samples * 2, "Sample population changed")
    require(footer.get("measured_natural_frames") == count * 4 * samples, "Natural frame denominator changed")
    require(footer.get("Q_source_sha256") == Q_SHADER_SHA and footer.get("Q_helper_sha256") == Q_HELPER_SHA, "Frozen Q identity mismatch")
    require(footer.get("Q_helper_binding_sha256") == variants["Q_helper_binding"], "Frozen Q admission adaptation mismatch")
    require(footer.get("candidate_source_sha256") == inputs["shaders/material_palette.gdshader"], "Candidate source mismatch")
    require(footer.get("candidate_helper_sha256") == inputs["scripts/palette_presentation_cache.gd"], "Candidate helper mismatch")
    require(footer.get("Q_variant_sha256") == variants["Q"] and footer.get("candidate_variant_sha256") == variants["Candidate"], "Selected ANGLE variant mismatch")
    require(footer.get("candidate_variant_kind") == "angle_full_history_transport" and footer.get("full_history_transport") is True, "Explicit full-history shader variant missing")
    require(footer.get("driver") == "opengl3_angle" and footer.get("output_size") == [1600, 900], "Actual ANGLE and fixed raster required")
    require(footer.get("readback") == "lossless_rgba16f_via_packed_rgba8", "Lossless readback footer absent")
    expected = [(kind, blend) for kind in ("architecture", "water", "botany") for blend in (1.0, 0.375)
                if not smoke or (kind != "water" and blend == 1.0)]
    require([(row.get("name", "").split("_")[0], row.get("snapshot_blend")) for row in rows] == expected, "Scene/blend population changed")
    require(len({row.get("name") for row in rows}) == count, "Duplicate natural cases")
    for row in rows:
        endpoint = row["snapshot_blend"] == 1.0
        require(row.get("endpoint_equivalence_required") is endpoint, "Endpoint predicate changed")
        pixels = row.get("pixels", {})
        require(pixels.get("valid") is True, "Frame comparison absent")
        if endpoint:
            require(pixels.get("max_rgba8_code_delta", 256) <= 1
                    and pixels.get("max_relative_rgb", 1.0) <= 1.0 / 512.0
                    and pixels.get("max_alpha", 1.0) <= 1.0 / 1024.0, "Settled endpoint bounds failed")
        blocks = row.get("blocks", [])
        require([block.get("arm") for block in blocks] == ["Q", "Candidate", "Candidate", "Q"], "ABBA order changed")
        by_arm = {"Q": [], "Candidate": []}
        raster = row["name"].startswith("botany_")
        for block in blocks:
            times = block.get("interval_usec", [])
            require(len(times) == samples and all(isinstance(value, int) and value > 0 for value in times), "Natural intervals missing")
            require(block.get("natural_draw_delta") == samples, "Natural draw progression incomplete")
            state = block.get("cache", {})
            if block["arm"] == "Candidate":
                if endpoint:
                    require(state.get("side_active") is False and state.get("active") is (not raster), "Candidate endpoint cache/direct path not admitted")
                else:
                    require(state.get("side_active") is True and state.get("shader_shared") is True and state.get("side_shader_shared") is True
                            and state.get("side_raster") is raster, "Candidate side path not admitted")
            else:
                require(state.get("active") is (not raster), "Frozen Q cache/direct path not admitted")
            by_arm[block["arm"]].extend(times)
        for arm, times in by_arm.items():
            ordered = sorted(times)
            actual = row.get(arm, {})
            require(actual.get("count") == 2 * samples and actual.get("median_usec") == statistics.median(times)
                    and actual.get("p95_usec") == ordered[math.ceil(len(times) * 0.95) - 1]
                    and actual.get("p99_usec") == ordered[math.ceil(len(times) * 0.99) - 1]
                    and actual.get("min_usec") == ordered[0] and actual.get("max_usec") == ordered[-1], "Natural statistics do not match raw intervals")
    return {"summary": footer, "rows": rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {"schema": "cybersand.foundation.full-history-natural.v1", "status": "running", "errors": [],
              "application_qualification": False, "focused_watchdogs": {"smoke": 600, "full": 1200},
              "scope": "Fixed synthetic palette component ABBA. Settled endpoint equivalence and added full-history cost are separate; no Main, owner FPS or cold startup acceptance."}
    receipt = out / "experiment.json"
    previous_root = runner.ROOT
    inputs = {}
    staged = None
    try:
        require(sys.platform == "win32", "Actual Windows host required")
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            require(source == args.expected_source, "Exact source mismatch")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
            staged, inputs = staging.stage_palette_project(out, cache_probe=True)
            for relative in (PROBE, "tests/probe_foundation_palette_full_history.gd", "tests/full_crossfade_reference.gd",
                             "tests/probe_foundation_palette_crossfade.gd", "tests/probe_foundation_palette_crossfade_reference.gd"):
                data = windows.git(ROOT, "show", "HEAD:godot/" + relative)
                (staged / "godot" / relative).write_bytes(data)
                inputs[relative] = hashlib.sha256(data).hexdigest()
            q_shader = windows.git(ROOT, "show", REFERENCE + ":godot/shaders/material_palette.gdshader")
            q_helper = windows.git(ROOT, "show", REFERENCE + ":godot/scripts/palette_presentation_cache.gd")
            require(hashlib.sha256(q_shader).hexdigest() == Q_SHADER_SHA and hashlib.sha256(q_helper).hexdigest() == Q_HELPER_SHA, "Frozen Q authentication failed")
            for relative, data in (("shaders/frozen_q_palette.gdshader", q_shader), ("reference/frozen_q_cache.gd.txt", q_helper)):
                path = staged / "godot" / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
                inputs[relative] = hashlib.sha256(data).hexdigest()
            variants = {"Q": hashlib.sha256(PREFIX + q_shader).hexdigest(),
                        "Candidate": hashlib.sha256(TRANSPORT_PREFIX + (staged / "godot/shaders/material_palette.gdshader").read_bytes()).hexdigest()}
            binding = q_helper.decode().replace("res://shaders/material_palette.gdshader", "res://shaders/frozen_q_palette.gdshader").replace(
                "ShaderSelector.for_current_renderer(CanonicalPalette).code",
                "ShaderSelector.palette_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME).code")
            variants["Q_helper_binding"] = hashlib.sha256(binding.encode()).hexdigest()
            report["reference"] = {"source": REFERENCE, "shader_sha256": Q_SHADER_SHA, "helper_sha256": Q_HELPER_SHA,
                                   "binding_only_adaptation": "Frozen helper canonical resource path and known ANGLE admission; rendering logic unchanged."}
        report["inputs"] = inputs
        runner.ROOT = staged
        profile = out / "isolated-profile"
        profile.mkdir()
        env = {key: value for key, value in os.environ.items() if not key.startswith("CYBERSAND_")}
        env.update(APPDATA=str(profile / "roaming"), LOCALAPPDATA=str(profile / "local"),
                   CYBERSAND_SOURCE_REVISION=source, GODOT_SILENCE_ROOT_WARNING="1",
                   CYBERSAND_FOUNDATION_Q_CACHE_REFERENCE=str(staged / "godot/reference/frozen_q_cache.gd.txt"))
        for name in ("roaming", "local"):
            (profile / name).mkdir()
        report["cases"] = []
        for label, smoke in (("smoke", True), ("full", False)):
            flags = ["--rendering-driver", "opengl3_angle", "--script", "res://" + PROBE, "--"]
            if smoke:
                flags.append("--foundation-history-natural-smoke")
            case = runner.Case("probe_foundation_full_history_natural", tuple(flags), 600 if smoke else 1200, 30.0, True)
            directory = out / label
            directory.mkdir()
            record, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            entry = {"name": label, "process": record}
            report["cases"].append(entry)
            runner.write_json(receipt, report)
            require(not failed, "Natural component process failed: " + label)
            log = directory / "probe_foundation_full_history_natural.log"
            entry["log_sha256"] = runner.sha256(log)
            entry["result"] = validate(log.read_text(encoding="utf-8", errors="replace"), inputs, smoke, variants)
            runner.write_json(receipt, report)
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(repr(error))
        print(repr(error), file=sys.stderr)
    finally:
        runner.ROOT = previous_root
        if staged is not None:
            drift = [name for name, digest in inputs.items() if runner.sha256(staged / "godot" / name) != digest]
            report["source_drift"] = drift
            if drift:
                report["status"] = "failed"
        runner.write_json(receipt, report)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
