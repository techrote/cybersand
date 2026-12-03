#!/usr/bin/env python3
"""Experiment only: probe pinned Clang COFF reproducibility on tiny fixtures.

This does not build godot-cpp, execute CyberSand, change routine compiler flags
or qualify Windows concurrency. Original objects and archives remain untouched.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
from types import SimpleNamespace

import execution_policy
import execution_telemetry
import godot_cpp_compile_pair as dependency
import native_compile_pair as pair
import performance_history
import run_timed_command

ROOT = Path(__file__).resolve().parents[2]
ORDER = ("control", "reproducible", "reproducible", "control")
OPTION = "-mno-incremental-linker-compatible"
PIN_SHA256 = "cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65"
TARGET = "x86_64-w64-windows-gnu"
DLL = "coff_repro_fixture.dll"
ARCHIVE = "coff_repro_fixture.a"
EXPORTS = tuple(f"coff_probe_{index}" for index in range(3))
OBJECT_NAMES = ("duplicate_long_translation_unit_name.o", "duplicate_long_translation_unit_name.o",
                "distinct_long_translation_unit_name.o")
FIXTURES = tuple(f'extern "C" __declspec(dllexport) int {name}() {{ return {index + 11}; }}\n'.encode()
                 for index, name in enumerate(EXPORTS))
EFFECTIVE_ENVIRONMENT = {"LC_ALL": "C", "TZ": "UTC", "SOURCE_DATE_EPOCH": "0"}


class CommandFailure(Exception):
    """An original executed command supplied a retained negative result."""


class ArchiveBuffer:
    """Let the existing strict parser consume the same immutable hashed bytes."""
    def __init__(self, data: bytes):
        self.data = data

    def open(self, mode: str):
        if mode != "rb":
            raise ValueError("Original archive buffer is read-only")
        return io.BytesIO(self.data)

    def stat(self):
        return SimpleNamespace(st_size=len(self.data))


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_record(path: Path) -> dict:
    data = path.read_bytes()
    return {"sha256": sha(data), "bytes": len(data)}


def valid_tool_identity(value: dict) -> bool:
    return (isinstance(value, dict) and type(value.get("size")) is int and value["size"] > 0
            and isinstance(value.get("sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", value["sha256"]) is not None
            and all(isinstance(value.get(key), str) and Path(value[key]).is_absolute() for key in ("path", "resolved")))


def valid_hash_inventory(value: dict) -> bool:
    return (isinstance(value, dict) and bool(value)
            and all(isinstance(name, str) and name and isinstance(digest, str)
                    and re.fullmatch(r"[0-9a-f]{64}", digest) is not None for name, digest in value.items()))


def configuration(expected: str, output: Path, toolchain_archive: Path) -> dict:
    source = pair.tracked_source(ROOT)
    execution = execution_telemetry.source_identity(ROOT)
    identity = {"source": source, "execution_source": execution}
    if (not pair.valid_execution_identity(identity) or source["commit"] != expected
            or os.environ.get("GITHUB_SHA") != expected or "tracked_delta_sha256" not in execution):
        raise ValueError("Probe requires an exact clean registered source/run/attempt")
    if (sys.platform != "linux" or os.environ.get("GITHUB_ACTIONS") != "true"
            or os.environ.get("RUNNER_ENVIRONMENT") != "github-hosted"):
        raise ValueError("Pinned probe requires one actual Linux GitHub-hosted worker")
    for key in ("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT", "CYBERSAND_DRY_RUN"):
        if os.environ.get(key, "0") != "0":
            raise ValueError("Probe refuses drift or dry-run overrides")
    for key in ("CPATH", "CPLUS_INCLUDE_PATH", "C_INCLUDE_PATH", "LIBRARY_PATH", "COMPILER_PATH",
                "GCC_EXEC_PREFIX", "LD_LIBRARY_PATH", "LD_PRELOAD", "CFLAGS", "CXXFLAGS", "CPPFLAGS",
                "LDFLAGS", "CCC_OVERRIDE_OPTIONS"):
        if os.environ.get(key):
            raise ValueError(f"Probe refuses injected build environment: {key}")
    llvm = Path(os.environ["LLVM_MINGW_ROOT"]).resolve(strict=True)
    components = {name: pair.file_identity(llvm / "bin" / executable) for name, executable in (
        ("driver", "x86_64-w64-mingw32-g++"), ("clang", "clang"), ("linker", "ld.lld"),
        ("archiver", "llvm-ar"), ("inspector", "llvm-readobj"))}
    version = pair.query(components["driver"]["path"], "--version")
    target = pair.query(components["driver"]["path"], "-dumpmachine")
    if "clang version 23.1.0 " not in version or target != TARGET:
        raise ValueError("Probe compiler is not the registered pinned Windows driver")
    acquisition = pair.file_identity(toolchain_archive)
    if acquisition["sha256"] != PIN_SHA256:
        raise ValueError("Original toolchain acquisition hash differs from the routine pin")
    # No fixture includes headers. Bind the actual driver configuration and
    # potential CRT/static link inputs in addition to executable components.
    inputs = set((llvm / "bin").glob("*.cfg"))
    for directory in (llvm / "x86_64-w64-mingw32/lib", llvm / "lib/clang"):
        inputs.update(path for path in directory.rglob("*") if path.is_file())
    if not inputs or not (llvm / "x86_64-w64-mingw32/lib").is_dir():
        raise ValueError("Pinned target link inputs are unavailable")
    scripts = [Path(__file__), Path(pair.__file__), Path(dependency.__file__), Path(run_timed_command.__file__),
               Path(execution_policy.__file__), Path(execution_telemetry.__file__),
               Path(performance_history.__file__),
               ROOT / "tools/ci/godot_timeout_diagnostics.py", ROOT / "godot/tests/support/ci_execution_policy.json"]
    policy = execution_policy.identity()
    if policy["scale"] != 1:
        raise ValueError("Probe requires the registered unchanged watchdog scale")
    return {**identity, "output_root": str(output), "option": OPTION, "target": target, "version": version,
            "toolchain_archive": acquisition, "components": components,
            "toolchain_inputs": {str(path.relative_to(llvm)): pair.digest(path) for path in sorted(inputs)},
            "build_inputs": {str(path.relative_to(ROOT)): pair.digest(path) for path in scripts},
            "execution_policy": policy, "command_watchdog_seconds": policy["watchdogs"]["operation_seconds"],
            "environment": {key: os.environ.get(key) for key in pair.ENVIRONMENT},
            "effective_environment": EFFECTIVE_ENVIRONMENT}


def commands(arm: Path, mode: str, baseline: dict) -> list[tuple[str, list[str]]]:
    compiler = baseline["components"]["driver"]["path"]
    flags = ["-std=c++20", "-O3", "-DNDEBUG", "-DWINDOWS_ENABLED", "-fno-exceptions", "-fno-rtti",
             f"-ffile-prefix-map={arm}=fixture"]
    if mode == "reproducible":
        flags.append(OPTION)
    elif mode != "control":
        raise ValueError("Unknown predeclared probe mode")
    objects = [arm / str(index) / name for index, name in enumerate(OBJECT_NAMES)]
    result = [(f"compile-{index}", [compiler, *flags, "-c", str(arm / str(index) / "fixture.cpp"), "-o", str(obj)])
              for index, obj in enumerate(objects)]
    result.append(("archive", [baseline["components"]["archiver"]["path"], "rcs", str(arm / ARCHIVE), *map(str, objects)]))
    result.append(("link", [compiler, "-shared", "-Wl,--whole-archive", str(arm / ARCHIVE),
                            "-Wl,--no-whole-archive", "-Wl,--no-undefined", "-static", "-Wl,--no-insert-timestamp",
                            "-o", str(arm / DLL)]))
    result.append(("inspect", [baseline["components"]["inspector"]["path"], "--coff-exports", str(arm / DLL)]))
    return result


def artifact_paths() -> list[str]:
    return [*(f"{index}/fixture.cpp" for index in range(3)),
            *(f"{index}/{name}" for index, name in enumerate(OBJECT_NAMES)), ARCHIVE, DLL]


def original_bytes(root: Path, relative: str) -> bytes:
    path = Path(relative)
    if path.is_absolute() or ".." in path.parts or not path.parts:
        raise ValueError("Artifact must be a contained relative original")
    current = root
    for part in path.parts:
        current /= part
        if current.is_symlink():
            raise ValueError("Artifact cannot redirect through a symbolic link")
    return current.read_bytes()


def coff_timestamp(data: bytes) -> int:
    if len(data) < 20:
        raise ValueError("Truncated COFF object")
    machine, sections, stamp, _, _, optional, _ = struct.unpack_from("<HHIIIHH", data)
    if machine != 0x8664 or sections < 1 or optional != 0 or 20 + 40 * sections > len(data):
        raise ValueError("Expected a complete standard AMD64 COFF fixture object")
    return stamp


def dll_header(data: bytes) -> dict:
    if len(data) < 64 or data[:2] != b"MZ":
        raise ValueError("Missing PE image")
    offset, = struct.unpack_from("<I", data, 60)
    if offset + 26 > len(data) or data[offset:offset + 4] != b"PE\0\0":
        raise ValueError("Malformed PE header")
    machine, sections, stamp, _, _, optional, characteristics = struct.unpack_from("<HHIIIHH", data, offset + 4)
    if (machine != 0x8664 or sections < 1 or not characteristics & 0x2000 or optional < 112
            or offset + 24 + optional + 40 * sections > len(data)
            or struct.unpack_from("<H", data, offset + 24)[0] != 0x20B):
        raise ValueError("Expected a complete AMD64 PE32+ DLL fixture")
    return {"machine": machine, "timestamp": stamp}


def adjudicate(record: dict, output: Path) -> dict:
    """Re-read immutable original receipts, logs and payloads before deciding."""
    failures, observations, payloads = [], [], []
    baseline = record.get("configuration", {})
    rows = record.get("arms", [])
    try:
        components = baseline.get("components", {})
        policy, timeout = baseline.get("execution_policy", {}), baseline.get("command_watchdog_seconds")
        if (not pair.valid_execution_identity(baseline)
                or "tracked_delta_sha256" not in baseline.get("execution_source", {})
                or baseline.get("source", {}).get("commit") != record.get("source")
                or baseline.get("execution_source", {}).get("run_id") != record.get("run_id")
                or baseline.get("execution_source", {}).get("run_attempt") != record.get("run_attempt")
                or not isinstance(record.get("job"), str) or not record["job"]
                or baseline.get("execution_source", {}).get("job") != record["job"]
                or baseline.get("target") != TARGET or baseline.get("option") != OPTION
                or "clang version 23.1.0 " not in baseline.get("version", "")
                or baseline.get("toolchain_archive", {}).get("sha256") != PIN_SHA256
                or not valid_tool_identity(baseline.get("toolchain_archive"))
                or set(components) != {"driver", "clang", "linker", "archiver", "inspector"}
                or not all(valid_tool_identity(value) for value in components.values())
                or not valid_hash_inventory(baseline.get("toolchain_inputs"))
                or not valid_hash_inventory(baseline.get("build_inputs"))
                or type(timeout) not in (int, float) or not math.isfinite(timeout) or timeout <= 0
                or policy.get("scale") != 1 or policy.get("watchdogs", {}).get("operation_seconds") != timeout
                or policy.get("path") != "godot/tests/support/ci_execution_policy.json"
                or policy.get("sha256") != baseline.get("build_inputs", {}).get(policy.get("path"))
                or not isinstance(baseline.get("output_root"), str) or not Path(baseline["output_root"]).is_absolute()
                or baseline.get("effective_environment") != EFFECTIVE_ENVIRONMENT):
            raise ValueError("Invalid pinned source/toolchain/run/attempt registration")
        if [(row.get("index"), row.get("mode")) for row in rows] != list(enumerate(ORDER, 1)):
            raise ValueError("Missing, duplicate or reordered four-arm population")
        if record.get("order") != list(ORDER):
            raise ValueError("Predeclared population changed")
        for row in rows:
            index, mode = row["index"], row["mode"]
            name = f"{index}-{mode}"
            actual_arm = output / name
            registered_arm = Path(baseline["output_root"]) / name
            if row.get("before") != baseline or row.get("after") != baseline:
                raise ValueError(f"Arm {index} compiler/source/environment identity changed")
            planned = commands(registered_arm, mode, baseline)
            receipts = row.get("commands", [])
            if len(receipts) != len(planned):
                raise ValueError(f"Arm {index} command population is incomplete")
            logs = {}
            for entry, (label, command) in zip(receipts, planned):
                receipt = performance_history.strict_json(original_bytes(actual_arm, f"execution/{label}/receipt.json"))
                log = original_bytes(actual_arm, f"execution/{label}/command.log")
                if (not isinstance(receipt, dict) or entry != {"label": label, "receipt": receipt}
                        or not pair.natural_success(receipt) or receipt.get("schema") != "execution-command-v1"
                        or receipt.get("label") != f"coff-{index}-{mode}-{label}"
                        or receipt.get("execution_policy") != policy
                        or type(receipt.get("timeout_seconds")) not in (int, float) or receipt["timeout_seconds"] != timeout
                        or receipt.get("command") != command or receipt.get("source") != baseline["execution_source"]
                        or receipt.get("log_sha256") != sha(log)):
                    raise ValueError(f"Arm {index} original {label} command/source/log did not pass naturally")
                logs[label] = log
            if set(row.get("artifacts", {})) != set(artifact_paths()):
                raise ValueError(f"Arm {index} original artifact population is incomplete")
            data = {name: original_bytes(actual_arm, name) for name in artifact_paths()}
            for name, contents in data.items():
                if row["artifacts"][name] != {"sha256": sha(contents), "bytes": len(contents)}:
                    raise ValueError(f"Arm {index} original bytes differ: {name}")
            for number, source in enumerate(FIXTURES):
                if data[f"{number}/fixture.cpp"] != source:
                    raise ValueError(f"Arm {index} fixture source changed")
            objects = {f"{number}/{name}": data[f"{number}/{name}"] for number, name in enumerate(OBJECT_NAMES)}
            contents = dependency.archive_member_contents(ArchiveBuffer(data[ARCHIVE]))
            if (not dependency.member_content_matches({name: sha(value) for name, value in objects.items()}, contents)
                    or [item["name"] for item in contents] != list(OBJECT_NAMES)):
                raise ValueError(f"Arm {index} archive member bytes/order/multiplicity differ")
            stamps = [coff_timestamp(value) for value in objects.values()]
            if (mode == "reproducible" and any(stamps)) or (mode == "control" and not all(stamps)):
                raise ValueError(f"Arm {index} compiler option/control lacks timestamp sensitivity")
            if dll_header(data[DLL])["timestamp"] != 0:
                raise ValueError(f"Arm {index} fixture DLL timestamp is not reproducible")
            exports = re.findall(rb"(?m)^\s+Name:\s+(\S+)\s*$", logs["inspect"])
            if sorted(exports) != sorted(name.encode() for name in EXPORTS):
                raise ValueError(f"Arm {index} linked fixture exports are incomplete or duplicated")
            payloads.append(data)
            observations.append({"index": index, "mode": mode, "object_timestamps": stamps,
                                 "archive_sha256": sha(data[ARCHIVE]), "dll_sha256": sha(data[DLL])})
        if payloads[1] != payloads[2]:
            raise ValueError("Repeated reproducible source/object/archive/DLL bytes differ")
        if len({sha(data[DLL]) for data in payloads}) != 1:
            raise ValueError("Original linked fixture DLL bytes differ across control and reproducible arms")
        object_names = [f"{number}/{name}" for number, name in enumerate(OBJECT_NAMES)]
        for name in object_names:
            if payloads[0][name] == payloads[3][name]:
                raise ValueError("Separated original control builds did not expose the timestamp variation")
            for data in payloads[1:]:
                left, right = payloads[0][name], data[name]
                if len(left) != len(right) or left[:4] != right[:4] or left[8:] != right[8:]:
                    raise ValueError("Option fixture differs outside its original COFF timestamp field")
    except (KeyError, OSError, ValueError, TypeError, AttributeError, struct.error, IndexError) as error:
        failures.append(f"{type(error).__name__}: {error}")
    return {"status": "passed" if not failures else "failed", "complete": not failures,
            "failures": failures, "original_byte_observations": observations,
            "scope": "Tiny pinned-compiler object/archive/link fixture only; no dependency, behavioural or scheduling admission"}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--toolchain-archive", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    args = parser.parse_args()
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=False)
    record = {"schema": "ci-renaissance-coff-reproducibility-probe-v1", "status": "incomplete", "complete": False,
              "source": args.expected_source, "run_id": os.environ.get("GITHUB_RUN_ID"),
              "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "job": os.environ.get("GITHUB_JOB"),
              "started_utc": datetime.now(timezone.utc).isoformat(), "host": execution_telemetry.host_identity(),
              "order": list(ORDER), "arms": [], "purpose": "Source-only option probe; no runtime publication"}
    pair.write(output / "comparison.json", record)
    try:
        baseline = configuration(args.expected_source, output, args.toolchain_archive)
        record["configuration"] = baseline
        pair.write(output / "registration.json", record)
        for index, mode in enumerate(ORDER, 1):
            arm = output / f"{index}-{mode}"
            arm.mkdir()
            (arm / "execution").mkdir()
            for number, source in enumerate(FIXTURES):
                (arm / str(number)).mkdir()
                (arm / str(number) / "fixture.cpp").write_bytes(source)
            row = {"index": index, "mode": mode, "commands": [], "artifacts": {},
                   "before": configuration(args.expected_source, output, args.toolchain_archive)}
            record["arms"].append(row)
            pair.write(output / "comparison.json", record)
            if row["before"] != baseline:
                raise ValueError("Registered compiler/source configuration changed before arm")
            for label, command in commands(arm, mode, baseline):
                with pair.environment(EFFECTIVE_ENVIRONMENT):
                    receipt = run_timed_command.run(command, label=f"coff-{index}-{mode}-{label}",
                        output_dir=arm / "execution" / label,
                        timeout_seconds=execution_policy.watchdog_seconds("operation_seconds"), root=ROOT)
                row["commands"].append({"label": label, "receipt": receipt})
                pair.write(output / "comparison.json", record)
                if not pair.natural_success(receipt):
                    raise CommandFailure(f"Original {index}/{label} process failed; retained all produced evidence")
            row["artifacts"] = {name: file_record(arm / name) for name in artifact_paths()}
            row["after"] = configuration(args.expected_source, output, args.toolchain_archive)
            pair.write(output / "comparison.json", record)
            if index != len(ORDER):
                time.sleep(1.1)  # Bounded control separation across whole-second COFF timestamps.
        record.update(adjudicate(record, output))
    except CommandFailure as error:
        record.update(status="failed", complete=False, error=str(error))
    except (KeyError, OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record.update(status="invalid_apparatus", complete=False, error=f"{type(error).__name__}: {error}")
    finally:
        pair.write(output / "comparison.json", record)
    print(json.dumps({key: record[key] for key in ("status", "complete")}), flush=True)
    return int(not record["complete"])


if __name__ == "__main__":
    raise SystemExit(main())
