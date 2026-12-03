"""Run the optional NetGraph control/model cases without a native application.

This isolated headless fixture is not Workbench, graphical, native-throughput,
per-callback observer-budget or continuous-use qualification.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

import common as c


BASELINE = "8f44c4fda235bdf9b845cc4792b37e524d078694"
REQUEST = ".github/workbench-netgraph-model-run.json"
BRANCH = "specialist/workbench-production-002-netgraph"
INPUTS = (
    "godot/scripts/workbench_netgraph_model.gd",
    "godot/scripts/workbench_netgraph.gd",
    "godot/scripts/simulation_snapshot.gd",
    "godot/tests/test_workbench_netgraph.gd",
    "godot/tests/test_workbench_netgraph_modes.gd",
    "godot/.godot/global_script_class_cache.cfg",
)
CASES = (
    ("controls", "test_workbench_netgraph.gd", "netgraph-controls.json", "WB netgraph", 50),
    ("modes", "test_workbench_netgraph_modes.gd", "netgraph-modes.json", "WB netgraph modes", 467),
)
SCOPE = "Isolated headless exact-source control/model fixture; no native runtime, application performance, graphical or continuous-use acceptance"
ENGINE_REPORT_STRING = "4.7-stable (official)"


def input_hashes():
    return {name: c.digest(c.ROOT / name) for name in INPUTS}


def admit(expected_source, hosted):
    identity = c.identity()
    c.need(expected_source == identity["source_commit"], "Requested source is not checked out")
    c.git(c.ROOT, "merge-base", "--is-ancestor", BASELINE, expected_source)
    for name in INPUTS:
        c.need(c.git(c.ROOT, "show", "HEAD:" + name) == (c.ROOT / name).read_bytes(),
               "Control/model input has an uncommitted delta: " + name)
    if not hosted:
        return identity, None
    c.need(os.environ.get("GITHUB_EVENT_NAME") == "push"
           and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH
           and os.environ.get("GITHUB_SHA") == expected_source, "Foreign campaign event, branch or source")
    c.need(not c.git(c.ROOT, "diff", "--name-only", "HEAD").strip(), "Dirty tracked hosted source")
    request = json.loads((c.ROOT / REQUEST).read_bytes())
    c.need(request == {"schema": "workbench-production-002-netgraph-model-run-v1",
                       "run_epoch": request.get("run_epoch"), "model_timing": request.get("model_timing"),
                       "disposition": "Draft/HOLD", "scope": "isolated-control-model-only"},
           "Unrecognized optional model request")
    c.need(type(request["run_epoch"]) is int and 1 <= request["run_epoch"] <= 8
           and type(request["model_timing"]) is bool, "Invalid bounded request")
    return identity, request


def check_case(folder, case, target, process):
    name, _, report_name, marker, count = case
    if name == "modes" and target == "windows":
        count -= 1  # The Linux-only /dev/full refusal remains platform-specific.
    c.need(process["exit_code"] == 0 and not process["timed_out"], "Unsuccessful original process")
    log = (folder / "process.log").read_text(encoding="utf-8", errors="replace")
    c.need(not re.search(r"(?:SCRIPT ERROR:|ERROR:|FAIL:)", log), "Original process contains an error")
    matches = re.findall(re.escape(marker) + r": (\d+) checks / (\d+) failures", log)
    c.need(matches == [(str(count), "0")], "Missing or changed complete control population")
    result = json.loads((folder / report_name).read_bytes())
    c.need(result["checks"] == count and result["failures"] == 0
           and result["engine"] == ENGINE_REPORT_STRING and result["display_server"] == "headless",
           "Control receipt count, platform scope or engine differs")
    c.need(result["captures"] == [], "Headless fixture must not claim graphical captures")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--model-timing", action="store_true", help="Separate descriptive model microbenchmark")
    args = parser.parse_args()
    output = args.output.resolve()
    c.need(not output.exists(), "Use a new output directory to preserve every original attempt")
    output.mkdir(parents=True)
    target = c.platform()
    source, request = admit(args.expected_source, os.environ.get("GITHUB_ACTIONS") == "true")
    engine = args.godot.resolve(strict=True)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    c.need(version == c.VERSION, "Exact pinned Godot 4.7 is required")
    inputs = input_hashes()
    record = {"schema": "workbench-production-002-netgraph-model-qualification-v1",
              "scope": SCOPE, "started_utc": datetime.now(timezone.utc).isoformat(),
              "source": source, "source_status": c.git(c.ROOT, "status", "--porcelain").decode(),
              "inputs_sha256": inputs, "runner_sha256": c.digest(Path(__file__)),
              "platform": target, "engine": {"version": version, "sha256": c.digest(engine)},
              "request": request, "graphical": False, "native_runtime_loaded": False,
              "production_admission": False, "cases": [], "passed": False}
    # The Windows console executable delegates to its paired GUI executable.
    # Bind both files when that wrapper is selected; the workflow also retains
    # the independently verified official-archive ENGINE.json.
    if target == "windows":
        payloads = [engine.parent / name for name in
                    ("Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe")]
        record["engine"]["payload_sha256"] = {p.name: c.digest(p) for p in payloads}
    c.write_json(output / "registration.json", record)
    record["registration_sha256"] = c.digest(output / "registration.json")
    with tempfile.TemporaryDirectory(prefix="isolated NetGraph model ", dir=output) as temporary:
        stage = Path(temporary)
        for name in INPUTS:
            destination = stage / Path(name).relative_to("godot")
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(c.ROOT / name, destination)
        project = 'config_version=5\n[application]\nconfig/name="NetGraph isolated control fixture"\n'
        (stage / "project.godot").write_text(project, encoding="utf-8")
        record["fixture_project_sha256"] = hashlib.sha256(project.encode()).hexdigest()
        for case in CASES:
            name, script, _, _, _ = case
            folder = output / name
            folder.mkdir()
            argv = [str(engine), "--headless", "--path", str(stage), "--script", "res://tests/" + script,
                    "--", "--wb-evidence=" + str(folder)]
            process = {"argv": argv, "timeout_seconds": 60}
            with (folder / "process.log").open("wb") as log:
                try:
                    result = subprocess.run(argv, stdout=log, stderr=subprocess.STDOUT, timeout=60, check=False)
                    process.update(exit_code=result.returncode, timed_out=False)
                except subprocess.TimeoutExpired:
                    process.update(exit_code=None, timed_out=True)
            process["log_sha256"] = c.digest(folder / "process.log")
            row = {"name": name, "script": "godot/tests/" + script, "process": process, "passed": False}
            try:
                row["result"] = check_case(folder, case, target, process)
                row["passed"] = True
            except (ValueError, OSError, KeyError) as error:
                row["error"] = str(error)
            row["files_sha256"] = {p.name: c.digest(p) for p in sorted(folder.iterdir()) if p.is_file()}
            record["cases"].append(row)
            c.write_json(output / "qualification.json", record)
    record["inputs_after_sha256"] = input_hashes()
    record["engine_after_sha256"] = c.digest(engine)
    if target == "windows":
        record["engine_payloads_after_sha256"] = {p.name: c.digest(p) for p in payloads}
    record["passed"] = (all(row["passed"] for row in record["cases"])
                        and len(record["cases"]) == len(CASES)
                        and record["inputs_after_sha256"] == inputs
                        and record["engine_after_sha256"] == record["engine"]["sha256"])
    if target == "windows":
        record["passed"] = (record["passed"] and record["engine_payloads_after_sha256"]
                            == record["engine"]["payload_sha256"])
    c.write_json(output / "qualification.json", record)
    if record["passed"] and (request["model_timing"] if request else args.model_timing):
        process = subprocess.run([sys.executable, str(c.ROOT / "tools/wb_ergonomics/statistics_microbenchmark.py"),
                                  "--godot", str(engine), "--output", str(output / "model-microbenchmark")],
                                 check=False, timeout=240)
        record["model_microbenchmark_exit_code"] = process.returncode
        record["passed"] = process.returncode == 0
        c.write_json(output / "qualification.json", record)
    print(json.dumps({"passed": record["passed"], "scope": SCOPE, "source": source,
                      "checks": [row.get("result", {}).get("checks") for row in record["cases"]],
                      "output": str(output)}))
    return int(not record["passed"])


if __name__ == "__main__":
    raise SystemExit(main())
