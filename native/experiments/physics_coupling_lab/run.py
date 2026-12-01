#!/usr/bin/env python3
"""Build/run isolated native coupling experiments and retain source-bound receipts.

No Godot/Rapier binaries are built, loaded, replaced or inferred by this runner.
Timing rows measure each lane's declared scope; they are not application frame time.
"""
from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
LAB = Path(__file__).resolve().parent
CORE = [ROOT / p for p in (
    "native/src/world.cpp", "native/src/material_rules.cpp",
    "native/src/scheduler_geometry.cpp", "native/src/settled_world_discovery.cpp",
    "native/src/render_snapshot.cpp",
)]
LANES = {
    "contract": LAB / "contract_main.cpp",
    "granular": LAB / "granular_solid_main.cpp",
    "fluids": LAB / "fluids/main.cpp",
    "reactive": LAB / "reactive/main.cpp",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def json_write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n")


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def core_inputs() -> list[Path]:
    return sorted(set(CORE + list((ROOT / "native/include").rglob("*.hpp")) +
                      list((ROOT / "native/src").glob("*.hpp")) +
                      list((ROOT / "native/src").glob("*.inc"))))


def lane_inputs(lane: str) -> list[Path]:
    source = LANES[lane]
    if lane == "contract":
        return [source, LAB / "contract.hpp"]
    if lane == "granular":
        return [source, LAB / "granular_solid.hpp"]
    return sorted(p for p in source.parent.rglob("*") if p.suffix in {".cpp", ".hpp"})


def inventory(paths: list[Path]) -> dict[str, str]:
    return {p.relative_to(ROOT).as_posix(): digest(p) for p in sorted(set(paths))}


def run_process(command: list[str], log: Path, timeout: float) -> dict:
    start = time.perf_counter()
    try:
        done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True,
                              timeout=timeout, check=False)
        stdout, stderr, code = done.stdout, done.stderr, done.returncode
        timed_out = False
    except subprocess.TimeoutExpired as error:
        stdout = error.stdout or b""
        stderr = error.stderr or b""
        if isinstance(stdout, bytes):
            stdout = stdout.decode(errors="replace")
        if isinstance(stderr, bytes):
            stderr = stderr.decode(errors="replace")
        code, timed_out = None, True
    log.write_text(stdout + ("\nSTDERR:\n" + stderr if stderr else ""))
    return {"command": command, "exit_code": code, "timed_out": timed_out,
            "elapsed_s": time.perf_counter() - start, "stdout": stdout,
            "stderr": stderr, "log_sha256": digest(log)}


