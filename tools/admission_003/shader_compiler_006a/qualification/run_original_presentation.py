#!/usr/bin/env python3
"""Invoke unchanged original presentation populations with source and cache seals.

The original display-split script owns fixtures, renderer, staging, deadlines,
measurement intervals and numerical predicates. These standalone components do
not establish application startup, native GL equality or owner frame cadence.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
from pathlib import Path
import sys

import run_original_controls as controls
from run_original_full_history import validate_child_custody

SCRIPT = "tools/ci/probe_foundation_display_split.py"
PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n"
FAMILIES = {
    "sampling": ("sampling", "probe_foundation_palette_sampling", "sampling_probe", (4, 24)),
    "prepass": ("cache", "probe_foundation_palette_prepass", "cache_probe", (3, 18)),
    "history": ("history", "probe_foundation_viewport_history", "history_probe", (3, 12)),
    "emission": ("emission", "probe_foundation_emission_hotpath", "emission_probe", (8, 44)),
    "palette": ("palette", "probe_foundation_palette_hotpath", "candidate_palette", (2, 14)),
}
MARKERS = {"sampling": "FOUNDATION_PALETTE_SAMPLING", "prepass": "FOUNDATION_PALETTE_PREPASS",
           "history": "FOUNDATION_VIEWPORT_HISTORY", "emission": "FOUNDATION_EMISSION_HOTPATH",
           "palette": "FOUNDATION_PALETTE_HOTPATH"}


def registration(family):
    label, fixture, mode, counts = FAMILIES[family]
    flags = ["--rendering-driver", "opengl3_angle", "--script", "res://tests/" + fixture + ".gd"]
    rows = [{"directory": "import", "name": "import", "flags": ["--editor", "--quit"],
             "display": False, "timeout": 1200, "role": "preflight"}]
    if family == "palette":
        flags += ["--", "--foundation-palette-candidate"]
        for arm in ("F2", "Candidate"):
            rows.append({"directory": "palette-smoke-" + arm.lower(), "name": fixture,
                         "flags": flags + ["--foundation-palette-smoke", "--foundation-palette-smoke-arm=" + arm],
                         "display": True, "timeout": 180, "role": "preflight", "smoke": True, "arm": arm})
    else:
        rows.append({"directory": label + "-smoke", "name": fixture,
                     "flags": flags + ["--", "--foundation-" + label + "-smoke"],
                     "display": True, "timeout": 180, "role": "preflight", "smoke": True})
    rows.append({"directory": label, "name": fixture, "flags": flags, "display": True,
                 "timeout": 1200, "role": "case", "smoke": False})
    return rows


def staged_paths(family):
    if family == "emission":
        return {"scripts/material_appearance_lut.gd", "shaders/material_emission.gdshader",
                "tests/probe_foundation_emission_hotpath.gd", "tests/hdr_framebuffer_readback.gd"}
    paths = {"scripts/material_appearance_lut.gd", "scripts/palette_shader_selector.gd",
             "scripts/palette_material_domain_variant.gd", "shaders/material_palette.gdshader"}
    if family == "palette":
        return paths | {"tests/probe_foundation_palette_hotpath.gd"}
    paths |= {"scripts/palette_presentation_cache.gd", "tests/probe_foundation_palette_prepass.gd",
              "tests/hdr_framebuffer_readback.gd"}
    if family == "sampling": paths.add("tests/probe_foundation_palette_sampling.gd")
    if family == "history":
        paths |= {"shaders/material_vapour_trail.gdshader", "tests/probe_foundation_viewport_history.gd"}
    return paths


def validate_palette_full(directory, rows, shaders):
    expected = [(variant, arm) for variant in range(4) for arm in
                (("Foundation", "Candidate", "F2", "Candidate", "Foundation") if variant == 0
                 else ("Foundation", "F2", "Candidate"))]
    controls.require([(row.get("variant"), row.get("arm")) for row in rows] == expected,
                     "Original full palette case/arm order differs")
    frames = {}
    for row in rows:
        variant, arm = row["variant"], row["arm"]
        frame = directory / "probe_foundation_palette_hotpath-artifacts" / ("variant-" + str(variant) + "-" + arm + ".bin")
        data = frame.read_bytes()
        controls.require(row.get("shader_sha256") == shaders[arm] and row.get("frame_format") == 11
                         and row.get("frame_size") == "(960, 540)" and len(data) == 960 * 540 * 16
                         and row.get("frame_sha256") == controls.sha(data)
                         and len(row.get("usec", [])) == 3 and all(type(value) is int and value > 0 for value in row["usec"]),
                         "Original full palette raw framebuffer or source custody differs")
        frames.setdefault(variant, set()).add(row["frame_sha256"])
    controls.require(len(frames) == 4 and all(len(hashes) == 1 for hashes in frames.values()),
                     "Original fixed-time frozen/candidate raw framebuffer equality failed")


def validate_original(directory, family, source):
    _, _, windows = controls.modules()
    original = importlib.import_module("probe_foundation_display_split")
    path = directory / "diagnostics.json"
    document = controls.strict_json(path.read_text())
    controls.require(document.get("source_commit") == source
                     and document.get("source_tree") == controls.git("rev-parse", source + "^{tree}").decode().strip(),
                     "Original presentation source identity differs")
    controls.require(document.get("source_drift") == [] and document.get("standalone_source_drift") == [],
                     "Original presentation source drift")
    for key in ("palette_only", "standalone_palette"):
        controls.require(document.get(key) is True, "Original standalone mode differs: " + key)
    controls.require(document.get("smoke_only") is False and document.get("particle_probe") is False,
                     "Original full presentation population differs")
    for _, _, mode, _ in FAMILIES.values():
        controls.require(document.get(mode) is (mode == FAMILIES[family][2]), "Original presentation family differs: " + mode)
    engine = document.get("godot_identity", {})
    controls.require(engine.get("version") == windows.GODOT_VERSION and engine.get("archive_sha512") == windows.GODOT_SHA512,
                     "Original pinned engine identity differs")
    inputs, staged = document["standalone_inputs"], directory / "standalone-project/godot"
    controls.require(set(inputs) == staged_paths(family), "Original staged input population differs")
    for name, digest in inputs.items():
        data = (staged / name).read_bytes()
        controls.require(controls.sha(data) == digest and data == controls.git("show", source + ":godot/" + name),
                         "Staged input is not exact tested source: " + name)
    expected_refs = ({"P3_palette": (original.P3, "p3-palette.gdshader", "material_palette.gdshader")} if family == "sampling" else
                     {"F4_emission": (original.F4, "f4-emission.gdshader", "material_emission.gdshader")} if family == "emission" else
                     {name: (rev, name.lower() + "-palette.gdshader", "material_palette.gdshader")
                      for name, rev in (("ORIGINAL", original.FOUNDATION), ("F2", original.F2), ("F3", original.F3), ("F4", original.F4))}
                     if family == "palette" else {})
    controls.require(set(document["frozen_shaders"]) == set(expected_refs), "Frozen original reference population differs")
    for name, (commit, filename, shader) in expected_refs.items():
        data = (directory / filename).read_bytes()
        record = document["frozen_shaders"][name]
        controls.require(record.get("source_commit") == commit and record.get("sha256") == controls.sha(data)
                         and data == controls.git("show", commit + ":godot/shaders/" + shader),
                         "Frozen original source differs: " + name)
    if family == "sampling":
        controls.require(document.get("candidate_bounded_sha256") == controls.sha(PREFIX + (staged / "shaders/material_palette.gdshader").read_bytes())
                         and document["frozen_shaders"]["P3_palette"].get("bounded_sha256") == controls.sha(PREFIX + (directory / "p3-palette.gdshader").read_bytes()),
                         "Original complete bounded source identity differs")
    if family == "history":
        data = (directory / "selected-main.txt").read_bytes()
        controls.require(data == controls.git("show", source + ":godot/scripts/main.gd")
                         and document.get("history_sources") == {"main": controls.sha(data),
                             "palette": inputs["shaders/material_palette.gdshader"], "vapour": inputs["shaders/material_vapour_trail.gdshader"]},
                         "Original history source binding differs")
    registered = registration(family)
    controls.require([row.get("directory") for row in document["cases"]] == [row["directory"] for row in registered],
                     "Original process population/order differs")
    result, smoke_rows = [], []
    for entry, spec in zip(document["cases"], registered):
        child = directory / spec["directory"]
        process = entry["receipt"]
        raw = (child / process["log"]).read_bytes()
        controls.validate_process(process, raw, spec["timeout"])
        command = process.get("command", [])
        prefix = ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--path"] if spec["display"] else ["--headless", "--path"]
        controls.require(command[1:1 + len(prefix)] == prefix and command[2 + len(prefix):] == spec["flags"]
                         and process.get("name") == spec["name"] and process.get("role") == spec["role"]
                         and process.get("requires_display") is spec["display"], "Original fixture/flags/backend descriptor differs")
        if not spec["display"]:
            result.append({"population": "import", "process_seconds": process["seconds"]})
            continue
        text = raw.decode("utf-8")
        marker = MARKERS[family]
        footers = controls.json_rows(text, marker + " ")
        rows = controls.json_rows(text, marker + "_ROW ")
        controls.json_rows(text, "FOUNDATION_HDR_READBACK_CONTROL ")
        controls.require(len(footers) == 1 and footers[0].get("driver") == "opengl3_angle"
                         and "ANGLE" in footers[0].get("renderer", "") and "OpenGL API OpenGL ES 3.0 (ANGLE " in text,
                         "Actual ANGLE backend marker missing or different")
        smoke = spec["smoke"]
        if family == "sampling":
            accepted = original.sampling_complete(child, smoke, inputs["shaders/material_palette.gdshader"],
                document["candidate_bounded_sha256"], document["frozen_shaders"]["P3_palette"]["bounded_sha256"])
        elif family == "history": accepted = original.history_complete(child, smoke, document["history_sources"])
        elif family == "prepass": accepted = original.cache_complete(child, smoke)
        elif family == "emission": accepted = original.emission_complete(child, smoke)
        elif smoke:
            arm = spec["arm"]
            shader = staged / "shaders/material_palette.gdshader" if arm == "Candidate" else directory / "f2-palette.gdshader"
            smoke_rows.append(original.palette_smoke_arm(child, arm, True, controls.sha(PREFIX + shader.read_bytes())))
            accepted = True
        else:
            accepted = original.palette_complete(child, False, True)
            shaders = {"Foundation": controls.sha(PREFIX + (directory / "original-palette.gdshader").read_bytes()),
                       "F2": controls.sha(PREFIX + (directory / "f2-palette.gdshader").read_bytes()),
                       "Candidate": controls.sha(PREFIX + (staged / "shaders/material_palette.gdshader").read_bytes())}
            validate_palette_full(child, rows, shaders)
        controls.require(accepted, "Unchanged original numerical reader rejected: " + spec["directory"])
        expected_count = (1 if family == "palette" and smoke else FAMILIES[family][3][0 if smoke else 1])
        controls.require(len(rows) == expected_count, "Original numerical row denominator differs")
        result.append({"population": spec["directory"], "process_seconds": process["seconds"],
                       "rows": len(rows), "raw_log_sha256": controls.sha(raw), "original_reader": "passed"})
    if family == "palette":
        controls.require(original.palette_smoke_pair(smoke_rows) == document.get("palette_smoke_comparison"),
                         "Original smoke comparison receipt differs")
        controls.require(document.get("palette_smoke_protocol") == {"arms": ["F2", "Candidate"],
            "process_timeout_seconds": 180, "fresh_process_per_arm": True, "isolated_profile_per_arm": True,
            "shared_project_import": True, "cold_driver_cache_guaranteed": False, "full_matrix_timeout_seconds": 1200},
            "Original palette smoke process/cache protocol differs")
    controls.require(document.get("status") == "completed" and not document.get("error"), "Original presentation did not complete")
    return {"original_report_sha256": controls.sha(path.read_bytes()), "populations": result, "original_result": "passed"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--family", choices=tuple(FAMILIES), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "original-presentation.json"
    report = {"schema": "cybersand.006a.original-presentation.v1", "status": "running", "errors": [],
              "family": args.family, "application_admission": False, "runtime_publication": False,
              "physical_acceptance": False, "registered_cases": registration(args.family),
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT")}
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    try:
        controls.require(sys.platform == "win32", "Actual Windows host required")
        report["observer_inputs"] = controls.observer_identity()
        report["registration"] = controls.original_registration(args.expected_source)
        scoped, _, windows = controls.modules()
        with windows.metadata_budget(): source = scoped.source_identity(args.expected_source)
        report["source"] = source
        import isolated_cli
        original_dir, observations = output / "original", output / "child-observations"
        mode = ["--standalone-palette", "--candidate-palette"] if args.family == "palette" else ["--" + FAMILIES[args.family][2].replace("_", "-")]
        arguments = ["--repo", str(controls.ROOT), "--expected-source", args.expected_source,
            "--expected-tree", source["tree"], "--profile-root", str(observations), "--script", SCRIPT, "--",
            "--godot-archive", str(args.godot_archive.resolve()), "--expected-source", args.expected_source,
            "--output", str(original_dir), *mode]
        report["original_invocation"] = {"isolation": "tools/admission_003/completion_002/qualification/isolated_cli.py", "arguments": arguments}
        save()
        code = isolated_cli.main(arguments)
        report["original_exit_code"] = code
        with windows.metadata_budget():
            controls.require(scoped.source_identity(args.expected_source) == source, "Source changed during original component")
        controls.require(controls.original_registration(args.expected_source) == report["registration"], "Original source seal changed during component")
        controls.require(controls.observer_identity() == report["observer_inputs"], "Qualification observer changed during component")
        report["cache_custody"] = validate_child_custody(observations, args.expected_source, source["tree"], len(registration(args.family)))
        report["readback"] = validate_original(original_dir, args.family, args.expected_source)
        controls.require(code == 0, "Original component returned failure")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    save()
    print(json.dumps({"status": report["status"], "family": args.family, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
