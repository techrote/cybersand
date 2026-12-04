#!/usr/bin/env python3
"""Exact shared SHA-256 increment; standalone native / Node WASM, not World parity."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
HEADER = ROOT / "native/include/cybersand/sha256.hpp"
FIXTURE = Path(__file__).with_name("convergence_sha256_probe.cpp")
LENGTHS = (0, 1, 2, 7, 31, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129,
           255, 1024, 65537, 1000000)


def run(args):
    return subprocess.run([str(x) for x in args], cwd=ROOT, text=True,
                          capture_output=True, check=True, timeout=180)


def expected():
    rows = []
    for n in LENGTHS:
        for pattern in range(3):
            data = (bytes(n) if pattern == 0 else b"a" * n if pattern == 1 else
                    bytes((i * 73 + (i >> 3) * 19 + 41) & 255 for i in range(n)))
            rows.append(f"{n},{pattern},{hashlib.sha256(data).hexdigest()}")
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", choices=("native", "compat", "threaded"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = {"scope": __doc__, "profile": args.profile, "status": "FAIL",
              "header_sha256": hashlib.sha256(HEADER.read_bytes()).hexdigest(),
              "fixture_sha256": hashlib.sha256(FIXTURE.read_bytes()).hexdigest(),
              "source": run(["git", "rev-parse", "HEAD"]).stdout.strip(),
              "tree": run(["git", "rev-parse", "HEAD^{tree}"]).stdout.strip(),
              "specimens": []}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    try:
        oracle = expected()
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            for target in ("native",) if args.profile == "native" else ("native", args.profile):
                compiler = os.environ.get("CXX", "g++") if target == "native" else "em++"
                output = base / ("probe" if target == "native" else "probe.js")
                flags = [] if target == "native" else ["-sENVIRONMENT=node", "-sEXIT_RUNTIME=1"]
                if target == "threaded":
                    flags += ["-pthread", "-sPTHREAD_POOL_SIZE=1"]
                command = [compiler, "-std=c++20", "-O2", "-I", ROOT / "native/include",
                           *flags, FIXTURE, "-o", output]
                version = run([compiler, "--version"]).stdout.splitlines()[0]
                run(command)
                executable = [output] if target == "native" else ["node", output]
                result = run(executable)
                record = {"target": target, "compiler": version,
                          "compile_command": [str(x) for x in command],
                          "run_command": [str(x) for x in executable],
                          "runtime": "native" if target == "native" else run(["node", "--version"]).stdout.strip(),
                          "binary_sha256": hashlib.sha256(output.read_bytes()).hexdigest(),
                          "wasm_sha256": None if target == "native" else hashlib.sha256(output.with_suffix(".wasm").read_bytes()).hexdigest(),
                          "stderr": result.stderr, "rows": result.stdout.splitlines()}
                report["specimens"].append(record)
                if record["rows"] != oracle:
                    raise ValueError(f"{target}: independent hashlib oracle mismatch")
                if target != "native" and "hardware_accelerated=0" not in result.stderr:
                    raise ValueError(f"{target}: portable path not witnessed")
        report["status"] = "PASS"
    except (subprocess.SubprocessError, OSError, ValueError) as exc:
        report["error"] = str(exc)
        if isinstance(exc, subprocess.CalledProcessError):
            report["stdout"] = exc.stdout
            report["stderr"] = exc.stderr
        raise
    finally:
        args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"{args.profile}: 60 independent digest vectors passed")


if __name__ == "__main__":
    main()
