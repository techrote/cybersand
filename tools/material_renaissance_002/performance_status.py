#!/usr/bin/env python3
"""Retain the registered result while keeping the experimental gallery on HOLD.

The predecessor CLI still owns every numeric reduction and threshold. This
wrapper preserves its original status, seals all supplied evidence, and gives
the successor an explicit non-publication disposition. It never runs a probe,
stages a runtime, or changes a registered performance result.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = "cybersand.material-renaissance-002.performance-status"
LEGACY_SCHEMA = "cybersand.material-renaissance.performance-status"
HOLD_REASON = "Experimental gallery; production promotion and runtime publication are not enabled."
JOB_RESULTS = ("success", "failure", "cancelled", "skipped")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def evidence_files(directory: Path | None) -> dict[str, str]:
    """Inventory every retained regular file; no special subtree is omitted."""
    if directory is None or not directory.exists():
        require(directory is None or not directory.is_symlink(), "Performance evidence cannot be a symlink")
        return {}
    require(directory.is_dir() and not directory.is_symlink(), "Performance evidence must be a regular directory")
    result = {}
    for path in sorted(directory.rglob("*")):
        require(not path.is_symlink(), "Performance evidence cannot contain symlinks")
        if path.is_dir():
            continue
        require(path.is_file(), "Performance evidence contains a non-regular file")
        name = path.relative_to(directory).as_posix()
        require("\\" not in name and not PurePosixPath(name).is_absolute() and
                ".." not in PurePosixPath(name).parts, "Unsafe performance evidence path")
        with path.open("rb") as stream:
            result[name] = hashlib.file_digest(stream, "sha256").hexdigest()
    return result


def _registered_status(source: str, directory: Path, job_result: str,
                       workflow_run_id: str | None = None) -> dict:
    # A separate Python process gives the old helper its own qualification and
    # package imports. Loading it into this successor's module namespace would
    # accidentally substitute same-named successor modules for predecessor ones.
    environment = dict(os.environ)
    if workflow_run_id is not None:
        environment["GITHUB_RUN_ID"] = workflow_run_id
    with tempfile.TemporaryDirectory(prefix="mr002-performance-status-") as temporary:
        output = Path(temporary) / "registered-status.json"
        command = [sys.executable, str(ROOT / "tools/material_renaissance/publication.py"),
                   "performance-status", "--source-sha", source, "--job-result", job_result,
                   "--performance", str(directory.resolve()), "--output", str(output)]
        completed = subprocess.run(command, cwd=ROOT, env=environment, text=True,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=120)
        require(completed.returncode == 0,
                "Predecessor performance reduction failed: " + completed.stderr.strip())
        return json.loads(output.read_text(encoding="utf-8"))


def _compose(source: str, files: dict, registered: dict | None,
             origin: str | None = None) -> dict:
    result = dict(registered) if registered is not None else {
        "source_commit": source, "owner_acceptance": "PENDING",
        "disposition": "HOLD_NOT_EVALUATED",
        "reason": "No registered performance status was supplied; retained files are unevaluated.",
    }
    result.update(schema=SCHEMA, schema_version=1, source_commit=source,
                  files_sha256=files, owner_acceptance="PENDING",
                  experimental_gallery=True, production_promotion=False,
                  runtime_publication_eligible=False,
                  registered_performance_eligible=registered["runtime_publication_eligible"] if registered else False,
                  publication_hold_reason=HOLD_REASON,
                  registered_performance_status=registered,
                  registered_evidence_directory=origin)
    return result


def _relocated_reason(reason: str, location: str) -> str:
    # OSError formats a filename with repr(), including escaped Windows
    # backslashes. Normalise only the recorded root, never arbitrary prose.
    for prefix in (repr(location)[1:-1], location):
        for separator in ("\\\\", "\\", "/"):
            reason = reason.replace(prefix + separator, "<retained-performance>/")
        reason = reason.replace(prefix, "<retained-performance>")
    return reason


def not_evaluated(source: str, directory: Path | None = None) -> dict:
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "Invalid performance source identity")
    return _compose(source, evidence_files(directory), None)


def evaluate(source: str, directory: Path, job_result: str) -> dict:
    require(re.fullmatch(r"[0-9a-f]{40}", source) is not None and job_result in JOB_RESULTS,
            "Invalid workflow performance context")
    before = evidence_files(directory)
    registered = _registered_status(source, directory, job_result)
    require(evidence_files(directory) == before, "Performance evidence changed during reduction")
    return _compose(source, before, registered, str(directory.resolve()))


def verify(value: dict, source: str, directory: Path | None) -> dict:
    require(isinstance(value, dict) and re.fullmatch(r"[0-9a-f]{40}", source) is not None and
            value.get("source_commit") == source, "Performance status belongs to another source")
    require(value.get("schema") == SCHEMA and type(value.get("schema_version")) is int and
            value["schema_version"] == 1 and value.get("experimental_gallery") is True and
            value.get("production_promotion") is False and value.get("runtime_publication_eligible") is False and
            type(value.get("registered_performance_eligible")) is bool and
            value.get("owner_acceptance") == "PENDING", "Experimental performance status cannot enable publication")
    files = evidence_files(directory)
    require(value.get("files_sha256") == files,
            "Retained performance evidence is missing, extra or changed")
    registered = value.get("registered_performance_status")
    origin = value.get("registered_evidence_directory")
    require(registered is None or isinstance(registered, dict), "Invalid original registered status")
    if registered is None:
        require(value == not_evaluated(source, directory), "Unevaluated performance status claims qualification")
        return value
    require(registered.get("schema") == LEGACY_SCHEMA and registered.get("source_commit") == source and
            registered.get("owner_acceptance") == "PENDING" and
            type(registered.get("runtime_publication_eligible")) is bool and
            registered.get("workflow_job_result") in JOB_RESULTS and
            isinstance(registered.get("workflow_run_id"), str) and
            isinstance(origin, str) and bool(origin), "Original registered status is incomplete or from another source")
    require(value == _compose(source, files, registered, origin),
            "Experimental status changed its original result or enabled publication")
    # A missing evidence directory is permitted only for an honestly retained
    # unavailable/incomplete result. A previous positive result cannot survive it.
    if directory is None:
        require(not files, "Missing performance evidence directory")
        with tempfile.TemporaryDirectory(prefix="mr002-unavailable-performance-") as temporary:
            actual_directory = Path(temporary) / "unavailable"
            recomputed = _registered_status(source, actual_directory, registered["workflow_job_result"],
                                             registered["workflow_run_id"])
            actual_origin = str(actual_directory.resolve())
    else:
        recomputed = _registered_status(source, directory, registered["workflow_job_result"],
                                         registered["workflow_run_id"])
        actual_origin = str(directory.resolve())
    # Error messages can contain the original absolute evidence location. Keep
    # that original verbatim while comparing the relocated diagnostic faithfully.
    original_compare, recomputed_compare = dict(registered), dict(recomputed)
    for record, location in ((original_compare, origin), (recomputed_compare, actual_origin)):
        if isinstance(record.get("reason"), str):
            record["reason"] = _relocated_reason(record["reason"], location)
    require(original_compare == recomputed_compare,
            "Registered performance result no longer reproduces from its original evidence")
    require(evidence_files(directory) == files, "Performance evidence changed during verification")
    return value


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--job-result", choices=JOB_RESULTS, required=True)
    parser.add_argument("--performance", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "Choose a fresh performance-status receipt")
    require(not args.output.resolve().is_relative_to(args.performance.resolve()),
            "Performance status must be outside its retained evidence directory")
    value = evaluate(args.source_sha, args.performance, args.job_result)
    verify(value, args.source_sha, args.performance)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"source_commit": args.source_sha, "disposition": value["disposition"],
                      "registered_performance_eligible": value["registered_performance_eligible"],
                      "runtime_publication_eligible": False}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
