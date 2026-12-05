"""External process timeout and phase-bound oracles; expected failures retained."""
import argparse
import json
import os
import platform
import subprocess
import time
from pathlib import Path

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument("--timeout", type=float, default=5.0)
    parser.add_argument("--binary", type=Path, default=Path(__file__).parent / "target" / "release" / ("strict_witness.exe" if os.name == "nt" else "strict_witness"))
    args = parser.parse_args()
    if args.timeout < 4 or args.repeat < 1:
        parser.error("timeout must exceed the 3s setup gate; repeat positive")
    if not args.binary.is_file():
        parser.error("build strict_witness with cargo +1.98.0 build --release --locked")
    scenarios = []
    for n in (1, 2, 4, 8):
        scenarios += [("blocking", n, "timeout", ["ARMED_ALL_QUEUED"]),
                      ("cooperative", n, "pass", ["ARMED_ALL_QUEUED", "RETURNED"]),
                      ("cooperative-nested-producer", n, "pass", ["ARMED_ALL_QUEUED", "RETURNED"])]
    scenarios += [
        ("nested-ready", 2, "timeout", ["ARMED", "NESTED_ENTERED", "PRODUCER_SENT"]),
        ("nested-finite", 2, "pass", ["ARMED", "NESTED_ENTERED", "PRODUCER_SENT", "RETURNED"]),
        ("finite-lifo", 1000, "pass", ["ARMED", "NEWER_JOBS_BEFORE_TARGET=1000", "RETURNED"]),
        ("panic-handled", 1, "pass", ["ARMED", "PRODUCER_PANIC", "DISCONNECT_CAUGHT", "RETURNED"]),
        ("cross-pool", 2, "pass", ["ARMED", "A_WORK", "RETURNED"]),
        ("wrong-pool", 2, "timeout", ["ARMED"]),
        ("teardown", 1, "pass", ["ARMED", "POOL_DROPPED", "DETACHED_FINISHED_AFTER_DROP", "RETURNED"]),
        ("receiver-drop", 1, "pass", ["ARMED", "PAYLOAD_DROPPED_ONCE", "RETURNED"]),
    ]
    def decode(v):
        return v.decode("utf-8", "replace") if isinstance(v, bytes) else (v or "")
    records = []
    for repeat in range(args.repeat):
        for name, n, expected, markers in scenarios:
            started = time.monotonic()
            code = None
            try:
                proc = subprocess.run([str(args.binary.resolve()), name, str(n)], capture_output=True, timeout=args.timeout)
                code, out, err = proc.returncode, decode(proc.stdout), decode(proc.stderr)
                actual = "pass" if code == 0 else "error"
            except subprocess.TimeoutExpired as exc:
                actual, out, err = "timeout", decode(exc.stdout), decode(exc.stderr)
            lines = out.splitlines()
            oracle = actual == expected and lines == markers
            if name != "panic-handled":
                oracle = oracle and not err
            else:
                oracle = oracle and "intentional producer panic" in err and "the deferred BVH optimization task died" in err
            record = dict(case=name, parameter=n, repetition=repeat, expected=expected,
                          observed=actual, returncode=code, stdout=out, stderr=err,
                          elapsed_seconds=time.monotonic()-started, oracle_pass=oracle)
            records.append(record)
            print(json.dumps(record), flush=True)
    data = dict(scope="Pinned standalone Rayon, not application qualification", platform=platform.platform(),
                timeout_seconds=args.timeout, records=records)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(data, indent=2)+"\n", encoding="utf-8")
    return 0 if all(r["oracle_pass"] for r in records) else 1

if __name__ == "__main__":
    raise SystemExit(main())
