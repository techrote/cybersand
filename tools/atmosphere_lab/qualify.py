"""Execute staged Godot atmosphere fixtures and retain source-bound receipts."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import platform
import subprocess
import time

from stage import fresh_directory, sha, stage, write_json

EXPECTED_VERSION = "4.7.stable.official.5b4e0cb0f"
DEFAULT_SUITES = {
    "test_air_query", "test_clouds", "test_composition_edges", "test_evaluator",
    "test_performance", "test_plumes", "test_source_bridge", "test_traversal",
    "test_velocity_grid", "test_wind", "test_world",
}


def strict_json(text: str):
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise ValueError(f"Duplicate JSON key: {key}")
            result[key] = value
        return result
    result = json.loads(text, object_pairs_hook=pairs)
    # Also catches NaN/Infinity and overflowing exponents in nested receipts.
    json.dumps(result, allow_nan=False)
    return result


def marker_json(log: str, marker: str):
    lines = [line[len(marker):] for line in log.splitlines() if line.startswith(marker)]
    if len(lines) != 1:
        raise ValueError(f"Expected one {marker} summary, observed {len(lines)}")
    return strict_json(lines[0])


def validate_summary(summary, expected_suite: str) -> None:
    if not isinstance(summary, dict):
        raise ValueError("Test summary must be an object")
    if summary.get("suite") != expected_suite:
        raise ValueError(f"Expected suite {expected_suite!r}; observed {summary.get('suite')!r}")
    if type(summary.get("checks")) is not int or summary["checks"] < 1:
        raise ValueError("Test check count must be a positive integer, not a boolean")
    if type(summary.get("passed")) is not bool:
        raise ValueError("Test summary requires a boolean passed value")
    if not isinstance(summary.get("failures"), list) or not all(isinstance(x, str) for x in summary["failures"]):
        raise ValueError("Test failures must be a list of strings")


def decoded(value) -> str:
    return value.decode("utf-8", errors="replace") if isinstance(value, bytes) else value or ""


def run_case(engine: Path, project: Path, script: Path, output: Path,
             timeout: int, ticks: int) -> dict:
    cmd = [str(engine), "--headless", "--path", str(project), "--script",
           "res://" + script.relative_to(project).as_posix(), "--", f"--long-ticks={ticks}"]
    started = time.monotonic()
    timed_out, execution_error = False, ""
    try:
        result = subprocess.run(cmd, text=True, encoding="utf-8", errors="replace",
                                capture_output=True, timeout=timeout,
                                env={**os.environ, "GODOT_SILENCE_ROOT_WARNING": "1"})
        log, code = result.stdout + result.stderr, result.returncode
    except subprocess.TimeoutExpired as error:
        log = decoded(error.stdout) + decoded(error.stderr) + "\nTIMEOUT\n"
        code, timed_out = None, True
    except OSError as error:
        execution_error = str(error)
        log, code = "EXECUTION ERROR: " + execution_error + "\n", None
    log_path = output / (script.stem + ".log")
    log_path.write_text(log, encoding="utf-8")
    summary, parse_error = None, ""
    try:
        summary = marker_json(log, "ATMOSPHERE_TEST:")
        validate_summary(summary, script.stem.removeprefix("test_"))
    except (ValueError, TypeError) as error:
        parse_error = str(error)
    passed = (code == 0 and not timed_out and not execution_error and not parse_error
              and summary["passed"] is True and not summary["failures"] and "ERROR:" not in log)
    return {"name": script.stem, "passed": bool(passed), "command": cmd,
            "returncode": code, "timed_out": timed_out, "timeout_seconds": timeout,
            "elapsed_seconds": time.monotonic() - started, "summary": summary,
            "parse_error": parse_error, "execution_error": execution_error,
            "requested_long_ticks": ticks, "log_sha256": sha(log_path)}


def positive_integer(value: str) -> int:
    result = int(value)
    if result < 1:
        raise argparse.ArgumentTypeError("value must be positive")
    return result


def long_ticks(value: str) -> int:
    result = int(value)
    if not 300 <= result <= 180000:
        raise argparse.ArgumentTypeError("long-run ticks must be in [300, 180000]")
    return result


def runtime_identity(engine: Path) -> dict:
    version = subprocess.check_output([str(engine), "--version"], text=True,
                                      encoding="utf-8", timeout=30).strip()
    if version != EXPECTED_VERSION:
        raise ValueError(f"Required {EXPECTED_VERSION}; observed {version}")
    return {"version": version, "path": str(engine), "sha256": sha(engine)}


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--timeout", type=positive_integer, default=600)
    parser.add_argument("--long-ticks", type=long_ticks, default=18000)
    parser.add_argument("--suite", action="append")
    args = parser.parse_args(argv)
    if args.suite and len(args.suite) != len(set(args.suite)):
        parser.error("suite selectors must be unique")
    try:
        output = fresh_directory(args.output)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    engine = args.godot.resolve()
    try:
        identity = runtime_identity(engine)
        manifest = stage(output / "project")
        manifest.update(engine=identity,
                        platform={"system": platform.system(), "release": platform.release(),
                                  "machine": platform.machine(), "cpu_count": os.cpu_count()},
                        utc_time=time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                        scope="Native-independent atmosphere laboratory; no flight, cellular or physical display acceptance")
        scripts = sorted((output / "project/tests/atmosphere_lab").glob("test_*.gd"))
        available = {script.stem for script in scripts}
        required = set(args.suite) if args.suite else DEFAULT_SUITES
        if not required <= available:
            raise ValueError("Missing required suites: " + ", ".join(sorted(required - available)))
        if args.suite:
            scripts = [script for script in scripts if script.stem in required]
        manifest.update(requested_suites=[script.stem for script in scripts],
                        full_suite_run=args.suite is None, requested_long_ticks=args.long_ticks)
        write_json(output / "manifest.json", manifest)
        records = []
        for script in scripts:
            record = run_case(engine, output / "project", script, output, args.timeout, args.long_ticks)
            records.append(record)
            write_json(output / "results.json", records)
            print(json.dumps({"suite": script.stem, "passed": record["passed"],
                              "seconds": round(record["elapsed_seconds"], 3),
                              "parse_error": record["parse_error"]}), flush=True)
        receipt = {"schema": "atmosphere-lab-qualification-v1", "passed": all(r["passed"] for r in records),
                   "suite_count": len(records), "full_suite_run": args.suite is None,
                   "checks": sum(r["summary"]["checks"] for r in records if not r["parse_error"]),
                   "source_commit": manifest["source_commit"], "source_dirty": manifest["source_dirty"],
                   "manifest_sha256": sha(output / "manifest.json"),
                   "results_sha256": sha(output / "results.json"), "physical_owner_acceptance": False}
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        receipt = {"schema": "atmosphere-lab-qualification-v1", "passed": False,
                   "setup_error": str(error), "physical_owner_acceptance": False}
    write_json(output / "receipt.json", receipt)
    print(json.dumps(receipt), flush=True)
    return 0 if receipt["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
