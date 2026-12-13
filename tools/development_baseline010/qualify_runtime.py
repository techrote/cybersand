#!/usr/bin/env python3
"""Execute retained native and CLI controls on their real target OS.

This bounded development-baseline population preserves every original command,
original SWARM 180-second child deadlines and result markers. The added full
epoch population has an explicit 600-second development-run watchdog. It is not full SWARM re-admission.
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

import common as c


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    runtime, output = args.runtime.resolve(), args.output.resolve()
    receipt = c.verify_runtime(runtime)
    platform = "windows" if os.name == "nt" else "linux"
    c.require(receipt["platform"] == platform, "Native controls must execute on their target OS")
    c.require(not output.exists(), "Preserve previous native evidence")
    output.mkdir(parents=True)
    sys.path.insert(0, str(c.ROOT / "tools/swarm45"))
    original = c.module("baseline010_native_markers", c.ROOT / "tools/swarm45/native_checks.py")
    floor = None
    if platform == "linux":
        inspector = c.module("baseline010_original_linux_floor", c.ROOT / "tools/swarm45/linux_floor.py")
        floor = inspector.inspect([runtime / receipt["native_file"], runtime / receipt["cli_file"]], output)
    results = []

    def run(label: str, command: list[str], logical: str = "", timeout: int = 180) -> None:
        log = output / (label + ".log")
        began = time.monotonic()
        timed_out = False
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.Popen(command, cwd=c.ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                       start_new_session=os.name != "nt")
            try:
                process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                timed_out = True
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], stdout=stream, stderr=subprocess.STDOUT, timeout=30)
                else:
                    os.killpg(process.pid, signal.SIGKILL)
                process.wait(timeout=30)
        text = log.read_text(encoding="utf-8", errors="replace")
        if logical == "test_epoch_clear_certificate":
            families = re.findall(r"^EPOCH_CERTIFICATE ([a-z_]+) stream=[0-9]+ content=[0-9]+ physical=[0-9]+$", text, re.MULTILINE)
            valid = families == ["quiet", "flora", "freemass", "pressure", "wave", "serial", "pressure_bulk", "pressure_bulk_inertia"] and \
                len(re.findall(r"^EPOCH_CERTIFICATE PASS checks=[1-9][0-9]*$", text, re.MULTILINE)) == 1
        elif logical == "test_object_shard_coordinator":
            valid = len(re.findall(r"^ObjectShard coordinator: [1-9][0-9]* checks, 0 failures$", text, re.MULTILINE)) == 1
        elif logical == "test_object_shard_native_contact":
            valid = len(re.findall(r"^ObjectShard native contact: [1-9][0-9]* checks, 0 failures; case0291 entry .+$", text, re.MULTILINE)) == 1
        elif logical == "test_m5_native_world_owner":
            rows = [json.loads(line) for line in text.splitlines() if line.startswith('{"case":"renaissance-native-owner-total"')]
            valid = len(rows) == 1 and rows[0].get("status") == "PASS" and rows[0].get("checks", 0) > 0
        elif logical in ("test_m5_native_contact_science", "test_m5_native_chain_axes_science"):
            key, count, oracle = ("definitive004-independent-unilateral-contact-science-v1", 51840,
                                  "exhaustive_contiguous_active_sets_not_PAVA") if logical == "test_m5_native_contact_science" else (
                                  "definitive004-oblique-chain-science-v1", 38881,
                                  "exhaustive_active_subsets_dense_pivoted_jacobian")
            rows = [json.loads(line) for line in text.splitlines() if line.startswith('{"case":"' + key + '"')]
            valid = len(rows) == 1 and rows[0].get("status") == "PASS" and rows[0].get("cases") == count and \
                rows[0].get("oracle") == oracle and rows[0].get("checks", 0) >= count
        elif logical == "test_support_wake_graph":
            valid = len(re.findall(r"^M5_SUPPORT_WAKE_GRAPH [1-9][0-9]* checks PASS$", text, re.MULTILINE)) == 1
        else:
            valid = original.marker_valid(logical, text) if logical else True
        if label == "v1-v2-request":
            valid = bool(re.search(r"Ran [1-9][0-9]* tests? in", text) and re.search(r"^OK$", text, re.MULTILINE)
                         and "skipped" not in text.lower())
        results.append({"name": label, "command": command, "returncode": process.returncode,
                        "timed_out": timed_out, "deadline_seconds": timeout,
                        "elapsed_seconds": time.monotonic() - began, "log_sha256": c.sha(log),
                        "passed": process.returncode == 0 and not timed_out and valid})
        c.write(output / "results.json", results)

    for logical, name in receipt["tests"].items():
        binary = runtime / name
        if platform == "linux":
            binary.chmod(binary.stat().st_mode | 0o111)
        deadline = 1200 if logical == "test_m5_native_world_owner" else 600 if logical == "test_epoch_clear_certificate" else 180
        run(logical, [str(binary)], logical, deadline)
    cli = runtime / receipt["cli_file"]
    if platform == "linux":
        cli.chmod(cli.stat().st_mode | 0o111)
    run("v1-v2-request", [sys.executable, "native/experiments/gentek_swarm/test_reciprocal_io.py", "--binary", str(cli), "-v"])
    run("v3-request", [sys.executable, "tools/swarm005/test_v3_request.py", "--exe", str(cli), "--output", str(output / "v3")])
    run("v4-request", [sys.executable, "tools/swarm006/test_v4_request.py", "--exe", str(cli), "--output", str(output / "v4"), "--source", receipt["source_commit"]])
    c.verify_runtime(runtime)
    passed = len(results) == len(receipt["tests"]) + 3 and all(row["passed"] for row in results)
    report = {"schema": "cybersand-development-baseline010-native-controls-v1", "status": "PASS" if passed else "FAIL",
              "platform": platform, "producer_source": receipt["source_commit"], "consumer_source": c.source()["source_commit"],
              "build_context": receipt["build_context"], "native_sha256": receipt["native_sha256"],
              "cli_sha256": receipt["cli_sha256"], "runtime_manifest_sha256": c.sha(runtime / c.NAME),
              "actual_target_os_execution": True, "sanitizers": [], "linux_runtime_floor": floor,
              "full_scientific_programme_qualification": False,
              "results": results}
    c.write(output / "NATIVE-CONTROLS.json", report)
    print(json.dumps({"status": report["status"], "platform": platform, "cases": len(results)}))
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
