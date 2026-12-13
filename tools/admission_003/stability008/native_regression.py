#!/usr/bin/env python3
"""Compile/run the unchanged native engine against mission 008 capacity controls.

The expected C1024 failure stays a failed native fixture in the record; the
campaign separately verifies that its historical boundary was reproduced.
No compiler, package, GPU or performance acceptance is inferred from this run.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import time


def sha256(path: Path) -> str:
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def git(repo: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(repo), *args], text=True).strip()


def read_rows(path: Path) -> list[dict]:
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            rows.append({"event": "invalid_output", "line": line})
    return rows


def execute(executable: Path, output: Path, capacity: int, workers: int,
            ticks: int, variant: int, fixture: str, timeout: int) -> tuple[dict, list[dict]]:
    name = f"{fixture}-c{capacity}-w{workers}-v{variant}-t{ticks}"
    stdout, stderr = output / f"{name}.jsonl", output / f"{name}.stderr.txt"
    command = [str(executable), str(capacity), str(workers), str(ticks), str(variant), fixture]
    start = time.monotonic()
    exit_code, timed_out = None, False
    with stdout.open("w", encoding="utf-8") as out, stderr.open("w", encoding="utf-8") as err:
        try:
            result = subprocess.run(command, stdout=out, stderr=err, timeout=timeout, check=False)
            exit_code = result.returncode
        except subprocess.TimeoutExpired:
            timed_out = True
    rows = read_rows(stdout)
    construction = next((r for r in rows if r.get("event") == "construction"), {})
    samples = [r for r in rows if r.get("event") == "tick"]
    final = rows[-1] if rows else {}
    expected_failure = capacity == 1024 and fixture == "owner-water"
    sequence_ok = [r.get("tick") for r in samples] == list(range(1, len(samples) + 1))
    construction_ok = (construction.get("capacity_applied") == capacity
                       and construction.get("workers_effective") == workers
                       and construction.get("gas_enabled") is True
                       and construction.get("gas_cadence") == 1)
    if expected_failure:
        witness_ok = (exit_code == 1 and final.get("event") == "failure"
                      and final.get("failed_tick_index") == 92
                      and final.get("last_completed_tick") == 91
                      and final.get("quarantined") is True
                      and final.get("last_tick_error") == "pressure gas compartment capacity exhausted"
                      and len(samples) == 91
                      and samples[-1].get("water_visible") == 173148294
                      and samples[-1].get("water_overfill") == 50738009
                      and samples[-1].get("water_ballistic") == 4030657)
    else:
        witness_ok = (exit_code == 0 and final.get("event") == "complete"
                      and final.get("completed_ticks") == ticks and len(samples) == ticks)
    record = {
        "name": name, "command": command, "process_exit_code": exit_code,
        "elapsed_seconds": time.monotonic() - start, "timeout": timed_out,
        "expected_historical_capacity_failure": expected_failure,
        "native_outcome": final.get("outcome", "INCOMPLETE"),
        "witness_verified": bool(witness_ok and sequence_ok and construction_ok and not timed_out),
        "construction": construction, "final": final,
        "completed_ticks": len(samples),
        "peak_live_completed": max((r["live"] for r in samples), default=0),
        "workers_observed_maximum": max((r["workers_observed"] for r in samples), default=0),
        "stdout": stdout.name, "stdout_sha256": sha256(stdout),
        "stderr": stderr.name, "stderr_sha256": sha256(stderr),
    }
    return record, samples


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--workers", default="1,4,6")
    parser.add_argument("--ticks", type=int, default=900)
    parser.add_argument("--ordinary-ticks", type=int, default=240)
    parser.add_argument("--reference-ticks", type=int, default=180)
    parser.add_argument("--timeout", type=int, default=1200)
    args = parser.parse_args()
    workers = [int(w) for w in args.workers.split(",")]
    if not workers or len(set(workers)) != len(workers) or any(w not in (1,4,6) for w in workers):
        parser.error("workers must be a unique subset of 1,4,6")
    if not 180 <= args.ticks <= 1800 or not 1 <= args.ordinary_ticks <= 1800 or not 92 <= args.reference_ticks <= args.ticks:
        parser.error("invalid completed-tick requirements")
    repo, output = args.repo.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    sources = [repo / "native/src" / f"{s}.cpp" for s in
               ("world", "material_rules", "scheduler_geometry", "settled_world_discovery")]
    sources.append(repo / "tools/admission_003/stability008/native_probe.cpp")
    inputs = sorted(set(sources + list((repo/"native/include").rglob("*.hpp"))
                        + list((repo/"native/include").rglob("*.h"))
                        + list((repo/"native/src").glob("*.inc"))
                        + list((repo/"native/src").glob("*.hpp"))))
    executable = output / ("native_probe.exe" if os.name == "nt" else "native_probe")
    command = [args.compiler, "-std=c++20", "-O2", "-DNDEBUG", "-pthread", "-I"+str(repo/"native/include"),
               *map(str, sources), "-o", str(executable)]
    report = {
        "schema": "cybersand.stability008.native-campaign.v1",
        "source_commit": git(repo,"rev-parse","HEAD"), "source_tree": git(repo,"rev-parse","HEAD^{tree}"),
        "platform": platform.platform(), "physical_owner_acceptance": False,
        "runtime_inputs": {str(p.relative_to(repo)):sha256(p) for p in inputs},
        "compile_command": command, "cases": [], "comparisons": [], "ok": False,
    }
    report_path = output / "native-report.json"
    write_json(report_path, report)
    with (output/"build.log").open("w", encoding="utf-8") as log:
        build = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=args.timeout, check=False)
    report["compile_exit_code"] = build.returncode
    write_json(report_path, report)
    if build.returncode != 0:
        return 2
    report["executable_sha256"] = sha256(executable)
    streams = {}
    for w in workers:
        for cap, ticks, variant, fixture in [(1024,180,2,"owner-water"),
                                           (2048,args.ticks,2,"owner-water"),
                                           (1024,args.ordinary_ticks,2,"ordinary-mixed")]:
            result, samples = execute(executable,output,cap,w,ticks,variant,fixture,args.timeout)
            report["cases"].append(result)
            streams[(cap,w,variant,fixture)] = samples
            write_json(report_path,report)
    # One literal gas/head operator control against its cached family successor.
    w = workers[0]
    result, samples = execute(executable,output,2048,w,args.reference_ticks,0,"owner-water",args.timeout)
    report["cases"].append(result)
    streams[(2048,w,0,"owner-water")] = samples
    baseline = streams[(2048,w,2,"owner-water")]
    def compare(label: str, a: list[dict], b: list[dict]) -> None:
        count = min(len(a),len(b))
        matches = count > 0 and all(a[i]["projection"] == b[i]["projection"] for i in range(count))
        report["comparisons"].append({"kind":label,"compared_ticks":count,"equal":matches})
    compare("literal_vs_cached",samples,baseline[:args.reference_ticks])
    for w in workers[1:]:
        compare(f"workers_{workers[0]}_vs_{w}",baseline,streams[(2048,w,2,"owner-water")])
    report["ok"] = all(c["witness_verified"] for c in report["cases"]) and all(c["equal"] for c in report["comparisons"])
    write_json(report_path,report)
    print(json.dumps({"ok":report["ok"],"report":str(report_path),"cases":len(report["cases"])}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
