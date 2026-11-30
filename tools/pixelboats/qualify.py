#!/usr/bin/env python3
"""Run source-bound Pixelboats witnesses through the existing Godot watchdogs.

Candidate manifests do not replace published runtime provenance. A development
run is explicitly non-qualifying and cannot authorize the Windows package.
"""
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
import execution_policy
import run_godot_regressions as runner
import run_workbench_actor_qualification as custody

FOCUSED = ("test_pixelboats_worker", "test_pixelboats_water_driver",
           "test_pixelboats_hydromechanics", "test_pixelboats_workbench",
           "test_pixelboats_canvas_contract", "test_pixelboats_checkpoint",
           "test_pixelboats_renaissance_contracts", "test_pixelboats_flooding",
           "test_pixelboats_renaissance_mechanics", "test_pixelboats_rectangle_sweep",
           "test_pixelboats_hydro_geometry", "test_pixelboats_actor_canvas",
           "test_pixelboats_large_world_native", "test_pixelboats_flooding_workbench",
           "test_pixelboats_voyage", "test_pixelboats_large_world")
REGRESSIONS = ("test_workbench_actor_catalog", "test_workbench_input",
               "test_workbench_physics_play", "test_workbench_wave",
               "test_workbench_wave_spill", "test_workbench_water_composition_native",
               "test_workbench_actor_composition_native")


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def driver_identity() -> dict[str, str]:
    paths = subprocess.check_output(["git", "ls-files", "-z", "--", "tools/pixelboats"], cwd=ROOT).decode().split("\0")
    return {name: sha(ROOT / name) for name in sorted(filter(None, paths))}


