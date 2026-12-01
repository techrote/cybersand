#!/usr/bin/env python3
"""Build/run finite platform probes, preserving commands and structured outcomes.

Requires Rust with wasm32-unknown-unknown and x86_64-pc-windows-msvc std targets,
Cargo and Node on PATH. Logs/build outputs stay in --work-dir, outside the repo.
No Godot, browser, owner physical runtime, or production package is qualified here.
"""
from __future__ import annotations

import argparse
import datetime as dt
import gzip
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import signal
import subprocess
import time


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--work-dir", required=True, type=Path)
    ap.add_argument("--output", required=True, type=Path)
    ap.add_argument("--ticks", type=int, default=768)
    ap.add_argument("--resume", action="store_true", help="Retain checkpoint and retry unfinished profiles")
    ap.add_argument("--jobs", type=int, default=1, help="Bound compiler concurrency")
    ap.add_argument("--native-only", action="store_true", help="Native execution plus feature guard; useful on Windows")
    ap.add_argument("--low-memory", action="store_true", help="Opt1/no-LTO dependencies; Rapier opt0/256 codegen units")
    ap.add_argument("--only", default="all", choices=(
        "all", "wasm_deterministic", "wasm_simd128_deterministic", "wasm_parallel_deterministic",
        "windows_msvc_typecheck", "reject_determinism_simd8",
    ), help="Run one unfinished arm while preserving an existing checkpoint")
    args = ap.parse_args()
    here = Path(__file__).resolve().parent
    work = args.work_dir.resolve()
    work.mkdir(parents=True, exist_ok=True)
    logs = work / "command-output"
    artifacts = work / "artifacts"
    logs.mkdir(exist_ok=True)
    artifacts.mkdir(exist_ok=True)
    target = work / "target"
    source_hashes = {
        str(p.relative_to(here)): digest(p.read_bytes())
        for p in [here / "Cargo.toml", here / "Cargo.lock", here / "src/lib.rs",
                  here / "src/main.rs", here / "run-wasm.mjs", here / "run_matrix.py"]
    }
    native_prefix = "windows" if os.name == "nt" else "linux"
    env = os.environ.copy()
    if args.jobs < 1:
        raise SystemExit("--jobs must be positive")
    if args.native_only and args.only != "all":
        raise SystemExit("Use either --native-only or --only")
    env.update(CARGO_TARGET_DIR=str(target), CARGO_BUILD_JOBS=str(args.jobs), RAYON_NUM_THREADS="4")
    profile_overrides = {}
    if args.low_memory:
        profile_overrides = {
            "CARGO_PROFILE_RELEASE_OPT_LEVEL": "1", "CARGO_PROFILE_RELEASE_LTO": "false",
            "CARGO_PROFILE_RELEASE_CODEGEN_UNITS": "16", "CARGO_PROFILE_DEV_DEBUG": "0",
        }
        env.update(profile_overrides)
    cargo_prefix = ["cargo"]
    if args.low_memory:
        cargo_prefix += ["--config", "profile.release.package.rapier2d.opt-level=0",
                         "--config", "profile.release.package.rapier2d.codegen-units=256"]
    report = {
        "schema": "cybersand-rapier-backend-platform-probe/v1",
        "fixture_revision": "bounded-step-trace-v2",
        "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "scope": "Raw Rapier kernel; no Godot integration or owner physical qualification",
        "host": platform.platform(),
        "ticks": args.ticks,
        "environment": {"CARGO_BUILD_JOBS": str(args.jobs), "RAYON_NUM_THREADS": "4"},
        "commands": [], "artifacts": {}, "runs": {}, "source_sha256": source_hashes,
    }
    if args.resume and args.output.exists():
        report = json.loads(args.output.read_text())
        if report["ticks"] != args.ticks:
            raise SystemExit("Resume tick count must match checkpoint")
        for name in ("Cargo.toml", "Cargo.lock", "src/lib.rs", "src/main.rs", "run-wasm.mjs"):
            if report.get("source_sha256", {}).get(name) != source_hashes[name]:
                raise SystemExit("Resume source differs: " + name + "; use a new output, preserving history")
        report.setdefault("resumptions_utc", []).append(dt.datetime.now(dt.timezone.utc).isoformat())
    report.setdefault("invocations", []).append({
        "utc": dt.datetime.now(dt.timezone.utc).isoformat(), "only": args.only,
        "native_only": args.native_only, "low_memory": args.low_memory,
        "profile_overrides": profile_overrides, "cargo_prefix": cargo_prefix,
        "source_sha256": source_hashes,
        "compiler_environment": {key: value for key, value in env.items()
                                 if key.startswith("CARGO_PROFILE_") or key in (
                                     "RUSTC", "RUSTC_WRAPPER", "RUSTC_WORKSPACE_WRAPPER",
                                     "RUSTUP_TOOLCHAIN", "CARGO_TARGET_DIR")},
    })

    def checkpoint() -> None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        pending = args.output.with_suffix(".pending.json")
        pending.write_text(json.dumps(report, indent=2) + "\n")
        pending.replace(args.output)

    def command(label: str, cmd: list[str], timeout: int = 600, flags: str = ""):
        command_env = env.copy()
        command_env.pop("RUSTFLAGS", None)
        command_env.pop("CARGO_ENCODED_RUSTFLAGS", None)
        if flags:
            command_env["RUSTFLAGS"] = flags
        start = time.monotonic()
        with subprocess.Popen(cmd, cwd=here, env=command_env, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, start_new_session=(os.name != "nt")) as process:
            try:
                stdout, stderr = process.communicate(timeout=timeout)
                status, timed_out = process.returncode, False
            except subprocess.TimeoutExpired:
                if os.name != "nt":
                    os.killpg(process.pid, signal.SIGKILL)
                else:
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
                stdout, stderr = process.communicate()
                status, timed_out = None, True
        raw = stdout + b"\n--- STDERR ---\n" + stderr
        (logs / (label + f"-{len(report['commands']):03d}.txt")).write_bytes(raw)
        entry = {"label": label, "argv": cmd, "rustflags": flags, "cargo_build_jobs": args.jobs,
                 "profile_overrides": profile_overrides,
                 "timeout_seconds": timeout, "exit_code": status,
                 "timed_out": timed_out, "wall_seconds": round(time.monotonic() - start, 3),
                 "raw_output_sha256": digest(raw), "raw_output_bytes": len(raw)}
        if status not in (0, None):
            entry["diagnostic_head"] = stderr.decode(errors="replace")[:1800]
            entry["diagnostic_tail"] = stderr.decode(errors="replace")[-2400:]
        report["commands"].append(entry)
        checkpoint()
        print(json.dumps({"command": label, "exit_code": status, "timeout": timed_out}), flush=True)
        if status != 0 and (b"No space left on device" in stderr or b"SIGKILL" in stderr):
            report["verdict"] = "RESOURCE_BLOCKED"
            report["last_resource_failure"] = {
                "label": label,
                "observed": "ENOSPC" if b"No space left on device" in stderr else "external SIGKILL",
                "interpretation": "No target compatibility conclusion from an incomplete compiler invocation",
            }
            checkpoint()
            raise SystemExit("Resource failure; preserve checkpoint and resume after capacity recovery")
        return status, stdout.decode(errors="replace")

    checkpoint()
    for label, cmd in [("rustc_version", ["rustc", "-Vv"]),
                       ("cargo_version", ["cargo", "-V"]),
                       ("node_version", ["node", "--version"])]:
        status, output = command(label, cmd, 20)
        report[label] = output.strip()
        if status != 0:
            raise SystemExit("Required tool unavailable: " + label)

    def preserve(label: str, source: Path) -> Path:
        dest = artifacts / (label + source.suffix)
        shutil.copyfile(source, dest)
        if source.suffix != ".wasm":
            dest.chmod(0o755)
        data = dest.read_bytes()
        report["artifacts"][label] = {
            "bytes": len(data), "gzip9_bytes": len(gzip.compress(data, compresslevel=9, mtime=0)),
            "sha256": digest(data),
        }
        checkpoint()
        return dest

    def preserve_trace(label: str, record: dict) -> None:
        fields = record.pop("trace_fields", None)
        trace = record.pop("trace", None)
        valid = (isinstance(fields, list) and len(fields) == 16
                 and isinstance(trace, list) and len(trace) == args.ticks
                 and all(isinstance(row, list) and len(row) == len(fields)
                         and all(isinstance(value, int) and 0 <= value <= 0xffffffff for value in row)
                         for row in trace))
        if valid:
            valid = f"{(trace[-1][1] << 32) | trace[-1][0]:016x}" == record.get("digest")
        trace_document = {"schema": "rapier-platform-step-trace/v1", "fields": fields,
                          "rows": trace, "scope": "per-tick category digests and body-zero samples"}
        data = (json.dumps(trace_document, separators=(",", ":")) + "\n").encode()
        path = artifacts / (label + ".trace.json")
        path.write_bytes(data)
        record["trace_receipt"] = {"file": path.name, "sha256": digest(data),
                                   "bytes": len(data), "ticks": len(trace) if isinstance(trace, list) else 0,
                                   "valid_and_matches_final_digest": valid}

    def build_native(label: str, features: list[str], thread_counts: list[int]):
        if all(f"{label}_threads{threads}_repeat{repeat}" in report["runs"]
               for threads in thread_counts for repeat in range(2)):
            return
        cmd = [*cargo_prefix, "build", "--release", "--locked", *features]
        status, _ = command(label + "_build", cmd)
        if status != 0:
            return
        executable = preserve(label, target / ("release/native-probe.exe" if os.name == "nt" else "release/native-probe"))
        for threads in thread_counts:
            for repeat in range(2):
                key = f"{label}_threads{threads}_repeat{repeat}"
                status, output = command(key, [str(executable), str(args.ticks), str(threads)], 45)
                if status == 0:
                    report["runs"][key] = json.loads(output)
                    preserve_trace(key, report["runs"][key])
                    checkpoint()

    if args.only == "all":
        build_native(native_prefix + "_deterministic", [], [0])
        build_native(native_prefix + "_parallel_deterministic", ["--features", "parallel"], [1, 2, 4])

    for label, features, flags in [
        ("wasm_deterministic", [], ""),
        ("wasm_simd128_deterministic", [], "-C target-feature=+simd128"),
        ("wasm_parallel_deterministic", ["--features", "parallel"], ""),
    ]:
        if args.native_only:
            break
        if args.only not in ("all", label):
            continue
        status, _ = command(label + "_build", [*cargo_prefix, "build", "--release", "--locked",
                           "--target", "wasm32-unknown-unknown", "--lib", *features], flags=flags)
        if status != 0:
            continue
        module = preserve(label, target / "wasm32-unknown-unknown/release/rapier_platform_probe.wasm")
        status, output = command(label + "_run", ["node", "run-wasm.mjs", str(module),
                                str(args.ticks), "2"], 45)
        if status == 0:
            report["runs"][label] = json.loads(output)
            for index, record in enumerate(report["runs"][label].get("records", [])):
                preserve_trace(f"{label}_repeat{index}", record)
            checkpoint()

    if not args.native_only and args.only in ("all", "windows_msvc_typecheck"):
        command("windows_msvc_typecheck", [*cargo_prefix, "check", "--locked", "--target",
                "x86_64-pc-windows-msvc", "--features", "parallel", "--lib"])
    if args.only in ("all", "reject_determinism_simd8"):
        command("reject_determinism_simd8", [*cargo_prefix, "check", "--locked", "--features", "simd8", "--lib"])
    report["source_sha256"] = source_hashes
    expected_native = [
        f"{native_prefix}_deterministic_threads0_repeat{repeat}" for repeat in range(2)
    ] + [
        f"{native_prefix}_parallel_deterministic_threads{threads}_repeat{repeat}"
        for threads in (1, 2, 4) for repeat in range(2)
    ]
    native = [report["runs"].get(name) for name in expected_native]
    reference = native[0]["digest"] if native[0] else None

    def valid(record):
        return bool(record and record.get("digest") == reference
                    and record.get("dynamic_bodies") == 128
                    and record.get("ticks") == args.ticks
                    and record.get("query_hits") == args.ticks
                    and record.get("finite_values") == 1)

    checks = {"eight_native_runs_match": all(valid(record) for record in native)}
    checks["eight_native_trace_exports_consistent"] = all(
        record and record.get("trace_receipt", {}).get("valid_and_matches_final_digest")
        for record in native)
    if not args.native_only:
        for label in ("wasm_deterministic", "wasm_simd128_deterministic", "wasm_parallel_deterministic"):
            result = report["runs"].get(label, {})
            checks[label + "_matches_native"] = (
                len(result.get("records", [])) == 2 and all(valid(record) for record in result["records"])
            )
            checks[label + "_no_imports_or_shared_memory"] = bool(
                result and result.get("imports") == [] and result.get("shared_memory") is False
            )
            checks[label + "_trace_exports_consistent"] = bool(
                result.get("records") and all(record.get("trace_receipt", {}).get(
                    "valid_and_matches_final_digest") for record in result["records"]))
        parallel_wasm = report["runs"].get("wasm_parallel_deterministic", {})
        checks["wasm_parallel_is_single_thread_fallback"] = (
            parallel_wasm.get("current_rayon_threads") == 1
            and parallel_wasm.get("explicit_pool_status") == 2
        )
        checked = [item for item in report["commands"] if item["label"] == "windows_msvc_typecheck"]
        checks["windows_msvc_typecheck"] = bool(checked and checked[-1]["exit_code"] == 0)
    guarded = [item for item in report["commands"] if item["label"] == "reject_determinism_simd8"]
    checks["simd8_determinism_rejected_for_intended_reason"] = bool(
        guarded and guarded[-1]["exit_code"] not in (0, None)
        and "8-lanes SIMD cannot be enabled" in (
            guarded[-1].get("diagnostic_head", "") + guarded[-1].get("diagnostic_tail", "")
        )
    )
    report["checks"] = checks
    latest = {entry["label"]: entry for entry in report["commands"]}
    incomplete_resource_commands = [
        name for name, entry in latest.items()
        if entry["exit_code"] not in (0, None) and any(
            needle in (entry.get("diagnostic_head", "") + entry.get("diagnostic_tail", ""))
            for needle in ("No space left on device", "SIGKILL")
        )
    ]
    report["incomplete_resource_commands"] = incomplete_resource_commands
    report["verdict"] = (
        "PASS" if all(checks.values()) else
        "RESOURCE_BLOCKED" if incomplete_resource_commands else "INCOMPLETE_OR_FAILED"
    )
    report["completed_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    checkpoint()
    if report["verdict"] != "PASS":
        raise SystemExit(1)


if __name__ == "__main__":
    main()
