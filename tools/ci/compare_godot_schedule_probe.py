#!/usr/bin/env python3
"""Compare source-matched 16/32 scheduling probes and their original raw logs.

This reader reports one bounded experiment, never complete regression admission.
The caller must retain authenticated Actions artifact custody for both input
directories; a local JSON hash cannot replace that external producer evidence.
"""
from __future__ import annotations

import argparse
from functools import lru_cache
import hashlib
import json
import math
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import subprocess

import godot_schedule_probe as probe

SCHEMA = "cybersand-godot-scheduling-comparison-v1"
HOST_FIELDS = ("platform", "os", "architecture", "cpu_model", "logical_cpu_count",
               "runner_class", "runner_environment", "runner_image", "runner_image_version",
               "hardware_cohort")
MATCH_FIELDS = ("case_contracts", "case_contracts_sha256", "source_inputs_before_sha256",
                "execution_policy", "production_scheduling", "engine", "native_reuse")
LIMITATIONS = [
    "One receipt per layout is an observation, not a statistically established speedup.",
    "Both 16-case groups share one hosted job; checkout, acquisition and artifact-transfer savings are not measured here.",
    "Only the registered 32 original cases are exercised; complete platform reducers remain required for comprehensive qualification.",
    "Original authenticated Actions artifact custody must accompany these locally verified receipts and logs.",
]


def require(value, message):
    if not value:
        raise ValueError(message)


def same(left, right):
    # JSON identity distinguishes Boolean values from integer counts.
    return probe.contracts.canonical_digest(left) == probe.contracts.canonical_digest(right)


def digest(value, size=64):
    return isinstance(value, str) and re.fullmatch(r"[0-9a-f]{" + str(size) + r"}", value) is not None


def seconds(value, label):
    require(type(value) in (int, float) and math.isfinite(value) and value >= 0,
            "Invalid finite timing: " + label)
    return value


@lru_cache(maxsize=16)
def source_tree(source):
    return subprocess.check_output(["git", "rev-parse", source + "^{tree}"], cwd=probe.ROOT, timeout=60).decode().strip()


@lru_cache(maxsize=2)
def reference_runtimes(platform):
    """Read the admitted immutable producer records, without hydrating binaries."""
    result = {}
    for kind, directory, filename in (
        ("native", "cybersand_native", "runtime-provenance.linux.json" if platform == "linux" else "runtime-provenance.json"),
        ("backend", "godot-rapier2d", "runtime-provenance." + platform + ".json"),
    ):
        path = "godot/addons/" + directory + "/" + filename
        raw = subprocess.check_output(["git", "show", probe.REFERENCE + ":" + path], cwd=probe.ROOT, timeout=60)
        manifest = probe.strict_json(raw)
        result[kind] = {"artifact": manifest["artifact"], "sha256": manifest["sha256"], "size": manifest["size"],
                        "producer_source": manifest["build_commit"], "manifest_sha256": hashlib.sha256(raw).hexdigest(),
                        "original_artifact": manifest["build_custody"]["original_artifact"]}
    return result


