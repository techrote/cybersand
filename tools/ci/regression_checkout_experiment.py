#!/usr/bin/env python3
"""Measure registered archive-only sparse checkout; never grant game qualification."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import shutil
import statistics
import subprocess
import sys
import time
from performance_history import strict_json
from ci_run_metrics import elapsed

SCHEMA = "ci-regression-checkout-trial-v1"
POLICY_SCHEMA = "ci-regression-archive-exclusions-v1"
POLICY_PATH = "tools/ci/regression_checkout_policy.json"
ORDERS = {"Linux": ("full", "sparse", "sparse", "full", "full", "sparse"),
          "Windows": ("sparse", "full", "full", "sparse", "sparse", "full")}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def memory_snapshot():
    if platform.system() == "Linux":
        fields = {}
        for line in Path("/proc/meminfo").read_text().splitlines():
            key, value = line.split(":", 1)
            if key in {"MemTotal", "MemAvailable", "SwapTotal", "SwapFree"}:
                fields[key] = int(value.split()[0]) * 1024
        return {"scope": "point-in-time-not-peak", "bytes": fields}
    if platform.system() == "Windows":
        import ctypes
        class MemoryStatus(ctypes.Structure):
            _fields_ = [("length", ctypes.c_uint32), ("load", ctypes.c_uint32)] + [
                (name, ctypes.c_uint64) for name in ("total_physical", "available_physical", "total_pagefile", "available_pagefile", "total_virtual", "available_virtual", "available_extended_virtual")]
        status = MemoryStatus()
        status.length = ctypes.sizeof(status)
        if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
            raise ValueError("Windows memory observation unavailable")
        return {"scope": "point-in-time-not-peak", "bytes": {"MemTotal": status.total_physical, "MemAvailable": status.available_physical}}
    return {"scope": "unavailable", "bytes": {}}


def cpu_description():
    if platform.system() == "Linux":
        return next((line.split(":", 1)[1].strip() for line in Path("/proc/cpuinfo").read_text().splitlines()
                     if line.startswith("model name")), "unavailable")
    return platform.processor()


def git(root, *arguments, optional=False):
    env = os.environ.copy()
    for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_NAMESPACE", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES"):
        env.pop(key, None)
    result = subprocess.run(["git", "-C", str(root), *arguments], capture_output=True, env=env, timeout=180)
    if result.returncode and not optional:
        raise ValueError("Git input check failed: " + " ".join(arguments) + ": " + result.stderr.decode(errors="replace")[-2000:])
    return result.stdout


def read_policy(root):
    raw = (root / POLICY_PATH).read_bytes()
    value = strict_json(raw)
    paths = value.get("excluded_archives") if isinstance(value, dict) else None
    if (not isinstance(value, dict) or set(value) != {"schema", "excluded_archives"}
            or value["schema"] != POLICY_SCHEMA or not isinstance(paths, list)
            or not 1 <= len(paths) <= 64 or any(not isinstance(p, str) for p in paths)
            or len(set(paths)) != len(paths)):
        raise ValueError("Invalid bounded archive exclusion policy")
    for path in paths:
        if ".." in path.split("/") or not re.fullmatch(r"docs/research/ambient-002/evidence/[A-Za-z0-9._/-]+\.zip\.part-[0-9]+", path):
            raise ValueError("Only registered Ambient historical ZIP chunks may be excluded")
    return set(paths), sha(raw)


def inspect_checkout(root, expected_source, mode):
    """Check retained history and exact materialization before executing inputs."""
    root = root.resolve()
    if not re.fullmatch(r"[0-9a-f]{40}", expected_source) or mode not in {"full", "sparse"}:
        raise ValueError("Explicit source and full/sparse arm required")
    if Path(git(root, "rev-parse", "--show-toplevel").decode().strip()).resolve() != root:
        raise ValueError("Checkout root is not the registered repository root")
    source = git(root, "rev-parse", "HEAD").decode().strip()
    if source != expected_source:
        raise ValueError("Checkout differs from frozen execution source")
    if git(root, "rev-parse", "--is-shallow-repository").strip() != b"false":
        raise ValueError("Full retained ancestry is mandatory")
    object_start = time.monotonic()
    objects = git(root, "rev-list", "--objects", "--no-object-names", "--missing=print", "HEAD").splitlines()
    if not objects or any(not re.fullmatch(rb"[0-9a-f]{40}", oid) for oid in objects):
        raise ValueError("Missing or invalid historical Git object; no lazy-fetch assumption admitted")
    objects = sorted(set(objects))
    object_seconds = time.monotonic() - object_start
    excluded, policy_hash = read_policy(root)
    tracked, skipped = set(), set()
    for item in git(root, "ls-files", "-v", "-z").split(b"\0"):
        if not item:
            continue
        if item[:2] not in (b"H ", b"S "):
            raise ValueError("Unmerged, assumed-unchanged or unsupported tracked-file state")
        name = item[2:].decode("utf-8")
        if name in tracked:
            raise ValueError("Duplicate tracked-file inventory")
        tracked.add(name)
        if item.startswith(b"S "):
            skipped.add(name)
    if not excluded <= tracked:
        raise ValueError("Registered excluded archive is absent from frozen source")
    expected_skips = excluded if mode == "sparse" else set()
    if skipped != expected_skips:
        raise ValueError("Sparse index differs from the exact registered archive inventory")
    for name in sorted(tracked):
        path = root / name
        present = path.exists() or path.is_symlink()
        if present == (name in expected_skips):
            raise ValueError("Tracked materialization differs from registered arm: " + name)
    if git(root, "status", "--porcelain=v1", "--untracked-files=no"):
        raise ValueError("Tracked source or index differs from frozen commit")
    tree = git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    manifest = git(root, "ls-tree", "-r", "-z", "--full-tree", "HEAD")
    fetched_refs = git(root, "for-each-ref", "--sort=refname", "--format=%(refname)%00%(objectname)")
    git_dir = Path(git(root, "rev-parse", "--absolute-git-dir").decode().strip())
    return {"commit": source, "tree": tree, "policy_sha256": policy_hash,
            "head_tree_manifest_sha256": sha(manifest), "reachable_object_count": len(objects),
            "reachable_object_inventory_sha256": sha(b"\n".join(objects) + b"\n"),
            "fetched_ref_count": len(fetched_refs.splitlines()), "fetched_refs_sha256": sha(fetched_refs),
            "object_completeness_check_seconds": round(object_seconds, 6),
            "complete_retained_history": True, "tracked_files": len(tracked),
            "skipped_archives": sorted(skipped),
            "materialized_tracked_bytes": sum((root / name).lstat().st_size for name in tracked - expected_skips),
            "git_directory_bytes": sum(p.stat().st_size for p in git_dir.rglob("*") if p.is_file()),
            "observed_partial_clone_filter": git(root, "config", "--get", "remote.origin.partialclonefilter", optional=True).decode().strip() or None}


def run_input_control(root, command, log):
    started = time.monotonic()
    with log.open("wb") as output:
        result = subprocess.run(command, cwd=root, stdout=output, stderr=subprocess.STDOUT, timeout=240)
    if result.returncode:
        raise ValueError("Required source-input control failed; original log: " + log.name)
    return round(time.monotonic() - started, 6)


def inspect_trial(args):
    observed_end = time.monotonic()
    started = strict_json(args.started.read_bytes())
    if (not isinstance(started, dict) or started.get("mode") != args.mode or started.get("sequence") != args.sequence
            or type(started.get("monotonic_seconds")) not in (int, float)
            or not math.isfinite(started["monotonic_seconds"]) or not 0 <= started["monotonic_seconds"] <= observed_end):
        raise ValueError("Missing or inconsistent original arm start observation")
    root = args.root.resolve()
    args.output = args.output.resolve()
    if args.output.is_relative_to(root):
        raise ValueError("Original observations must remain outside the bounded-cleanup checkout")
    report = {"schema": SCHEMA, "status": "failed", "mode": args.mode, "sequence": args.sequence,
              "checkout_envelope_seconds": round(observed_end - started["monotonic_seconds"], 6),
              "host": {"os": platform.system(), "architecture": platform.machine(), "cpu": cpu_description(),
                       "logical_cpus": os.cpu_count(), "name_sha256": sha(platform.node().encode())},
              "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "qualification": "input-preparation-only-not-behavioral-qualification"}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    try:
        guard_start = time.monotonic()
        report["memory_after_checkout"] = memory_snapshot()
        report["disk_free_bytes_before_checkout"] = started.get("disk_free_bytes")
        report["checkout"] = inspect_checkout(root, args.expect_source, args.mode)
        report["guard_seconds"] = round(time.monotonic() - guard_start, 6)
        log_prefix = args.output.with_suffix("")
        report["compatibility_seconds"] = run_input_control(root,
            [sys.executable, "tools/material_catalogue/compatibility.py", "--check"],
            log_prefix.with_name(log_prefix.name + "-compatibility.log"))
        plan_path = log_prefix.with_name(log_prefix.name + "-plan.json")
        report["plan_seconds"] = run_input_control(root,
            [sys.executable, "tools/ci/godot_job_plan.py", "--output", str(plan_path)],
            log_prefix.with_name(log_prefix.name + "-plan.log"))
        plan = strict_json(plan_path.read_bytes())
        if set(plan) != {"linux", "windows"} or any(p["source"]["commit"] != args.expect_source for p in plan.values()):
            raise ValueError("Execution plan differs from frozen source")
        report["plan_sha256"] = sha(encode(plan))
        report["case_counts"] = {key: part["case_count"] for key, part in plan.items()}
        report["shard_counts"] = {key: part["shard_count"] for key, part in plan.items()}
        # Read this arm's physical inputs using this arm's implementation.
        code = "import json,sys;sys.path.insert(0,'tools/ci');import run_godot_regressions as r;print(json.dumps(r.tested_inputs(r.ROOT),sort_keys=True))"
        result = subprocess.run([sys.executable, "-c", code], cwd=root, capture_output=True, timeout=120, check=True)
        protected = strict_json(result.stdout)
        report["protected_input_count"] = len(protected)
        report["protected_input_sha256"] = sha(encode(protected))
        report["disk_free_bytes_after_controls"] = shutil.disk_usage(root).free
        report["memory_after_controls"] = memory_snapshot()
        report["control_envelope_seconds"] = round(time.monotonic() - guard_start, 6)
        report["validated_preparation_seconds"] = round(time.monotonic() - started["monotonic_seconds"], 6)
        report["status"] = "passed"
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = str(error)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({k: report[k] for k in ("status", "mode", "sequence", "checkout_envelope_seconds", "qualification")}, sort_keys=True))
    return 0 if report["status"] == "passed" else 1


def reduce_trials(paths, *, expected_source, expected_tree, run_id, attempt, policy):
    if len(paths) != 6 or len(set(paths)) != 6:
        raise ValueError("Exactly six distinct original trial receipts are required")
    buffers = {p: p.read_bytes() for p in paths}
    rows = sorted((strict_json(data) for data in buffers.values()), key=lambda r: r["sequence"])
    if any(type(r["sequence"]) is not int for r in rows) or [r["sequence"] for r in rows] != list(range(1, 7)):
        raise ValueError("Missing, duplicate or unexpected trial sequence")
    first = rows[0]
    excluded, policy_hash = policy
    if (not re.fullmatch(r"[0-9a-f]{40}", expected_source)
            or not re.fullmatch(r"[0-9a-f]{40}", expected_tree)
            or first.get("checkout", {}).get("commit") != expected_source
            or first.get("checkout", {}).get("tree") != expected_tree
            or str(first.get("run_id")) != str(run_id) or str(first.get("run_attempt")) != str(attempt)):
        raise ValueError("Original trial differs from registered execution source/run/attempt")
    order = ORDERS.get(first.get("host", {}).get("os"))
    if order is None or tuple(r["mode"] for r in rows) != order:
        raise ValueError("Wrong predeclared platform arm order")
    if not re.fullmatch(r"[1-9][0-9]*", str(first.get("run_id", ""))) or not re.fullmatch(r"[1-9][0-9]*", str(first.get("run_attempt", ""))):
        raise ValueError("Original run and attempt identity required")
    for row in rows:
        if row.get("schema") != SCHEMA or row.get("status") != "passed":
            raise ValueError("Failed or incomplete original trial")
        for field in ("host", "run_id", "run_attempt", "plan_sha256", "protected_input_sha256", "protected_input_count", "case_counts", "shard_counts"):
            if row.get(field) != first.get(field) or row.get(field) is None:
                raise ValueError("Trial source-input/host/run identity mismatch: " + field)
        for field in ("commit", "tree", "policy_sha256", "head_tree_manifest_sha256", "reachable_object_count", "reachable_object_inventory_sha256", "tracked_files"):
            if row["checkout"].get(field) != first["checkout"].get(field) or row["checkout"].get(field) is None:
                raise ValueError("Trial retained-source identity mismatch: " + field)
        if row["checkout"].get("complete_retained_history") is not True:
            raise ValueError("Incomplete original history")
        checkout = row["checkout"]
        expected_skips = sorted(excluded) if row["mode"] == "sparse" else []
        if checkout.get("policy_sha256") != policy_hash or checkout.get("skipped_archives") != expected_skips:
            raise ValueError("Original trial used another exclusion policy or sparse inventory")
        for field in ("reachable_object_count", "tracked_files", "materialized_tracked_bytes", "git_directory_bytes"):
            if type(checkout.get(field)) is not int or checkout[field] < 1:
                raise ValueError("Missing positive source-input inventory: " + field)
        if (type(row.get("protected_input_count")) is not int or row["protected_input_count"] < 1
                or row["protected_input_count"] > checkout["tracked_files"]):
            raise ValueError("Missing or contradictory protected-input inventory")
        for field in ("policy_sha256", "head_tree_manifest_sha256", "reachable_object_inventory_sha256"):
            if not re.fullmatch(r"[0-9a-f]{64}", str(checkout.get(field, ""))):
                raise ValueError("Malformed original source digest: " + field)
        if checkout.get("fetched_refs_sha256") is not None and not re.fullmatch(r"[0-9a-f]{64}", checkout["fetched_refs_sha256"]):
            raise ValueError("Malformed fetched-ref digest")
        for field in ("plan_sha256", "protected_input_sha256"):
            if not re.fullmatch(r"[0-9a-f]{64}", str(row.get(field, ""))):
                raise ValueError("Missing original input digest")
        if (not isinstance(row.get("case_counts"), dict) or set(row["case_counts"]) != {"linux", "windows"}
                or not isinstance(row.get("shard_counts"), dict) or set(row["shard_counts"]) != {"linux", "windows"}
                or any(type(v) is not int or v < 1 for group in (row["case_counts"], row["shard_counts"]) for v in group.values())):
            raise ValueError("Incomplete positive two-platform case/shard inventory")
        if any(row["shard_counts"][key] > row["case_counts"][key] for key in ("linux", "windows")):
            raise ValueError("More nonempty shards than cases")
        for field in ("checkout_envelope_seconds", "guard_seconds", "compatibility_seconds", "plan_seconds", "control_envelope_seconds", "validated_preparation_seconds"):
            value = row.get(field)
            if type(value) not in (int, float) or not math.isfinite(value) or value <= 0:
                raise ValueError("Invalid original timing: " + field)
        # Reported timers are rounded to six decimals. These are sequential,
        # nested scopes; a claimed saving cannot contradict their own sum.
        epsilon = 0.00001
        if row["control_envelope_seconds"] + epsilon < sum(row[key] for key in ("guard_seconds", "compatibility_seconds", "plan_seconds")):
            raise ValueError("Control envelope is shorter than its original constituent timings")
        if row["validated_preparation_seconds"] + epsilon < row["checkout_envelope_seconds"] + row["control_envelope_seconds"]:
            raise ValueError("Validated preparation is shorter than checkout plus controls")
    medians = {mode: {field: statistics.median(r[field] for r in rows if r["mode"] == mode)
                      for field in ("checkout_envelope_seconds", "guard_seconds", "compatibility_seconds", "plan_seconds", "control_envelope_seconds", "validated_preparation_seconds")}
               for mode in ("full", "sparse")}
    ref_hashes = {row["checkout"].get("fetched_refs_sha256") for row in rows}
    ref_status = "unavailable" if None in ref_hashes else "stable" if len(ref_hashes) == 1 else "changed-between-arms"
    return {"schema": "ci-regression-checkout-comparison-v1", "status": "complete-input-experiment",
            "qualification": "input-preparation-only-not-behavioral-qualification",
            "source": first["checkout"]["commit"], "tree": first["checkout"]["tree"],
            "run_id": first["run_id"], "run_attempt": first["run_attempt"], "host": first["host"],
            "fetched_refs_comparability": ref_status,
            "input_sha256": {str(p): sha(data) for p, data in buffers.items()}, "medians": medians, "trials": rows,
            "limitations": ["Checkout envelope includes step-boundary dispatch; original masked Actions group logs separately identify fetch and checkout intervals.",
                "Fresh worktrees retain the same host OS/page/network caches; opposite platform orders reduce only some order effects.",
                "The explicit sparse fetch filter may affect server pack work even when all historical objects are present.",
                "Fetch-depth zero includes all branches/tags; other branch changes can alter acquisition outside the frozen HEAD ancestry.",
                "Source controls do not replace fresh game/runtime/coverage qualification."]}


def checkout_log_metrics(raw, expected_checkouts, expected_sparse):
    """Read the pinned action's original masked group logs, without Git tracing."""
    if (type(expected_checkouts) is not int or not 1 <= expected_checkouts <= 6
            or type(expected_sparse) is not int or not 0 <= expected_sparse <= expected_checkouts):
        raise ValueError("Bounded predeclared checkout counts required")
    names = {"Fetching the repository": "object_retrieval", "Checking out the ref": "working_tree_checkout",
             "Setting up sparse checkout": "sparse_configuration"}
    stack, groups = [], []
    for line in raw.decode("utf-8-sig").splitlines():
        match = re.match(r"^(\S+)\s+##\[(group|endgroup)\](.*)$", line)
        if not match:
            continue
        clock, kind, name = match.groups()
        if kind == "group":
            stack.append((name, clock))
        elif stack:
            started_name, started_at = stack.pop()
            if started_name in names:
                seconds = elapsed(started_at, clock)
                if seconds is None:
                    raise ValueError("Invalid original action group clock")
                groups.append({"phase": names[started_name], "started_at": started_at,
                               "completed_at": clock, "seconds": seconds})
    if any(name in names for name, _ in stack):
        raise ValueError("Truncated original action group")
    counts = {phase: sum(row["phase"] == phase for row in groups) for phase in names.values()}
    if counts != {"object_retrieval": expected_checkouts, "working_tree_checkout": expected_checkouts,
                  "sparse_configuration": expected_sparse}:
        raise ValueError("Missing or unexpected original checkout-group population")
    return {"schema": "ci-checkout-original-group-timings-v1", "log_sha256": sha(raw), "groups": groups,
            "counts": counts, "scope": "original provider-rendered Actions group timestamps",
            "qualification": "not-established-by-log-timing"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    inspect = commands.add_parser("inspect")
    inspect.add_argument("--root", type=Path, required=True)
    inspect.add_argument("--expect-source", required=True)
    inspect.add_argument("--mode", choices=("full", "sparse"), required=True)
    inspect.add_argument("--sequence", type=int, choices=range(1, 7), required=True)
    inspect.add_argument("--started", type=Path, required=True)
    inspect.add_argument("--output", type=Path, required=True)
    reduce = commands.add_parser("reduce")
    reduce.add_argument("--receipts", type=Path, nargs="+", required=True)
    reduce.add_argument("--output", type=Path, required=True)
    reduce.add_argument("--expect-source", required=True)
    reduce.add_argument("--run-id", required=True)
    reduce.add_argument("--attempt", required=True)
    logs = commands.add_parser("log-metrics")
    logs.add_argument("--log", type=Path, required=True)
    logs.add_argument("--checkouts", type=int, required=True)
    logs.add_argument("--sparse-checkouts", type=int, required=True)
    logs.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.command == "inspect":
            return inspect_trial(args)
        if args.command == "log-metrics":
            result = checkout_log_metrics(args.log.read_bytes(), args.checkouts, args.sparse_checkouts)
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
            print(json.dumps(result["counts"], sort_keys=True))
            return 0
        if not re.fullmatch(r"[0-9a-f]{40}", args.expect_source):
            raise ValueError("Expected source must be a complete commit ID")
        repository = Path(__file__).resolve().parents[2]
        expected_tree = git(repository, "rev-parse", args.expect_source + "^{tree}").decode().strip()
        result = reduce_trials(args.receipts, expected_source=args.expect_source, expected_tree=expected_tree,
                               run_id=args.run_id, attempt=args.attempt, policy=read_policy(repository))
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
        print(json.dumps({"status": result["status"], "qualification": result["qualification"]}))
        return 0
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(json.dumps({"status": "refused", "error": str(error), "qualification": "not-established"}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
