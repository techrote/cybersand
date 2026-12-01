#!/usr/bin/env python3
"""Source-bound actual Rapier tests, complete comparison, repeats and graphics."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import sys
import time
import runtime as rt

ARCHITECTURES = ["raycast", "wheels", "bogie", "continuous", "articulated"]
FOCUSED = [
    ("raycast", "track_lab/tests/test_raycast_track.gd", "TRACK_LAB_RAYCAST", "TRACK_LAB_RAYCAST_REPORT"),
    ("wheels", "track_lab/tests/test_wheel_track.gd", "TRACK_WHEEL_RESULT", ""),
    ("wheel-sensitivity", "track_lab/tests/test_wheel_sweep.gd", "TRACK_WHEEL_SWEEP", ""),
    ("continuous-articulated", "track_lab/tests/test_continuous_articulated.gd", "TRACK_LAB_C_REPORT", "TRACKLAB_C_REPORT"),
    ("continuous-footprint", "track_lab/tests/test_continuous_footprint.gd", "TRACK_LAB_C_FOOTPRINT", "TRACKLAB_C_FOOTPRINT_REPORT"),
    ("planar-steering", "track_lab/run_steering.gd", "TRACK_STEERING", ""),
    ("evaluator", "track_lab/tests/test_evaluator.gd", "TRACK_LAB_EVALUATOR", "TRACK_LAB_EVALUATOR_REPORT"),
    ("full-grade-control", "track_lab/tests/test_full_grade_control.gd", "TRACK_LAB_FULL_GRADE", "TRACK_LAB_FULL_GRADE_REPORT"),
]

FULL_GRADE_PHASES = [
    ("settle_braked", 360, 0.0, 1.0), ("hold", 300, 0.0, 1.0),
    ("controlled_descent", 180, -0.05, 0.0), ("stop", 180, 0.0, 1.0),
    ("neutral_release", 120, 0.0, 0.0), ("final_stop", 120, 0.0, 1.0),
]
FULL_GRADE_SOURCES = ["track_lab/tests/test_full_grade_control.gd", "track_lab/fixture.gd",
    "scripts/rapier_physics_bridge.gd", "track_lab/terrain.gd"] + [
    "track_lab/models/" + name + "_track.gd" for name in
    ["raycast", "wheel", "bogie", "continuous", "articulated"]]


def finite_json(text):
    def reject(value):
        raise ValueError("Non-finite JSON number: " + value)
    value = json.loads(text, parse_constant=reject)
    def visit(item):
        if isinstance(item, float) and not math.isfinite(item):
            raise ValueError("Non-finite JSON number")
        if isinstance(item, dict):
            for child in item.values():
                visit(child)
        elif isinstance(item, list):
            for child in item:
                visit(child)
    visit(value)
    return value


def marker(log, name):
    rows = [line[len(name) + 1:] for line in log.read_text(encoding="utf-8", errors="replace").splitlines()
            if line.startswith(name + " ")]
    if len(rows) != 1:
        raise RuntimeError("Expected one " + name + " marker in " + str(log))
    result = finite_json(rows[0])
    if not isinstance(result, dict):
        raise RuntimeError("Marker must be a JSON object: " + name)
    return result


def validate_full_grade(report, project, source):
    if (report.get("specimen") != "matched_full_grade_control" or
            report.get("source_sha") != source or report.get("backend") != "Rapier2D" or
            report.get("ticks_per_architecture") != 1260 or report.get("grade") != 0.1 or
            report.get("behavior_gates_ci") is not False):
        raise RuntimeError("Full-grade source, backend or specimen admission mismatch")
    expected = [{"name": name, "ticks": ticks, "left": drive, "right": drive, "brake": brake}
                for name, ticks, drive, brake in FULL_GRADE_PHASES]
    if report.get("phases") != expected:
        raise RuntimeError("Full-grade exact control schedule differs")
    hashes = report.get("source_files_sha256", {})
    if set(hashes) != set(FULL_GRADE_SOURCES):
        raise RuntimeError("Full-grade source coverage differs")
    for relative in FULL_GRADE_SOURCES:
        if rt.sha256(project / relative) != hashes[relative]:
            raise RuntimeError("Full-grade actual source differs: " + relative)
    observations = report.get("observations", [])
    if Counter(row.get("architecture") for row in observations) != Counter(ARCHITECTURES):
        raise RuntimeError("Full-grade architecture coverage differs")
    for row in observations:
        if (row.get("completed_ticks") != 1260 or row.get("body_nodes_surviving") != 0 or
                row.get("joint_nodes_surviving") != 0 or len(row.get("phases", [])) != 6):
            raise RuntimeError("Full-grade execution or teardown incomplete")
        start = 0
        for phase, contract in zip(row["phases"], expected):
            command = {key: contract[key] for key in ["left", "right", "brake"]}
            if (phase.get("name") != contract["name"] or phase.get("command") != command or
                    phase.get("start_tick") != start or phase.get("end_tick") != start + contract["ticks"] or
                    phase.get("requested_ticks") != contract["ticks"] or
                    phase.get("completed_ticks") != contract["ticks"] or phase.get("finite") is not True or
                    phase.get("fixture_faults") != [] or phase.get("tail_window_ticks") != 60):
                raise RuntimeError("Full-grade phase incomplete, changed or faulted")
            start += contract["ticks"]
    return {"checks": report["checks"], "specimens": 5, "ticks": 6300,
            "classification": "matched full-grade execution; hold, descent and grade exposure remain separate outcomes"}


def validate_focused(name, report, terminal, project, source=None):
    if report.get("failures", []) or terminal.get("failures", []):
        raise RuntimeError("Focused test reports failures: " + name)
    if name == "wheel-sensitivity":
        rows = report.get("rows", [])
        if len(rows) != 48 or any(row.get("fault") or row.get("ticks") != 900 for row in rows):
            raise RuntimeError("Wheel sensitivity campaign is incomplete or faulted")
        return {"specimens": len(rows), "ticks": sum(row["ticks"] for row in rows),
                "classification": "development sensitivity; traversal failures retained"}
    checks = report.get("checks", 0)
    if not isinstance(checks, int) or checks < 1:
        raise RuntimeError("Focused test did not execute assertions: " + name)
    if "checks" in terminal and terminal["checks"] != checks:
        raise RuntimeError("Focused report/terminal counts disagree: " + name)
    if name == "planar-steering" and (len(report.get("results", [])) != 8 or checks < 32):
        raise RuntimeError("Planar steering coverage is incomplete")
    if name == "full-grade-control":
        return validate_full_grade(report, project, source)
    for resource, digest in report.get("source_sha256", {}).items():
        if not resource.startswith("res://") or rt.sha256(project / resource[6:]) != digest:
            raise RuntimeError("Focused source identity differs: " + resource)
    return {"checks": checks, "classification": "mechanism assertions completed; no owner feel claim"}


def validate_campaign(report, terminal, architecture, expected, source):
    if report.get("schema") != "cybersand-track-lab-v1" or report.get("architecture") != architecture:
        raise RuntimeError("Wrong comparative schema or architecture")
    if report.get("source_sha") != source or report.get("backend") != "Rapier2D" or report.get("suite") != "full":
        raise RuntimeError("Comparative runtime/source admission mismatch")
    if report.get("failures") != [] or terminal.get("failures") != []:
        raise RuntimeError("Comparative report contains runtime failures")
    rows = report.get("results", [])
    if Counter(row.get("case") for row in rows) != Counter(expected.keys()) or terminal.get("cases") != len(expected):
        raise RuntimeError("Coverage differs from the frozen scenario catalog")
    outcomes, traces = Counter(), {}
    for row in rows:
        name = row["case"]
        ticks = expected[name]["ticks"]
        if row.get("fault") or row.get("outcome") not in {"cleared", "incomplete"}:
            raise RuntimeError("Unexpected fault/admission outcome: " + name)
        if row.get("completed_ticks") != ticks or row.get("body_nodes_surviving") != 0:
            raise RuntimeError("Incomplete execution or teardown leak: " + name)
        if row.get("scenario", {}).get("ticks") != ticks:
            raise RuntimeError("Scenario differs from frozen catalog: " + name)
        trace = row.get("trace", [])
        count = (ticks - 1) // 6 + 1 + int((ticks - 1) % 6 != 0)
        if len(trace) != count or row.get("trace_stride_ticks") != 6:
            raise RuntimeError("Truncated trace: " + name)
        digest = row.get("trace_sha256", "")
        if not re.fullmatch("[0-9a-f]{64}", digest):
            raise RuntimeError("Missing trace digest: " + name)
        traces[name] = {"godot_digest": digest, "canonical_json_digest": hashlib.sha256(
            json.dumps(trace, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()}
        outcomes[row["outcome"]] += 1
    return {"cases": len(rows), "outcomes": dict(outcomes), "traces": traces,
            "meaning": "complete bounded experiment; incomplete traversal remains a research outcome"}


def png_dimensions(path):
    data = path.read_bytes()
    if len(data) < 32 or data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise RuntimeError("Capture is not a PNG: " + str(path))
    width, height = struct.unpack(">II", data[16:24])
    if width < 1280 or height < 720:
        raise RuntimeError(f"Evaluator capture is unexpectedly small: {width}x{height}; minimum 1280x720")
    return width, height


def capture(binary, project, output, architecture):
    png = output / ("evaluator-" + architecture + ".png")
    log = output / ("evaluator-" + architecture + ".log")
    process = rt.run([str(binary), "--audio-driver", "Dummy", "--path", str(project), "--rendering-method", "gl_compatibility",
        *(["--rendering-driver", "opengl3_angle"] if sys.platform == "win32" else ["--display-driver", "x11"]),
        "res://track_lab/evaluator.tscn", "--", "--architecture=" + architecture,
        "--course=bumps", "--capture=" + str(png), "--quit-after-capture"],
        cwd=project, log=log, seconds=rt.allowance("graphical_case_seconds"))
    result = marker(log, "TRACK_LAB_CAPTURE")
    if result.get("error") != 0 or result.get("architecture") != architecture or result.get("script_ticks", 0) < 240:
        raise RuntimeError("Evaluator did not complete the requested rendered run")
    width, height = png_dimensions(png)
    return {"architecture": architecture, "png": png.name, "sha256": rt.sha256(png),
            "width": width, "height": height, "capture": result, "process": process,
            "scope": "cloud rendered capture; physical owner feel unqualified"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--work", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--repeats", type=int, choices=[1, 2], default=2)
    parser.add_argument("--graphics", action="store_true")
    parser.add_argument("--package-output", type=Path)
    args = parser.parse_args()
    output, work = args.output.resolve(), args.work.resolve()
    output.mkdir(parents=True, exist_ok=True)
    report = {"schema": 1, "mission": "CYBERSAND TRACK-LAB-001", "status": "running",
              "source_sha": args.source, "platform": sys.platform, "errors": [],
              "focused": [], "campaigns": [], "captures": [], "repeats": args.repeats,
              "physical_owner_accepted": False, "cross_platform_lockstep_claim": False,
              "workflow_run": os.environ.get("GITHUB_RUN_ID"),
              "workflow_attempt": os.environ.get("GITHUB_RUN_ATTEMPT")}
    started = time.monotonic()
    def save():
        report["wall_seconds"] = round(time.monotonic() - started, 3)
        rt.write_json(output / "qualification.json", report)
    def attempt(name, action):
        try:
            value = action()
            save()
            return value
        except (OSError, RuntimeError, ValueError, KeyError, TypeError) as error:
            report["errors"].append(name + ": " + str(error))
            save()
            return None
    save()
    try:
        if sys.platform not in {"linux", "win32"}:
            raise RuntimeError("Qualification requires actual Linux or Windows")
        platform = "windows" if sys.platform == "win32" else "linux"
        if work.exists():
            raise RuntimeError("Work directory must be new: " + str(work))
        work.mkdir(parents=True)
        identity = rt.source_identity(args.source)
        rt.write_json(output / "source-manifest.json", identity)
        report["source_manifest_sha256"] = rt.sha256(output / "source-manifest.json")
        runtime = rt.materialize(args.source, platform, output)
        rt.write_json(output / "rapier-runtime.json", runtime)
        binary, report["engine"] = rt.engine(work, platform, output)
        project, staged = rt.stage(work, platform, identity, runtime)
        rt.write_json(output / "project-manifest.json", staged)
        report["project_manifest_sha256"] = rt.sha256(output / "project-manifest.json")
        env = {"TRACK_LAB_SOURCE_SHA": args.source, "GODOT_SILENCE_ROOT_WARNING": "1"}
        rt.run([str(binary), "--headless", "--path", str(project), "--editor", "--import"],
               cwd=project, log=output / "import.log", env=env,
               seconds=rt.allowance("godot_import_seconds"))
        catalog_log = output / "catalog.log"
        rt.run([str(binary), "--headless", "--path", str(project), "--script",
                "res://track_lab/_qualification_catalog.gd"],
               cwd=project, log=catalog_log, env=env, seconds=rt.allowance("operation_seconds"))
        catalog = marker(catalog_log, "TRACK_LAB_CATALOG")
        if catalog.get("architectures") != ARCHITECTURES:
            raise RuntimeError("Expected exactly five competing architectures")
        expected = {row["id"]: row for row in catalog["cases"]}
        if len(expected) != len(catalog["cases"]) or len(expected) < 36:
            raise RuntimeError("Scenario catalog is duplicated or incomplete")
        rt.write_json(output / "case-catalog.json", catalog)
        report["expected_cases_per_architecture"] = len(expected)
        for name, script, terminal_name, environment_name in FOCUSED:
            def focused(name=name, script=script, terminal_name=terminal_name, environment_name=environment_name):
                destination = output / ("focused-" + name + ".json")
                log = output / ("focused-" + name + ".log")
                local_env = dict(env)
                if environment_name:
                    local_env[environment_name] = str(destination)
                process = rt.run([str(binary), "--headless", "--path", str(project),
                                  "--script", "res://" + script, "--", "--output=" + str(destination)],
                                 cwd=project, log=log, env=local_env,
                                 seconds=rt.allowance("complex_fixture_seconds"))
                raw = finite_json(destination.read_text(encoding="utf-8"))
                checked = validate_focused(name, raw, marker(log, terminal_name), project, args.source)
                report["focused"].append({"name": name, "report": destination.name,
                    "sha256": rt.sha256(destination), "process": process, **checked})
            attempt("focused " + name, focused)
        first = {}
        for repeat in range(1, args.repeats + 1):
            for architecture in ARCHITECTURES:
                def campaign(architecture=architecture, repeat=repeat):
                    destination = output / (architecture + "-repeat-" + str(repeat) + ".json")
                    log = destination.with_suffix(".log")
                    process = rt.run([str(binary), "--headless", "--path", str(project),
                        "--script", "res://track_lab/run_campaign.gd", "--",
                        "--architecture=" + architecture, "--suite=full", "--output=" + str(destination)],
                        cwd=project, log=log, env=env, seconds=rt.allowance("complex_fixture_seconds"))
                    raw = finite_json(destination.read_text(encoding="utf-8"))
                    checked = validate_campaign(raw, marker(log, "TRACK_LAB_COMPLETE"), architecture, expected, args.source)
                    if repeat == 1:
                        first[architecture] = checked["traces"]
                    elif first.get(architecture) != checked["traces"]:
                        mismatches = [case for case in expected
                                      if first.get(architecture, {}).get(case) != checked["traces"][case]]
                        raise RuntimeError("Same-platform exact trace repeat mismatch: " + ", ".join(mismatches))
                    report["campaigns"].append({"architecture": architecture, "repeat": repeat,
                        "report": destination.name, "sha256": rt.sha256(destination), "process": process, **checked})
                attempt("campaign " + architecture + " repeat " + str(repeat), campaign)
        if args.graphics:
            for architecture in ARCHITECTURES:
                result = attempt("render " + architecture,
                    lambda architecture=architecture: capture(binary, project, output, architecture))
                if result is not None:
                    report["captures"].append(result)
        rt.verify_stage(project, staged)
        rt.verify_source(identity)
        if len(report["focused"]) != len(FOCUSED) or len(report["campaigns"]) != len(ARCHITECTURES) * args.repeats:
            report["errors"].append("Required test/campaign coverage did not complete")
        if args.graphics and len(report["captures"]) != len(ARCHITECTURES):
            report["errors"].append("Required rendered evaluator coverage did not complete")
        if args.package_output:
            if platform != "windows" or not args.graphics:
                raise RuntimeError("Portable qualification requires native Windows graphics")
            if not report["errors"]:
                import package_windows
                report["package"] = package_windows.build_and_qualify(
                    project, binary.parent, staged, identity, report["engine"],
                    work, output, args.package_output.resolve())
                rt.verify_stage(project, staged)
                rt.verify_source(identity)
        report["status"] = "passed" if not report["errors"] else "failed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    save()
    print("TRACK_LAB_QUALIFICATION " + json.dumps({
        "status": report["status"], "source_sha": args.source,
        "focused": len(report["focused"]), "campaigns": len(report["campaigns"]),
        "captures": len(report["captures"]), "errors": report["errors"]}, sort_keys=True), flush=True)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
