#!/usr/bin/env python3
"""Execute the explicit corrective population on immutable staged application bytes.

Successful observation cases establish execution and conservation only; they
do not certify acceptable flotation, vehicle handling or the whole #983 backlog.
"""
from __future__ import annotations

import argparse
import json
import os
import platform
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
              value.get("ok", True) is True and value.get("passed", True) is True, "Terminal reports failed checks: " + marker)
    checks = value.get("checks", value.get("assertions", 0))
    c.require(type(checks) is int and checks >= minimum, "Incomplete assertion population: " + marker)
    return value


def boat_route(receipt: dict, captures: Path, case: dict) -> None:
    expected = [(f"neutral-{index}", 180) for index in range(4)] + [(f"forward-{index}", 30) for index in range(3)] + [(f"coast-{index}", 60) for index in range(3)]
    phases = receipt.get("phases", [])
    c.require(len(phases) == len(expected), "Incomplete authored neutral/drive/coast population")
    for row, (label, minimum) in zip(phases, expected):
        c.require(row.get("label") == label and row.get("passed") is True and
                  row.get("physical_steps", 0) >= minimum and row.get("native_steps", 0) >= minimum - 1,
                  "Incomplete actual boat phase: " + label)
    evidence = json.loads((captures / "owner-boats-graphical.json").read_text(encoding="utf-8"))
    c.require(evidence.get("case", {}).get("extent") == case.get("extent", [8192, 1024]) and
              evidence["case"].get("workers") == int(case["env"]["CYBERSAND_OWNER_BOAT_WORKERS"]) and
              bool(evidence.get("timings")), "Authored boat case or real timing observations differ")
    if case.get("graphical"):
        c.require(len(receipt.get("screenshots", [])) == 11, "Incomplete continuous-phase framebuffer sequence")


