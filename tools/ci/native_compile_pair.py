#!/usr/bin/env python3
"""Experiment only: source-identical original/two-driver extension ABBA builds.

Fresh behavioural qualification remains independently required. This experiment
never publishes a runtime, restores a compiler cache or accepts test results.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import resource
import shutil
import subprocess
import threading
import time

import execution_policy
import execution_telemetry
import run_timed_command

ROOT = Path(__file__).resolve().parents[2]
ORDER = (1, 2, 2, 1)
RUNTIME_NAMES = {"linux": "libcybersand_native.linux.x86_64.so", "windows": "cybersand_native.windows.x86_64.dll"}
PIN = "101ae38034304346a46ea9ea84ae156d3e860496"
ENVIRONMENT = ("PATH", "CPATH", "CPLUS_INCLUDE_PATH", "C_INCLUDE_PATH", "LIBRARY_PATH",
               "COMPILER_PATH", "GCC_EXEC_PREFIX", "GCC_COMPARE_DEBUG", "LD_LIBRARY_PATH",
               "LD_PRELOAD", "CFLAGS", "CXXFLAGS", "CPPFLAGS", "LDFLAGS", "TMPDIR", "TMP", "TEMP",
               "LINUX_CXX", "WINDOWS_CXX", "LLVM_MINGW_ROOT", "CYBERSAND_REAL_CXX", "GODOT_CPP_ROOT",
               "SCONS_PYTHON", "SCONS_JOBS", "CC", "CXX", "AR", "AS", "LANG", "LC_ALL", "TZ",
               "SOURCE_DATE_EPOCH", "CCC_OVERRIDE_OPTIONS", "CLANG_SPAWN_CC1")


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def query(*command: str, cwd: Path = ROOT) -> str:
    return subprocess.check_output(command, cwd=cwd, text=True, stderr=subprocess.STDOUT, timeout=300).strip()


def write(path: Path, document: dict) -> None:
    run_timed_command.write_json(path, document)


def file_identity(path: Path) -> dict:
    resolved = path.resolve(strict=True)
    return {"path": str(path), "resolved": str(resolved), "sha256": digest(resolved), "size": resolved.stat().st_size}


def tracked_source(root: Path) -> dict:
    return {"commit": query("git", "rev-parse", "HEAD", cwd=root),
            "tree": query("git", "rev-parse", "HEAD^{tree}", cwd=root),
            "tracked_status": query("git", "status", "--porcelain=v1", "--untracked-files=no", cwd=root)}


def identity(target: str, dependency: Path, expected_source: str) -> dict:
    source = tracked_source(ROOT)
    if source["commit"] != expected_source or source["tracked_status"]:
        raise ValueError("Experiment requires a clean exact expected source")
    if os.environ.get("GITHUB_SHA") != expected_source:
        raise ValueError("Workflow execution source differs from expected source")
    if os.environ.get("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT", "0") != "0":
        raise ValueError("Hosted proof does not permit compiler drift")
    if os.environ.get("CYBERSAND_DRY_RUN", "0") != "0":
        raise ValueError("Dry-run cannot qualify the experiment")
    dependency_source = tracked_source(dependency)
    if dependency_source["commit"] != PIN or dependency_source["tracked_status"]:
        raise ValueError("godot-cpp must retain its exact clean pinned source")
    archive = dependency / f"bin/libgodot-cpp.{target}.template_debug.x86_64.a"
    compiler = Path(os.environ["LINUX_CXX" if target == "linux" else "WINDOWS_CXX"])
    components = {"driver": file_identity(compiler)}
    if target == "linux":
        for name in ("cc1plus", "ld", "as"):
            value = query(str(compiler), "-print-prog-name=" + name)
            components[name] = file_identity(Path(shutil.which(value) or value))
    else:
        for name in ("clang", "ld.lld", "llvm-ar"):
            components[name] = file_identity(Path(os.environ["LLVM_MINGW_ROOT"]) / "bin" / name)
    native_paths = query("git", "ls-files", "native/include", "native/src", "godot/native_extension").splitlines()
    source["native_inputs"] = {name: digest(ROOT / name) for name in native_paths if (ROOT / name).is_file()}
    source["build_inputs"] = {str(path.relative_to(ROOT)): digest(path) for path in [
        ROOT / "tools/build_native_extension.sh", ROOT / "tools/build_native_extension_windows.sh",
        ROOT / "tools/build_pinned_godot_cpp.sh", ROOT / "tools/requirements-build.txt",
        *sorted((ROOT / "tools/ci").glob("*.py")), ROOT / "godot/tests/support/ci_execution_policy.json"]}
    headers = {str(path.relative_to(dependency)): digest(path)
               for directory in ("include", "gen/include", "gdextension")
               for path in sorted((dependency / directory).rglob("*")) if path.is_file()}
    return {"source": source, "dependency_source": dependency_source,
            "execution_source": execution_telemetry.source_identity(ROOT),
            "dependency_archive": file_identity(archive), "dependency_headers": headers,
            "compiler": {"components": components, "version": query(str(compiler), "--version"),
                         "target": query(str(compiler), "-dumpmachine")},
            "environment": {name: os.environ.get(name) for name in ENVIRONMENT},
            "effective_compile_environment": {"LC_ALL": "C", "TZ": "UTC", "SOURCE_DATE_EPOCH": "0"}}


@contextmanager
def environment(values: dict):
    previous = {name: os.environ.get(name) for name in values}
    try:
        for name, value in values.items():
            if value is None:
                os.environ.pop(name, None)
            else:
                os.environ[name] = str(value)
        yield
    finally:
        for name, value in previous.items():
            if value is None:
                os.environ.pop(name, None)
            else:
                os.environ[name] = value


class MemorySamples:
    """Read-only sampled tree RSS; shared pages may be counted more than once."""
    def __init__(self, path: Path):
        self.path = path
        self.stop = threading.Event()
        self.thread = threading.Thread(target=self.collect, daemon=True)
        self.peak = 0
        self.minimum_available = None
        self.samples = 0
        self.error = None
        self.program_peaks = {}

    def collect(self):
        started = time.monotonic()
        try:
            with self.path.open("w", encoding="utf-8") as stream:
                while not self.stop.is_set():
                    table = run_timed_command.process_table()
                    owned = {os.getpid()}
                    while True:
                        children = {pid for pid, row in table.items() if row["parent"] in owned}
                        if children.issubset(owned):
                            break
                        owned |= children
                    rss = 0
                    programs = {}
                    for pid in owned - {os.getpid()}:
                        try:
                            lines = Path(f"/proc/{pid}/status").read_text().splitlines()
                            rss += next((int(line.split()[1]) * 1024 for line in lines if line.startswith("VmRSS:")), 0)
                            name = next((line.partition(":")[2].strip() for line in lines if line.startswith("Name:")), "unknown")
                            programs[name] = programs.get(name, 0) + 1
                        except (OSError, ValueError):
                            pass
                    memory = {line.split(":")[0]: int(line.split()[1]) * 1024
                              for line in Path("/proc/meminfo").read_text().splitlines()
                              if line.startswith(("MemAvailable:", "SwapFree:", "SwapTotal:"))}
                    self.peak = max(self.peak, rss)
                    self.minimum_available = (memory["MemAvailable"] if self.minimum_available is None
                                              else min(self.minimum_available, memory["MemAvailable"]))
                    self.samples += 1
                    for name, count in programs.items():
                        self.program_peaks[name] = max(self.program_peaks.get(name, 0), count)
                    stream.write(json.dumps({"seconds": time.monotonic() - started, "sum_tree_rss_bytes": rss,
                                             "processes": len(owned) - 1, "program_counts": programs,
                                             "host_memory_bytes": memory}) + "\n")
                    stream.flush()
                    self.stop.wait(.25)
        except (OSError, ValueError, RuntimeError) as error:
            self.error = str(error)

    def summary(self) -> dict:
        if self.thread.is_alive():
            self.error = "Memory sampling thread did not retire"
        return {"scope": "sampled descendant RSS sum, shared pages counted per process; not physical peak memory",
                "sample_interval_seconds": .25, "samples": self.samples, "peak_sampled_tree_rss_bytes": self.peak,
                "minimum_host_memavailable_bytes": self.minimum_available, "error": self.error,
                "peak_observed_processes_by_program": self.program_peaks,
                "raw_samples_sha256": digest(self.path)}


def natural_success(receipt: dict) -> bool:
    elapsed = receipt.get("elapsed_seconds")
    return (receipt.get("status") == "passed" and type(receipt.get("returncode")) is int
            and receipt["returncode"] == 0 and receipt.get("natural_completion") is True
            and receipt.get("complete") is True and receipt.get("timed_out") is False
            and not any(receipt.get(key) for key in ("cleanup_error", "error", "surviving_descendants", "terminated_descendants"))
            and type(elapsed) in (int, float) and math.isfinite(elapsed) and elapsed > 0)


def valid_execution_identity(identity: dict) -> bool:
    source, execution = identity.get("source"), identity.get("execution_source")
    if not isinstance(source, dict) or not isinstance(execution, dict):
        return False
    return (all(isinstance(source.get(key), str) and re.fullmatch(r"[0-9a-f]{40}", source[key])
                and execution.get(key) == source[key] for key in ("commit", "tree"))
            and source.get("tracked_status") == "" and execution.get("tracked_delta_sha256") is None
            and all(isinstance(execution.get(key), str) and execution[key].isdigit()
                    and int(execution[key]) >= 1 for key in ("run_id", "run_attempt")))


def adjudicate(arms: list[dict], expected_identity: dict) -> dict:
    failures = []
    if [(arm["index"], arm["jobs"]) for arm in arms] != list(enumerate(ORDER, 1)):
        failures.append("Incomplete or reordered predeclared ABBA population")
    execution_source = expected_identity.get("execution_source")
    if not valid_execution_identity(expected_identity):
        failures.append("Missing registered execution source/run/attempt identity")
    for arm in arms:
        if not natural_success(arm["receipt"]):
            failures.append(f"Arm {arm['index']} original process did not pass naturally")
        if arm["receipt"].get("source") != execution_source or arm.get("execution_log_verified") is not True:
            failures.append(f"Arm {arm['index']} original source/run/attempt or log identity differs")
        if arm["before"] != expected_identity or arm["after"] != expected_identity:
            failures.append(f"Arm {arm['index']} source/compiler/dependency/environment identity changed")
        if not arm.get("runtime_sha256") or not arm.get("runtime_size", 0):
            failures.append(f"Arm {arm['index']} runtime is absent")
        if arm["memory"].get("error") or not arm["memory"].get("samples"):
            failures.append(f"Arm {arm['index']} memory apparatus is incomplete")
        if arm["jobs"] == 2:
            proof = arm.get("compilation", {})
            records = proof.get("records", [])
            if (proof.get("status") != "passed" or proof.get("complete") is not True
                    or proof.get("returncode") != 0 or proof.get("peak_compiler_processes") != 2
                    or proof.get("cleanup_error") or proof.get("surviving_descendants")
                    or proof.get("terminated_descendants") or proof.get("signal") is not None
                    or any(proof.get(key) != (execution_source or {}).get(source_key)
                           for key, source_key in (("source_commit", "commit"), ("run_id", "run_id"), ("run_attempt", "run_attempt")))
                    or proof.get("output_sha256") != arm.get("runtime_sha256")
                    or [(row.get("phase"), row.get("index")) for row in records]
                        != [("compile", index) for index in range(16)] + [("link", -1)]
                    or any(row.get("returncode") != 0 or row.get("cancelled") is not False for row in records)
                    or arm.get("compilation_logs_verified") is not True):
                failures.append(f"Arm {arm['index']} bounded compile evidence is incomplete")
    if len({arm.get("runtime_sha256") for arm in arms}) != 1:
        failures.append("Paired runtime bytes differ")
    return {"status": "passed" if not failures else "failed", "complete": not failures, "failures": failures}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target", choices=("linux", "windows"), required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=False)
    record = {"schema": "ci-renaissance-native-compile-abba-v1", "status": "incomplete", "complete": False,
              "target": args.target, "started_utc": datetime.now(timezone.utc).isoformat(),
              "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "job": os.environ.get("GITHUB_JOB"), "source": args.expected_source,
              "runtime_basename": RUNTIME_NAMES[args.target],
              "host": execution_telemetry.host_identity(), "runner": execution_telemetry.source_identity(ROOT),
              "order": list(ORDER), "arms": [],
              "scope": "Fresh extension compilation only; no behavioural, integration or owner acceptance claim",
              "cache_policy": "Fresh objects every arm; one fresh pinned dependency build; OS caches not cleared"}
    write(output / "comparison.json", record)
    try:
        dependency = Path(os.environ["GODOT_CPP_ROOT"])
        baseline = identity(args.target, dependency, args.expected_source)
        record["identity"] = baseline
        write(output / "registration.json", record)
        script = ROOT / ("tools/build_native_extension.sh" if args.target == "linux" else "tools/build_native_extension_windows.sh")
        runtime_name = RUNTIME_NAMES[args.target]
        for index, jobs in enumerate(ORDER, 1):
            arm = output / f"{index}-jobs{jobs}"
            arm.mkdir()
            runtime = arm / runtime_name
            before = identity(args.target, dependency, args.expected_source)
            if before != baseline:
                raise ValueError("Identity changed before a predeclared arm")
            sampler = MemorySamples(arm / "memory-samples.jsonl")
            usage_before = resource.getrusage(resource.RUSAGE_CHILDREN)
            sampler.thread.start()
            try:
                with environment({"CYBERSAND_NATIVE_BUILD_JOBS": str(jobs), "CYBERSAND_NATIVE_OUTPUT": str(runtime),
                                  "CYBERSAND_NATIVE_BUILD_EVIDENCE": str(arm / "compilation") if jobs == 2 else None}):
                    receipt = run_timed_command.run(["bash", str(script)],
                        timeout_seconds=execution_policy.watchdog_seconds("native_compile_seconds"),
                        label=f"extension-{args.target}-{index}-jobs{jobs}", output_dir=arm / "execution", root=ROOT)
            finally:
                sampler.stop.set()
                sampler.thread.join(timeout=10)
            usage_after = resource.getrusage(resource.RUSAGE_CHILDREN)
            row = {"index": index, "jobs": jobs, "receipt": receipt, "before": before,
                   "runtime_file": runtime.name,
                   "after": identity(args.target, dependency, args.expected_source), "memory": sampler.summary(),
                   "runtime_sha256": digest(runtime) if runtime.is_file() else None,
                   "runtime_size": runtime.stat().st_size if runtime.is_file() else None,
                   "user_cpu_seconds": usage_after.ru_utime - usage_before.ru_utime,
                   "system_cpu_seconds": usage_after.ru_stime - usage_before.ru_stime,
                   "cpu_scope": "waited child processes including descendants; apparatus queries may contribute"}
            row["execution_log_verified"] = receipt.get("log_sha256") == digest(arm / "execution/command.log")
            if (arm / "compilation/compilation.json").is_file():
                row["compilation"] = json.loads((arm / "compilation/compilation.json").read_text())
                row["compilation_logs_verified"] = all(
                    item.get("log_sha256") == digest(arm / "compilation" / item["log"])
                    for item in row["compilation"].get("records", []))
            record["arms"].append(row)
            write(output / "comparison.json", record)
            if receipt["status"] != "passed":
                break
        record.update(adjudicate(record["arms"], baseline))
        if record["complete"]:
            serial = sum(arm["receipt"]["elapsed_seconds"] for arm in record["arms"] if arm["jobs"] == 1)
            parallel = sum(arm["receipt"]["elapsed_seconds"] for arm in record["arms"] if arm["jobs"] == 2)
            record["observed"] = {"serial_mean_seconds": serial / 2, "parallel_mean_seconds": parallel / 2,
                                  "extension_wall_reduction_percent": (serial - parallel) / serial * 100,
                                  "extension_runner_minutes_saved_per_build": (serial - parallel) / 120,
                                  "scope": "Same-worker extension arms only, excluding common dependency/setup; not workflow savings"}
    except (KeyError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="invalid_apparatus", complete=False, error=f"{type(error).__name__}: {error}")
    finally:
        write(output / "comparison.json", record)
    print(json.dumps({key: record[key] for key in ("status", "complete")}, sort_keys=True), flush=True)
    return 0 if record["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
