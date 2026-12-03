#!/usr/bin/env python3
"""Run focused qualification and preserve every failure and original log."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

BASE = ["test_wave_flow", "test_wave_spill", "test_wave_body_boundary",
        "test_persistent_area_continuation", "test_persistent_area_residency_lifetime",
        "test_stage3b_sparse_activity_deadline"]
BUILD_MODES = ("release", "normal", "verify", "fallback", "asan", "tsan", "tsan-verify")


def commands(directory):
    rows = [(name, [str(directory / name)]) for name in BASE]
    for workers in (1, 4, 12):
        rows.append((f"empty-{workers}", [str(directory / "test_wave_empty_derived"), str(workers)]))
        rows.append((f"limits-{workers}", [str(directory / "test_wave_mask_extremes"), "120", str(workers)]))
        for mode in ("dense", "sparse", "small", "none"):
            rows.append((f"epoch-{mode}-{workers}", [str(directory / "test_epoch_wrap"), "800", str(workers), mode]))
    return rows


def timeout_seconds(label, mode):
    # The original full-law TSan spill fixture exceeded 600s on hosted Linux.
    # Its ASan runtime was 378s; other TSan fixtures took about twice ASan.
    # Extend only this unchanged fixture, keeping every other limit intact.
    return 1200 if label == "test_wave_spill" and mode in ("tsan", "tsan-verify") else 600


def print_log_tail(log, label):
    if not log.exists():
        return
    limit = 65536
    size = log.stat().st_size
    with log.open("rb") as stream:
        stream.seek(max(0, size - limit))
        output = stream.read().decode("utf-8", errors="replace")
    qualifier = f"last {limit} bytes of {size}" if size > limit else "complete"
    print(f"--- {label} log ({qualifier}; original retained in artifact) ---", flush=True)
    print(output, end="" if output.endswith("\n") else "\n", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--only", nargs="+", choices=[label for label, _ in commands(Path("."))],
                        help="Run only the named unchanged fixtures, in their original order.")
    args = parser.parse_args()
    directory = args.directory.resolve()
    build = json.loads((directory / "build.json").read_text(encoding="utf-8"))
    mode = build.get("mode")
    if mode not in BUILD_MODES:
        raise ValueError("missing or unknown source-bound build mode: " + str(mode))
    args.out.mkdir(parents=True, exist_ok=True)
    selected = set(args.only) if args.only else None
    records = []
    for label, command in commands(directory):
        if selected is not None and label not in selected:
            continue
        log = args.out / (label + ".log")
        timeout = timeout_seconds(label, mode)
        row = {"label": label, "command": command, "returncode": None, "error": None,
               "timeout_seconds": timeout}
        try:
            with log.open("w", encoding="utf-8") as stream:
                result = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT,
                                        timeout=timeout)
            row["returncode"] = result.returncode
        except (OSError, subprocess.TimeoutExpired) as error:
            row["error"] = str(error)
        row["passed"] = row["returncode"] == 0 and row["error"] is None
        row["log_sha256"] = hashlib.sha256(log.read_bytes()).hexdigest() if log.exists() else None
        records.append(row)
        (args.out / "summary.json").write_text(
            json.dumps({"complete": False, "mode": mode, "results": records}, indent=2) + "\n",
            encoding="utf-8")
        print(json.dumps(row), flush=True)
        if label == "test_wave_spill" or not row["passed"]:
            print_log_tail(log, label)
    passed = bool(records) and all(row["passed"] for row in records)
    (args.out / "summary.json").write_text(
        json.dumps({"complete": True, "passed": passed, "mode": mode, "results": records}, indent=2) + "\n",
        encoding="utf-8")
    return int(not passed)


if __name__ == "__main__":
    raise SystemExit(main())