def validate_identity(report, source, run_id, attempt, platform):
    require(report.get("status") == "passed" and report.get("errors") == [] and report.get("source_drift") == [],
            "The original probe did not pass without errors or source drift")
    require(report.get("platform") == platform, "Incorrect actual platform substitution")
    engine_path = report.get("engine_path")
    path_type = PureWindowsPath if platform == "windows" else PurePosixPath
    expected_binary = "Godot_v4.7-stable_win64_console.exe" if platform == "windows" else "Godot_v4.7-stable_linux.x86_64"
    require(isinstance(engine_path, str) and "\0" not in engine_path and path_type(engine_path).is_absolute()
            and path_type(engine_path).name == expected_binary, "Unexpected producer engine executable path")
    identity = report.get("source")
    require(isinstance(identity, dict) and identity.get("commit") == source and identity.get("tree") == source_tree(source)
            and "tracked_delta_sha256" in identity and identity["tracked_delta_sha256"] is None,
            "Incorrect, uncommitted or missing source identity")
    require(identity.get("run_id") == run_id and identity.get("run_attempt") == str(attempt)
            and identity.get("job") == platform + "-probe" and digest(identity.get("runner_name_sha256")),
            "Incorrect hosted run, attempt, job or runner identity")
    host = report.get("host")
    require(isinstance(host, dict) and all(field in host for field in HOST_FIELDS), "Incomplete hardware cohort")
    require(host["platform"] == {"linux": "Linux", "windows": "Windows"}[platform]
            and all(host[field] == "github-hosted" for field in ("runner_class", "runner_environment", "hardware_cohort")),
            "A genuine hosted platform receipt is required")
    require(type(host["logical_cpu_count"]) is int and host["logical_cpu_count"] > 0
            and all(isinstance(host[field], str) and host[field] not in ("", "unknown")
                    for field in HOST_FIELDS if field != "logical_cpu_count"), "Unknown hardware cohort")
    require(isinstance(report.get("execution_policy"), dict) and report["execution_policy"]
            and isinstance(report.get("production_scheduling"), dict) and report["production_scheduling"],
            "Missing execution policy or production scheduling identity")
    engine = report.get("engine")
    require(isinstance(engine, dict) and engine.get("version") == probe.windows.GODOT_VERSION
            and digest(engine.get("runtime_sha256")) and type(engine.get("archive_size")) is int
            and engine["archive_size"] > 0, "Missing or malformed engine identity")
    if platform == "windows":
        require(engine.get("archive_sha512") == probe.windows.GODOT_SHA512 and digest(engine.get("console_sha256")),
                "Engine archive differs from the pinned Windows archive")
    else:
        lock = probe.strict_json(subprocess.check_output(
            ["git", "show", probe.REFERENCE + ":third_party/godot-runtime.lock.json"], cwd=probe.ROOT, timeout=60))
        require(engine.get("archive_sha256") == lock["editor"]["sha256"] and engine["archive_size"] == lock["editor"]["size"],
                "Engine archive differs from the pinned Linux archive")
    reuse = report.get("native_reuse")
    require(isinstance(reuse, dict) and reuse.get("reference_source") == probe.REFERENCE
            and reuse.get("runtime_rebuilt") is False
            and reuse.get("historical_application_results_are_current_qualification") is False,
            "Invalid source-equivalent runtime reuse boundary")
    require(all(type(reuse.get(field)) is int and reuse[field] > 0
                for field in ("compiled_build_input_count", "definition_input_count"))
            and all(digest(reuse.get(field)) for field in ("definition_sha256", "compiled_build_inputs_sha256", "definition_inputs_sha256")),
            "Missing compiled/build or definition input identities")
    require(same(reuse.get("runtime_reuse"), reference_runtimes(platform)),
            "Runtime identity or actual producer differs from the admitted immutable record")