def semantic_rows(rows: list[dict]) -> list[dict]:
    # Only declared timings are removed; fixture state/counters remain exact.
    def strip(value: object) -> object:
        if isinstance(value, dict):
            return {k: strip(v) for k, v in value.items()
                    if not (k.startswith("us_") or k.endswith("_us") or
                            k.startswith("ns_") or k.endswith("_ns") or
                            k in {"elapsed_s", "cpu_us", "timing"})}
        if isinstance(value, list):
            return [strip(v) for v in value]
        return value
    return [strip(row) for row in rows if row.get("type") not in {"benchmark", "timing"}]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lanes", nargs="+", choices=list(LANES), default=list(LANES))
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--build", type=Path, default=ROOT / "build/physics-coupling-lab")
    parser.add_argument("--cxx", default=os.environ.get("CXX", "g++"))
    parser.add_argument("--repeat", type=int, default=2)
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--sanitize", action="store_true")
    args = parser.parse_args()
    if not 1 <= args.repeat <= 10 or not 1 <= args.jobs <= 8:
        parser.error("repeat must be 1..10 and jobs 1..8")
    out = args.out.resolve()
    if out.exists() and any(out.iterdir()):
        parser.error("evidence directory must be empty; prior receipts are preserved")
    out.mkdir(parents=True, exist_ok=True)
    compiler = shutil.which(args.cxx)
    if compiler is None:
        parser.error("C++20 compiler not found")
    version = subprocess.check_output([compiler, "--version"], text=True)
    flags = ["-std=c++20", "-O2", "-g0", "-pthread", "-Wall", "-Wextra", "-Wpedantic",
             "-I" + str(ROOT / "native/include")]
    if args.sanitize:
        flags[1:3] = ["-O1", "-g", "-fno-omit-frame-pointer", "-fsanitize=address,undefined"]
    paths = core_inputs() + [Path(__file__).resolve()]
    for lane in args.lanes:
        if not LANES[lane].is_file():
            parser.error(f"missing lane source: {LANES[lane]}")
        paths.extend(lane_inputs(lane))
    before = inventory(paths)
    core_manifest = inventory(core_inputs())
    build_key = hashlib.sha256(json.dumps([compiler, version, flags, core_manifest], sort_keys=True).encode()).hexdigest()
    build = args.build.resolve() / build_key[:20]
    build.mkdir(parents=True, exist_ok=True)
    receipt = {
        "schema": "physics-coupling-lab-v1", "created_utc": datetime.now(timezone.utc).isoformat(),
        "source_head": git("rev-parse", "HEAD"), "source_branch": git("branch", "--show-current"),
        "source_inputs_sha256": before, "source_input_digest": hashlib.sha256(json.dumps(before, sort_keys=True).encode()).hexdigest(),
        "host": {"platform": platform.platform(), "machine": platform.machine(), "processor": platform.processor(),
                 "cpu_count": os.cpu_count()},
        "compiler": {"path": compiler, "version": version, "flags": flags},
        "scope": "native World plus isolated coupling laws; no rigid solver or rendered application in timings",
        "sanitizers": args.sanitize, "builds": [], "lanes": {}, "pass": False,
    }
    def compile_core(source: Path) -> tuple[Path, dict]:
        target = build / (source.stem + ".o")
        if target.exists():
            return target, {"source": source.relative_to(ROOT).as_posix(), "reused_exact_input_object": True,
                            "sha256": digest(target), "exit_code": 0}
        partial = target.with_suffix(".partial.o")
        command = [compiler, *flags, "-c", str(source), "-o", str(partial)]
        record = run_process(command, out / (source.stem + "-compile.log"), 600)
        record.pop("stdout")
        record.pop("stderr")
        if record["exit_code"] == 0:
            partial.replace(target)
            record["sha256"] = digest(target)
        return target, record
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        compiled = list(pool.map(compile_core, CORE))
    objects = [p for p, _ in compiled]
    receipt["builds"] = [r for _, r in compiled]
    if any(r["exit_code"] != 0 for _, r in compiled):
        json_write(out / "receipt.json", receipt)
        print("native compilation failed; see receipt and compile logs", file=sys.stderr)
        return 1
    passed = True
    for lane in args.lanes:
        target = build / lane
        command = [compiler, *flags, str(LANES[lane]), *map(str, objects), "-o", str(target)]
        record = run_process(command, out / (lane + "-link.log"), 600)
        record.pop("stdout")
        record.pop("stderr")
        lane_receipt = {"build": record, "runs": [], "same_host_semantics_equal": None}
        receipt["lanes"][lane] = lane_receipt
        if record["exit_code"] != 0:
            passed = False
            continue
        lane_receipt["binary_sha256"] = digest(target)
        expected = None
        for repeat in range(args.repeat):
            run = run_process([str(target)], out / f"{lane}-{repeat + 1}.log", 180)
            rows, unparsed = [], []
            for line in run.pop("stdout").splitlines():
                try:
                    row = json.loads(line)
                    if isinstance(row, dict):
                        rows.append(row)
                    else:
                        unparsed.append(line)
                except ValueError:
                    unparsed.append(line)
            run["rows"] = rows
            run["unparsed_stdout"] = unparsed
            lane_receipt["runs"].append(run)
            current = semantic_rows(rows)
            if expected is None:
                expected = current
                lane_receipt["same_host_semantics_equal"] = True if args.repeat > 1 else None
            elif current != expected:
                lane_receipt["same_host_semantics_equal"] = False
                passed = False
            if run["exit_code"] != 0 or not rows or unparsed or any(r.get("pass") is False for r in rows):
                passed = False
        print(f"{lane}: exit codes {[r['exit_code'] for r in lane_receipt['runs']]}, "
              f"same-host semantic repeat {lane_receipt['same_host_semantics_equal']}", flush=True)
        json_write(out / "receipt.json", receipt)
    receipt["source_inputs_unchanged"] = inventory(paths) == before
    receipt["pass"] = passed and receipt["source_inputs_unchanged"]
    json_write(out / "receipt.json", receipt)
    print(f"receipt: {out / 'receipt.json'}; pass={receipt['pass']}", flush=True)
    return 0 if receipt["pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