def cases(population: str = "gameplay") -> list[dict]:
    if population == "water-timing":
        result = []
        # Each pair is repeated in reverse order on the same isolated host.
        # These are ordinary authored workloads, not the pathological stress
        # population, and successful execution is not a performance threshold.
        for repeat, worker_order in enumerate(((1, 6), (6, 1)), start=1):
            for profile, gas in ((0, False), (1, False), (4, False), (5, False), (6, False), (4, True)):
                for workers in worker_order:
                    result.append({"name": f"coupled-r{repeat}-p{profile}-w{workers}-gas{int(gas)}",
                                   "script": "pixeltanks/observe_owner_coupled_water.gd",
                                   "marker": "OWNER_COUPLED_WATER", "minimum": 905, "timeout": 240,
                                   "args": [f"--profile={profile}", f"--workers={workers}", "--ticks=900"] + (["--gas"] if gas else [])})
        for profile in (4, 5):
            for workers in (1, 6):
                for slow in (False, True):
                    result.append({"name": f"cadence-p{profile}-w{workers}-slow{int(slow)}",
                                   "script": "pixeltanks/observe_owner_workshop_cadence.gd",
                                   "marker": "OWNER_WORKSHOP_CADENCE", "minimum": 18, "graphical": True, "timeout": 180,
                                   "args": ["--pixeltanks-mechanogenesis", "--pixeltanks-world=amphibious",
                                            "--pixeltanks-canvas=1024x512", "--pixeltanks-vehicle=amphibian",
                                            f"--profile={profile}", f"--workers={workers}"] + (["--slow"] if slow else [])})
        return result
    if population == "boats-timing":
        comparators = [{"name": "amphibian-" + label, "script": "observe_owner_playthrough_amphibian.gd",
                        "marker": "OWNER_AMPHIBIAN_COMPARATOR", "minimum": 7 if spray else 6,
                        "observation_only": True,
                        "env": {"CYBERSAND_OWNER_AMPHIBIAN_WATER": label,
                                **({"CYBERSAND_OWNER_AMPHIBIAN_SPRAY": spray} if spray else {})}}
                       for label, spray in (("current", ""), ("wave", ""), ("wave-boating", "full"))]
        return [*comparators, *[{"name": f"long-coast-r{repeat}-w{workers}-{'graphical' if graphical else 'headless'}",
                 "script": "observe_owner_playthrough_boats_graphical.gd",
                 "marker": "PIXELBOATS_WORKBENCH_RESULT", "minimum": 55 if graphical else 33,
                 "graphical": graphical, "boat_route": True, "timeout": 900,
                 "env": {"CYBERSAND_OWNER_BOAT_SCENE": "long_coast", "CYBERSAND_OWNER_BOAT_WORKERS": str(workers)}}
                for repeat, worker_order in enumerate(((1, 4), (4, 1)), start=1)
                for workers in worker_order for graphical in (False, True)]]
    equipment = ["--pixeltanks-mechanogenesis", "--pixeltanks-world=open_sandbox",
                 "--pixeltanks-canvas=1024x512", "--pixeltanks-vehicle=excavator"]
    return [
        {"name": "loaded-masonry-footing", "script": "test_owner_playthrough_m5.gd",
         "marker": "OWNER_PLAYTHROUGH_M5_RESULT", "minimum": 0, "graphical": True,
         "args": ["--case=footing", "--require-corrected"]},
        {"name": "supported-acid-undercut", "script": "test_owner_playthrough_m5.gd",
         "marker": "OWNER_PLAYTHROUGH_M5_RESULT", "minimum": 0, "graphical": True,
         "args": ["--case=acid", "--require-corrected"]},
        *[{"name": "recut-" + label, "script": "test_owner_playthrough_m5.gd",
           "marker": "OWNER_PLAYTHROUGH_M5_RESULT", "minimum": 0, "graphical": True, "required_images": 2,
           "args": ["--case=recut", f"--recut-delay={delay}", "--require-corrected"]}
          for label, delay in (("moving", 30), ("terrain-contact", 300), ("sleeping", 900))],
        {"name": "recut-owned-support", "script": "test_owner_playthrough_m5_recut_support.gd",
         "marker": "OWNER_PLAYTHROUGH_M5_RECUT_SUPPORT_RESULT", "minimum": 1018},
        {"name": "recut-lifecycle", "script": "test_object_shard_m5_compact_recut.gd",
         "marker": "M5_COMPACT_RECUT_RESULT", "minimum": 5051, "timeout": 900,
         "reducer": "reduce_compact_recut.py", "reducer_args": ["--adverse"], "reducer_cases": 17},
        {"name": "recut-original-gallery", "script": "test_object_shard_m5_recut_gallery.gd",
         "marker": "M5_RENAISSANCE_RECUT_GALLERY_RESULT", "minimum": 1, "graphical": True,
         "reducer": "reduce_recut_gallery.py", "required_images": 4},
        {"name": "original-m5-native-contact", "script": "test_object_shard_m5_native_contact_support.gd",
         "marker": "M5_RENAISSANCE_NATIVE_CONTACT", "minimum": 20542},
        {"name": "original-m5-scene-gallery", "script": "test_object_shard_m5_scene_gallery.gd",
         "marker": "M5_RENAISSANCE_GALLERY_RESULT", "minimum": 4197, "timeout": 900},
        {"name": "navigation", "script": "test_workbench_session_navigation.gd",
         "marker": "WORKBENCH_SESSION_NAVIGATION_RESULT", "minimum": 42},
        {"name": "ordinary-usability", "script": "test_owner_playthrough_usability.gd",
         "marker": "OWNER_PLAYTHROUGH_USABILITY", "minimum": 30, "graphical": True},
        {"name": "equipment-controls", "script": "pixeltanks/test_owner_equipment_controls.gd",
         "marker": "OWNER_EQUIPMENT_CONTROLS", "minimum": 208, "args": equipment},
        {"name": "equipment-visible", "script": "pixeltanks/test_owner_equipment_controls.gd",
         "marker": "OWNER_EQUIPMENT_CONTROLS", "minimum": 210, "args": equipment, "graphical": True},
        {"name": "loaded-workyard", "script": "pixeltanks/test_owner_loaded_work.gd",
         "marker": "OWNER_LOADED_WORK", "minimum": 22, "graphical": True, "required_images": 11, "timeout": 900},
        {"name": "ordinary-workshop-loaded-work", "script": "pixeltanks/test_owner_workshop_work.gd",
         "marker": "OWNER_UI_WORK", "minimum": 12, "graphical": True, "required_images": 6, "timeout": 900,
         "args": ["--pixeltanks-mechanogenesis", "--pixeltanks-world=owner_workyard",
                  "--pixeltanks-canvas=1024x512", "--pixeltanks-vehicle=excavator"]},
        {"name": "native-contact-boundaries", "script": "pixeltanks/test_owner_contact_boundaries.gd",
         "marker": "OWNER_CONTACT_BOUNDARIES", "minimum": 12},
        {"name": "suspension-reach", "script": "pixeltanks/test_owner_suspension_reach.gd",
         "marker": "OWNER_SUSPENSION_REACH", "minimum": 11},
        {"name": "amphibian-wet-brake", "script": "pixeltanks/test_owner_brake_water.gd",
         "marker": "OWNER_BRAKE_WATER", "minimum": 9},
        {"name": "loaded-supports", "script": "pixeltanks/equipment_outriggers.gd",
         "marker": "PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT", "minimum": 1},
        {"name": "frame-restore", "script": "pixeltanks/test_mechanogenesis_frame_restore.gd",
         "marker": "MECHANOGENESIS_FRAME_RESTORE", "minimum": 1},
        {"name": "flotation-readback", "script": "test_owner_playthrough_flotation_readback.gd",
         "marker": "OWNER_PLAYTHROUGH_FLOTATION_READBACK", "minimum": 23},
        {"name": "flotation-ordinary-controls", "script": "test_owner_playthrough_flotation_ui.gd",
         "marker": "PIXELBOATS_WORKBENCH_RESULT", "minimum": 19, "graphical": True},
        *[{"name": "neutral-control-" + vessel, "script": "observe_owner_playthrough_boats_graphical.gd",
           "marker": "PIXELBOATS_WORKBENCH_RESULT", "minimum": 64, "graphical": True,
           "extra_marker": "OWNER_NEUTRAL_FLOTATION", "extra_minimum": 9,
           "boat_route": True, "extent": [512, 512], "timeout": 900,
           "env": {"CYBERSAND_OWNER_BOAT_SCENE": "neutral_flotation", "CYBERSAND_OWNER_BOAT_VESSEL": vessel,
                   "CYBERSAND_OWNER_BOAT_WORKERS": "1", "CYBERSAND_OWNER_REQUIRE_NEUTRAL": "1"}}
          for vessel in ("pixelboat_motor", "pixelboat_platform")],
        {"name": "retained-water-controls", "script": "test_cumulative_vehicle_water_controls.gd",
         "marker": "CUMULATIVE_VEHICLE_WATER_CONTROLS", "minimum": 58, "graphical": True, "timeout": 900},
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--package", required=True, type=Path)
    parser.add_argument("--runtime", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--population", choices=("gameplay", "water-timing", "boats-timing"), default="gameplay")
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
              "population": args.population, "performance_threshold_claimed": False,
              "host": {"system": platform.platform(), "processor": platform.processor(), "logical_cpus": os.cpu_count(),
                       "runner": os.environ.get("RUNNER_NAME", "local"), "runner_os": os.environ.get("RUNNER_OS", "")},
              "entire_issue_983_closed": False, "cases": [], "errors": []}

    def save():
        c.write(output / "QUALIFICATION.json", report)

    population = [{"name": "import", "flags": ["--editor", "--import", "--quit"], "timeout": 600}, *cases(args.population)]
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
                   CYBERSAND_OWNER_WATER_OUTPUT=str(captures), CYBERSAND_PIXELBOATS_OUTPUT=str(captures),
                   CYBERSAND_OWNER_AMPHIBIAN_OUTPUT=str(captures / "amphibian.json"),
                   CYBERSAND_M5_SOURCE=source, CYBERSAND_M5_OWNER_EVIDENCE=str(captures),
                   CYBERSAND_M5_RECUT_GALLERY_CAPTURE=str(captures),
                   CYBERSAND_VEHICLE_EVIDENCE=str(captures))
        env.update(case.get("env", {}))
        env[rendering_profile.VARIABLE] = rendering_profile.COMPACT_POLICY
        row = {"name": name, "status": "RUNNING", "command": command, "graphical": graphical,
               "observation_only": case.get("observation_only", args.population != "gameplay"),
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
                if case["marker"] in ("OWNER_PLAYTHROUGH_M5_RESULT", "OWNER_PLAYTHROUGH_M5_RECUT_SUPPORT_RESULT"):
                    evidence_name = receipt["case"] if case["marker"] == "OWNER_PLAYTHROUGH_M5_RESULT" else "recut-owned-support"
                    observed = json.loads((captures / (evidence_name + ".json")).read_text(encoding="utf-8"))
                    rapier_name = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
                    c.require(observed.get("source_id") == source and observed.get("runtime_sha256") == report["native_sha256"] and
                              observed.get("rapier_sha256") == c.sha(package / "godot/addons/godot-rapier2d/bin" / rapier_name),
                              "M5 per-case source or selected host runtime hash differs from immutable application")
                if case.get("boat_route"): boat_route(receipt, captures, case)
                c.write(location / "terminal.json", receipt)
                row["terminal_sha256"] = c.sha(location / "terminal.json")
                if "extra_marker" in case:
                    physical = terminal(text, case["extra_marker"], case["extra_minimum"])
                    c.write(location / "physical-terminal.json", physical)
                    row["physical_terminal_sha256"] = c.sha(location / "physical-terminal.json")
            if "reducer" in case:
                reduced = location / "independent-reduction.json"
                command = [sys.executable, str(ROOT / "tools/objectshard_m5/synthesis_qualification" / case["reducer"]),
                           str(log), "--output", str(reduced), *case.get("reducer_args", [])]
                row["independent_reducer_command"] = command
                with (location / "independent-reducer.log").open("w", encoding="utf-8") as stream:
                    reducer = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=240)
                c.require(reducer.returncode == 0, "Independent original evidence reduction/adverse controls failed")
                reduction = json.loads(reduced.read_text(encoding="utf-8"))
                c.require(reduction.get("ok") is True and reduction.get("status", reduction.get("evidence_reduction")) == "PASS",
                          "Independent reduction lacks a complete passing receipt")
                if "reducer_cases" in case:
                    c.require(reduction.get("case_count") == case["reducer_cases"] and bool(reduction.get("adverse_rejections")),
                              "Original lifecycle or adverse population is incomplete")
                else:
                    c.require(bool(reduction.get("adverse_controls")), "Original gallery adverse controls were not executed")
                row["independent_reduction_sha256"] = c.sha(reduced)
            if graphical:
                images = sorted(captures.glob("*.png"))
                if name in ("ordinary-usability", "equipment-visible", "loaded-masonry-footing", "supported-acid-undercut") or args.population != "gameplay":
                    c.require(bool(images), "Graphical case did not retain actual framebuffer evidence")
                c.require(len(images) >= case.get("required_images", 0), "Graphical authored-route sequence is incomplete")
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
