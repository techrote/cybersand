#!/usr/bin/env python3
"""Exact-source PixelTanks qualification using the repository process watchdog."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_godot_regressions as runner
import run_workbench_actor_qualification as custody
import windows_observation

FOCUSED = ("pixeltanks_tracks", "pixeltanks_equipment", "pixeltanks_terrain",
           "pixeltanks_runtime", "pixeltanks_workshop", "pixeltanks_equipment_native", "pixeltanks_equipment_loaded", "pixeltanks_recovery", "pixeltanks_population", "pixeltanks_outriggers", "pixeltanks_excavation", "pixeltanks_fleet", "pixeltanks_experiments", "pixeltanks_amphibian", "pixeltanks_crane", "pixeltanks_fleet_cargo", "pixeltanks_terramechanics", "pixeltanks_presentation", "pixeltanks_longrun", "pixeltanks_workers")
REGRESSIONS = ("test_workbench_actor_catalog", "test_workbench_input",
               "test_workbench_physics_play", "test_workbench_actor_composition_native",
               "test_transport_profile_reuse")
SCRIPTS = dict(zip(FOCUSED, ("test_tracks.gd", "equipment_mechanics.gd", "test_terrain.gd",
                           "test_runtime.gd", "test_workshop.gd", "equipment_native_terrain.gd", "equipment_loaded.gd", "equipment_recovery.gd", "test_population.gd", "equipment_outriggers.gd", "equipment_runtime_excavation.gd", "test_fleet.gd", "test_experiments.gd", "test_amphibian.gd", "equipment_runtime_crane.gd", "test_fleet_cargo.gd", "test_terramechanics.gd", "test_presentation.gd", "test_longrun.gd", "test_workers.gd")))
MARKERS = {"pixeltanks_tracks": "PIXELTANKS_TRACK_REPORT ",
           "pixeltanks_equipment": "PIXELTANKS_EQUIPMENT_RESULT ",
           "pixeltanks_runtime": "PIXELTANKS_RUNTIME_RESULT ",
           "pixeltanks_workshop": "PIXELTANKS_WORKSHOP_RESULT ",
           "pixeltanks_equipment_native": "PIXELTANKS_EQUIPMENT_NATIVE_RESULT ",
           "pixeltanks_equipment_loaded": "PIXELTANKS_EQUIPMENT_LOADED_RESULT ",
           "pixeltanks_recovery": "PIXELTANKS_EQUIPMENT_RECOVERY_RESULT ",
           "pixeltanks_population": "PIXELTANKS_POPULATION_RESULT ",
           "pixeltanks_outriggers": "PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT ",
           "pixeltanks_excavation": "PIXELTANKS_EQUIPMENT_RUNTIME_EXCAVATION_RESULT ",
           "pixeltanks_fleet": "PIXELTANKS_FLEET_RESULT ",
           "pixeltanks_experiments": "PIXELTANKS_EXPERIMENTS_RESULT ",
           "pixeltanks_amphibian": "PIXELTANKS_AMPHIBIAN_RESULT ",
           "pixeltanks_crane": "PIXELTANKS_EQUIPMENT_RUNTIME_CRANE_RESULT ",
           "pixeltanks_fleet_cargo": "PIXELTANKS_FLEET_CARGO_RESULT ",
           "pixeltanks_terramechanics": "PIXELTANKS_TERRAMECHANICS_RESULT ",
           "pixeltanks_presentation": "PIXELTANKS_PRESENTATION_RESULT ",
           "pixeltanks_longrun": "PIXELTANKS_LONGRUN_RESULT ",
           "pixeltanks_workers": "PIXELTANKS_WORKERS_RESULT "}


# The ordinary Genesis corpus remains mandatory. Integrated cases add stronger
# product evidence instead of substituting component-only success.
MECHANOGENESIS = {
    "mechanogenesis_observation": ("pixeltanks/test_mechanogenesis_observation.gd", "MECHANOGENESIS_OBSERVATION "),
    "mechanogenesis_implements": ("machinery_lab/mechanogenesis_implements.gd", "MECHANOGENESIS_IMPLEMENTS_RESULT "),
    "mechanogenesis_journey": ("pixeltanks/test_mechanogenesis_journey.gd", "MECHANOGENESIS_JOURNEY "),
    "mechanogenesis_frame_restore": ("pixeltanks/test_mechanogenesis_frame_restore.gd", "MECHANOGENESIS_FRAME_RESTORE "),
    "mechanogenesis_catalogue": ("pixeltanks/test_mechanogenesis_catalogue.gd", "MECHANOGENESIS_CATALOGUE "),
    "mechanogenesis_quarry_recovery": ("machinery_lab/mechanogenesis_quarry.gd", "MECHANOGENESIS_QUARRY_RESULT "),
    "mechanogenesis_quarry": ("machinery_lab/mechanogenesis_quarry.gd", "MECHANOGENESIS_QUARRY_RESULT "),
    "mechanogenesis_workshop_job": ("pixeltanks/test_mechanogenesis_workshop_job.gd", "MECHANOGENESIS_WORKSHOP_JOB "),
    "mechanogenesis_workshop_atlas": ("pixeltanks/test_mechanogenesis_workshop_atlas.gd", "MECHANOGENESIS_ATLAS_WORKSHOP "),
    "mechanogenesis_ballast": ("pixeltanks/test_mechanogenesis_ballast.gd", "MECHANOGENESIS_BALLAST "),
    "mechanogenesis_fleet": ("machinery_lab/mechanogenesis_fleet.gd", "MECHANOGENESIS_FLEET_RESULT "),
    "mechanogenesis_combined": ("pixeltanks/test_mechanogenesis.gd", "PIXELTANKS_MECHANOGENESIS "),
    "mechanogenesis_soil_mobility": ("pixeltanks/test_mechanogenesis_soil_mobility.gd", "MECHANOGENESIS_SOIL_MOBILITY "),
    "mechanogenesis_surface_frames": ("pixeltanks/test_mechanogenesis_surface_frames.gd", "MECHANOGENESIS_SURFACE_FRAMES "),
    "mechanogenesis_traversal": ("pixeltanks/test_mechanogenesis_traversal.gd", "MECHANOGENESIS_TRAVERSAL "),
    "mechanogenesis_locomotion": ("pixeltanks/test_mechanogenesis_locomotion.gd", "MECHANOGENESIS_LOCOMOTION "),
    "mechanogenesis_terrain_fleet": ("pixeltanks/test_terramechanics_fleet.gd", "MECHANOGENESIS_TERRAIN_FLEET_RESULT "),
    "mechanogenesis_equipment": ("machinery_lab/mechanogenesis_equipment.gd", "MECHANOGENESIS_EQUIPMENT "),
    "mechanogenesis_supports": ("machinery_lab/mechanogenesis_supports.gd", "PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT "),
    "mechanogenesis_landscapes": ("pixeltanks/test_mechanogenesis_landscapes.gd", "MECHANOGENESIS_LANDSCAPES "),
    "mechanical_renaissance": ("pixeltanks/test_mechanical_renaissance.gd", "MECHANICAL_RENAISSANCE "),
    "engineering_implements": ("pixeltanks/test_engineering_implements.gd", "ENGINEERING_IMPLEMENTS "),
    "engineering_work_cycles": ("pixeltanks/test_engineering_work_cycles.gd", "ENGINEERING_WORK_CYCLES "),
    "mechanogenesis_expedition": ("pixeltanks/test_mechanogenesis_expedition.gd", "PIXELTANKS_MECHANOGENESIS_EXPEDITION "),
    "mechanogenesis_workshop": ("pixeltanks/test_mechanogenesis_workshop.gd", "PIXELTANKS_MECHANOGENESIS_WORKSHOP "),
    "pressure_support_product": ("pixeltanks/test_pressure_support_product_proofs.gd", "PRESSURE_SUPPORT_PRODUCT_PROOFS "),
    "pressure_support_strict_restart": ("pixeltanks/test_pressure_support_strict_restart.gd", "STRICT_RESTART_RESULT "),
    "pressure_support_work_cycles": ("pixeltanks/test_engineering_work_cycles.gd", "ENGINEERING_WORK_CYCLES "),
    "pressure_support_departure_routes": ("pixeltanks/test_distributed_berm_comparison.gd", "BERM_COMPARISON "),
}
FOCUSED += tuple(MECHANOGENESIS)
SCRIPTS.update({name: "res://tests/" + row[0] for name, row in MECHANOGENESIS.items()})
MARKERS.update({name: row[1] for name, row in MECHANOGENESIS.items()})
MARKERS["test_transport_profile_reuse"] = "PUBPRES_TRANSPORT_REUSE_RESULT "

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")

def completion(name: str, output: str) -> dict:
    if name == "pixeltanks_terrain":
        rows = re.findall(r"^PIXELTANKS_TERRAIN_RESULT checks=(\d+) failures=(\d+)$", output, re.M)
        if len(rows) != 1 or int(rows[0][0]) < 20 or int(rows[0][1]) != 0:
            raise ValueError("Incomplete native terrain assertions")
        return {"checks": int(rows[0][0]), "failures": 0}
    if name in MARKERS:
        prefix = MARKERS[name]
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1 or rows[0].get("failures") != [] or rows[0].get("checks", 0) <= 0:
            raise ValueError("Incomplete or failed " + name + " assertions")
        if name == "mechanogenesis_quarry_recovery" and (rows[0].get("grade_case") is not True or rows[0].get("assisted_grade") is not True or not rows[0].get("grade_recovery")):
            raise ValueError("Loaded grade recovery was not exercised")
        if name in ("engineering_work_cycles", "pressure_support_work_cycles"):
            if name == "pressure_support_work_cycles" and rows[0].get("checks", 0) < 195:
                raise ValueError("Missing selected-bearing productive machinery assertions")
            cases = rows[0].get("cases", [])
            required = {"grading_dozer", "front_loader", "precision_excavator", "recovery_crawler"}
            if len(cases) != 4 or {case.get("case") for case in cases} != required:
                raise ValueError("Incomplete productive work-cycle population")
            by_name = {case["case"]: case for case in cases}
            if rows[0].get("semantic_steps", 0) != sum(case.get("steps", 0) for case in cases):
                raise ValueError("Work-cycle stage ledger differs")
            if rows[0].get("checks", 0) < 190 or by_name["grading_dozer"].get("acknowledged_pushes", 0) < 32 or by_name["grading_dozer"].get("work_distance", 0) <= 25:
                raise ValueError("Missing productive grading work")
            for key in ("front_loader", "precision_excavator"):
                case = by_name[key]
                if case.get("collected", 0) < 12 or case.get("placed_in_receiver", 0) < case["collected"]:
                    raise ValueError("Incomplete native bucket work cycle: " + key)
            recovery = by_name["recovery_crawler"]
            if recovery.get("peer_travel", 0) <= 10 or recovery.get("wet_contact_rows", 0) <= 0 or recovery.get("peak_force", 0) <= 0:
                raise ValueError("Missing loaded wet recovery")
            for case in cases:
                if case.get("steps", 0) <= 0 or case.get("maximum_examined", 99999) > 24576 or case.get("maximum_moves", 999) > 48:
                    raise ValueError("Unqualified work-cycle bounds")
        if name == "engineering_implements":
            required = {"grading_dozer", "front_loader", "precision_excavator", "recovery_crawler"}
            cases = rows[0].get("cases", [])
            if len(cases) != 4 or {case.get("case") for case in cases} != required or rows[0].get("semantic_steps") != 480:
                raise ValueError("Incomplete engineering implements campaign")
        if name == "mechanical_renaissance":
            required = {"mountain_excavation", "floodplain_works", "deep_quarry", "swamp_recovery", "alpine_expedition", "industrial_construction", "cargo_route"}
            cases = rows[0].get("cases", [])
            if len(cases) != 7 or {case.get("case") for case in cases} != required or rows[0].get("semantic_steps") != 1680:
                raise ValueError("Incomplete mechanical renaissance landscape campaign")
        if name == "mechanogenesis_implements":
            required = {"ordinary_terraformer_grade", "ordinary_atlas_crate", "atlas_hook_overload_refusal"}
            cases = rows[0].get("cases", [])
            if len(cases) != 3 or {case.get("case") for case in cases} != required or rows[0].get("actual_native_rapier_ticks", 0) <= 0:
                raise ValueError("Ordinary blade, independent lift and overload were not all exercised")
        if name == "pressure_support_strict_restart":
            evidence = rows[0].get("evidence", [])
            if len(evidence) != 1 or rows[0].get("checks", 0) < 21 or rows[0].get("steps", 0) <= 0:
                raise ValueError("Incomplete original strict restart")
            row = evidence[0]
            for phase, target in (("lead_forward", 520), ("lead_clear", 760),
                                  ("follower_forward", 540), ("follower_reverse", 140)):
                phase_row = row.get(phase, {})
                if phase_row.get("reached") is not True or phase_row.get("target_x") != target:
                    raise ValueError("Strict held-load restart/follower gate failed: " + phase)
            if row.get("initial_material") != row.get("final_material") or row.get("ledger", {}).get("bearing_moves", 0) <= 0:
                raise ValueError("Strict restart lacks native conservation/redistribution")
        if name == "pressure_support_departure_routes":
            by_name = {row["case"]: row for row in rows[0].get("cases", [])}
            for key in ("bearing_unapron", "bearing_apron"):
                if by_name.get(key, {}).get("travel", 0) <= 5 or by_name[key].get("travel_pass") is not True:
                    raise ValueError("Original selected-bearing departure failed: " + key)
            expected = {"mountain_excavation", "floodplain_works", "deep_quarry", "swamp_recovery", "alpine_expedition", "industrial_construction", "cargo_route"}
            selected = [row for row in rows[0].get("routes", []) if row.get("profile") == "bearing"]
            if len(selected) != 7 or {row.get("case") for row in selected} != expected or not all(row.get("reached") is True for row in selected):
                raise ValueError("Incomplete selected-bearing original waypoint population")
        if name == "pressure_support_product":
            evidence = rows[0].get("evidence", [])
            required = {"bearing_continuation", "two_heavy_shared_ground", "prepared_vs_unprepared"}
            if len(evidence) != 3 or {case.get("case") for case in evidence} != required or rows[0].get("semantic_steps", 0) <= 0:
                raise ValueError("Incomplete pressure-support product population")
            by_name = {case["case"]: case for case in evidence}
            continuation = by_name["bearing_continuation"]
            if not continuation.get("outbound", {}).get("reached") or not continuation.get("resumed", {}).get("reached"):
                raise ValueError("Pressure-support continuation did not resume loaded mobility")
            profile = continuation.get("profile", {})
            if not all(profile.get(key) is True for key in ("pressure", "berms", "bearing")):
                raise ValueError("Pressure-support continuation lost exact selected profile identity")
            shared = by_name["two_heavy_shared_ground"]
            if shared.get("sustained_hold_turns", 0) < 360 or shared.get("lead_remains_stopped_during_follower") is not True:
                raise ValueError("Stopped heavy sustained-load observation is missing")
            if not shared.get("lead_forward", {}).get("reached") or not shared.get("follower_forward", {}).get("reached") or not shared.get("follower_reverse", {}).get("reached"):
                raise ValueError("Two-heavy shared native lane was not traversed in both directions")
            if shared.get("initial_material") != shared.get("final_material"):
                raise ValueError("Shared-ground Packed Earth census changed")
            prepared = by_name["prepared_vs_unprepared"]
            prepared_case = prepared.get("prepared", {})
            control_case = prepared.get("unprepared", {})
            if prepared.get("matched_initial_site") is not True or prepared.get("matched_initial_history") is not True or prepared.get("matched_start") is not True:
                raise ValueError("Prepared-terrain effect is not a matched comparison")
            if prepared_case.get("initial_site_hash") != control_case.get("initial_site_hash") or prepared_case.get("initial_history_hash") != control_case.get("initial_history_hash"):
                raise ValueError("Prepared and unprepared authoritative initial state differs")
            if not prepared_case.get("crossing", {}).get("reached") or prepared_case.get("pushes", 0) < 32:
                raise ValueError("Prepared-terrain loaded crossing lacks real grading or mobility")
            if prepared_case.get("initial_material") != prepared_case.get("final_material") or control_case.get("initial_material") != control_case.get("final_material") or prepared.get("grading_useful_by_crossing_steps") is not True:
                raise ValueError("Prepared-terrain proof lacks conservative useful matched grading")
        return rows[0]
    return {}

def verify_report(path: Path, *, require_graphical: bool = False,
                  required: tuple[str, ...] = FOCUSED) -> dict:
    report = json.loads(path.read_text(encoding="utf-8"))
    if report.get("schema") != "cybersand-pixeltanks-qualification-v1" or report.get("status") != "passed" or report.get("completed") is not True:
        raise ValueError("Incomplete or failed qualification cannot authorize packaging")
    names = [row.get("name") for row in report.get("results", [])]
    if len(names) != len(set(names)) or not {"import", *required}.issubset(names):
        raise ValueError("Missing or duplicate qualification case")
    for row in report["results"]:
        if row.get("status") != "passed" or row.get("returncode") != 0 or not row.get("natural_completion"):
            raise ValueError("Unsuccessful engine process")
        log = path.parent / row["log"]
        if log.resolve().parent != path.parent.resolve() or sha(log) != row.get("log_sha256"):
            raise ValueError("Original process log identity changed")
        output = log.read_text(encoding="utf-8", errors="replace")
        if runner.case_diagnostic_error(row["name"], output, row["returncode"]):
            raise ValueError("Runtime diagnostic in original process log")
        if completion(row["name"], output) != row.get("completion", {}):
            raise ValueError("Assertion receipt differs from original log")
    if require_graphical:
        for name in ("pixeltanks_workshop", "mechanogenesis_workshop", "mechanogenesis_workshop_job", "mechanogenesis_workshop_atlas"):
            gui = next((row for row in report["results"] if row["name"] == name), {})
            if not gui.get("requires_display") or "--headless" in gui.get("command", []) or gui.get("completion", {}).get("headless") is not False:
                raise ValueError("Actual graphical Workshop qualification is missing: " + name)
    return report

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--regressions", action="store_true")
    parser.add_argument("--case", action="append", choices=FOCUSED + REGRESSIONS)
    args = parser.parse_args()
    platform = "windows" if sys.platform == "win32" else "linux"
    source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    candidate = custody.candidate(args.candidate, platform)
    project = args.package.resolve() if args.package else ROOT
    if args.output.exists():
        raise ValueError("Evidence directory must be new; failed evidence is retained")
    before = custody.project_inputs()
    runtime = project / custody.NATIVE[platform]
    if sha(runtime) != candidate["sha256"] or candidate["source_commit"] != source:
        raise ValueError("Source and installed native candidate disagree")
    rapier = json.loads((ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json").read_text())
    if sha(project / custody.RAPIER[platform]) != rapier["sha256"]:
        raise ValueError("Installed Rapier differs from retained qualified dependency")
    package_manifest = custody.verify_package(project, candidate) if args.package else None
    engine = args.godot.resolve(strict=True)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    if version != custody.VERSION:
        raise ValueError("Engine differs from repository pin")
    requested = args.case or list(FOCUSED) + (list(REGRESSIONS) if args.regressions else [])
    if len(requested) != len(set(requested)):
        raise ValueError("Duplicate test request")
    available = {case.name: case for case in runner.discover_cases()}
    cases = [runner.Case("import", ("--editor", "--quit"), 240, 3)]
    for name in requested:
        if name in SCRIPTS:
            graphical = name in ("pixeltanks_workshop", "pixeltanks_presentation", "mechanogenesis_workshop", "mechanogenesis_workshop_job", "mechanogenesis_workshop_atlas") and args.graphical
            script = SCRIPTS[name] if SCRIPTS[name].startswith("res://") else "res://tests/pixeltanks/" + SCRIPTS[name]
            flags = ("--script", script)
            if graphical and platform == "windows":
                flags += ("--rendering-driver", "opengl3_angle")
            if name in ("mechanogenesis_workshop", "mechanogenesis_workshop_job", "mechanogenesis_workshop_atlas"):
                flags += ("--", "--pixeltanks-mechanogenesis")
                if name == "mechanogenesis_workshop_job": flags += ("--pixeltanks-world=quarry_works",)
                if name == "mechanogenesis_workshop_atlas": flags += ("--pixeltanks-world=proving_ground",)
            cases.append(runner.Case(name, flags, 1800 if name == "pressure_support_departure_routes" else (1500 if name == "pixeltanks_runtime" else 600), 1, graphical))
        else:
            cases.append(available[name])
    args.output.mkdir(parents=True)
    report = {"schema": "cybersand-pixeltanks-qualification-v1", "status": "running", "completed": False,
              "platform": platform, "host": runner.execution_telemetry.host_identity(), "source_commit": source, "candidate": candidate,
              "godot_version": version, "godot_sha256": sha(engine), "native_sha256": sha(runtime),
              "rapier_sha256": rapier["sha256"], "package": package_manifest, "results": [],
              "owner_physically_qualified": False}
    report_path = args.output / "qualification.json"
    previous_root = runner.ROOT
    previous_observer = runner.execution_telemetry.observe_process
    if os.name == "nt": runner.execution_telemetry.observe_process = windows_observation.observe_process
    runner.ROOT = project
    failed = False
    write(report_path, report)
    try:
        for case in cases:
            artifacts = (args.output / (case.name + "-data")).resolve()
            profile = artifacts / "profile"
            profile.mkdir(parents=True)
            env = dict(os.environ, CYBERSAND_PIXELTANKS_OUTPUT=str(artifacts),
                       CYBERSAND_PIXELTANKS_TRACK_REPORT=str(artifacts / "tracks.json"),
                       CYBERSAND_SOURCE_REVISION=source, MECHANOGENESIS_SOURCE_SHA=source, GODOT_SILENCE_ROOT_WARNING="1")
            env.update({key: str(profile) for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")})
            if case.name == "engineering_work_cycles":
                env["CYBERSAND_ENGINEERING_CASE"] = ""
                env["CYBERSAND_ENGINEERING_CONSOLIDATED"] = ""
            if case.name == "pressure_support_work_cycles":
                env.update(CYBERSAND_ENGINEERING_CASE="", CYBERSAND_ENGINEERING_CONSOLIDATED="",
                           CYBERSAND_ENGINEERING_PRESSURE="1", CYBERSAND_ENGINEERING_BERMS="1",
                           CYBERSAND_ENGINEERING_BEARING="1")
            if case.name == "pressure_support_departure_routes":
                env.update(CYBERSAND_BERM_ROUTES="1", CYBERSAND_BEARING_ROUTES="1")
            if case.name == "mechanogenesis_implements":
                env["CYBERSAND_IMPLEMENTS_CASE"] = ""
            if case.name in ("mechanogenesis_quarry", "mechanogenesis_quarry_recovery"):
                env.update(CYBERSAND_QUARRY_WORK_FACE="grade" if case.name.endswith("_recovery") else "upper",
                           CYBERSAND_QUARRY_ASSISTED="1" if case.name.endswith("_recovery") else "0",
                           CYBERSAND_QUARRY_COUNTERWEIGHT="0", CYBERSAND_QUARRY_TARGET_CARGO="48",
                           CYBERSAND_QUARRY_SUPPORT_SPEED="14")
            row, bad = runner.run_case(str(engine), case, args.output, "pixeltanks", env=env)
            try:
                row["completion"] = completion(case.name, (args.output / row["log"]).read_text(encoding="utf-8", errors="replace"))
            except (ValueError, KeyError, json.JSONDecodeError) as error:
                row.update(status="failed", completion_error=str(error))
                bad = True
            report["results"].append(row)
            print("PIXELTANKS_CASE_MEASUREMENT " + json.dumps({key: row.get(key) for key in ("name", "status", "seconds", "resources", "completion_error")}, allow_nan=False), flush=True)
            failed |= bad
            write(report_path, report)
        if custody.project_inputs() != before:
            raise ValueError("Qualification source changed while processes ran")
        if args.package and custody.verify_package(project, candidate) != package_manifest:
            raise ValueError("Extracted payload changed while processes ran")
        report.update(status="failed" if failed else "passed", completed=True)
    except BaseException as error:
        report.update(status="failed", error=f"{type(error).__name__}: {error}")
        raise
    finally:
        runner.ROOT = previous_root
        runner.execution_telemetry.observe_process = previous_observer
        write(report_path, report)
    print(json.dumps({key: report[key] for key in ("status", "platform", "source_commit", "completed")}))
    return int(failed)

if __name__ == "__main__":
    raise SystemExit(main())