def read_receipt(path, capacity, source, run_id, attempt, platform):
    require(path.is_file() and not path.is_symlink(), "Missing or symlinked probe receipt")
    raw = path.read_bytes()
    report = probe.strict_json(raw)
    require(isinstance(report, dict), "Probe receipt is not an object")
    validate_identity(report, source, run_id, attempt, platform)
    require(type(report.get("capacity")) is int and report["capacity"] == capacity, "Incorrect comparison arm")
    executed = probe.validate_terminal(report, path.parent)
    expected_counts = {"case_count": executed, "case_and_import_launches": executed + len(report["groups"]),
                       "engine_version_launches": 1, "engine_launches": executed + len(report["groups"]) + 1}
    require(all(type(report.get(field)) is int and report[field] == count for field, count in expected_counts.items()),
            "Declared case or engine-launch count differs from the actual receipt")
    for group in report["groups"]:
        require(same(group.get("identity"), report["source"]), "Group producer identity differs from its original probe")
    rows = [row for group in report["groups"] for row in group["results"]]
    imports = sum(seconds(row.get("seconds"), row["name"]) for row in rows if row["role"] == "preflight")
    cases = {row["name"]: seconds(row.get("seconds"), row["name"]) for row in rows if row["role"] == "case"}
    elapsed = seconds(report.get("elapsed_seconds"), "elapsed_seconds")
    process_seconds = imports + sum(cases.values())
    require(elapsed > 0 and elapsed + (len(rows) + 1) * 0.001 >= process_seconds,
            "Sequential process time exceeds the complete probe time")
    metrics = {"elapsed_seconds": elapsed, "import_process_seconds": round(imports, 6),
               "case_process_seconds": round(sum(cases.values()), 6),
               "other_seconds": round(max(0.0, elapsed - process_seconds), 6),
               "timing_rounding_seconds": round(min(0.0, elapsed - process_seconds), 6),
               "groups": len(report["groups"]), **expected_counts}
    return report, {"receipt_sha256": hashlib.sha256(raw).hexdigest(), "metrics": metrics,
                    "case_seconds": cases, "source": report["source"], "host": report["host"]}


def change(before, after):
    return {"before": before, "after": after, "after_minus_before": round(after - before, 6),
            "percent_change": round((after / before - 1) * 100, 6) if before else None}


def compare(before, after, source, run_id, attempt, platform):
    require(digest(source, 40) and isinstance(run_id, str) and re.fullmatch(r"[1-9][0-9]*", run_id)
            and type(attempt) is int and attempt > 0 and platform in ("linux", "windows"), "Invalid expected producer identity")
    left, left_view = read_receipt(before, 16, source, run_id, attempt, platform)
    right, right_view = read_receipt(after, 32, source, run_id, attempt, platform)
    require(left["source"]["tree"] == right["source"]["tree"], "Mismatched source trees")
    require(all(field in left and field in right and same(left[field], right[field]) for field in MATCH_FIELDS),
            "Workload, relevant source inputs, policy or runtime identities differ between arms")
    differing_host_fields = [field for field in HOST_FIELDS if not same(left["host"][field], right["host"][field])]
    output = {"schema": SCHEMA, "status": "blocked" if differing_host_fields else "comparable",
              "full_regression_qualification": False, "qualification_status": "not_evaluated",
              "expected_source": source, "run_id": run_id, "run_attempt": attempt, "platform": platform,
              "case_contracts_sha256": left["case_contracts_sha256"], "before": left_view, "after": right_view,
              "host_mismatch_fields": differing_host_fields, "limitations": LIMITATIONS,
              "errors": ["Hardware cohorts differ; no matched performance change is reported"] if differing_host_fields else []}
    if not differing_host_fields:
        output["observed_change"] = {key: change(left_view["metrics"][key], right_view["metrics"][key])
                                     for key in left_view["metrics"] if key != "timing_rounding_seconds"}
        output["per_case_observed_change"] = {name: change(left_view["case_seconds"][name], right_view["case_seconds"][name])
                                              for name in sorted(left_view["case_seconds"])}
    return output


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path, required=True, help="Capacity-16 probe.json")
    parser.add_argument("--after", type=Path, required=True, help="Capacity-32 probe.json")
    parser.add_argument("--source", required=True, help="Expected actual tested Git commit")
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--attempt", type=int, required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        report = compare(args.before, args.after, args.source, args.run_id, args.attempt, args.platform)
    except (OSError, ValueError, TypeError, KeyError, AttributeError, OverflowError, subprocess.SubprocessError) as error:
        report = {"schema": SCHEMA, "status": "blocked", "full_regression_qualification": False,
                  "qualification_status": "not_evaluated", "errors": [type(error).__name__ + ": " + str(error)]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2, sort_keys=True, allow_nan=False)
        handle.write("\n")
    print(json.dumps({"status": report["status"], "errors": report["errors"]}))
    return int(report["status"] != "comparable")


if __name__ == "__main__":
    raise SystemExit(main())
