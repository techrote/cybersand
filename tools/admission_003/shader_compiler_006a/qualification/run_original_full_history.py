#!/usr/bin/env python3
"""Invoke and independently read the unchanged original full-history component.

Original staging, populations, flags, renderer, readers and clocks remain in
their original scripts. The existing isolated CLI observes per-child profiles
and caches. This wrapper adds source seals and original-result readback only.
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
from pathlib import Path
import sys

import run_original_controls as controls

SCRIPTS = {name: "tools/ci/probe_foundation_full_history_" + name + ".py" for name in ("cold", "visual", "natural")}
VISUAL_POPULATIONS = (("smoke-opaque", True, False, False), ("smoke-transparent", True, True, False),
                      ("full-opaque", False, False, False), ("full-transparent", False, True, False),
                      ("full1080-row-wrap", False, False, True))
PREFIX = b"#define CYBER_BOUNDED_CROSSFADE\n"
TRANSPORT_PREFIX = PREFIX + b"#define CYBER_FULL_HISTORY_TRANSPORT\n"


def validate_original(directory, experiment, source):
    _, _, windows = controls.modules()
    original = importlib.import_module("probe_foundation_full_history_" + experiment)
    path = directory / "experiment.json"
    document = controls.strict_json(path.read_text())
    controls.require(document.get("source_commit") == source and document.get("source_drift") == [],
                     "Original component source identity or staged drift differs")
    controls.require(document.get("source_tree") == controls.git("rev-parse", source + "^{tree}").decode().strip(),
                     "Original component source tree differs")
    controls.require(document.get("application_qualification") is False, "Component incorrectly claims application qualification")
    engine = document.get("godot_identity", {})
    controls.require(engine.get("version") == windows.GODOT_VERSION and engine.get("archive_sha512") == windows.GODOT_SHA512,
                     "Original pinned engine identity differs")
    inputs = document["inputs"]
    staged = directory / "standalone-project/godot"
    for name, digest in inputs.items():
        target = staged / name
        controls.require(target.resolve().is_relative_to(staged.resolve()) and target.is_file()
                         and controls.sha(target.read_bytes()) == digest, "Actual staged original input differs: " + name)
        if name not in ("shaders/frozen_q_palette.gdshader", "reference/frozen_q_cache.gd.txt"):
            controls.require(target.read_bytes() == controls.git("show", source + ":godot/" + name),
                             "Staged input is not the exact tested source: " + name)
    palette = (staged / "shaders/material_palette.gdshader").read_bytes()
    expected_variant = controls.sha(TRANSPORT_PREFIX + palette)
    rows = []
    def validate_descriptor(process, flags):
        command = process.get("command", [])
        controls.require(len(command) >= 7 and command[1:6] == ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--path"]
                         and command[7:] == flags and process.get("requires_display") is True,
                         "Original component fixture/flags/backend descriptor differs")
    if experiment == "cold":
        controls.require(document.get("case_watchdog_seconds") == 90 and document.get("expected_variant_sha256") == expected_variant,
                         "Original cold90 registration differs")
        process = document["process"]
        validate_descriptor(process, ["--rendering-driver", "opengl3_angle", "--script", "res://" + original.PROBE])
        raw = (directory / "cold" / process["log"]).read_bytes()
        controls.validate_process(process, raw, 90)
        value = original.validate(raw.decode("utf-8"), inputs, expected_variant)
        controls.require(value == document["result"], "Original cold reader receipt differs from raw evidence")
        rows.append({"population": "cold", "process_seconds": process["seconds"], "result": value})
    elif experiment == "visual":
        controls.require(controls.sha((directory / "frozen-p3-palette.gdshader").read_bytes()) == original.REFERENCE_SHA256,
                         "Retained frozen visual reference differs")
        controls.require(document.get("focused_watchdogs") == {"smoke": 600, "full": 1200}
                         and document.get("expected_variant_sha256") == expected_variant, "Original visual registration differs")
        controls.require([entry.get("name") for entry in document["cases"]] == [row[0] for row in VISUAL_POPULATIONS],
                         "Original visual case order/population differs")
        for entry, (label, smoke, transparent, wide) in zip(document["cases"], VISUAL_POPULATIONS):
            process = entry["process"]
            flags = ["--rendering-driver", "opengl3_angle", "--script", "res://" + original.PROBE, "--"]
            if smoke: flags.append("--foundation-full-history-smoke")
            if transparent: flags.append("--foundation-full-history-transparent")
            if wide: flags.append("--foundation-full-history-wide")
            validate_descriptor(process, flags)
            raw = (directory / label / process["log"]).read_bytes()
            controls.validate_process(process, raw, 600 if smoke else 1200)
            controls.require(entry.get("log_sha256") == controls.sha(raw), "Original visual raw-log custody differs")
            value = original.validate(raw.decode("utf-8"), inputs, smoke, transparent, wide, expected_variant)
            controls.require(value == entry["result"], "Original visual reader receipt differs from raw evidence")
            rows.append({"population": label, "process_seconds": process["seconds"], "result": value})
        controls.require(sum(len(row["result"]["rows"]) for row in rows) == 106, "Original 106-row visual denominator differs")
    else:
        controls.require(document.get("focused_watchdogs") == {"smoke": 600, "full": 1200}, "Original natural registration differs")
        q_shader = (staged / "shaders/frozen_q_palette.gdshader").read_bytes()
        q_helper = (staged / "reference/frozen_q_cache.gd.txt").read_bytes()
        controls.require(controls.sha(q_shader) == original.Q_SHADER_SHA and controls.sha(q_helper) == original.Q_HELPER_SHA,
                         "Frozen Q source identity differs")
        binding = q_helper.decode().replace("res://shaders/material_palette.gdshader", "res://shaders/frozen_q_palette.gdshader").replace(
            "ShaderSelector.for_current_renderer(CanonicalPalette).code",
            "ShaderSelector.palette_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME).code")
        variants = {"Q": controls.sha(PREFIX + q_shader), "Candidate": expected_variant, "Q_helper_binding": controls.sha(binding.encode())}
        controls.require([entry.get("name") for entry in document["cases"]] == ["smoke", "full"], "Original natural populations differ")
        for entry, smoke in zip(document["cases"], (True, False)):
            label, process = entry["name"], entry["process"]
            flags = ["--rendering-driver", "opengl3_angle", "--script", "res://" + original.PROBE, "--"]
            if smoke: flags.append("--foundation-history-natural-smoke")
            validate_descriptor(process, flags)
            raw = (directory / label / process["log"]).read_bytes()
            controls.validate_process(process, raw, 600 if smoke else 1200)
            controls.require(entry.get("log_sha256") == controls.sha(raw), "Original natural raw-log custody differs")
            value = original.validate(raw.decode("utf-8"), inputs, smoke, variants)
            controls.require(value == entry["result"], "Original natural reader receipt differs from raw evidence")
            rows.append({"population": label, "process_seconds": process["seconds"], "result": value})
    controls.require(document.get("status") == "passed" and document.get("errors") == [], "Original component did not pass")
    return {"original_report_sha256": controls.sha(path.read_bytes()), "populations": rows,
            "original_result": "passed", "visual_comparisons": 212 if experiment == "visual" else None}


def validate_child_custody(directory, source, tree, expected_cases):
    path = directory / "child-environments.json"
    document = controls.strict_json(path.read_text())
    controls.require(document.get("source") == source and document.get("tree") == tree and document.get("errors") == [],
                     "Original isolated-child source or observation errors differ")
    controls.require(document.get("driver_cache_coldness") == "unverified", "Unsupported driver cache coldness claim")
    engines = []
    for child in document["children"]:
        seal = child["cache_before"]
        target = directory / seal["file"]
        data = target.read_bytes()
        controls.require(target.parent == directory and controls.sha(data) == seal["sha256"] and len(data) == seal["bytes"],
                         "Original child cache inventory custody differs")
        value = controls.strict_json(data.decode())
        controls.require(value.get("source") == source and value.get("tree") == tree and value.get("command") == child["command"],
                         "Cache observation does not identify the actual child")
        if value.get("applicable") is True:
            controls.require(value.get("complete") is True and value.get("boundary") == "immediately_before_original_Popen",
                             "Owned engine cache observation incomplete or wrong boundary")
            engines.append({"child": child["child"], "pid": child["pid"], "profiles": child["profiles"],
                            "seal": seal, "configured_roots_empty": value["configured_roots_empty"],
                            "roots": [{key: row[key] for key in ("kind", "exists", "empty", "bytes", "inventory_sha256")}
                                      for row in value["roots"]]})
    controls.require(len(engines) == expected_cases, "Original actual engine child population differs")
    return {"child_environments_sha256": controls.sha(path.read_bytes()), "engine_children": engines,
            "global_driver_cache_coldness": "unverified"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--experiment", choices=tuple(SCRIPTS), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "original-full-history.json"
    report = {"schema": "cybersand.006a.original-full-history.v1", "status": "running", "errors": [],
              "experiment": args.experiment, "application_admission": False, "runtime_publication": False,
              "physical_acceptance": False, "scope": "Unchanged original standalone component with original reader and cache/source custody",
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT")}
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    try:
        controls.require(sys.platform == "win32", "Actual Windows host required")
        report["observer_inputs"] = controls.observer_identity()
        report["registration"] = controls.original_registration(args.expected_source)
        scoped, _, windows = controls.modules()
        with windows.metadata_budget():
            source = scoped.source_identity(args.expected_source)
        report["source"] = source
        import isolated_cli
        original_dir, observations = output / "original", output / "child-observations"
        arguments = ["--repo", str(controls.ROOT), "--expected-source", args.expected_source,
                     "--expected-tree", source["tree"], "--profile-root", str(observations), "--script", SCRIPTS[args.experiment],
                     "--", "--godot-archive", str(args.godot_archive.resolve()), "--expected-source", args.expected_source,
                     "--output", str(original_dir)]
        report["original_invocation"] = {"isolation": "tools/admission_003/completion_002/qualification/isolated_cli.py", "arguments": arguments}
        save()
        code = isolated_cli.main(arguments)
        report["original_exit_code"] = code
        with windows.metadata_budget():
            controls.require(scoped.source_identity(args.expected_source) == source, "Source changed during original component")
        controls.require(controls.original_registration(args.expected_source) == report["registration"], "Original source seal changed during component")
        controls.require(controls.observer_identity() == report["observer_inputs"], "Qualification observer changed during component")
        report["cache_custody"] = validate_child_custody(observations, args.expected_source, source["tree"],
                                                       {"cold": 1, "visual": 5, "natural": 2}[args.experiment])
        report["readback"] = validate_original(original_dir, args.experiment, args.expected_source)
        controls.require(code == 0, "Original component returned failure")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    save()
    print(json.dumps({"status": report["status"], "experiment": args.experiment, "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
