#!/usr/bin/env python3
"""Replay retained, hash-verified Wasm modules with the unsigned JS trace fix.

No Rust or native target is rebuilt. Original signed traces remain unchanged.
All output belongs under a new --work-dir; compact evidence goes to --output.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import time

LABELS = ("wasm_deterministic", "wasm_simd128_deterministic", "wasm_parallel_deterministic")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def file_sha(path: Path) -> str:
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--original-results", required=True, type=Path)
    ap.add_argument("--original-artifacts", required=True, type=Path)
    ap.add_argument("--source-commit", required=True)
    ap.add_argument("--run-id", required=True, type=int)
    ap.add_argument("--work-dir", required=True, type=Path)
    ap.add_argument("--output", required=True, type=Path)
    args = ap.parse_args()
    here = Path(__file__).resolve().parent
    original_bytes = args.original_results.read_bytes()
    original = json.loads(original_bytes)
    ticks = original["ticks"]
    if original.get("schema") != "cybersand-rapier-backend-platform-probe/v1":
        raise SystemExit("Unexpected original result schema")
    if len(args.source_commit) != 40 or any(c not in "0123456789abcdef" for c in args.source_commit):
        raise SystemExit("An exact original Git commit is required")
    args.work_dir.mkdir(parents=True, exist_ok=True)
    artifact_dir = args.work_dir / "artifacts"
    log_dir = args.work_dir / "command-output"
    artifact_dir.mkdir(exist_ok=True)
    log_dir.mkdir(exist_ok=True)
    node = shutil.which("node")
    if not node:
        raise SystemExit("Node is required")
    node_path = Path(node).resolve()
    wrapper = here / "run-wasm.mjs"
    identities = {name: file_sha(here / name)
                  for name in ("Cargo.toml", "Cargo.lock", "src/lib.rs", "src/main.rs", "run-wasm.mjs")}
    inputs_unchanged = all(identities[name] == original.get("source_sha256", {}).get(name)
                           for name in ("Cargo.toml", "Cargo.lock", "src/lib.rs", "src/main.rs"))
    report = {
        "schema": "cybersand-rapier-wasm-representation-replay/v1",
        "started_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "original_run_id": args.run_id, "original_source_commit": args.source_commit,
        "original_result_sha256": sha(original_bytes), "original_verdict": original.get("verdict"),
        "original_wrapper_sha256": original.get("source_sha256", {}).get("run-wasm.mjs"),
        "replay_source_sha256": identities,
        "replay_runner_sha256": file_sha(Path(__file__)),
        "node_executable": str(node_path), "node_executable_sha256": file_sha(node_path),
        "physics_source_and_lock_unchanged": inputs_unchanged,
        "ticks": ticks, "commands": [], "modules": {}, "checks": {},
        "limits": [
            "Replays the original Wasm binaries; no Rust or native compilation occurs.",
            "The corrected JS wrapper normalizes returned i32 words with >>> 0.",
            "Original signed traces and first-campaign verdict are preserved unchanged.",
            "Raw Node Wasm execution does not qualify a Godot side-module or browser deployment.",
        ],
    }

    def checkpoint() -> None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        temporary = args.output.with_suffix(".pending.json")
        temporary.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        temporary.replace(args.output)

    def execute(label: str, command: list[str], timeout: int = 45):
        env = os.environ.copy()
        env.pop("NODE_OPTIONS", None)
        start = time.monotonic()
        with subprocess.Popen(command, cwd=here, env=env, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, start_new_session=(os.name != "nt")) as process:
            try:
                stdout, stderr = process.communicate(timeout=timeout)
                status, timed_out = process.returncode, False
            except subprocess.TimeoutExpired:
                if os.name == "nt":
                    subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
                else:
                    os.killpg(process.pid, signal.SIGKILL)
                stdout, stderr = process.communicate()
                status, timed_out = None, True
        raw = stdout + b"\n--- STDERR ---\n" + stderr
        (log_dir / (label + ".txt")).write_bytes(raw)
        report["commands"].append({
            "label": label, "argv": command, "exit_code": status, "timed_out": timed_out,
            "timeout_seconds": timeout, "wall_seconds": round(time.monotonic() - start, 3),
            "raw_output_sha256": sha(raw), "raw_output_bytes": len(raw), "node_options_cleared": True,
        })
        checkpoint()
        return status, stdout

    checkpoint()
    if not inputs_unchanged:
        report["verdict"] = "REFUSED_DIFFERENT_PHYSICS_INPUTS"
        checkpoint()
        raise SystemExit(1)
    status, raw_version = execute("node_identity", [node, "-p", "JSON.stringify(process.versions)"], 15)
    if status != 0:
        raise SystemExit("Node identity command failed")
    report["node_versions"] = json.loads(raw_version)
    report["checks"]["same_node_version"] = "v" + report["node_versions"]["node"] == original.get("node_version")
    native = original.get("runs", {}).get("linux_deterministic_threads0_repeat0", {})
    expected_digest = native.get("digest")
    report["native_reference_digest"] = expected_digest
    for label in LABELS:
        module = args.original_artifacts / (label + ".wasm")
        expected = original.get("artifacts", {}).get(label, {})
        if not module.is_file():
            report["modules"][label] = {"status": "MISSING_MODULE"}
            report["checks"][label + "_module_identity"] = False
            checkpoint()
            continue
        module_hash = file_sha(module)
        identity = module_hash == expected.get("sha256") and module.stat().st_size == expected.get("bytes")
        report["checks"][label + "_module_identity"] = identity
        report["modules"][label] = {"sha256": module_hash, "bytes": module.stat().st_size,
                                    "original_artifact_receipt": expected}
        if not identity:
            checkpoint()
            continue
        status, stdout = execute(label, [node, str(wrapper), str(module.resolve()), str(ticks), "2"])
        if status != 0:
            report["checks"][label + "_executed"] = False
            checkpoint()
            continue
        value = json.loads(stdout)
        original_records = original.get("runs", {}).get(label, {}).get("records", [])
        checks = []
        for repeat, record in enumerate(value.get("records", [])):
            fields, rows = record.pop("trace_fields", None), record.pop("trace", None)
            valid = (isinstance(fields, list) and len(fields) == 16 and isinstance(rows, list)
                     and len(rows) == ticks and all(isinstance(row, list) and len(row) == 16
                     and all(isinstance(word, int) and 0 <= word <= 0xffffffff for word in row) for row in rows))
            if valid:
                valid = f"{(rows[-1][1] << 32) | rows[-1][0]:016x}" == record.get("digest")
            trace = {"schema": "rapier-platform-step-trace/v1", "fields": fields, "rows": rows,
                     "scope": "per-tick category digests and body-zero samples"}
            data = (json.dumps(trace, separators=(",", ":")) + "\n").encode()
            filename = f"{label}_repeat{repeat}.trace.json"
            (artifact_dir / filename).write_bytes(data)
            record["trace_receipt"] = {"file": filename, "sha256": sha(data), "bytes": len(data),
                                       "ticks": len(rows) if isinstance(rows, list) else 0,
                                       "valid_and_matches_final_digest": valid}
            old = original_records[repeat] if repeat < len(original_records) else {}
            receipt = old.get("trace_receipt", {})
            old_name = receipt.get("file", "")
            if not old_name or Path(old_name).name != old_name or "/" in old_name or "\\" in old_name:
                record["original_trace_error"] = "Missing or invalid original artifact basename"
                equivalent = False
            else:
                old_bytes = (args.original_artifacts / old_name).read_bytes()
                old_trace = json.loads(old_bytes)
                old_identity = sha(old_bytes) == receipt.get("sha256")
                normalized = [[word & 0xffffffff for word in row] for row in old_trace["rows"]]
                equivalent = old_identity and fields == old_trace["fields"] and rows == normalized
                record["original_trace_sha256_verified"] = old_identity
                record["signed_words_in_original_trace"] = sum(word < 0 for row in old_trace["rows"] for word in row)
                record["matches_original_after_u32_normalization"] = equivalent
                record["original_trace_sha256"] = sha(old_bytes)
            finite = (record.get("dynamic_bodies") == 128 and record.get("ticks") == ticks
                      and record.get("query_hits") == ticks and record.get("finite_values") == 1
                      and record.get("digest") == expected_digest == old.get("digest"))
            checks.append(valid and equivalent and finite)
        report["modules"][label]["runtime_result"] = value
        report["checks"][label + "_two_equal_finite_replays"] = len(checks) == 2 and all(checks)
        report["checks"][label + "_no_imports_or_shared_memory"] = value.get("imports") == [] and value.get("shared_memory") is False
        report["checks"][label + "_binary_unchanged_after_replay"] = file_sha(module) == module_hash
        if label == "wasm_parallel_deterministic":
            report["checks"]["parallel_is_one_thread_fallback"] = value.get("current_rayon_threads") == 1 and value.get("explicit_pool_status") == 2
        if label == "wasm_simd128_deterministic":
            report["checks"]["simd128_declared_by_module"] = "+simd128" in value.get("target_features", [])
        checkpoint()
    report["checks"]["node_executable_unchanged"] = file_sha(node_path) == report["node_executable_sha256"]
    report["checks"]["wrapper_unchanged"] = file_sha(wrapper) == identities["run-wasm.mjs"]
    report["verdict"] = "REPLAY_PASS" if report["checks"] and all(report["checks"].values()) else "INCOMPLETE_OR_FAILED"
    report["completed_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
    checkpoint()
    print(json.dumps({"verdict": report["verdict"], "checks": report["checks"]}))
    if report["verdict"] != "REPLAY_PASS":
        raise SystemExit(1)


if __name__ == "__main__":
    main()
