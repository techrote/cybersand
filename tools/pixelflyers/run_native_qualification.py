#!/usr/bin/env python3
"""Build and execute source-bound native normal and sanitizer witnesses."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time

import gate_records
import native_manifest

ROOT = Path(__file__).resolve().parents[2]
SUITES = tuple(gate_records.NATIVE_RECORDS)
FLAGS = {
    "normal": ["-O2"],
    "sanitized": ["-O1", "-g", "-fno-omit-frame-pointer", "-fsanitize=address,undefined"],
}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def input_digest(inputs: dict) -> str:
    return hashlib.sha256(json.dumps(inputs, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def source_files(suite: str) -> list[str]:
    if suite == "material_baseline":
        return ["native/src/world.cpp", "native/src/material_rules.cpp", "native/src/scheduler_geometry.cpp",
                "native/src/settled_world_discovery.cpp", "native/tests/test_material_baseline.cpp"]
    return ["native/tests/pixelflyers/test_" + suite + ".cpp"] + (
        ["native/src/material_rules.cpp"] if suite == "aircraft_structure" else [])


def compiler_arguments(suite: str, mode: str) -> list[str]:
    if mode not in FLAGS:
        raise ValueError("Unknown native qualification mode")
    if suite == "material_baseline":
        # Match the existing Makefile target, including its warning contract.
        # The four PixelFlyers suites keep their original -Werror commands.
        flags = (["-O2", "-g", "-pthread"] if mode == "normal" else
                 ["-O1", "-g", "-pthread", "-fno-omit-frame-pointer", "-fsanitize=address,undefined"])
        return ["-std=c++20", "-Wall", "-Wextra", "-Wpedantic", "-Wconversion", "-Wshadow",
                "-Inative/include", *flags, *source_files(suite), "-o"]
    return ["-std=c++20", *FLAGS[mode], "-Wall", "-Wextra", "-Werror", "-I", "native/include",
            *source_files(suite), "-o"]


def execution_environment(suite: str) -> dict[str, str]:
    asan = "detect_leaks=1:halt_on_error=1"
    if suite == "material_baseline":
        asan += ":strict_string_checks=1"
    return {"ASAN_OPTIONS": asan, "UBSAN_OPTIONS": "halt_on_error=1:print_stacktrace=1"}


def run(args: argparse.Namespace) -> dict:
    before = native_manifest.capture(ROOT, "linux")
    gate_records.need(args.source_commit == before["source_commit"], "Native qualification source differs")
    args.output.mkdir(parents=True, exist_ok=True)
    args.build_dir.mkdir(parents=True, exist_ok=True)
    compiler = subprocess.check_output([args.compiler, "--version"], text=True, timeout=30)
    compiler_file = args.output / "native-compiler.txt"
    compiler_file.write_text(compiler, encoding="utf-8")
    receipt = {"schema": "pixelflyers-native-executed-gates-v1", "source_commit": args.source_commit,
               "native_inputs_sha256": input_digest(before["source_inputs"]), "platform": os.name,
               "compiler_sha256": sha(compiler_file), "cases": [], "passed": False,
               "scope": "Actual standalone native units from the same captured sources; shared-library execution is recorded separately."}
    path = args.output / "native-qualification.json"
    for mode, flags in FLAGS.items():
        for suite in SUITES:
            identity = suite + "-" + mode
            executable = args.build_dir / ("pxf-" + identity)
            executable.unlink(missing_ok=True)
            log = args.output / ("native-" + identity + ".log")
            compile_log = args.output / ("native-" + identity + "-compile.log")
            sources = {name: sha(ROOT / name) for name in source_files(suite)}
            command = [args.compiler, *compiler_arguments(suite, mode), str(executable)]
            environment_options = execution_environment(suite)
            environment = os.environ | environment_options
            row = {"suite": suite, "mode": mode, "flags": flags, "source_files": sources,
                   "compile_command": command, "execution_environment": environment_options, "passed": False}
            begun = time.monotonic()
            try:
                with compile_log.open("w", encoding="utf-8") as stream:
                    compiled = subprocess.run(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                              timeout=600 if suite == "material_baseline" else 180)
                row["compile_exit_code"] = compiled.returncode
                gate_records.need(compiled.returncode == 0 and executable.is_file(), "Native compilation failed")
                row["executable_sha256"] = sha(executable)
                with log.open("w", encoding="utf-8") as stream:
                    process = subprocess.run([str(executable)], cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
                                             env=environment, timeout=120)
                row["exit_code"] = process.returncode
                gate_records.need(process.returncode == 0, "Native witness returned a failure exit code")
                row["completion"] = gate_records.native_result(suite, log.read_text(encoding="utf-8", errors="replace"))
                gate_records.need(sources == {name: sha(ROOT / name) for name in sources}, "Native test source changed during execution")
                row["passed"] = True
            except (ValueError, subprocess.TimeoutExpired) as error:
                row["reason"] = str(error)
            row["wall_seconds"] = round(time.monotonic() - begun, 6)
            row["log_sha256"] = sha(log) if log.is_file() else None
            row["compile_log_sha256"] = sha(compile_log) if compile_log.is_file() else None
            receipt["cases"].append(row)
            path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
            print(json.dumps(row), flush=True)
    gate_records.need(native_manifest.capture(ROOT, "linux") == before, "Native sources changed during qualification")
    receipt["passed"] = all(row["passed"] for row in receipt["cases"])
    path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    return receipt


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compiler", default="g++-13")
    parser.add_argument("--source-commit", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--build-dir", type=Path, required=True)
    arguments = parser.parse_args()
    arguments.output = arguments.output.resolve()
    arguments.build_dir = arguments.build_dir.resolve()
    raise SystemExit(0 if run(arguments)["passed"] else 1)
