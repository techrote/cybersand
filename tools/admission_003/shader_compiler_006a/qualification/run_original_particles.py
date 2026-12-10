#!/usr/bin/env python3
"""Run original particle6/30 fixtures using the genuine retained B runtime.

The original display-split CLI's native-candidate route requires a fresh native
build at the shader source commit. This explicitly separate observer uses the
unchanged retained-runtime verifier instead, and preserves its genuine native
source/build identity. Original fixtures, case descriptors, numerical reader,
process supervisor and 180/1200-second limits remain unchanged.
"""
from __future__ import annotations

import argparse
from dataclasses import replace
import importlib
import json
import os
from pathlib import Path
import sys
import time

import run_original_controls as controls

PROBE = "probe_foundation_particle_bounds"
FLAGS = ("--rendering-driver", "opengl3_angle", "--script", "res://tests/" + PROBE + ".gd")
MARKER = "FOUNDATION_PARTICLE_BOUNDS"


def original_cases(runner):
    imported = runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
    full = runner.Case(PROBE, FLAGS, 1200, 30.0, True)
    smoke = replace(full, timeout=180, flags=(*full.flags, "--", "--foundation-particle-smoke"))
    return (("import", imported, "preflight", None), ("particles-smoke", smoke, "preflight", True),
            ("particles", full, "case", False))


def validate_particle(directory, process, smoke, palette_sha256):
    controls.modules()
    original = importlib.import_module("probe_foundation_display_split")
    raw = (directory / process["log"]).read_bytes()
    controls.validate_process(process, raw, 180 if smoke else 1200)
    command = process.get("command", [])
    flags = list(FLAGS) + (["--", "--foundation-particle-smoke"] if smoke else [])
    controls.require(command[1:6] == ["--rendering-method", "gl_compatibility", "--audio-driver", "Dummy", "--path"]
                     and command[7:] == flags and process.get("requires_display") is True
                     and process.get("name") == PROBE and process.get("role") == ("preflight" if smoke else "case"),
                     "Original particle fixture/flags/backend descriptor differs")
    text = raw.decode("utf-8")
    footers = controls.json_rows(text, MARKER + " ")
    rows = controls.json_rows(text, MARKER + "_ROW ")
    controls.json_rows(text, "FOUNDATION_HDR_READBACK_CONTROL ")
    controls.require(len(footers) == 1 and footers[0].get("shader_sha256") == palette_sha256
                     and footers[0].get("driver") == "opengl3_angle" and "ANGLE" in footers[0].get("renderer", "")
                     and "OpenGL API OpenGL ES 3.0 (ANGLE " in text,
                     "Actual particle source or ANGLE backend identity differs")
    controls.require(original.particle_complete(directory, smoke), "Unchanged original particle numerical reader rejected")
    controls.require(len(rows) == (6 if smoke else 30), "Original particle row denominator differs")
    return {"original_reader": "passed", "rows": len(rows), "first_and_steady_comparisons": len(rows) * 2,
            "raw_log_sha256": controls.sha(raw), "process_seconds": process["seconds"], "terminal": footers[0]}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.006a.original-particles.v1", "status": "running", "errors": [], "cases": [],
              "application_admission": False, "runtime_publication": False, "physical_acceptance": False,
              "native_route": "unchanged original retained-runtime verifier; genuine B build identity",
              "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT"),
              "scope": "Original particle6/30 and first/steady native classification; no native rebuild or application startup claim",
              "cache_conditions": "Seven fresh roots per child; project import shared; before-Popen cache inventories; global driver coldness unverified"}
    def save():
        (output / "original-particles.json").write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    save()
    started = time.monotonic()
    try:
        controls.require(sys.platform == "win32", "Actual Windows host required")
        report["observer_inputs"] = controls.observer_identity()
        report["registration"] = controls.original_registration(args.expected_source)
        scoped, runner, windows = controls.modules()
        with windows.metadata_budget():
            report["source"] = scoped.source_identity(args.expected_source)
            report["runtime"] = windows.verify_retained_runtime(controls.ROOT)
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        native = report["runtime"]
        plan = original_cases(runner)
        report["plan"] = [{"directory": label, "case": runner.case_dict(case), "role": role} for label, case, role, _ in plan]
        report["planned_processes_including_import"] = 3
        palette_sha = controls.sha((controls.ROOT / "godot/shaders/material_palette.gdshader").read_bytes())
        for label, case, role, smoke in plan:
            directory = output / label
            directory.mkdir()
            base = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = scoped.fresh_environment(output / "profiles", label, base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_FOUNDATION_TIMING="1",
                               GODOT_SILENCE_ROOT_WARNING="1")
            environment.update(runner.native_qualification_environment(native["cybersand_runtime"]["sha256"], native["runtime_source_commit"]))
            process, failed, observations = controls.run_observed_case(scoped, runner, godot, case, directory, role,
                environment, output / "profiles" / label, report["source"])
            entry = {"directory": label, "case": runner.case_dict(case), "process": process, "failed": failed,
                     "prelaunch_cache_observations": observations,
                     "profile_roots": {key: environment[key] for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")}}
            report["cases"].append(entry)
            try:
                raw = (directory / process["log"]).read_bytes()
                controls.validate_process(process, raw, case.timeout)
                engine_observations = [row for row in observations if row.get("launch", {}).get("kind") == "direct_engine"]
                controls.require(len(engine_observations) == 1 and engine_observations[0]["seal"]["complete"] is True,
                                 "Owned prelaunch engine cache observation incomplete")
                if smoke is not None:
                    entry["numerical"] = validate_particle(directory, process, smoke, palette_sha)
            except Exception as error:
                entry["failed"] = True
                entry["reader_error"] = type(error).__name__ + ": " + str(error)
            save()
            # The original display-split CLI does not start full after a failed
            # import or smoke. Preserve that execution population on failure.
            if entry["failed"]:
                break
        with windows.metadata_budget():
            controls.require(scoped.source_identity(args.expected_source) == report["source"], "Source changed during original particle controls")
            controls.require(windows.verify_retained_runtime(controls.ROOT) == native, "Published runtime changed during particle controls")
        controls.require(controls.original_registration(args.expected_source) == report["registration"], "Original source seal changed during particle controls")
        controls.require(controls.observer_identity() == report["observer_inputs"], "Qualification observer changed during particle controls")
        controls.require(len(report["cases"]) == 3 and not any(row["failed"] for row in report["cases"]),
                         "Original complete particle population failed or is incomplete")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - started
    save()
    print(json.dumps({"status": report["status"], "errors": report["errors"]}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
