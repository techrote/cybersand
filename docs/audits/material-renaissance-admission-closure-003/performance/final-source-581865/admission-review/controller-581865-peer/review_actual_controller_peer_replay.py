#!/usr/bin/env python3
"""Replay the original controller bytes with the unchanged frozen reducer."""
from __future__ import annotations
import argparse
import collections
import hashlib
import importlib
import json
from pathlib import Path
import subprocess
import sys
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
AUDIT = Path("docs/audits/material-renaissance-admission-closure-003")

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def require(value, reason):
    if not value:
        raise ValueError(reason)

def observation_identity(value):
    if isinstance(value, dict):
        return {key: observation_identity(item) for key, item in value.items()
                if key not in ("observed_at", "snapshot_sha256")}
    if isinstance(value, list):
        return [observation_identity(item) for item in value]
    return value

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-checkout", type=Path, required=True)
    parser.add_argument("--evidence-checkout", type=Path, required=True)
    parser.add_argument("--snapshot", type=Path, required=True)
    args = parser.parse_args()
    source, evidence = args.source_checkout.resolve(), args.evidence_checkout.resolve()
    audit, root = evidence / AUDIT, evidence / AUDIT / "qualification/controller-581865"
    def git(*parts):
        return subprocess.check_output(["git", "-C", str(source), *parts])
    require(git("rev-parse", "HEAD").decode().strip() == SOURCE, "Wrong frozen source")
    reducer_path = "tools/material_convergence/admission.py"
    reducer = (source / reducer_path).read_bytes()
    require(reducer == git("show", SOURCE + ":" + reducer_path), "Frozen reducer changed")
    sys.path.insert(0, str(source / "tools/material_convergence"))
    admission = importlib.import_module("admission")
    custody = json.loads((root / "original-api-custody.json").read_text())
    raw = (root / "original-controller-artifact.zip").read_bytes()
    require(len(raw) == custody["artifact"]["size_in_bytes"], "Wrong archive size")
    require("sha256:" + sha(raw) == custody["artifact"]["digest"], "Wrong archive digest")
    with zipfile.ZipFile(root / "original-controller-artifact.zip") as archive:
        require(archive.namelist() == ["admission-register.json", "attempt-1.json"],
                "Unexpected or duplicated controller members")
        archive_bytes = {name: archive.read(name) for name in archive.namelist()}
    for name, data in archive_bytes.items():
        require(data == (root / "members" / name).read_bytes(), "Extracted member changed: " + name)
    original = json.loads(archive_bytes["admission-register.json"])
    original_snapshot = json.loads(archive_bytes["attempt-1.json"])
    require(not admission.snapshot_errors(original_snapshot), "Invalid original snapshot")
    reproduced = admission.build_register(SOURCE, [original_snapshot])
    require(reproduced == original, "Original controller register did not reproduce")
    fresh = json.loads(args.snapshot.read_text())
    require(not admission.snapshot_errors(fresh), "Invalid fresh exact-attempt snapshot")
    current = admission.build_register(SOURCE, [fresh])
    require(observation_identity(current) == observation_identity(original),
            "Gate identities or dispositions changed beyond observation timestamp/snapshot digest")
    require(len(original["requirements"]) == 22, "Original gate population changed")
    jobs = {job["id"]: job for job in fresh["jobs"]["jobs"]}
    require(jobs[144243703338]["conclusion"] == "failure", "Controller did not fail")
    require(jobs[144244313382]["conclusion"] == "skipped", "Publisher was not skipped")
    counts = dict(collections.Counter(row["status"] for row in original["requirements"]))
    require(counts == {"passed": 20, "failed": 2}, "Unexpected original gate outcomes")
    result = {
        "schema": "cybersand.material-closure.actual-controller-review.v1",
        "source_commit": SOURCE, "principal_run_id": 47066389080, "run_attempt": 1,
        "original_artifact_id": 15717910015, "original_artifact_sha256": sha(raw),
        "original_members": {name: {"bytes": len(data), "sha256": sha(data)}
                             for name, data in archive_bytes.items()},
        "frozen_reducer_sha256": sha(reducer),
        "original_register_reproduced_exactly": True,
        "fresh_snapshot_preserves_all_gate_identity_and_disposition_fields": True,
        "fresh_comparison_excludes_only": ["observed_at", "snapshot_sha256"],
        "fresh_snapshot_sha256": sha(args.snapshot.read_bytes()),
        "requirement_count": len(original["requirements"]), "status_counts": counts,
        "blocking_requirements": original["blocking_requirements"],
        "controller_job_id": 144243703338, "controller_conclusion": "failure",
        "publisher_job_id": 144244313382, "publisher_conclusion": "skipped",
        "runtime_publication_executed": False,
        "review_reader_sha256": sha(Path(__file__).read_bytes()),
        "scope": "Original22 execution gates only. The separate45-record review retains scientific, tail, custody and owner requirements. Compact delivery is separate."
    }
    Path("/workspace/scratch/53dd52080383/performance-a/controller-581865-peer-replay.json").write_text(json.dumps(result, indent=2) + "\n")
    Path("/workspace/scratch/53dd52080383/performance-a/controller-581865-peer-execution-register.json").write_text(json.dumps(current, indent=2) + "\n")
    print(json.dumps(result, indent=2))

if __name__ == "__main__":
    main()

