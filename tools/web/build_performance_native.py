#!/usr/bin/env python3
"""Build and attest the exact native/standalone-WASM performance executable.

The receipt joins actual input content, compiler command and emitted bytes.
An existing output is never overwritten, and changing inputs during compilation
cannot produce a successful build receipt. This does not export the Godot app.
"""
from __future__ import annotations

import argparse
import datetime
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time

from run_performance_native import ROOT, digest, source_identity

SOURCES = (
    "native/src/world.cpp", "native/src/material_rules.cpp",
    "native/src/scheduler_geometry.cpp", "native/src/settled_world_discovery.cpp",
    "tools/bench/web_performance_native.cpp",
)


def build_command(compiler: str, output: Path, profile: str, instrumented: bool,
                  compiler_args: list[str] | None = None) -> list[str]:
    command = [compiler, "-std=c++20", "-O3", "-DNDEBUG", "-I" + str(ROOT / "native/include")]
    if instrumented:
        command.append("-DCYBERSAND_PERFORMANCE_LAB")
    if profile == "native":
        command.append("-pthread")
    else:
        command += ["-fno-math-errno", "-fwasm-exceptions", "-sWASM_LEGACY_EXCEPTIONS=1",
                    "-sSUPPORT_LONGJMP=wasm", "-sENVIRONMENT=node", "-sWASM_BIGINT=1",
                    "-sALLOW_MEMORY_GROWTH=1", "-sINITIAL_MEMORY=134217728",
                    "-sMAXIMUM_MEMORY=2147483648", "-sSTACK_SIZE=5242880", "-sEXIT_RUNTIME=1"]
        if profile == "threaded":
            command += ["-pthread", "-sPTHREAD_POOL_SIZE=8"]
    return command + list(compiler_args or []) + [str(ROOT / path) for path in SOURCES] + ["-o", str(output)]


def emitted_files(output: Path, profile: str) -> list[Path]:
    if profile == "native":
        return [output] if output.is_file() else []
    return sorted(path for path in output.parent.glob(output.stem + ".*")
                  if path.is_file() and path.suffix in {".js", ".mjs", ".wasm", ".data"})


def stop_process(process: subprocess.Popen) -> None:
    if os.name == "posix":
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
    else:
        process.terminate()
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        if os.name == "posix":
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
        else:
            process.kill()
        process.wait(timeout=5)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--profile", choices=("native", "compat", "threaded"), required=True)
    parser.add_argument("--instrumented", action="store_true")
    parser.add_argument("--compiler-arg", action="append", default=[],
                        help="Additional recorded compiler flag; repeat with --compiler-arg=FLAG (no shell expansion)")
    parser.add_argument("--timeout", type=int, default=1800)
    args = parser.parse_args()
    if args.timeout < 1 or args.timeout > 3600:
        parser.error("timeout must be 1..3600 seconds")
    for flag in args.compiler_arg:
        if (not flag.startswith("-") or any(character in flag for character in "\x00\r\n")
                or flag in {"-c", "-E", "-S", "-fsyntax-only", "-o"}
                or flag.startswith(("-o", "--output", "-DCYBERSAND_PERFORMANCE_LAB", "-UCYBERSAND_PERFORMANCE_LAB"))):
            parser.error("compiler-arg must be a compile flag without output/mode/instrumentation overrides")
    output = args.output.resolve()
    receipt_path = Path(str(output) + ".build.json")
    log_path = Path(str(output) + ".build.log")
    if any(path.exists() for path in (output, receipt_path, log_path)):
        parser.error("use a fresh output path; existing build evidence is preserved")
    if args.profile != "native" and output.suffix not in {".js", ".mjs"}:
        parser.error("standalone WASM output must end in .js or .mjs")
    if emitted_files(output, args.profile):
        parser.error("matching emitted files already exist; use a fresh output stem")
    compiler = shutil.which(args.compiler)
    if not compiler:
        parser.error("compiler is not available: " + args.compiler)
    output.parent.mkdir(parents=True, exist_ok=True)
    command = build_command(compiler, output, args.profile, args.instrumented, args.compiler_arg)
    report = {
        "schema": "cybersand-web-performance-build-v1", "status": "building",
        "created_at_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "profile": args.profile, "instrumented": args.instrumented,
        "source": source_identity(), "source_unchanged": False,
        "builder_sha256": digest(Path(__file__).resolve()), "compiler": compiler,
        "additional_compiler_args": args.compiler_arg,
        "command": command, "cwd": str(ROOT), "timeout_seconds": args.timeout,
        "binaries": {}, "errors": [],
        "scope": "Actual private-World executable compilation. Node WASM is not a browser/Godot export; performance and correctness require separately retained executions.",
    }
    save = lambda: receipt_path.write_text(json.dumps(report, indent=2) + "\n")
    save()
    start = time.monotonic()
    try:
        banner = subprocess.run([compiler, "--version"], cwd=ROOT, capture_output=True,
                                text=True, timeout=30)
        report["compiler_version"] = {"exit_code": banner.returncode,
                                      "stdout": banner.stdout, "stderr": banner.stderr}
        if banner.returncode:
            raise RuntimeError("compiler version command failed")
        print("Compiling " + args.profile + (" with laboratory instrumentation" if args.instrumented else " with existing counters"), flush=True)
        print(json.dumps({"command": command}), flush=True)
        with log_path.open("w", encoding="utf-8") as log:
            process = subprocess.Popen(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                       start_new_session=os.name == "posix")
            try:
                report["exit_code"] = process.wait(timeout=args.timeout)
            except subprocess.TimeoutExpired:
                stop_process(process)
                report["exit_code"] = process.returncode
                report["errors"].append("compiler exceeded its recorded wall timeout")
        if report.get("exit_code") != 0:
            report["errors"].append("compiler did not finish successfully")
        report["source_after"] = source_identity()
        report["source_unchanged"] = report["source"]["inputs_sha256"] == report["source_after"]["inputs_sha256"]
        if not report["source_unchanged"]:
            report["errors"].append("source content changed during compilation")
        files = emitted_files(output, args.profile)
        report["binaries"] = {path.name: digest(path) for path in files}
        if not output.is_file():
            report["errors"].append("requested executable was not emitted")
        if args.profile != "native" and not output.with_suffix(".wasm").is_file():
            report["errors"].append("WASM payload was not emitted")
    except (OSError, subprocess.SubprocessError, RuntimeError, ValueError) as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        report["build_wall_ms"] = (time.monotonic() - start) * 1000
        if log_path.is_file():
            report["compiler_log"] = {"path": log_path.name, "sha256": digest(log_path),
                                      "bytes": log_path.stat().st_size}
        report["status"] = "failed" if report["errors"] else "complete"
        save()
    print(json.dumps({"status": report["status"], "receipt": str(receipt_path),
                      "binaries": report["binaries"], "errors": report["errors"]}), flush=True)
    if report["errors"] and log_path.is_file():
        print(log_path.read_text(encoding="utf-8", errors="replace")[-12000:], file=sys.stderr)
    return int(report["status"] != "complete")


if __name__ == "__main__":
    raise SystemExit(main())
