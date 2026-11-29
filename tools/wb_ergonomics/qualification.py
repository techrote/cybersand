#!/usr/bin/env python3
"""Execute and independently replay a fixed, source-bound Workbench UX population."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import common as c

CASES = (
    ("numeric-focus", "test_workbench_numeric_focus.gd", "WB_NUMERIC_FOCUS", None),
    ("input-camera", "test_workbench_input_ergonomics.gd", "WB_INPUT_ERGONOMICS", None),
    ("native-pixel-camera", "test_native_pixel_camera.gd", "NATIVE_PIXEL_CAMERA_RESULT", None),
    ("observation-lab", "test_workbench_observation_lab.gd", None, "workspace-layout.json"),
    ("commands", "test_workbench_commands.gd", "WB_COMMANDS", None),
    ("observation-capture", "test_workbench_observation_capture.gd", None, "observation-capture.json"),
    ("professional-workspace", "test_workbench_professional_workspace.gd", None, "workspace-layout.json"),
    ("liquid-edges", "test_workbench_liquid_edges.gd", "WORKBENCH_EDGE", None),
    ("workspace-layout", "test_workbench_workspace_layout.gd", None, "workspace-layout.json"),
    ("netgraph-modes", "test_workbench_netgraph_modes.gd", None, "netgraph-modes.json"),
    ("netgraph", "test_workbench_netgraph.gd", None, "netgraph-controls.json"),
    ("canvas-save-load", "test_workbench_canvas.gd", "WORKBENCH_CANVAS", None),
    ("deferred-paint", "test_workbench_deferred_paint.gd", "WB_DEFERRED_PAINT", None),
    ("actor-interaction", "test_workbench_actor_interaction.gd", "WB_ACTOR_SANDBOX_INTERACTION", None),
    ("actor-manipulation", "test_workbench_actor_manipulation.gd", "WB_ACTOR_MANIPULATION_RESULT", None),
    ("strata-document", "test_workbench_strata_document.gd", "STRATA_DOCUMENT", None),
    ("art-architecture", "test_art_architecture_workbench.gd", "ART_ARCHITECTURE_WORKBENCH_RESULT", None),
    ("persistent-launcher", "test_persistent_areas_ordinary_launcher.gd", "GEN006_ORDINARY_WORKBENCH", None),
    ("persistent-reflow", "test_workbench_persistent_reflow.gd", "WB_PERSISTENT_REFLOW", None),
    ("failure-containment", "test_workbench_failure_containment.gd", "WORKBENCH_FAILURE_CONTAINMENT", None),
)
SCHEMA = "wb-ergonomics-graphical-qualification-v1"


def summary(location, case):
    name, script, marker, receipt = case
    text = (location / "process.log").read_text(encoding="utf-8", errors="replace")
    c.need("SCRIPT ERROR:" not in text and "Parse Error:" not in text
           and "ERROR: Error calling deferred method:" not in text, "Script/lifecycle error in " + name)
    if receipt:
        result = json.loads((location / receipt).read_bytes())
    else:
        lines = [line for line in text.splitlines() if line.startswith(marker + " ")]
        c.need(lines, "No complete test summary for " + name)
        line = lines[-1][len(marker):].strip()
        if line.startswith("{"):
            result = json.loads(line)
        else:
            match = re.fullmatch(r"(\d+) checks, (\d+) failures", line)
            c.need(match is not None, "Malformed test summary for " + name)
            result = {"checks": int(match[1]), "failures": int(match[2])}
    c.need(isinstance(result.get("checks"), int) and result["checks"] > 0, "No executed checks for " + name)
    failures = result.get("failures")
    c.need(failures == 0 or failures == [], "Assertions failed for " + name)
    c.need(not result.get("errors") and result.get("completed", True) and result.get("passed", True),
           "Incomplete/refused case " + name)
    c.need(result.get("headless") is not True and result.get("display_server") != "headless"
           and result.get("graphical") is not False, "Graphical population ran headlessly")
    return result


def files(location):
    return {path.relative_to(location).as_posix(): c.digest(path) for path in sorted(location.rglob("*"))
            if path.is_file() and path.name != "qualification.json" and "profiles" not in path.parts}


def run(args):
    source, engine, output = args.source.resolve(), args.engine.resolve(), args.output.resolve()
    c.need(not output.exists(), "Use a fresh qualification evidence directory")
    output.mkdir(parents=True)
    who = c.identity(source)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    c.need(version == c.VERSION, "Pinned Godot 4.7 is required")
    native = c.runtime(source)
    record = {"schema": SCHEMA, "mission": c.MISSION, **who, "platform": c.platform(),
              "engine": {"version": version, "sha256": c.digest(engine)}, "runtime": native,
              "population": [row[0] for row in CASES], "scope": args.scope,
              "physical_owner_evaluation": "HOLD", "cases": [], "passed": False}
    c.write_json(output / "qualification.json", record)
    profile = output / "profiles/import"
    imported = c.execute(c.engine_flags(engine, source, graphical=False) + ["--editor", "--quit"],
                         output / "import.log", c.environment(source, profile, source_identity=who), timeout=300, cwd=source)
    record["import"] = imported
    c.need(imported["exit_code"] == 0 and not imported["timed_out"], "Pinned source import failed")
    for case in CASES:
        name, script, marker, receipt = case
        location = output / name
        location.mkdir()
        argv = c.engine_flags(engine, source) + ["--script", "res://tests/" + script,
                                                "--", "--wb-evidence=" + str(location)]
        if name == "persistent-launcher":
            argv.append("--workbench")
        if name == "persistent-reflow":
            argv += ["--persistent-start-paused", "--persistent-profile=" + str(output / "profiles" / name / "persistent-store")]
        env = c.environment(source, output / "profiles" / name, source_identity=who)
        if name == "native-pixel-camera":
            env["CYBERSAND_TEST_ARTIFACT_DIR"] = str(location)
        print("WB_QUALIFICATION_START " + name, flush=True)
        process = c.execute(argv, location / "process.log", env, timeout=900, cwd=source)
        row = {"name": name, "script": "godot/tests/" + script,
               "script_sha256": c.digest(source / "godot/tests" / script), "process": process, "passed": False}
        try:
            c.need(process["exit_code"] == 0 and not process["timed_out"], "Process failed or exceeded its registered 900s bound")
            row["summary"] = summary(location, case)
            row["passed"] = True
        except (ValueError, OSError, json.JSONDecodeError) as error:
            row["error"] = str(error)
        record["cases"].append(row)
        c.write_json(output / "qualification.json", record)
        print("WB_QUALIFICATION_END " + name + " " + ("PASS" if row["passed"] else "FAIL: " + row["error"]), flush=True)
    record["passed"] = all(row["passed"] for row in record["cases"]) and len(record["cases"]) == len(CASES)
    record["files_sha256"] = files(output)
    c.write_json(output / "qualification.json", record)
    if record["passed"]:
        verify(source, engine, output)
    return int(not record["passed"])


def verify(source, engine, output):
    record = json.loads((output / "qualification.json").read_bytes())
    c.need(record.get("schema") == SCHEMA and record.get("mission") == c.MISSION and record.get("passed") is True,
           "Incomplete or foreign qualification")
    c.need({k: record[k] for k in ("source_commit", "source_tree")} == c.identity(source), "Qualification source differs")
    c.need(record["engine"]["sha256"] == c.digest(engine) and record["engine"]["version"] == c.VERSION,
           "Qualification engine differs")
    c.need(record["runtime"] == c.runtime(source, record["platform"]), "Qualification runtime differs")
    c.need(record["population"] == [row[0] for row in CASES] and len(record["cases"]) == len(CASES), "Changed population")
    for row, case in zip(record["cases"], CASES):
        name, script, marker, receipt = case
        c.need(row["name"] == name and row["passed"] is True and row["script"] == "godot/tests/" + script,
               "Missing/reordered case")
        c.need(row["script_sha256"] == c.digest(source / row["script"]), "Executed case source differs")
        c.need(row["process"]["exit_code"] == 0 and not row["process"]["timed_out"], "Unsuccessful original process")
        c.need(row["process"]["log_sha256"] == c.digest(output / name / "process.log"), "Changed original log")
        c.need(row["summary"] == summary(output / name, case), "Original summary replay differs")
        argv = row["process"]["argv"]
        c.need("--headless" not in argv and "res://tests/" + script in argv and "--rendering-driver" in argv,
               "Wrong graphical command")
        if name == "persistent-launcher":
            c.need("--workbench" in argv, "Ordinary launcher route was not selected")
        if name == "persistent-reflow":
            c.need("--persistent-start-paused" in argv
                   and any(value.startswith("--persistent-profile=") and value != "--persistent-profile=" for value in argv),
                   "Persistent reflow did not use an explicit isolated profile")
    c.need(record["files_sha256"] == files(output), "Qualification payload differs")
    print("WB_QUALIFICATION_VERIFIED " + str(len(CASES)) + " complete graphical processes", flush=True)
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("run", "verify"))
    parser.add_argument("--source", type=Path, default=c.ROOT)
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--scope", choices=("source", "independent-extracted"), default="source")
    args = parser.parse_args()
    if args.action == "run":
        return run(args)
    verify(args.source.resolve(), args.engine.resolve(), args.output.resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
