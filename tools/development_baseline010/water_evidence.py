#!/usr/bin/env python3
"""Keep the strict Water failure separate from bounded development admission."""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import sys

import common as c

STRICT_SCHEMA = "cybersand-development-baseline010-strict-water-execution-v1"
ASSESSMENT_SCHEMA = "cumulative-010a-development-water-fidelity-v1"
COMPARATOR = "tools/water_dynamics/run_cumulative_fidelity.py"
PROBE = "tools/water_dynamics/claude_fidelity_probe.gd"


def payload(raw: bytes | str):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            c.require(key not in result, "Duplicate Water evidence JSON field: " + key)
            result[key] = value
        return result

    def invalid_constant(value):
        raise ValueError("Non-finite Water evidence JSON number: " + value)

    return json.loads(raw, object_pairs_hook=unique, parse_constant=invalid_constant)


def validate_strict_execution(record: dict, raw: bytes, stdout: bytes, *, source_root: Path,
                              candidate_commit: str, candidate_tree: str) -> dict:
    fields = {"schema", "source_commit", "source_tree", "actual_exit_code", "comparator_sha256",
              "probe_sha256", "parity_sha256", "stdout_sha256", "strict_whole_record_pass"}
    c.require(type(record) is dict and set(record) == fields and record.get("schema") == STRICT_SCHEMA,
              "Strict Water execution receipt is missing or has an unknown shape")
    c.require(record["source_commit"] == candidate_commit and record["source_tree"] == candidate_tree and
              c.git("rev-parse", candidate_commit + "^{tree}", root=source_root) == candidate_tree,
              "Strict Water execution belongs to another source")
    report = payload(raw)
    c.require(report.get("schema") == "cumulative-010a-water-fidelity-v1" and
              report.get("pass") is False and report.get("errors") == [] and
              record["strict_whole_record_pass"] is False and
              type(record["actual_exit_code"]) is int and record["actual_exit_code"] == 1,
              "The original strict Water FAIL and actual exit1 must remain explicit")
    c.require(hashlib.sha256(raw).hexdigest() == record["parity_sha256"],
              "Strict Water report bytes changed")
    c.require(hashlib.sha256(stdout).hexdigest() == record["stdout_sha256"],
              "Strict Water complete output bytes changed")
    marker = "CUMULATIVE_WATER_FIDELITY "
    terminals = [payload(line[len(marker):]) for line in stdout.decode("utf-8").splitlines()
                 if line.startswith(marker)]
    expected = [{key: report[key] for key in ("pass", "modes", "errors")}]
    c.require(json.dumps(terminals, sort_keys=True, allow_nan=False) ==
              json.dumps(expected, sort_keys=True, allow_nan=False),
              "Strict Water output lacks its unique original failed terminal")
    for name, field in ((COMPARATOR, "comparator_sha256"), (PROBE, "probe_sha256")):
        committed = subprocess.check_output(
            ["git", "-C", str(source_root), "show", candidate_commit + ":" + name], timeout=180)
        c.require(hashlib.sha256(committed).hexdigest() == record[field],
                  "Strict Water comparator or original probe differs from the qualified source")
    return {"strict_whole_record_identity": "FAIL", "actual_exit_code": 1,
            "parity_sha256": record["parity_sha256"], "stdout_sha256": record["stdout_sha256"],
            "comparator_sha256": record["comparator_sha256"],
            "probe_sha256": record["probe_sha256"]}


def validate_archive(archive, destination: Path, *, source_root: Path,
                     candidate_commit: str, candidate_tree: str) -> dict:
    """Recompute the assessment from original bytes, then retain every input."""
    sys.path.insert(0, str(source_root / "tools/water_dynamics"))
    assessor = importlib.import_module("assess_cumulative_fidelity")
    comparison = PurePosixPath(archive.unique("parity.json")).parent
    staging = PurePosixPath(archive.unique("reference-staging.json")).parent
    members = {}
    files = {}
    for group, prefix, required in (
            ("comparison", comparison, assessor.REQUIRED_COMPARISON_MEMBERS),
            ("staging", staging, assessor.REQUIRED_STAGING_MEMBERS)):
        for name in required:
            c.require(name not in files, "Ambiguous Water assessment input")
            member = str(prefix / name)
            raw = archive.read(member)
            files[name] = raw
            members[name] = {"original_member": member, "sha256": hashlib.sha256(raw).hexdigest(),
                             "retained_path": group + "/" + name}
    assessment_member = str(comparison / "development-fidelity.json")
    assessment_raw = archive.read(assessment_member)
    recorded = payload(assessment_raw)
    recomputed = assessor.validate_recorded_assessment(
        recorded, files, source_root=source_root, candidate_commit=candidate_commit,
        candidate_tree=candidate_tree)
    c.require(recomputed == recorded and recorded.get("schema") == ASSESSMENT_SCHEMA and
              recorded.get("status") == "PASS" and recorded.get("errors") == [] and
              recorded.get("strict_comparison_pass") is False and
              recorded.get("owner_physical_acceptance") is False,
              "The separately named bounded development assessment did not pass")
    execution_member = str(comparison / "strict-execution.json")
    execution_raw = archive.read(execution_member)
    stdout = archive.read(str(comparison / "strict.stdout.log"))
    strict = validate_strict_execution(payload(execution_raw), files["parity.json"], stdout,
                                      source_root=source_root, candidate_commit=candidate_commit,
                                      candidate_tree=candidate_tree)
    c.require(not destination.exists(), "Keep original Water evidence replay attempts")
    destination.mkdir(parents=True)
    for name, raw in files.items():
        target = destination / members[name]["retained_path"]
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
    (destination / "comparison/development-fidelity.json").write_bytes(assessment_raw)
    (destination / "comparison/strict-execution.json").write_bytes(execution_raw)
    (destination / "comparison/strict.stdout.log").write_bytes(stdout)
    return {"status": "PASS", "development_fidelity": "PASS", **strict,
            "strict_execution_sha256": hashlib.sha256(execution_raw).hexdigest(),
            "assessment_sha256": hashlib.sha256(assessment_raw).hexdigest(),
            "assessment_original_member": assessment_member,
            "source_commit": candidate_commit, "source_tree": candidate_tree,
            "owner_physical_acceptance": False, "raw_inputs": members}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--comparison", type=Path, required=True)
    args = parser.parse_args()
    result = validate_strict_execution(
        payload((args.comparison / "strict-execution.json").read_bytes()),
        (args.comparison / "parity.json").read_bytes(),
        (args.comparison / "strict.stdout.log").read_bytes(), source_root=c.ROOT,
        candidate_commit=c.git("rev-parse", "HEAD"), candidate_tree=c.git("rev-parse", "HEAD^{tree}"))
    print("STRICT_WATER_FAILURE_CUSTODY", json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
