#!/usr/bin/env python3
"""Execute the explicit corrective population on immutable staged application bytes.

Successful observation cases establish execution and conservation only; they
do not certify acceptable flotation, vehicle handling or the whole #983 backlog.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/development_baseline010"))
import common as c
import package as pack
import rendering_profile


def terminal(text: str, marker: str, minimum: int) -> dict:
    rows = [line[len(marker) + 1:] for line in text.splitlines() if line.startswith(marker + " ")]
    c.require(len(rows) == 1, "Missing or duplicate terminal receipt: " + marker)
    value = json.loads(rows[0])
    if marker == "OWNER_PLAYTHROUGH_M5_RESULT":
        qualification = value.get("qualification", {}) if isinstance(value, dict) else {}
        c.require(value.get("completed_without_hold") is True and qualification.get("passed") is True and
                  qualification.get("status") == "PASS" and qualification.get("failures") == [],
                  "M5 observation is not a passing corrected gameplay qualification")
        return value
    c.require(isinstance(value, dict) and value.get("failures") in (0, []) and
              value.get("ok", True) is True, "Terminal reports failed checks: " + marker)
    checks = value.get("checks", value.get("assertions", 0))
    c.require(type(checks) is int and checks >= minimum, "Incomplete assertion population: " + marker)
    return value


def cases() -> list[dict]:
    equipment = ["--pixeltanks-mechanogenesis", "--pixeltanks-world=open_sandbox",
                 "--pixeltanks-canvas=1024x512", "--pixeltanks-vehicle=excavator"]
    return [
        {"name": "loaded-masonry-footing", "script": "test_owner_playthrough_m5.gd",
         "marker": "OWNER_PLAYTHROUGH_M5_RESULT", "minimum": 0, "graphical": True,
         "args": ["--case=footing", "--require-corrected"]},
        {"name": "supported-acid-undercut", "script": "test_owner_playthrough_m5.gd",
         "marker": "OWNER_PLAYTHROUGH_M5_RESULT", "minimum": 0, "graphical": True,
         "args": ["--case=acid", "--require-corrected"]},
        {"name": "navigation", "script": "test_workbench_session_navigation.gd",
         "marker": "WORKBENCH_SESSION_NAVIGATION_RESULT", "minimum": 42},
        {"name": "ordinary-usability", "script": "test_owner_playthrough_usability.gd",
         "marker": "OWNER_PLAYTHROUGH_USABILITY", "minimum": 30, "graphical": True},
        {"name": "equipment-controls", "script": "pixeltanks/test_owner_equipment_controls.gd",
         "marker": "OWNER_EQUIPMENT_CONTROLS", "minimum": 208, "args": equipment},
        {"name": "equipment-visible", "script": "pixeltanks/test_owner_equipment_controls.gd",
         "marker": "OWNER_EQUIPMENT_CONTROLS", "minimum": 210, "args": equipment, "graphical": True},
        {"name": "loaded-supports", "script": "pixeltanks/equipment_outriggers.gd",
         "marker": "PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT", "minimum": 1},
        {"name": "frame-restore", "script": "pixeltanks/test_mechanogenesis_frame_restore.gd",
         "marker": "MECHANOGENESIS_FRAME_RESTORE", "minimum": 1},
        {"name": "flotation-readback", "script": "test_owner_playthrough_flotation_readback.gd",
         "marker": "OWNER_PLAYTHROUGH_FLOTATION_READBACK", "minimum": 19},
        {"name": "retained-water-controls", "script": "test_cumulative_vehicle_water_controls.gd",
         "marker": "CUMULATIVE_VEHICLE_WATER_CONTROLS", "minimum": 58, "graphical": True, "timeout": 900},
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--package", required=True, type=Path)
    parser.add_argument("--runtime", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    godot, package, runtime, output = [getattr(args, key).resolve() for key in ("godot", "package", "runtime", "output")]
    build = c.verify_runtime(runtime)
    join = json.loads((package / "provenance/APPLICATION-RUNTIME-JOIN.json").read_text(encoding="utf-8"))
    source, tree = c.git("rev-parse", "HEAD"), c.git("rev-parse", "HEAD^{tree}")
    c.require(join["application_source"] == source and join["application_tree"] == tree and
              join["runtime_manifest_sha256"] == c.sha(runtime / c.NAME), "Application/runtime/source join differs")
    c.require(not output.exists(), "Preserve previous corrective evidence")
    output.mkdir(parents=True)
    immutable = pack.verify(package)["files_sha256"] if (package / "PACKAGE.json").exists() else c.inventory(package)
    c.write(output / "immutable-inputs.json", immutable)
    report = {"schema": "cybersand-owner-playthrough-refinement-v1", "status": "RUNNING",
              "source_commit": source, "source_tree": tree, "platform": build["platform"],
              "engine_sha256": c.sha(godot), "native_sha256": build["native_sha256"],
              "runtime_manifest_sha256": c.sha(runtime / c.NAME), "producer": build["build_context"],
              "actual_target_os_execution": True, "owner_physical_acceptance": False,
              "entire_issue_983_closed": False, "cases": [], "errors": []}

    def save():
        c.write(output / "QUALIFICATION.json", report)

    population = [{"name": "import", "flags": ["--editor", "--import", "--quit"], "timeout": 600}, *cases()]
    save()
    for case in population:
        name = case["name"]
        location = output / name
        location.mkdir()
        captures = location / "observations"
        captures.mkdir()
        graphical = case.get("graphical", False)
        flags = [] if graphical else ["--headless"]
        if graphical:
            flags += ["--rendering-method", "gl_compatibility"]
            if os.name == "nt": flags += ["--rendering-driver", "opengl3_angle"]
        flags += case.get("flags", ["--script", "res://tests/" + case.get("script", "")])
        if case.get("args"): flags += ["--", *case["args"]]
        command = [str(godot), "--path", str(package / "godot"), "--audio-driver", "Dummy", *flags]
        env = {key: value for key, value in os.environ.items() if not key.startswith(("CYBERSAND_", "MECHANOGENESIS_", "FEATURE_AUTHORING_", "PAINT_", "STRATA_"))}
        user = location / "userdata"
        for leaf in ("data", "config", "cache", "roaming", "local"): (user / leaf).mkdir(parents=True)
        env.update(XDG_DATA_HOME=str(user / "data"), XDG_CONFIG_HOME=str(user / "config"),
                   XDG_CACHE_HOME=str(user / "cache"), APPDATA=str(user / "roaming"), LOCALAPPDATA=str(user / "local"),
                   CYBERSAND_SOURCE_REVISION=source, CYBERSAND_SOURCE_TREE=tree, MECHANOGENESIS_SOURCE_SHA=source,
                   CYBERSAND_OWNER_TANKS_OUTPUT=str(captures), CYBERSAND_PRODUCTION_CAPTURE=str(captures),
                   CYBERSAND_M5_SOURCE=source, CYBERSAND_M5_OWNER_EVIDENCE=str(captures),
                   CYBERSAND_VEHICLE_EVIDENCE=str(captures))
        env[rendering_profile.VARIABLE] = rendering_profile.COMPACT_POLICY
        row = {"name": name, "status": "RUNNING", "command": command, "graphical": graphical,
               "deadline_seconds": case.get("timeout", 600)}
        report["cases"].append(row)
        save()
        print("OWNER_REFINEMENT_CASE_START", name, flush=True)
        started = time.monotonic()
        log = location / "godot.log"
        try:
            c.verify_inventory(package, immutable)
            with log.open("w", encoding="utf-8") as stream:
                process = subprocess.Popen(command, cwd=package, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                           start_new_session=os.name != "nt")
                row["process_id"] = process.pid
                try:
                    process.wait(timeout=row["deadline_seconds"])
                except subprocess.TimeoutExpired:
                    row["timed_out"] = True
                    if os.name == "nt":
                        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], stdout=stream, stderr=subprocess.STDOUT, timeout=30)
                    else:
                        os.killpg(process.pid, signal.SIGKILL)
                    process.wait(timeout=30)
                row["returncode"] = process.returncode
            text = log.read_text(encoding="utf-8", errors="replace")
            c.require(process.returncode == 0 and not row.get("timed_out"), "Actual child did not complete successfully")
            c.require(not any(token in text for token in ("SCRIPT ERROR:", "Parse Error:", "FATAL:")), "Actual child emitted a script/fatal error")
            if "marker" in case:
                receipt = terminal(text, case["marker"], case["minimum"])
                c.write(location / "terminal.json", receipt)
                row["terminal_sha256"] = c.sha(location / "terminal.json")
            if graphical:
                images = sorted(captures.glob("*.png"))
                if name in ("ordinary-usability", "equipment-visible", "loaded-masonry-footing", "supported-acid-undercut"):
                    c.require(bool(images), "Graphical case did not retain actual framebuffer evidence")
                row["screenshots_sha256"] = {path.name: c.sha(path) for path in images}
            c.verify_inventory(package, immutable)
            row["status"] = "PASS"
        except Exception as error:
            row.update(status="FAIL", error=type(error).__name__ + ": " + str(error))
            report["errors"].append(name + ": " + row["error"])
        finally:
            row["elapsed_seconds"] = time.monotonic() - started
            if log.exists(): row["log_sha256"] = c.sha(log)
            save()
            print("OWNER_REFINEMENT_CASE_END", json.dumps(row), flush=True)
    report["status"] = "PASS" if not report["errors"] and len(report["cases"]) == len(population) else "FAIL"
    c.verify_runtime(runtime)
    save()
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
