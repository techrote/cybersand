#!/usr/bin/env python3
"""Validate the bounded Windows worker-poll campaign and retain exact identities."""
from __future__ import annotations

import argparse
from collections import defaultdict
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import statistics
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE_PATHS = (
    "godot/native_extension/worker_poll_wait.hpp",
    "native/tests/test_worker_poll_wait.cpp",
    "native/bench/worker_poll_wait.cpp",
    "tools/ci/validate_worker_poll_evidence.py",
    ".github/workflows/production-convergence.yml",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def read_rows(path):
    path = Path(path)
    require(path.stat().st_size <= 1024 * 1024, "Unbounded poll evidence")
    rows = [json.loads(line) for line in path.read_text(encoding="utf-8-sig").splitlines() if line.strip()]
    require(all(isinstance(row, dict) for row in rows), "Poll evidence must contain JSON objects")
    return rows


def finite_number(value):
    return type(value) in (int, float) and math.isfinite(value)


def validate_timing(row):
    for key in ("wall_nanoseconds", "process_cpu_ticks_before", "process_cpu_ticks_after", "cpu_ticks_per_second"):
        require(type(row.get(key)) is int and row[key] >= 0, "Invalid raw CPU/wall counter: " + key)
    require(row["wall_nanoseconds"] > 0 and row["cpu_ticks_per_second"] == 10_000_000,
            "Expected Windows GetProcessTimes 100 ns ticks and positive wall duration")
    ticks = row["process_cpu_ticks_after"] - row["process_cpu_ticks_before"]
    require(ticks >= 0, "Process CPU counter moved backwards")
    seconds = row["wall_nanoseconds"] / 1e9
    cpu = ticks / row["cpu_ticks_per_second"]
    expected = {"seconds": seconds, "process_cpu_seconds": cpu, "cpu_percent_of_core": 100 * cpu / seconds}
    for key, value in expected.items():
        require(finite_number(row.get(key)) and math.isclose(row[key], value, rel_tol=1e-7, abs_tol=1e-6),
                "Derived timing differs from the retained raw counters: " + key)
    require(type(row.get("high_resolution_timer_available")) is bool,
            "Actual Windows high-resolution timer availability was not observed")


def validate_rows(cpu, churn):
    expected_order = [
        (arm, usec, work)
        for repeat in range(3) for usec in (100, 250) for work in (0, 1000)
        for arm in (("precise", "sleep") if repeat % 2 else ("sleep", "precise"))
    ]
    require(len(cpu) == 24 and [(row.get("mode"), row.get("poll_usec"), row.get("synthetic_work_usec"))
                               for row in cpu] == expected_order,
            "Expected all 24 alternating sleep/precise CPU observations exactly once in campaign order")
    groups = defaultdict(list)
    for row in cpu:
        validate_timing(row)
        require(type(row["poll_usec"]) is int and type(row["synthetic_work_usec"]) is int,
                "Polling and synthetic work durations must be integer microseconds")
        require(row["seconds"] >= 5 and type(row.get("wakeups")) is int and row["wakeups"] > 0,
                "Incomplete five-second polling observation")
        for key, expected in (("wakeups_per_second", row["wakeups"] / row["seconds"]),
                              ("mean_iteration_usec", row["seconds"] * 1e6 / row["wakeups"])):
            require(finite_number(row.get(key)) and math.isclose(row[key], expected, rel_tol=1e-7, abs_tol=0.0006),
                    "Wakeup summary differs from raw counts: " + key)
        groups[(row["mode"], row["poll_usec"], row["synthetic_work_usec"])].append(row)
    require(len(churn) == 1, "Expected exactly one worker-lifetime observation")
    lifetime = churn[0]
    validate_timing(lifetime)
    require(lifetime.get("mode") == "churn" and type(lifetime.get("lifetimes")) is int
            and lifetime["lifetimes"] == 2000, "Incomplete 2,000-lifetime campaign")
    require(all(type(lifetime.get(key)) is int and lifetime[key] > 0
                for key in ("handles_before", "handles_after"))
            and lifetime["handles_after"] <= lifetime["handles_before"]
            and lifetime.get("handle_check_passed") is True, "Worker lifetime handles increased or were not measured")
    summary = [{"mode": mode, "poll_usec": usec, "synthetic_work_usec": work,
                "observations": len(rows),
                "median_cpu_percent_of_core": statistics.median(row["cpu_percent_of_core"] for row in rows),
                "median_wakeups_per_second": statistics.median(row["wakeups_per_second"] for row in rows)}
               for (mode, usec, work), rows in sorted(groups.items())]
    return {"cpu_observations": len(cpu), "lifetime_observations": 1,
            "high_resolution_path_qualified": all(row["high_resolution_timer_available"] for row in [*cpu, lifetime]),
            "handles_before": lifetime["handles_before"], "handles_after": lifetime["handles_after"],
            "groups": summary}


def pe_identity(path):
    path = Path(path)
    with path.open("rb") as handle:
        header = handle.read(64)
        require(len(header) == 64 and header[:2] == b"MZ", "Expected a Windows probe executable")
        handle.seek(struct.unpack_from("<I", header, 60)[0])
        require(handle.read(6) == b"PE\0\0\x64\x86", "Expected an x86_64 PE probe executable")
    return {"sha256": digest(path), "size": path.stat().st_size}


def source_identity(source):
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "Expected exact source commit")
    def git(*args):
        return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=60)
    require(git("rev-parse", "HEAD").decode().strip() == source, "Poll campaign checkout differs from its source")
    ledger = {}
    for relative in SOURCE_PATHS:
        raw = git("show", source + ":" + relative)
        require((ROOT / relative).read_bytes().replace(b"\r\n", b"\n") == raw,
                "Poll campaign source changed: " + relative)
        ledger[relative] = hashlib.sha256(raw).hexdigest()
    return {"commit": source, "tree": git("rev-parse", "HEAD^{tree}").decode().strip(), "inputs_sha256": ledger}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    args = parser.parse_args()
    require(sys.platform == "win32", "Windows qualification receipt requires actual Windows execution")
    directory = args.directory.resolve()
    summary = validate_rows(read_rows(directory / "poll-cpu.jsonl"), read_rows(directory / "poll-churn.jsonl"))
    output = (directory / "poll-test.log").read_text(encoding="utf-8-sig")
    require(len(re.findall(r"(?m)^WORKER_POLL_PLATFORM checks=6 failures=0 lifetimes=2000\s*$", output)) == 1,
            "Actual Windows helper assertions are incomplete")
    files = ("poll-cpu.jsonl", "poll-churn.jsonl", "poll-test.log")
    toolchain = directory / "worker-poll-toolchain.txt"
    report = {
        "schema": "worker-poll-windows-qualification-v1",
        "status": "passed" if summary["high_resolution_path_qualified"] else "timer-unavailable",
        "source": source_identity(args.source_sha),
        "execution": {"platform": platform.platform(), "python": platform.python_version(),
                      "processor": platform.processor(), "logical_cpus": os.cpu_count(),
                      "workflow_run": os.environ.get("GITHUB_RUN_ID"),
                      "workflow_attempt": os.environ.get("GITHUB_RUN_ATTEMPT")},
        "binaries": {name: pe_identity(directory / name) for name in ("worker_poll_test.exe", "worker_poll_probe.exe")},
        "raw_logs_sha256": {name: digest(directory / name) for name in files},
        "compiler": {"available": toolchain.is_file(), "sha256": digest(toolchain) if toolchain.is_file() else None},
        "observations": summary,
        "scope": "Actual Windows helper and synthetic CPU/lifetime probes; no graphical application or physical owner acceptance.",
    }
    (directory / "worker-poll-receipt.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], **summary}, sort_keys=True))
    return int(not summary["high_resolution_path_qualified"])


if __name__ == "__main__":
    raise SystemExit(main())