def completion(name: str, output: str) -> dict:
    if name == "test_pixelboats_actor_canvas":
        found = re.findall(r"^PIXELBOATS_ACTOR_CANVAS PASS checks=(\d+) actual_physics_ticks=(\d+) ordinary_canvas_presets=7 principal_vessel_types=5$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 150 or int(found[0][1]) < 288:
            raise ValueError("Missing real Rapier admission and teardown across all canvas and vessel presets")
        return {"checks":int(found[0][0]), "physical_ticks":int(found[0][1]), "failures":0, "canvases":7, "vessels":5}
    if name == "test_pixelboats_hydro_geometry":
        found = re.findall(r"^PIXELBOATS_HYDRO_GEOMETRY: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 20:
            raise ValueError("Missing real native wall-gauge and equivalent-cover witness")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_rectangle_sweep":
        found = re.findall(r"^PIXELBOATS_RECTANGLES PASS checks=(\d+)$", output, re.M)
        if len(found) != 1 or int(found[0]) < 100:
            raise ValueError("Missing independent rectangle-raster oracle")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_large_world_native":
        found = re.findall(r"^PIXELBOATS_LARGE_WORLD_NATIVE PASS checks=(\d+) canvases=7 warmup_per_canvas=64 measured_per_canvas=128 no_gpu_fps_claim=true$", output, re.M)
        if len(found) != 1 or int(found[0]) < 100:
            raise ValueError("Missing seven-canvas native operation and exact continuation")
        return {"checks": int(found[0]), "failures": 0, "canvases": 7, "measured_ticks_per_canvas": 128}
    if name in ("test_pixelboats_flooding_workbench", "test_pixelboats_voyage", "test_pixelboats_voyage_create"):
        prefix = "PIXELBOATS_FLOODING_WORKBENCH_RESULT " if name.endswith("flooding_workbench") else "PIXELBOATS_VOYAGE_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1 or rows[0].get("passed") is not True or rows[0].get("failures") != [] or rows[0].get("checks", 0) < 20:
            raise ValueError("Missing complete actual-owner receipt for " + name)
        if "voyage" in name:
            row = rows[0]
            if row.get("saved_native_tick", 0) < 300 or row.get("saved_physical_tick", 0) < 300:
                raise ValueError("Voyage lacks completed wet-vessel simulation before capture")
            for field in ("voyage_sha256", "witness_sha256", "native_sha256"):
                if not re.fullmatch(r"[0-9a-f]{64}", str(row.get(field, ""))):
                    raise ValueError("Missing voyage process identity: " + field)
            if not re.fullmatch(r"[0-9a-f]{32}", str(row.get("process_nonce", ""))):
                raise ValueError("Missing independent voyage process lifetime nonce")
            if name.endswith("_create"):
                if row.get("creation_only") is not True or row.get("child_mode") is not False:
                    raise ValueError("Voyage creation must terminate before another process reopens it")
            elif row.get("fresh_process") is not True or row.get("child_mode") is not True \
                    or row.get("native_tick", 0) < row["saved_native_tick"] + 119 or row.get("physical_tick", 0) < 120:
                raise ValueError("Voyage must reopen and continue both owners in a fresh engine process")
        return rows[0]
    if name == "test_pixelboats_canvas_contract":
        found = re.findall(r"^PIXELBOATS_CANVAS PASS assertions=(\d+)$", output, re.M)
        if len(found) != 1 or int(found[0]) < 40:
            raise ValueError("Missing complete canvas admission witness")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_checkpoint":
        found = re.findall(r"^PIXELBOATS_CHECKPOINT PASS checks=(\d+) captured_tick=96 resumed_ticks=96 bytes=(\d+) exact_native_state=true driver_phase_retained=true$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 100 or int(found[0][1]) <= 0:
            raise ValueError("Missing exact native checkpoint continuation witness")
        return {"checks": int(found[0][0]), "failures": 0, "captured_tick": 96, "resumed_ticks": 96, "bytes": int(found[0][1])}
    if name == "test_pixelboats_renaissance_mechanics":
        found = re.findall(r"^PIXELBOATS_RENAISSANCE_MECHANICS: (\d+) checks, (\d+) failures, (\d+) semantic steps$", output, re.M)
        if len(found) != 1 or int(found[0][0]) <= 0 or int(found[0][1]) != 0 or int(found[0][2]) < 1800:
            raise ValueError("Missing completed real-runtime mechanical stress witness")
        return {"checks": int(found[0][0]), "failures": 0, "semantic_steps": int(found[0][2])}
    if name in ("test_pixelboats_renaissance_contracts", "test_pixelboats_flooding"):
        suite = name.removeprefix("test_")
        rows = []
        for line in output.splitlines():
            if line.startswith("{"):
                try:
                    value = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(value, dict) and value.get("suite") == suite:
                    rows.append(value)
        if len(rows) != 1 or type(rows[0].get("checks")) is not int or rows[0]["checks"] <= 0:
            raise ValueError("Missing completed " + suite + " receipt")
        failed = rows[0].get("failures")
        if not ((type(failed) is int and failed == 0) or (type(failed) is list and not failed)):
            raise ValueError("Failed " + suite + " receipt")
        if name == "test_pixelboats_flooding" and rows[0].get("semantic_ticks", 0) < 1000:
            raise ValueError("Flooding receipt lacks completed material-transfer ticks")
        return rows[0]
    if name == "test_pixelboats_large_world":
        prefix = "PIXELBOATS_LARGE_WORLD_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing principal physical traversal receipt")
        row = rows[0]
        if row.get("passed") is not True or row.get("failures") != [] or row.get("extent") != [8192, 1024] \
                or row.get("semantic_ticks", 0) < 4000 or row.get("physical_ticks", 0) < 4000 \
                or row.get("furthest_x", 0) < 7984 or row.get("far_edge_paint_acknowledged") is not True:
            raise ValueError("Principal traversal or live far-edge authoring incomplete")
        return row
    if name == "test_pixelboats_worker":
        found = re.findall(r"^PIXELBOATS_WORKER: (\d+) checks, (\d+) failures$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 23 or int(found[0][1]) != 0:
            raise ValueError("Missing completed mailbox assertions")
        return {"checks":int(found[0][0]),"failures":0}
    if name == "test_pixelboats_water_driver":
        found = re.findall(r"^PIXELBOATS_WATER_DRIVER: PASS \((\d+) checks, 0 failures\)$", output, re.M)
        if len(found) != 1 or int(found[0]) <= 0:
            raise ValueError("Missing native Water actuator completion")
        return {"checks":int(found[0]),"failures":0}
    if name == "test_pixelboats_hydromechanics":
        found = re.findall(r"^PIXELBOATS_HYDROMECHANICS: (\d+) checks, (\d+) failures$", output, re.M)
        if len(found) != 1 or int(found[0][0]) <= 0 or int(found[0][1]) != 0:
            raise ValueError("Missing completed hydromechanics assertions")
        return {"checks":int(found[0][0]),"failures":0}
    if name == "test_pixelboats_workbench":
        prefix = "PIXELBOATS_WORKBENCH_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1 or rows[0].get("failures") != [] or rows[0].get("passed") is not True or rows[0].get("checks",0) <= 0:
            raise ValueError("Missing completed actual-Workbench receipt")
        return rows[0]
    return {}


def verify_voyage_chain(report: dict, directory: Path) -> None:
    rows = {row["name"]: row for row in report["results"]}
    if not {"test_pixelboats_voyage_create", "test_pixelboats_voyage"}.issubset(rows):
        raise ValueError("Both sequential voyage processes and original logs are required")
    created = rows["test_pixelboats_voyage_create"]["completion"]
    reopened = rows["test_pixelboats_voyage"]["completion"]
    for field in ("saved_native_tick", "saved_physical_tick", "saved_extent", "voyage_sha256", "witness_sha256"):
        if created.get(field) != reopened.get(field):
            raise ValueError("Voyage process handoff differs: " + field)
    # PIDs can be reused after a process exits. Separate original process logs,
    # natural exits and fresh lifetime nonces prove this sequential handoff.
    if created.get("process_nonce") == reopened.get("process_nonce") \
            or reopened.get("parent_nonce") != created.get("process_nonce") \
            or reopened.get("parent_pid") != created.get("pid"):
        raise ValueError("Voyage was not continued from the recorded creator process")
    for receipt in (created, reopened):
        if receipt.get("source_revision") != report.get("source_commit") or receipt.get("native_sha256") != report.get("native_sha256"):
            raise ValueError("Voyage source/runtime differs from the qualification campaign")
    for name, field in (("voyage", "voyage_sha256"), ("witness", "witness_sha256")):
        artifact = report.get("voyage_artifacts", {}).get(name, {})
        path = (directory / artifact.get("path", "")).resolve()
        if not path.is_relative_to(directory.resolve()) or not path.is_file() \
                or sha(path) != artifact.get("sha256") or artifact.get("sha256") != created[field]:
            raise ValueError("Original voyage handoff artifact is missing or changed: " + name)


def verify_report(path: Path, *, require_graphical: bool = False, required: tuple[str, ...] = FOCUSED) -> dict:
    report = json.loads(path.read_text(encoding="utf-8"))
    if report.get("schema") != "cybersand-pixelboats-qualification-v1" or report.get("status") != "passed" \
            or report.get("development") is not False or report.get("completed") is not True:
        raise ValueError("Qualification report is failed, partial or development-only")
    rows = report.get("results", [])
    names = [row.get("name") for row in rows]
    if len(names) != len(set(names)) or not {"import", *required}.issubset(names):
        raise ValueError("Required qualification cases are missing or duplicated")
    for row in rows:
        if row.get("status") != "passed" or row.get("returncode") != 0 or not row.get("natural_completion"):
            raise ValueError("Unsuccessful actual engine process")
        log = path.parent / row["log"]
        if log.resolve().parent != path.parent.resolve() or sha(log) != row.get("log_sha256"):
            raise ValueError("Original process log changed or escaped evidence directory")
        output = log.read_text(encoding="utf-8",errors="replace")
        if runner.case_diagnostic_error(row["name"],output,row["returncode"]):
            raise ValueError("Original process log contains runtime diagnostics")
        if completion(row["name"],output) != row.get("completion",{}):
            raise ValueError("Assertion receipt differs from original process log")
    if "test_pixelboats_voyage" in required:
        verify_voyage_chain(report, path.parent)
    if require_graphical:
        boat = next(row for row in rows if row["name"] == "test_pixelboats_workbench")
        if not boat.get("requires_display") or "--headless" in boat.get("command",[]):
            raise ValueError("Actual graphical boating witness was not executed")
        if boat["completion"].get("headless") is not False:
            raise ValueError("The boating fixture did not observe a graphical renderer")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--regressions", action="store_true")
    parser.add_argument("--case", action="append", choices=FOCUSED + REGRESSIONS)
    parser.add_argument("--development", action="store_true")
    args = parser.parse_args()
    platform = "windows" if sys.platform == "win32" else "linux"
    source = subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    project = args.package.resolve() if args.package else ROOT
    if args.output.exists():
        raise ValueError("Evidence directory must be new; original failures are retained")
    if not args.development and args.candidate is None:
        raise ValueError("Qualification requires an attested source-built candidate")
    if not args.development:
        subprocess.run(["git","diff","--exit-code","HEAD","--","tools/pixelboats"],cwd=ROOT,check=True)
    before = {} if args.development else custody.project_inputs()
    driver = driver_identity()
    candidate = custody.candidate(args.candidate,platform) if args.candidate else None
    runtime = project / custody.NATIVE[platform]
    if candidate and sha(runtime) != candidate["sha256"]:
        raise ValueError("Installed native runtime differs from the attested build")
    rapier = json.loads((ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json").read_text())
    if sha(project / custody.RAPIER[platform]) != rapier["sha256"]:
        raise ValueError("Installed Rapier differs from accepted dependency")
    package_manifest = custody.verify_package(project,candidate) if args.package else None
    engine = args.godot.resolve(strict=True)
    version = subprocess.check_output([str(engine),"--version"],text=True,timeout=30).strip()
    if version != custody.VERSION:
        raise ValueError("Godot version differs from the repository pin")
    requested = args.case or list(FOCUSED) + (list(REGRESSIONS) if args.regressions else [])
    if len(requested) != len(set(requested)):
        raise ValueError("Duplicate test request")
    available = {case.name:case for case in runner.discover_cases()}
    if any(name not in available for name in requested):
        raise ValueError("A requested actual fixture is missing")
    args.output.mkdir(parents=True)
    report = {"schema":"cybersand-pixelboats-qualification-v1","status":"running","completed":False,
              "development":args.development,"platform":platform,"source_commit":source,
              "candidate":candidate,"driver_inputs":driver,"godot_version":version,
              "godot_sha256":sha(engine),"native_sha256":sha(runtime),"rapier_sha256":rapier["sha256"],
              "package":package_manifest,"results":[]}
    report_path = args.output / "qualification.json"
    write(report_path,report)
    previous_root = runner.ROOT
    runner.ROOT = project
    failed = False
    try:
        cases = [runner.Case("import",("--editor","--quit"),execution_policy.watchdog_seconds("godot_import_seconds"),3)]
        for name in requested:
            case = available[name]
            graphical = args.graphical and name in ("test_pixelboats_workbench", "test_pixelboats_large_world")
            flags = case.flags
            if graphical and platform == "windows": flags += ("--rendering-driver","opengl3_angle")
            if name == "test_pixelboats_voyage":
                voyage_path = (args.output / "test_pixelboats_voyage_create-data" / "wet-voyage.cyboat").resolve()
                cases.append(runner.Case(name+"_create", flags+("--", "--voyage-create", str(voyage_path)), case.timeout, case.weight))
                flags += ("--", "--voyage-reopen", str(voyage_path))
            cases.append(runner.Case(case.name,flags,max(case.timeout, 1200) if name == "test_pixelboats_large_world" else case.timeout,case.weight,graphical))
        for case in cases:
            case_output = (args.output / (case.name + "-data")).resolve()
            case_output.mkdir()
            profile = case_output / "profile"
            profile.mkdir()
            env = dict(os.environ,CYBERSAND_PIXELBOATS_OUTPUT=str(case_output),CYBERSAND_SOURCE_REVISION=source,
                       GODOT_SILENCE_ROOT_WARNING="1",CYBERSAND_MATERIAL_PUBLICATION="auto")
            env.update({key:str(profile) for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME")})
            row,bad = runner.run_case(str(engine),case,args.output,"pixelboats",env=env)
            try:
                row["completion"] = completion(case.name,(args.output / row["log"]).read_text(encoding="utf-8",errors="replace"))
            except (ValueError,KeyError,json.JSONDecodeError) as error:
                row.update(status="failed",completion_error=str(error))
                bad = True
            report["results"].append(row)
            if case.name == "test_pixelboats_voyage_create":
                report["voyage_artifacts"] = {}
                for name, artifact_path in (("voyage", voyage_path), ("witness", Path(str(voyage_path)+".witness"))):
                    if artifact_path.is_file():
                        report["voyage_artifacts"][name] = {"path": artifact_path.relative_to(args.output.resolve()).as_posix(), "sha256": sha(artifact_path)}
            failed |= bad
            write(report_path,report)
        if not failed and "test_pixelboats_voyage" in requested:
            verify_voyage_chain(report, args.output)
        if not args.development and (custody.project_inputs() != before or driver_identity() != driver):
            raise ValueError("Qualification source changed while engine processes ran")
        if args.package and custody.verify_package(project,candidate) != package_manifest:
            raise ValueError("Extracted evaluator payload changed while engine processes ran")
        report.update(status="failed" if failed else "passed",completed=True)
    except BaseException as error:
        report.update(status="failed",error=f"{type(error).__name__}: {error}")
        raise
    finally:
        runner.ROOT = previous_root
        write(report_path,report)
    print(json.dumps({key:report[key] for key in ("status","development","platform","source_commit","completed")}))
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
