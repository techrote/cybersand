#!/usr/bin/env python3
"""Measure bounded Acid service against an exact Linux native runtime.

The native probe uses real World ticks and native ownership receipts. Its bodies
have value poses, not Rapier RIDs. It isolates a distant noncontact Acid source;
the output is a component diagnostic, not an application FPS benchmark.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shlex
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", required=True, type=Path)
    parser.add_argument("--receipt", required=True, type=Path)
    parser.add_argument("--headers-root", required=True, type=Path,
                        help="Exact runtime source checkout/archive containing native/include.")
    parser.add_argument("--output", type=Path, default=ROOT / "build/acid-scan-profile")
    parser.add_argument("--compiler", default="g++")
    args = parser.parse_args()
    if sys.platform != "linux":
        parser.error("this runtime-linked development probe is Linux-only")
    runtime = args.runtime.resolve()
    receipt = json.loads(args.receipt.read_text())
    runtime_sha = digest(runtime)
    if receipt.get("runtime_sha256") != runtime_sha or receipt.get("returncode") != 0:
        raise ValueError("runtime bytes do not match a successful build receipt")
    headers = args.headers_root.resolve()
    checked: dict[str, str] = {}
    for name, expected in receipt.get("source_inputs_sha256", {}).items():
        if not name.startswith("native/include/"):
            continue
        actual = digest(headers / name)
        if actual != expected:
            raise ValueError(f"runtime/header ABI custody mismatch: {name}")
        checked[name] = actual
    if "native/include/cybersand/object_shard_coordinator.hpp" not in checked:
        raise ValueError("receipt does not identify the native coordinator header")
    source = ROOT / "native/tests/benchmark_object_shard_acid_scan.cpp"
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")
    output = args.output.resolve() / f"{stamp}-{runtime_sha[:12]}"
    (output / "runtime").mkdir(parents=True, exist_ok=False)
    copied = output / "runtime" / runtime.name
    shutil.copyfile(runtime, copied)
    shutil.copyfile(args.receipt, output / "native-build-receipt.json")
    shutil.copyfile(source, output / source.name)
    executable = output / "acid-scan-profile"
    compiler = shlex.split(args.compiler)
    command = [*compiler, "-std=c++20", "-O3", "-DNDEBUG", "-pthread", "-Wall", "-Wextra", "-Werror",
               "-I", str(headers / "native/include"), str(output / source.name),
               "-L", str(copied.parent), f"-l:{copied.name}", "-Wl,-rpath,$ORIGIN/runtime", "-o", str(executable)]
    result: dict[str, object] = {
        "schema": "objectshard-acid-scan-runtime-profile-v1", "status": "building",
        "source_commit": receipt.get("source_commit"), "runtime_sha256": runtime_sha,
        "build_receipt_sha256": digest(args.receipt), "probe_sha256": digest(source),
        "driver_sha256": digest(Path(__file__)), "checked_header_inputs": checked,
        "compiler": subprocess.run([*compiler, "--version"], text=True, capture_output=True,
                                   check=True, timeout=30).stdout.strip(),
        "platform": platform.platform(), "affinity": sorted(os.sched_getaffinity(0)),
        "compile_command": command, "run_directory": str(output), "scope": __doc__,
    }
    built = subprocess.run(command, text=True, capture_output=True, timeout=180)
    (output / "build.log").write_text(built.stdout + built.stderr)
    result["build_returncode"] = built.returncode
    if built.returncode:
        result["status"] = "build_failed"
    else:
        loaded = subprocess.run(["ldd", str(executable)], text=True, capture_output=True, timeout=30)
        (output / "loader.log").write_text(loaded.stdout + loaded.stderr)
        if loaded.returncode or str(copied) not in loaded.stdout:
            raise ValueError("loader did not resolve the copied exact native runtime")
        result["executable_sha256"] = digest(executable)
        measured = subprocess.run([str(executable)], text=True, capture_output=True, timeout=180)
        (output / "stdout.json").write_text(measured.stdout)
        (output / "stderr.log").write_text(measured.stderr)
        result["run_returncode"] = measured.returncode
        result["output_sha256"] = digest(output / "stdout.json")
        result["status"] = "execution_failed"
        if measured.returncode == 0:
            report = json.loads(measured.stdout)
            if report.get("failures") != 0 or {row.get("bodies") for row in report.get("cases", [])} != {0, 1, 6, 12}:
                raise ValueError("incomplete Acid component population profile")
            result["status"] = "measured"
            result["report"] = report
    (output / "summary.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "summary": str(output / "summary.json")}, sort_keys=True), flush=True)
    return 0 if result["status"] == "measured" else 1


if __name__ == "__main__":
    raise SystemExit(main())
