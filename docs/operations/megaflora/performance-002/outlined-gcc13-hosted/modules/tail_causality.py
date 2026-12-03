"""Bounded source-bound ordinary-tail experiment; never an admission replacement."""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import signal
import statistics
import subprocess
import sys
import tarfile
import time

FROZEN = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
SOURCES = {
    "legacy": "2e8d81dd9510657e537e52a6e9e493e9576bf89c",
    "selected": FROZEN,
    "outlined": "fd79cd34e85d243d6f8a74206ed54ef21a0695d5",
    "miss_outlined": "6a1bc90879eeeb3e7f29f0c3b33af857f622c1b3",
}
ROLES = tuple(SOURCES)
SOURCE_FILES = ("world.cpp", "material_rules.cpp", "scheduler_geometry.cpp", "settled_world_discovery.cpp")
APPARATUS = "native/bench/material_renaissance.cpp"
ACTIVE_OUTPUT: Path | None = None

if not __debug__:
    raise RuntimeError("This observer must execute with assertions enabled")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def utc() -> str:
    return datetime.now(timezone.utc).isoformat()


def output_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True).strip()


def execute(command: list[str], output: Path, name: str, timeout: float, context: dict) -> tuple[bytes, bytes]:
    receipt = dict(context, command=command, started_utc=utc(), status="running",
                   returncode=None, watchdog_seconds=timeout, natural_exit=False)
    receipt_path = output / (name + "-process.json")
    output_json(receipt_path, receipt)
    started = time.monotonic()
    stdout_path = output / (name + ".stdout")
    stderr_path = output / (name + ".stderr")
    failure = None
    try:
        with stdout_path.open("wb") as out, stderr_path.open("wb") as err:
            child = subprocess.Popen(command, stdout=out, stderr=err, start_new_session=True)
            try:
                code = child.wait(timeout=timeout)
                receipt.update(returncode=code, natural_exit=code >= 0,
                               status="natural_exit" if code >= 0 else "terminated_by_signal",
                               termination_signal=-code if code < 0 else None)
            except subprocess.TimeoutExpired:
                receipt["status"] = "timed_out"
                os.killpg(child.pid, signal.SIGTERM)
                try:
                    child.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    os.killpg(child.pid, signal.SIGKILL)
                    child.wait(timeout=10)
                # The compiler driver exiting does not prove its descendants exited.
                try:
                    os.killpg(child.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                receipt["returncode"] = child.returncode
                failure = TimeoutError(name + " exceeded its observer watchdog")
    except BaseException as error:
        receipt.update(status="launch_or_cleanup_failed", error=repr(error))
        failure = error
    finally:
        receipt.update(completed_utc=utc(), wall_seconds=time.monotonic() - started)
        for stream, path in (("stdout", stdout_path), ("stderr", stderr_path)):
            if path.exists():
                receipt[stream] = {"bytes": path.stat().st_size, "sha256": sha(path.read_bytes())}
        output_json(receipt_path, receipt)
    if failure is not None:
        raise failure
    if receipt["returncode"] != 0:
        raise RuntimeError(name + " ended with " + receipt["status"] + ": " + str(receipt["returncode"]))
    return stdout_path.read_bytes(), stderr_path.read_bytes()


def custody_controls(output: Path) -> None:
    """Meaningful observer controls, separate from all native measurements."""
    output.mkdir()
    cases = (
        ("normal", 'print("original output", flush=True)', 10, "natural_exit", 0),
        ("nonzero", 'import sys; print("original output", flush=True); sys.exit(7)', 10, "natural_exit", 7),
        ("signal", 'import os, signal; print("original output", flush=True); os.kill(os.getpid(), signal.SIGTERM)', 10, "terminated_by_signal", -15),
        ("timeout", 'import time; print("original output", flush=True); time.sleep(30)', 1, "timed_out", None),
    )
    for name, code, budget, status, returncode in cases:
        try:
            execute([sys.executable, "-c", code], output, name, budget, {"kind": "observer-negative-control"})
        except (RuntimeError, TimeoutError):
            assert name != "normal"
        else:
            assert name == "normal"
        receipt = json.loads((output / (name + "-process.json")).read_text())
        assert receipt["status"] == status
        assert receipt["natural_exit"] == (status == "natural_exit")
        if returncode is not None:
            assert receipt["returncode"] == returncode
        assert (output / (name + ".stdout")).read_text().strip() == "original output"
    output_json(output / "summary.json", {"controls": 4, "passed": True, "native_timing_claim": False})


def order(repeat: int) -> tuple[str, ...]:
    offset = repeat % len(ROLES)
    rotated = ROLES[offset:] + ROLES[:offset]
    return rotated if repeat < len(ROLES) else rotated[::-1]


def validate_observation(row: dict, requested_side: int) -> None:
    assert requested_side in (512, 1024)
    assert row["scene"] == "active_liquids" and row["side"] == requested_side
    assert row["workers"] == row["observed_workers"] == 4
    assert row["seed"] == 807 and row["warmup_ticks"] == row["first_tick"] == 32
    assert row["last_tick"] == 160 and row["semantic_ticks"] == 128
    assert row["living_cells"] == row["nano_cells"] == 0
    values = row["tick_ms"]
    assert len(values) == 128 and all(math.isfinite(x) and x >= 0 for x in values)
    assert math.isclose(sum(values), row["elapsed_ms"], rel_tol=1e-9, abs_tol=1e-9)
    assert math.isclose(row["ticks_per_second"], 128000 / sum(values), rel_tol=1e-9)
    for key, q in (("median_tick_ms", .5), ("p95_tick_ms", .95), ("p99_tick_ms", .99)):
        assert math.isclose(row[key], sorted(values)[math.ceil(q * len(values)) - 1], rel_tol=1e-9)
    assert math.isclose(row["maximum_tick_ms"], max(values), rel_tol=1e-9)
    assert all(isinstance(row[key], str) and re.fullmatch(r"[0-9a-f]{64}", row[key])
               for key in ("setup_tuple_digest", "final_tuple_digest"))


def reduce_observations(rows: list[dict]) -> dict:
    assert len(rows) == 64
    assert {(row["role"], row["side"], row["repeat"]) for row in rows} == {
        (role, side, repeat) for role in ROLES for side in (512, 1024) for repeat in range(8)
    }
    comparisons = []
    equality_keys = ("setup_tuple_digest", "final_tuple_digest", "visited_cells", "moved_cells",
                     "scheduled_cores", "water_quantity", "mean_active_blocks", "maximum_active_blocks")
    for side in (512, 1024):
        case = [row for row in rows if row["side"] == side]
        for key in equality_keys:
            assert len({row[key] for row in case}) == 1, (side, key)
        reduced = {}
        for role in ROLES:
            group = [row for row in case if row["role"] == role]
            reduced[role] = {key: statistics.median(row[key] for row in group)
                             for key in ("ticks_per_second", "median_tick_ms", "p95_tick_ms", "p99_tick_ms")}
            reduced[role]["p99_repeat_ms"] = [row["p99_tick_ms"] for row in group]
            reduced[role]["maximum_tick_ms"] = max(row["maximum_tick_ms"] for row in group)
        for role in ROLES[1:]:
            row = {"scene": "active_liquids", "side": side, "workers": 4, "role": role,
                   "source": SOURCES[role], "observations": reduced[role], "processes": 8,
                   "exact_reported_tuples_and_counted_work": True}
            for reference in ("legacy", "selected"):
                row["versus_" + reference] = {
                    "throughput_ratio": reduced[role]["ticks_per_second"] / reduced[reference]["ticks_per_second"],
                    "p95_ratio": reduced[role]["p95_tick_ms"] / reduced[reference]["p95_tick_ms"],
                    "p99_ratio": reduced[role]["p99_tick_ms"] / reduced[reference]["p99_tick_ms"],
                }
            row["original_numeric_floor_met_in_this_subset"] = row["versus_legacy"]["throughput_ratio"] >= .95
            row["original_tail_review_triggered_in_this_subset"] = max(
                row["versus_legacy"]["p95_ratio"], row["versus_legacy"]["p99_ratio"]) > 1.10
            comparisons.append(row)
    return {
        "comparisons": comparisons, "all_original_samples_retained": True,
        "independent_processes": len(rows),
        "measured_native_tick_intervals": sum(len(row["tick_ms"]) for row in rows),
        "exact_reported_tuples_and_counted_work": True,
        "disposition": "EXPERIMENT_ONLY_NOT_ADMISSION_QUALIFICATION",
        "scope": "Two unchanged ordinary cases with eight independent process repeats. This subset cannot replace the complete registered matrix, erase earlier negative observations, qualify botanical performance, or authorize runtime publication.",
    }


def main() -> None:
    global ACTIVE_OUTPUT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="g++-13")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--replica", required=True, type=int)
    args = parser.parse_args()
    assert args.replica in (1, 2, 3)
    assert not args.output.exists(), "Use a fresh directory; never overwrite original observations"
    args.output.mkdir(parents=True)
    ACTIVE_OUTPUT = args.output
    assert all(sorted(order(repeat)) == sorted(ROLES) for repeat in range(8))
    assert all([order(repeat)[position] for repeat in range(8)].count(role) == 2
               for position in range(4) for role in ROLES)
    metadata = {
        "schema": "cybersand.material-convergence.hosted-tail-causality.v1",
        "started_utc": utc(), "execution_source": git("rev-parse", "HEAD"),
        "execution_tree": git("rev-parse", "HEAD^{tree}"), "selected_source": FROZEN,
        "selected_architecture_changed": False, "replica": args.replica,
        "sources": SOURCES, "platform": platform.platform(), "python": sys.version,
        "logical_cpus": os.cpu_count(), "affinity": sorted(os.sched_getaffinity(0)),
        "cpuinfo": Path("/proc/cpuinfo").read_text(),
        "workflow": {key: os.environ.get(key) for key in (
            "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB", "GITHUB_SHA",
            "RUNNER_NAME", "RUNNER_OS", "RUNNER_ARCH", "ImageOS", "ImageVersion")},
        "execution_file_sha256": {
            "tools/material_convergence/tail_causality.py": sha(Path(__file__).read_bytes()),
            ".github/workflows/material-tail-causality.yml": sha(Path(".github/workflows/material-tail-causality.yml").read_bytes()),
        },
        "compiler": subprocess.check_output([args.compiler, "--version"], text=True),
        "compiler_version": subprocess.check_output([args.compiler, "-dumpfullversion"], text=True).strip(),
        "orders": [order(repeat) for repeat in range(8)],
        "scope": "Auxiliary causal measurement. A successful job means evidence collection and exactness checks completed; it does not mean all numerical observations pass or authorize admission.",
    }
    assert metadata["compiler_version"].split(".")[0] == "13"
    assert len(metadata["affinity"]) >= 4
    output_json(args.output / "execution.json", metadata)
    custody_controls(args.output / "observer-controls")
    apparatus = subprocess.check_output(["git", "show", FROZEN + ":" + APPARATUS])
    probe = args.output / "material_renaissance.cpp"
    probe.write_bytes(apparatus)
    binaries = {}
    for role, source in SOURCES.items():
        destination = args.output / "build" / role
        destination.mkdir(parents=True)
        archived = destination / "native.tar"
        with archived.open("wb") as stream:
            subprocess.run(["git", "archive", source, "native/include", "native/src"], stdout=stream, check=True)
        with tarfile.open(archived) as bundle:
            bundle.extractall(destination, filter="data")
        archived.unlink()
        binary = destination / "material-probe"
        command = [args.compiler, "-std=c++20", "-O2", "-pthread", "-I", str(destination / "native/include"),
                   *[str(destination / "native/src" / name) for name in SOURCE_FILES], str(probe), "-o", str(binary)]
        inputs = {str(path.relative_to(destination)): {"bytes": path.stat().st_size, "sha256": sha(path.read_bytes())}
                  for path in sorted((destination / "native").rglob("*")) if path.is_file()}
        ledger = {"source": source, "source_tree": git("rev-parse", source + "^{tree}"), "command": command,
                  "status": "prepared", "native_inputs": inputs,
                  "apparatus_source": FROZEN, "apparatus_path": APPARATUS, "apparatus_sha256": sha(apparatus)}
        output_json(args.output / (role + "-build.json"), ledger)
        execute(command, args.output, role + "-build", 600, {"role": role, "source": source, "kind": "build"})
        ledger.update(status="completed", exit_code=0,
                      binary={"path": str(binary), "bytes": binary.stat().st_size, "sha256": sha(binary.read_bytes())})
        output_json(args.output / (role + "-build.json"), ledger)
        binaries[role] = binary
    rows = []
    with (args.output / "original-runs.jsonl").open("w", encoding="utf-8") as stream:
        for repeat in range(8):
            for side in ((512, 1024) if repeat % 2 == 0 else (1024, 512)):
                for role in order(repeat):
                    command = [str(binaries[role]), "--scene", "active_liquids", "--size", str(side),
                               "--workers", "4", "--ticks", "128", "--warmup", "32", "--seed", "807"]
                    name = f"{repeat:02d}-{side}-{role}"
                    started = time.monotonic()
                    stdout, stderr = execute(command, args.output, name, 300,
                                             {"role": role, "source": SOURCES[role], "side": side,
                                              "repeat": repeat, "kind": "measurement"})
                    row = json.loads(stdout)
                    row.update(role=role, source=SOURCES[role], repeat=repeat, command=command,
                               stderr=stderr.decode("utf-8", errors="replace"), exit_code=0,
                               wall_seconds_including_setup=time.monotonic() - started)
                    stream.write(json.dumps(row, separators=(",", ":")) + "\n")
                    stream.flush()
                    validate_observation(row, side)
                    rows.append(row)
                    print(name + " completed", flush=True)
    summary = reduce_observations(rows)
    summary.update(completed_utc=utc(), metadata=metadata,
                   original_runs_sha256=sha((args.output / "original-runs.jsonl").read_bytes()))
    output_json(args.output / "summary.json", summary)
    # Full, bounded reduction is available through cloud job logs while local
    # execution is unavailable; the original artifact remains authoritative.
    print("CAUSAL_SUMMARY_BEGIN")
    print(json.dumps(summary, sort_keys=True))
    print("CAUSAL_SUMMARY_END")


if __name__ == "__main__":
    try:
        main()
    except BaseException as error:
        if ACTIVE_OUTPUT is not None:
            output_json(ACTIVE_OUTPUT / "incomplete-or-failed.json", {
                "completed_utc": utc(),
                "status": "incomplete" if isinstance(error, (TimeoutError, KeyboardInterrupt)) else "failed",
                "measurement_complete": False, "failure_type": type(error).__name__, "error": repr(error),
                "scope": "No successful numerical or admission conclusion follows from this unfinished campaign. Original build/process receipts and partial streams are retained.",
            })
        raise
