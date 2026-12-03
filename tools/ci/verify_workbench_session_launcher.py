#!/usr/bin/env python3
"""Execute the original portable Workbench launcher after fresh extraction.

The first invocation is ordinary Workbench admission using its existing opt-in
readiness receipt and normal quit. The second uses the unchanged shipped Menu/F2
fixture. Both retain the default renderer, unrelated working directory and logs.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package_workbench_sessions as package
import run_workbench_sessions as sessions
from bounded_campaign_process import run_campaign
from verify_workbench_sessions import require


def launcher_command(comspec: Path, folder: Path, *, navigation: bool) -> str:
    require(not any(char in str(comspec) + str(folder) for char in ('"', '%', '\r', '\n')),
            "Unsupported command-path quoting")
    arguments = "--audio-driver Dummy"
    if navigation:
        arguments += " --script res://tests/test_workbench_session_navigation.gd"
    return f'"{comspec}" /d /s /c ""{folder / "Open Workbench.cmd"}" {arguments}"'


def execute(command: str, cwd: Path, environment: dict, directory: Path, timeout: float) -> dict:
    directory.mkdir(parents=True, exist_ok=False)
    log = directory / "process.log"
    record = {"command": command, "cwd": str(cwd), "timeout_seconds": timeout,
              "status": "running", "natural_completion": False, "returncode": None}
    started = time.perf_counter()
    try:
        with log.open("w", encoding="utf-8") as stream:
            try:
                outcome = run_campaign(command, cwd=cwd, timeout=timeout, record_path=directory / "process-owner.json",
                                       env=environment, stdout=stream, stderr=subprocess.STDOUT)
                record["returncode"] = outcome.returncode
                record["natural_completion"] = True
            except subprocess.TimeoutExpired:
                record["status"] = "timeout"
        owner = json.loads((directory / "process-owner.json").read_text(encoding="utf-8"))
        record["process_owner"] = owner
        record["pid"] = owner["pid"]
        record["returncode"] = owner["returncode"]
        require(owner.get("process_created") is True and owner.get("parent_left_descendants") is False
                and owner.get("retirement_error") == "", "Owned descendants or cleanup failed the existing process contract")
        text = log.read_text(encoding="utf-8", errors="replace")
        record["diagnostic_error"] = sessions.regressions.case_diagnostic_error("portable_session_launcher", text, record["returncode"])
        record["skipped"] = bool(re.search(r"\bskipped\b|^\s*SKIP\b", text, re.I | re.M))
        if record["status"] == "running":
            record["status"] = "passed" if (record["natural_completion"] and record["returncode"] == 0
                                                   and not record["diagnostic_error"] and not record["skipped"]) else "failed"
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="failed", error=str(error))
    finally:
        owner_file = directory / "process-owner.json"
        if owner_file.is_file():
            record["process_owner"] = json.loads(owner_file.read_text(encoding="utf-8"))
            record["process_owner_sha256"] = sessions.digest(owner_file)
            record["returncode"] = record["process_owner"].get("returncode")
        record["ownership_scope"] = ("The existing process owner refuses retained active descendants or failed cleanup. "
                                     "Its historical exact-handle proof is retained verbatim and may remain unproven.")
        record["seconds"] = round(time.perf_counter() - started, 6)
        record["log_sha256"] = sessions.digest(log) if log.exists() else None
        sessions.write_json(directory / "process.json", record)
    return record


def readiness(text: str, file_record: dict, source: str) -> dict:
    marker = "WORKBENCH_LAUNCH_READY "
    receipts = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    require(len(receipts) == 1 and receipts[0] == file_record, "Missing or contradictory installed Workbench readiness")
    receipt = receipts[0]
    require(receipt.get("source") == source and receipt.get("workbench_installed") is True
            and type(receipt.get("world_generation")) is int and receipt["world_generation"] >= 0
            and type(receipt.get("uploaded_revision")) is int and receipt["uploaded_revision"] >= 0
            and type(receipt.get("snapshot_serial")) is int and receipt["snapshot_serial"] >= 0
            and receipt.get("pending_hard_chunks") == 0, "Workbench did not admit a complete native presentation")
    require(receipt.get("physics_required") is False or receipt.get("rapier_initialized") is True,
            "Authored actor admission lacks its initialized mechanical session")
    require(text.count("SHARED_WORKBENCH_LAUNCH_READY") == 1, "Ordinary launcher argument route was not observed exactly once")
    return receipt


def run(args) -> dict:
    require(sys.platform == "win32", "Actual Windows is required to execute the shipped CMD launcher")
    folder = args.package.resolve(strict=True)
    cwd = args.working_directory.resolve(strict=True)
    output = args.output.resolve()
    require(" " in str(folder), "Use a fresh extraction path containing spaces")
    require(cwd.is_dir() and cwd != folder and not cwd.is_relative_to(folder), "Use an unrelated working directory")
    require(not output.exists() and not output.is_relative_to(folder), "Use a new evidence directory outside the package")
    manifest = package.verify(folder, pristine=True)
    output.mkdir(parents=True)
    result = {"schema_version": 1, "status": "running", "source_commit": manifest["source_commit"],
              "source_tree": manifest["source_tree"], "package": str(folder), "working_directory": str(cwd),
              "manifest_sha256": sessions.digest(folder / package.MANIFEST), "results": [],
              "scope": "Actual shipped launcher, native admission and Menu/F2 routes; default renderer, no physical owner acceptance."}
    destination = output / "launcher-results.json"
    sessions.write_json(destination, result)
    try:
        environment = dict(os.environ)
        for spec in sessions.load_manifest()["cases"]:
            for phase in spec["phases"]:
                for name in phase["environment"]:
                    environment.pop(name, None)
        ready_file = output / "installed-ready.json"
        environment["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(ready_file)
        environment["CYBERSAND_LAUNCH_QUIT_AFTER_READY"] = "1"
        environment["CYBERSAND_EVALUATOR_AUTOMATED"] = "1"
        comspec = Path(os.environ["COMSPEC"]).resolve(strict=True)
        timeout = sessions.regressions.execution_policy.watchdog_seconds("godot_import_seconds")
        timeout += sessions.regressions.execution_policy.case_seconds("test_workbench_session_navigation", True)
        first = execute(launcher_command(comspec, folder, navigation=False), cwd, environment, output / "cold-launch", timeout)
        result["results"].append({"phase": "cold-launch", "process": first})
        require(first["status"] == "passed", "Shipped cold launcher did not complete successfully")
        result["installed"] = readiness((output / "cold-launch/process.log").read_text(encoding="utf-8", errors="strict"),
                                         json.loads(ready_file.read_text(encoding="utf-8")), manifest["source_commit"])
        package.verify(folder)
        for name in ("CYBERSAND_LAUNCH_READY_RECEIPT", "CYBERSAND_LAUNCH_QUIT_AFTER_READY"):
            environment.pop(name)
        second = execute(launcher_command(comspec, folder, navigation=True), cwd, environment, output / "navigation", timeout)
        result["results"].append({"phase": "navigation", "process": second})
        require(second["status"] == "passed", "Shipped functional launcher did not complete successfully")
        result["navigation"] = sessions.completion((output / "navigation/process.log").read_text(encoding="utf-8", errors="strict"),
                                                   "WORKBENCH_SESSION_NAVIGATION_RESULT", expected_source=manifest["source_commit"])
        package.verify(folder)
        result["status"] = "passed"
    except (OSError, ValueError, KeyError, RuntimeError) as error:
        result.update(status="failed", error=str(error))
    finally:
        sessions.write_json(destination, result)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("package", "output", "working-directory"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    result = run(args)
    print(json.dumps({"status": result["status"], "evidence": str(args.output / "launcher-results.json")}))
    return 0 if result["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
