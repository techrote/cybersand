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
           "test_pixelboats_hydromechanics", "test_pixelboats_workbench")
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
            graphical = args.graphical and name == "test_pixelboats_workbench"
            flags = case.flags
            if graphical and platform == "windows": flags += ("--rendering-driver","opengl3_angle")
            cases.append(runner.Case(case.name,flags,case.timeout,case.weight,graphical))
        for case in cases:
            case_output = (args.output / (case.name + "-data")).resolve()
            case_output.mkdir()
            profile = case_output / "profile"
            profile.mkdir()
            env = dict(os.environ,CYBERSAND_PIXELBOATS_OUTPUT=str(case_output),CYBERSAND_SOURCE_REVISION=source,
                       GODOT_SILENCE_ROOT_WARNING="1")
            env.update({key:str(profile) for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME")})
            row,bad = runner.run_case(str(engine),case,args.output,"pixelboats",env=env)
            try:
                row["completion"] = completion(case.name,(args.output / row["log"]).read_text(encoding="utf-8",errors="replace"))
            except (ValueError,KeyError,json.JSONDecodeError) as error:
                row.update(status="failed",completion_error=str(error))
                bad = True
            report["results"].append(row)
            failed |= bad
            write(report_path,report)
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
