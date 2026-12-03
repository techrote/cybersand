#!/usr/bin/env python3
"""Collect/reduce the frozen source-fetch study; never grant runtime qualification."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path, PurePosixPath, PureWindowsPath
import platform
import re
import statistics
import subprocess
import sys
import time

import exact_source_ancestry as ancestry
import regression_checkout_experiment as common
import source_fetch_bootstrap as bootstrap

SCHEMA = "ci-source-fetch-trial-v1"
QUALIFICATION = "source-acquisition-only-not-behavioral-qualification"
ORDERS = {"Linux": ("control", "fresh", "fresh", "control", "control", "fresh"),
          "Windows": ("fresh", "control", "control", "fresh", "fresh", "control")}
EPSILON = 0.00001


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def encode(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()


def positive(value, label, *, integer=False):
    if type(value) not in ((int,) if integer else (int, float)) or not math.isfinite(value) or value <= 0:
        raise ValueError("Missing positive original value: " + label)
    return value


def digest(value, label, length=64):
    if not isinstance(value, str) or not re.fullmatch("[0-9a-f]{" + str(length) + "}", value):
        raise ValueError("Malformed original identity: " + label)
    return value


def check_integrity(value, source):
    if (not isinstance(value, dict) or type(value.get("returncode")) is not int or value["returncode"] != 0
            or value.get("command") != ["git", "fsck", "--full", "--no-reflogs", "--no-dangling", source]):
        raise ValueError("Original complete-object integrity check is missing or failed")
    positive(value.get("elapsed_seconds"), "object integrity seconds")
    for name in ("stdout", "stderr"):
        if not isinstance(value.get(name), str) or sha(value[name].encode()) != value.get(name + "_sha256"):
            raise ValueError("Original object-integrity diagnostics differ from their digest")


def check_lfs(value):
    if not isinstance(value, dict) or value.get("runtime_materialized") is not False:
        raise ValueError("Original unmaterialized pointer inventory required")
    positive(value.get("count"), "LFS pointer count", integer=True)
    rows = value.get("pointers")
    if not isinstance(rows, list) or len(rows) != value["count"]:
        raise ValueError("Incomplete LFS pointer inventory")
    names = []
    for row in rows:
        if (not isinstance(row, dict) or not isinstance(row.get("path"), str)
                or row["path"].startswith("/") or any(p in {"", ".", ".."} for p in row["path"].split("/"))):
            raise ValueError("Invalid retained LFS path")
        names.append(row["path"])
        digest(row.get("git_blob"), "LFS Git blob", 40)
        digest(row.get("pointer_sha256"), "LFS pointer")
        digest(row.get("runtime_sha256"), "LFS runtime")
        positive(row.get("runtime_bytes"), "LFS runtime bytes", integer=True)
    if len(set(names)) != len(names) or sha(encode(rows)) != value.get("inventory_sha256"):
        raise ValueError("Duplicate or contradictory LFS pointer inventory")


def normalized_settings(value):
    defaults = {"core.autocrlf": "false", "core.eol": "native", "core.longpaths": "false",
                "core.symlinks": "true", "core.filemode": "true", "core.ignorecase": "false"}
    return {key: item if item is not None else defaults[key]
            for key, item in bootstrap.validate_settings(value).items()}


def check_preparation(value, source, run_id, attempt):
    if (not isinstance(value, dict) or value.get("schema") != "ci-source-fetch-preparation-v1"
            or value.get("source") != source or value.get("run_id") != str(run_id)
            or value.get("run_attempt") != str(attempt)):
        raise ValueError("Original trusted preparation differs from source/run/attempt")
    positive(value.get("seconds"), "complete preparation seconds")
    start, end = value.get("clock_start"), value.get("clock_end")
    for row in (start, end):
        if not isinstance(row, dict) or not isinstance(row.get("python"), str) or not row["python"]:
            raise ValueError("Original provisioning clock/Python identity is missing")
        positive(row.get("monotonic_seconds"), "original preparation clock")
        clock = row.get("clock", {})
        if (clock.get("monotonic") is not True or clock.get("adjustable") is not False
                or not isinstance(clock.get("implementation"), str) or not clock["implementation"]):
            raise ValueError("Original preparation clock is not a known monotonic implementation")
        positive(clock.get("resolution"), "original preparation clock resolution")
    if (start["clock"]["implementation"] != end["clock"]["implementation"]
            or end["monotonic_seconds"] <= start["monotonic_seconds"]
            or abs(value["seconds"] - end["monotonic_seconds"] + start["monotonic_seconds"]) > EPSILON):
        raise ValueError("Preparation clocks changed or their complete interval was omitted")


def check_bootstrap(value, source, tree, source_ref, run_id, attempt):
    expected = {"schema": "ci-fresh-source-bootstrap-v1", "status": "verified-source", "source": source,
                "source_ref": source_ref, "run_id": str(run_id), "run_attempt": str(attempt),
                "origin": bootstrap.ORIGIN, "qualification": QUALIFICATION,
                "credential_configuration_absent": True}
    if not isinstance(value, dict) or any(type(value.get(k)) is not type(v) or value[k] != v for k, v in expected.items()):
        raise ValueError("Bootstrap differs from original successful source/run/attempt/origin")
    root = value.get("root")
    if not isinstance(root, str) or not isinstance(value.get("workspace"), str):
        raise ValueError("Bootstrap source and workspace boundaries are missing")
    path_type = PureWindowsPath if PureWindowsPath(root).drive else PurePosixPath
    child, workspace = path_type(root), path_type(value["workspace"])
    if (not child.is_absolute() or child.parent != workspace
            or not re.fullmatch(r"source-fetch-trial-0[1-6]", child.name)
            or ".." in child.parts or ".." in workspace.parts):
        raise ValueError("Bootstrap differs from the bounded registered child")
    # Registered argv strings are checked without interpreting another OS's paths.
    commands = bootstrap.registered_commands(root, source, source_ref, value.get("settings"))
    actual = value.get("commands")
    if not isinstance(actual, list) or len(actual) != len(commands):
        raise ValueError("Original command inventory is incomplete")
    for row, (phase, command) in zip(actual, commands):
        if (not isinstance(row, dict) or row.get("phase") != phase or row.get("command") != command
                or type(row.get("returncode")) is not int or row["returncode"] != 0):
            raise ValueError("Original command differs, failed or is incomplete")
        positive(row.get("seconds"), "original command seconds")
    history = value.get("history", {})
    state = history.get("source_state", {})
    if (history.get("schema") != "ci-exact-source-ancestry-result-v1"
            or history.get("status") != "complete-source-history" or history.get("qualification") != ancestry.QUALIFICATION
            or history.get("run_id") != str(run_id) or history.get("run_attempt") != str(attempt)
            or type(history.get("original_fetch_returncode")) is not int or history["original_fetch_returncode"] != 0
            or state.get("source") != source or state.get("tree") != tree or state.get("shallow") is not False
            or state.get("origin") != bootstrap.ORIGIN or state.get("ref_count") != 1):
        raise ValueError("Bootstrap source-history identity is incomplete")
    positive(state.get("tracked_files"), "history tracked files", integer=True)
    positive(state.get("ref_count"), "source ref count", integer=True)
    digest(state.get("refs_sha256"), "source refs")
    if state["refs_sha256"] != sha((source_ref + "\0" + source + "\n").encode()):
        raise ValueError("Original candidate source-ref digest contradicts its exact registered ref")
    digest(state.get("compatibility_source_sha256"), "compatibility source")
    pins = state.get("required_commits")
    if not isinstance(pins, list) or not pins or len(set(pins)) != len(pins):
        raise ValueError("Required retained compatibility ancestry is incomplete")
    for pin in pins:
        digest(pin, "compatibility ancestor", 40)
    positive(history.get("reachable_object_count"), "reachable objects", integer=True)
    digest(history.get("reachable_object_inventory_sha256"), "reachable objects")
    check_integrity(history.get("object_integrity"), source)
    check_lfs(value.get("lfs"))
    normalized_settings(value.get("effective_settings"))
    trusted = value.get("trusted_tool_sha256")
    if not isinstance(trusted, dict) or set(trusted) != {"exact_source_ancestry.py", "source_fetch_bootstrap.py"}:
        raise ValueError("Trusted external bootstrap/verifier identities are missing")
    for name, identity in trusted.items():
        digest(identity, name)
    digest(value.get("original_log_sha256"), "original Git acquisition log")
    for field in ("acquisition_seconds", "required_guard_seconds", "seconds"):
        positive(value.get(field), field)
    if (value["acquisition_seconds"] + EPSILON < sum(row["seconds"] for row in actual)
            or value["required_guard_seconds"] + EPSILON < history["object_integrity"]["elapsed_seconds"]
            or value["seconds"] + EPSILON < value["acquisition_seconds"] + value["required_guard_seconds"]):
        raise ValueError("Bootstrap timing omits required acquisition or validation work")


def collect(args):
    # This boundary precedes all common research controls. The fresh arm has
    # already completed every newly required guard in the trusted bootstrap.
    boundary = time.monotonic()
    start = ancestry.strict_json(args.started.read_bytes())
    if (not isinstance(start, dict) or start.get("mode") != args.mode or start.get("sequence") != args.sequence
            or type(start.get("monotonic_seconds")) not in (int, float)
            or not math.isfinite(start["monotonic_seconds"]) or not 0 <= start["monotonic_seconds"] < boundary):
        raise ValueError("Original registered trial start is missing or inconsistent")
    root, output = args.root.resolve(), args.output.resolve()
    if output.is_relative_to(root) or output.exists():
        raise ValueError("Original observations require a fresh path outside the checkout")
    preparation_raw = args.preparation.read_bytes()
    preparation = ancestry.strict_json(preparation_raw)
    check_preparation(preparation, args.expect_source, args.run_id, args.attempt)
    # Charge the complete one-time bootstrap preparation to EACH candidate
    # trial. It is not charged to today's control or amortized across fresh jobs.
    preparation_charge = preparation["seconds"] if args.mode == "fresh" else 0
    report = {"schema": SCHEMA, "status": "failed", "mode": args.mode, "sequence": args.sequence,
              "qualification": QUALIFICATION, "source_ref": args.source_ref,
              "run_id": str(args.run_id), "run_attempt": str(args.attempt),
              "host": {"os": platform.system(), "architecture": platform.machine(), "cpu": common.cpu_description(),
                       "logical_cpus": os.cpu_count(), "name_sha256": sha(platform.node().encode())},
              "acquisition_envelope_seconds": boundary - start["monotonic_seconds"],
              "bootstrap_preparation": preparation, "bootstrap_preparation_sha256": sha(preparation_raw),
              "admission_seconds": boundary - start["monotonic_seconds"] + preparation_charge,
              "disk_free_bytes_before": start.get("disk_free_bytes")}
    try:
        report["checkout"] = common.inspect_checkout(root, args.expect_source, "full")
        tree = report["checkout"]["tree"]
        report["trusted_tool_sha256"] = {name: sha((root / "tools/ci" / name).read_bytes())
            for name in ("source_fetch_bootstrap.py", "exact_source_ancestry.py")}
        if args.mode == "fresh":
            raw = args.bootstrap.read_bytes()
            proof = ancestry.strict_json(raw)
            check_bootstrap(proof, args.expect_source, tree, args.source_ref, args.run_id, args.attempt)
            if (Path(proof["root"]).resolve() != root or report["acquisition_envelope_seconds"] + EPSILON < proof["seconds"]
                    or sha(args.bootstrap_log.read_bytes()) != proof["original_log_sha256"]):
                raise ValueError("Original bootstrap location, timing or log identity differs")
            report.update(bootstrap=proof, bootstrap_sha256=sha(raw), lfs=proof["lfs"],
                          object_integrity=proof["history"]["object_integrity"],
                          required_commits=proof["history"]["source_state"]["required_commits"],
                          compatibility_source_sha256=proof["history"]["source_state"]["compatibility_source_sha256"],
                          effective_settings=proof["effective_settings"])
        else:
            # These controls validate the study, not the existing production
            # control mechanism; they are outside its admission denominator.
            report["object_integrity"] = ancestry.verify_object_integrity(root, args.expect_source)
            report["lfs"] = ancestry.verify_lfs_pointers(root)
            pins, identity = ancestry.history_requirements(root)
            for pin in pins:
                if ancestry.git(root, "merge-base", "--is-ancestor", pin, args.expect_source, check=False).returncode:
                    raise ValueError("Required retained compatibility ancestor is missing")
            report.update(required_commits=pins, compatibility_source_sha256=identity,
                          effective_settings=bootstrap.read_settings(root))
        report["common_source_guard_seconds"] = time.monotonic() - boundary
        prefix = output.with_suffix("")
        report["compatibility_seconds"] = common.run_input_control(root,
            [sys.executable, "tools/material_catalogue/compatibility.py", "--check"],
            prefix.with_name(prefix.name + "-compatibility.log"))
        plan_path = prefix.with_name(prefix.name + "-plan.json")
        report["plan_seconds"] = common.run_input_control(root,
            [sys.executable, "tools/ci/godot_job_plan.py", "--output", str(plan_path)],
            prefix.with_name(prefix.name + "-plan.log"))
        plan = ancestry.strict_json(plan_path.read_bytes())
        if set(plan) != {"linux", "windows"} or any(p["source"]["commit"] != args.expect_source for p in plan.values()):
            raise ValueError("Execution plan differs from frozen source")
        report.update(plan_sha256=sha(encode(plan)), case_counts={k: p["case_count"] for k, p in plan.items()},
                      shard_counts={k: p["shard_count"] for k, p in plan.items()})
        report["protected_inputs"] = {}
        began = time.monotonic()
        for name, module in (("linux_supplemental", "run_godot_regressions"), ("windows_full", "run_windows_godot_regressions")):
            code = "import json,sys;sys.path.insert(0,'tools/ci');import " + module + " as r;print(json.dumps(r.tested_inputs(r.ROOT),sort_keys=True))"
            observed = subprocess.run([sys.executable, "-c", code], cwd=root, capture_output=True, check=True, timeout=120)
            inputs = ancestry.strict_json(observed.stdout)
            report["protected_inputs"][name] = {"count": len(inputs), "sha256": sha(encode(inputs))}
        report["protected_input_seconds"] = time.monotonic() - began
        report["memory_after_controls"] = common.memory_snapshot()
        report["common_validation_seconds"] = time.monotonic() - boundary
        report["trial_wall_seconds"] = time.monotonic() - start["monotonic_seconds"]
        report["validated_total_seconds"] = report["trial_wall_seconds"] + preparation_charge
        report["status"] = "passed"
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["error"] = str(error)
        if isinstance(error, ancestry.GitIntegrityError):
            report["original_git_integrity_failure"] = error.original_git_result
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({k: report[k] for k in ("status", "mode", "sequence", "admission_seconds", "qualification")}))
    return 0 if report["status"] == "passed" else 1


def reduce_trials(paths, *, expected_source, expected_tree, source_ref, run_id, attempt):
    digest(expected_source, "registered source", 40)
    digest(expected_tree, "registered tree", 40)
    ancestry.positive_identity(run_id)
    ancestry.positive_identity(attempt)
    if not isinstance(source_ref, str) or not re.fullmatch(r"refs/heads/[A-Za-z0-9._/-]+", source_ref):
        raise ValueError("Registered immutable push ref required")
    if len(paths) != 6 or len(set(paths)) != 6:
        raise ValueError("Exactly six distinct original trial receipts required")
    buffers = {path: path.read_bytes() for path in paths}
    rows = [ancestry.strict_json(raw) for raw in buffers.values()]
    if any(not isinstance(row, dict) or type(row.get("sequence")) is not int for row in rows):
        raise ValueError("Original trial sequence is missing")
    rows.sort(key=lambda row: row["sequence"])
    if [row["sequence"] for row in rows] != list(range(1, 7)):
        raise ValueError("Missing, duplicate or unexpected trial")
    first = rows[0]
    if tuple(row.get("mode") for row in rows) != ORDERS.get(first.get("host", {}).get("os")):
        raise ValueError("Wrong predeclared platform arm order")
    for row in rows:
        if (row.get("schema") != SCHEMA or row.get("status") != "passed" or row.get("qualification") != QUALIFICATION
                or row.get("run_id") != str(run_id) or row.get("run_attempt") != str(attempt) or row.get("source_ref") != source_ref):
            raise ValueError("Failed, incomplete or mismatched original source trial")
        for field in ("host", "plan_sha256", "case_counts", "shard_counts", "protected_inputs", "required_commits",
                      "compatibility_source_sha256", "lfs", "trusted_tool_sha256"):
            if row.get(field) is None or row.get(field) != first.get(field):
                raise ValueError("Original trial source/input/host identity differs: " + field)
        host = row["host"]
        positive(host.get("logical_cpus"), "host CPUs", integer=True)
        digest(host.get("name_sha256"), "host identity")
        if any(not isinstance(host.get(k), str) or not host[k] for k in ("architecture", "cpu")):
            raise ValueError("Original worker hardware identity is missing")
        checkout = row.get("checkout", {})
        if (checkout.get("commit") != expected_source or checkout.get("tree") != expected_tree
                or checkout.get("complete_retained_history") is not True or checkout.get("skipped_archives") != []):
            raise ValueError("Full source/tree/history/materialization required")
        for field in ("head_tree_manifest_sha256", "reachable_object_inventory_sha256", "policy_sha256"):
            digest(checkout.get(field), field)
        for field in ("tracked_files", "reachable_object_count", "materialized_tracked_bytes", "git_directory_bytes", "fetched_ref_count"):
            positive(checkout.get(field), field, integer=True)
        digest(checkout.get("fetched_refs_sha256"), "fetched refs")
        for field in ("head_tree_manifest_sha256", "reachable_object_count", "reachable_object_inventory_sha256", "tracked_files", "materialized_tracked_bytes"):
            if checkout[field] != first["checkout"].get(field):
                raise ValueError("Frozen source graph or physical materialization differs: " + field)
        digest(row.get("plan_sha256"), "execution plan")
        digest(row.get("compatibility_source_sha256"), "compatibility source")
        pins = row.get("required_commits")
        if not isinstance(pins, list) or not pins or len(set(pins)) != len(pins):
            raise ValueError("Required compatibility ancestor inventory is missing")
        for pin in pins:
            digest(pin, "required ancestor", 40)
        for name in ("case_counts", "shard_counts"):
            if not isinstance(row[name], dict) or set(row[name]) != {"linux", "windows"}:
                raise ValueError("Complete two-platform plan required")
            for value in row[name].values():
                positive(value, name, integer=True)
        if any(row["shard_counts"][key] > row["case_counts"][key] for key in ("linux", "windows")):
            raise ValueError("More shards than nonempty cases")
        protected = row.get("protected_inputs")
        if not isinstance(protected, dict) or set(protected) != {"linux_supplemental", "windows_full"}:
            raise ValueError("Both complete protected-input inventories required")
        for inputs in protected.values():
            positive(inputs.get("count"), "protected inputs", integer=True)
            digest(inputs.get("sha256"), "protected inputs")
            if inputs["count"] > checkout["tracked_files"]:
                raise ValueError("Protected inputs contradict tracked inventory")
        check_integrity(row.get("object_integrity"), expected_source)
        check_lfs(row.get("lfs"))
        if normalized_settings(row.get("effective_settings")) != normalized_settings(first.get("effective_settings")):
            raise ValueError("Physical checkout settings differ between arms")
        trusted = row.get("trusted_tool_sha256")
        if not isinstance(trusted, dict) or set(trusted) != {"exact_source_ancestry.py", "source_fetch_bootstrap.py"}:
            raise ValueError("Frozen trusted-tool inventory missing")
        for name, identity in trusted.items():
            digest(identity, name)
        preparation = row.get("bootstrap_preparation", {})
        check_preparation(preparation, expected_source, run_id, attempt)
        if (preparation.get("trusted_tool_sha256") != trusted
                or preparation != first.get("bootstrap_preparation")):
            raise ValueError("Original trusted bootstrap preparation is incomplete or inconsistent")
        preparation_original = (json.dumps(preparation, indent=2, sort_keys=True, allow_nan=False) + "\n").encode()
        if sha(preparation_original) != row.get("bootstrap_preparation_sha256"):
            raise ValueError("Trusted preparation differs from its original byte identity")
        positive(row.get("acquisition_envelope_seconds"), "original acquisition envelope")
        charged_preparation = preparation["seconds"] if row["mode"] == "fresh" else 0
        if abs(row["admission_seconds"] - row["acquisition_envelope_seconds"] - charged_preparation) > EPSILON:
            raise ValueError("Admission omits or misattributes trusted bootstrap preparation")
        timings = ("admission_seconds", "common_source_guard_seconds", "compatibility_seconds", "plan_seconds",
                   "protected_input_seconds", "common_validation_seconds", "validated_total_seconds", "trial_wall_seconds")
        for name in timings:
            positive(row.get(name), name)
        if (row["common_validation_seconds"] + EPSILON < sum(row[k] for k in timings[1:5])
                or row["validated_total_seconds"] + EPSILON < row["admission_seconds"] + row["common_validation_seconds"]
                or abs(row["validated_total_seconds"] - row["trial_wall_seconds"] - charged_preparation) > EPSILON):
            raise ValueError("Total preparation omits original required work")
        if row["mode"] == "fresh":
            proof = row.get("bootstrap")
            check_bootstrap(proof, expected_source, expected_tree, source_ref, run_id, attempt)
            if PureWindowsPath(proof["root"]).name != f"source-fetch-trial-{row['sequence']:02d}":
                raise ValueError("Original candidate child belongs to a different registered trial")
            original = (json.dumps(proof, indent=2, sort_keys=True, allow_nan=False) + "\n").encode()
            if sha(original) != row.get("bootstrap_sha256"):
                raise ValueError("Nested bootstrap differs from its original byte identity")
            history = proof["history"]
            if (row["acquisition_envelope_seconds"] + EPSILON < proof["seconds"]
                    or any(row[name] != proof[name] for name in ("lfs", "effective_settings", "trusted_tool_sha256"))
                    or row["object_integrity"] != history["object_integrity"]
                    or row["required_commits"] != history["source_state"]["required_commits"]
                    or row["compatibility_source_sha256"] != history["source_state"]["compatibility_source_sha256"]
                    or checkout["reachable_object_count"] != history["reachable_object_count"]
                    or checkout["reachable_object_inventory_sha256"] != history["reachable_object_inventory_sha256"]
                    or checkout["fetched_ref_count"] != 1
                    or checkout["fetched_refs_sha256"] != history["source_state"]["refs_sha256"]
                    or checkout["tracked_files"] != history["source_state"]["tracked_files"]):
                raise ValueError("Candidate admission omits or contradicts mandatory bootstrap guards")
        elif row["common_source_guard_seconds"] + EPSILON < row["object_integrity"]["elapsed_seconds"]:
            raise ValueError("Control research guard timing omits original object verification")
    medians = {mode: {field: statistics.median(row[field] for row in rows if row["mode"] == mode)
                      for field in ("admission_seconds", "common_validation_seconds", "validated_total_seconds", "trial_wall_seconds")}
               for mode in ("control", "fresh")}
    return {"schema": "ci-source-fetch-comparison-v1", "status": "complete-source-experiment", "qualification": QUALIFICATION,
            "source": expected_source, "tree": expected_tree, "source_ref": source_ref,
            "run_id": str(run_id), "run_attempt": str(attempt), "host": first["host"], "medians": medians,
            "input_sha256": {str(path): sha(raw) for path, raw in buffers.items()}, "trials": rows,
            "admission_denominator": "Current checkout only versus fresh acquisition, every newly required guard, and the full trusted preparation cost charged to each fresh trial; common research controls excluded from both.",
            "limitations": ["Three observations per arm on one worker per platform; host/page/network caches remain shared.",
                "Unrelated remote refs may change in the current all-ref control; exact frozen HEAD ancestry is mandatory in both arms.",
                "Validated total includes experiment-only controls; it cannot alone establish a production saving.",
                "No runtime build, game execution, coverage reduction or ordinary runner-minute saving is established."]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode_command", choices=("collect", "reduce"))
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--expect-source", required=True)
    parser.add_argument("--source-ref", default=os.environ.get("GITHUB_REF"))
    parser.add_argument("--run-id", default=os.environ.get("GITHUB_RUN_ID"))
    parser.add_argument("--attempt", default=os.environ.get("GITHUB_RUN_ATTEMPT"))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--mode", choices=("control", "fresh"))
    parser.add_argument("--sequence", type=int)
    parser.add_argument("--started", type=Path)
    parser.add_argument("--bootstrap", type=Path)
    parser.add_argument("--bootstrap-log", type=Path)
    parser.add_argument("--preparation", type=Path)
    parser.add_argument("--receipts", type=Path)
    args = parser.parse_args()
    try:
        if args.mode_command == "collect":
            return collect(args)
        if args.receipts is None:
            raise ValueError("Original receipt directory required")
        tree = common.git(args.root, "rev-parse", args.expect_source + "^{tree}").decode().strip()
        result = reduce_trials(sorted(args.receipts.glob("trial-??.json")), expected_source=args.expect_source,
                               expected_tree=tree, source_ref=args.source_ref, run_id=args.run_id, attempt=args.attempt)
        with args.output.open("x", encoding="utf-8") as output:
            json.dump(result, output, indent=2, sort_keys=True, allow_nan=False)
            output.write("\n")
        print(json.dumps({"status": result["status"], "medians": result["medians"], "qualification": QUALIFICATION}))
        return 0
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print(json.dumps({"status": "refused", "error": str(error), "qualification": QUALIFICATION}), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
