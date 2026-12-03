#!/usr/bin/env python3
"""Run the original A/B/C populations on source or the installed package.

Each lane retains its original receipts. Failures cannot erase another lane's
result; displayed creative execution still requires its headless catalogue.
No population, test watchdog or performance requirement is replaced.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/wb_ergonomics"))
import common as custody
import package_identity


def execute(command, log, *, timeout=21600):
    began = time.monotonic()
    result = {"argv": [str(item) for item in command], "exit_code": None, "timed_out": False}
    with log.open("wb") as stream:
        try:
            completed = subprocess.run(result["argv"], cwd=ROOT, stdout=stream,
                                       stderr=subprocess.STDOUT, timeout=timeout)
            result["exit_code"] = completed.returncode
        except subprocess.TimeoutExpired:
            result["timed_out"] = True
        except OSError as error:
            result["launch_error"] = str(error)
    result.update(seconds=round(time.monotonic() - began, 3), log_sha256=custody.digest(log))
    return result


def plan(args, output):
    python = sys.executable
    installed = args.action == "extracted"
    save = [python, ROOT / "tools/ci/qualify_save_integrity_closure.py", "--source", args.expected_source,
            "--output", output / "persistence"]
    if installed:
        save += ["--engine", args.console, "--package-root", ROOT]
    else:
        save += ["--archive", args.archive]
        if args.baseline:
            save += ["--baseline", args.baseline]
    ergonomics = [python, ROOT / "tools/wb_ergonomics/qualification_maintenance.py", "run",
                  "--engine", args.engine, "--output", output / "ergonomics"]
    if installed:
        ergonomics += ["--package-root", ROOT, "--scope", "independent-extracted"]
    creative = [python, ROOT / "tools/ci/run_creative_workflow_003.py", "--godot", args.console]
    if installed:
        creative += ["--package"]
    return (
        ("persistence", save, "persistence/qualification.json", None),
        ("ergonomics", ergonomics, "ergonomics/qualification.json", None),
        ("creative-headless", creative + ["--output", output / "creative-headless"],
         "creative-headless/summary.json", None),
        ("creative-displayed", creative + ["--output", output / "creative-displayed", "--graphical",
         "--headless-summary", output / "creative-headless/summary.json"],
         "creative-displayed/summary.json", "creative-headless"),
    )


def completed_receipt(name, receipt, identity):
    if name == "persistence":
        custody.need(receipt.get("status") == "passed" and receipt.get("completed") is True
                     and not receipt.get("errors"), "Persistence did not complete")
    elif name == "ergonomics":
        custody.need(receipt.get("passed") is True, "Ergonomics did not complete")
    else:
        custody.need(receipt.get("status") == "passed" and receipt.get("source", {}).get("clean") is True,
                     "Creative qualification did not complete on clean source")
    observed = receipt.get("source", {}) if name.startswith("creative-") else receipt
    keys = ("commit", "tree") if name.startswith("creative-") else ("source_commit", "source_tree")
    custody.need([observed.get(key) for key in keys] == [identity["source_commit"], identity["source_tree"]],
                 "Component source identity differs: " + name)


def run(args):
    installed = args.action == "extracted"
    output = args.output.resolve()
    custody.need(not output.exists(), "Use a fresh cumulative evidence directory")
    custody.need(not installed or not output.is_relative_to(ROOT), "Keep extracted evidence outside the installation")
    custody.need(installed or args.archive is not None, "Source qualification requires the pinned engine archive")
    custody.need(not installed or args.baseline is None, "The baseline belongs to source qualification")
    who = custody.identity(ROOT, installed=installed)
    custody.need(who["source_commit"] == args.expected_source, "Selected source identity differs")
    if installed:
        package_identity.engine_identity(ROOT, args.engine)
        package_identity.engine_identity(ROOT, args.console)
    runtime = custody.runtime(ROOT, installed=installed)
    output.mkdir(parents=True)
    record = {"schema": "workbench-production-completion-002-v1", "programme": package_identity.PROGRAMME,
              **who, "scope": "independent-extracted" if installed else "source",
              "platform": custody.platform(), "runtime": runtime, "components": [], "passed": False,
              "physical_owner_acceptance": "pending", "netgraph": "excluded; separate performance hold"}
    destination = output / "cumulative-qualification.json"
    custody.write_json(destination, record)
    for name, command, relative, prerequisite in plan(args, output):
        row = {"name": name, "receipt": relative, "passed": False}
        if prerequisite and not any(item["name"] == prerequisite and item["passed"] for item in record["components"]):
            row.update(status="blocked", reason="Required native catalogue campaign did not pass")
        else:
            print("WORKBENCH_COMPONENT_BEGIN " + name, flush=True)
            row["process"] = execute(command, output / (name + ".log"))
            try:
                custody.need(row["process"]["exit_code"] == 0 and not row["process"]["timed_out"],
                             "Component process did not complete successfully")
                receipt = json.loads((output / relative).read_bytes())
                completed_receipt(name, receipt, who)
                row.update(passed=True, status="passed", receipt_sha256=custody.digest(output / relative),
                           cases=len(receipt.get("cases", [])))
            except (ValueError, OSError, KeyError) as error:
                row.update(status="failed", reason=str(error))
            print("WORKBENCH_COMPONENT_END " + name + " " + row["status"], flush=True)
        record["components"].append(row)
        custody.write_json(destination, record)
    if installed:
        package_identity.verify(ROOT)
    record["passed"] = len(record["components"]) == 4 and all(row["passed"] for row in record["components"])
    custody.write_json(destination, record)
    return int(not record["passed"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("source", "extracted"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--engine", type=Path, required=True, help="Actual engine for PID-bound ergonomics")
    parser.add_argument("--console", type=Path, required=True, help="Console engine for retained creative qualification")
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    return run(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
