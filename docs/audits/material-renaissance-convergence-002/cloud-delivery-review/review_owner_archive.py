#!/usr/bin/env python3
"""Hash the complete published evaluator without claiming target execution."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import zipfile
import review

ARTIFACT = {"id": 15680430930, "bytes": 2187244905,
    "sha256": "2560a8d9f1d6f424d98a794c302637fd26916491a04a4b3bc348d7dc11fbd4c7"}
JOB = 143961756172
INNER = "CyberSand-Megaflora-Performance-001-Windows.zip"
SIDECAR = "CyberSand-Megaflora-Performance-001-Windows.identity.json"
LAUNCHERS = ["Open Workbench.cmd", "Verify performance package.cmd", "Compare native performance.cmd",
             "Collect performance diagnostics.cmd", "Exercise mature forest.cmd"]


def validate_identity(value, inner_bytes):
    review.require(value.get("source_commit") == review.SOURCE and value.get("disposition") == "Draft/HOLD" and
        value.get("physical_owner_acceptance") is False and value.get("runtime_publication_eligible") is False,
        "Sealed identity source or admission disposition differs")
    review.require(value.get("execution_status") == "RELOCATED_AND_INDEPENDENT_EXECUTION_PENDING",
        "Sealed identity must describe its immutable pre-consumer stage")
    review.require(type(value.get("archive_bytes")) is int and value["archive_bytes"] == inner_bytes and inner_bytes > 0,
        "Inner ZIP byte count differs from the sealed sidecar")
    for key in ("archive_sha256", "package_manifest_sha256"):
        review.require(review.HEX.fullmatch(str(value.get(key))), "Missing declared SHA-256: " + key)
    previous = value.get("archive_revalidation", {})
    review.require(previous.get("status") == "passed" and previous.get("source_commit") == review.SOURCE and
        previous.get("archive_sha256") == value["archive_sha256"] and
        previous.get("package_manifest_sha256") == value["package_manifest_sha256"] and
        previous.get("all_original_members_rehashed") is True,
        "The original producer seal is incomplete or mismatched")


def read_outer(original, output):
    with zipfile.ZipFile(original) as archive:
        review.validate_members(archive)
        review.require(set(archive.namelist()) == {INNER, SIDECAR}, "Unexpected sealed outer inventory")
        review.require(archive.getinfo(SIDECAR).file_size <= 1024 * 1024, "Oversized identity sidecar")
        raw = archive.read(SIDECAR)
        value = json.loads(raw)
        validate_identity(value, archive.getinfo(INNER).file_size)
        review.require(shutil.disk_usage(output).free > value["archive_bytes"] + 256 * 1024 ** 2,
            "Insufficient free storage for complete inner-archive hashing")
        inner = output / INNER
        with archive.open(INNER) as source, inner.open("xb") as target:
            digest = hashlib.sha256()
            while chunk := source.read(1024 * 1024):
                digest.update(chunk)
                target.write(chunk)
        review.require(inner.stat().st_size == value["archive_bytes"] and digest.hexdigest() == value["archive_sha256"],
            "Actual inner ZIP bytes differ from the immutable sidecar")
        (output / SIDECAR).write_bytes(raw)
    return inner, value


def validate_producer(artifact, job):
    review.require(job.get("id") == JOB and job.get("name") == "Assemble immutable cumulative Windows evaluator" and
        job.get("run_id") == review.RUN and job.get("run_attempt") == 1 and job.get("head_sha") == review.SOURCE and
        job.get("status") == "completed" and job.get("conclusion") == "success", "Wrong or unsuccessful seal producer")
    expected_name = f"megaflora-performance-001-owner-windows-{review.SOURCE}-{review.RUN}-1"
    owner = artifact.get("workflow_run", {})
    review.require(artifact.get("id") == ARTIFACT["id"] and artifact.get("name") == expected_name and
        artifact.get("size_in_bytes") == ARTIFACT["bytes"] and artifact.get("digest") == "sha256:" + ARTIFACT["sha256"] and
        artifact.get("expired") is False and owner.get("id") == review.RUN and owner.get("head_sha") == review.SOURCE,
        "Published owner artifact differs from its exact source/attempt registration")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root, output = args.source_root.resolve(strict=True), args.output.resolve()
    review.require(not output.exists(), "Use a new immutable archive review directory")
    output.mkdir(parents=True)
    result = {"schema": "cybersand.material-convergence.owner-archive-byte-review.v1", "status": "running",
        "source_commit": review.SOURCE, "source_tree": review.TREE, "original_run_id": review.RUN, "original_run_attempt": 1,
        "artifact_id": ARTIFACT["id"], "producer_job_id": JOB, "review_source": os.environ.get("GITHUB_SHA"),
        "review_run_id": os.environ.get("GITHUB_RUN_ID"), "review_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "actual_target_execution_repeated": False, "runtime_publication_performed": False,
        "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    try:
        for expression, expected in (("HEAD", review.SOURCE), ("HEAD^{tree}", review.TREE)):
            review.require(subprocess.check_output(["git", "-C", str(root), "rev-parse", expression], text=True).strip() == expected,
                "The archive validators are not the frozen source")
        artifact, job = review.api(f"/actions/artifacts/{ARTIFACT['id']}"), review.api(f"/actions/jobs/{JOB}")
        validate_producer(artifact, job)
        review.write(output / "producer-metadata.json", {"artifact": artifact, "job": job})
        review.require(shutil.disk_usage(output).free > 2 * ARTIFACT["bytes"] + 1024 ** 3,
            "Insufficient storage for the complete original and inner archives")
        original = output / "original-owner-artifact.zip"
        result["outer_archive"] = review.download(ARTIFACT, original)
        inner, identity = read_outer(original, output)
        publication = review.private_module("frozen_owner_archive_validation", root / "tools/material_convergence/publication.py")
        result["archive_revalidation"] = publication.evaluator.verify_archive_payload(inner,
            identity["archive_sha256"], review.SOURCE, identity["package_manifest_sha256"])
        with zipfile.ZipFile(inner) as archive:
            raw_manifest = archive.read(publication.evaluator.MANIFEST)
            manifest = json.loads(raw_manifest)
            review.require(manifest["native_sha256"] == review.RUNTIMES["windows"], "Shipped native runtime differs")
            mission = manifest.get("megaflora_performance001", {})
            review.require(mission.get("runtime_publication_eligible") is False and
                mission.get("owner_acceptance") == "PENDING" and mission.get("disposition") == "Draft/HOLD",
                "Shipped package claims unsupported admission")
            for launcher in LAUNCHERS:
                review.require(launcher in manifest["files_sha256"], "Shipped owner command is missing")
            result["shipped_launchers"] = {name: manifest["files_sha256"][name] for name in LAUNCHERS}
            result["native_sha256"] = manifest["native_sha256"]
            result["legacy_scene_ids"] = mission.get("legacy_scene_ids")
            result["save_reopen_scope"] = "Authored-start reconstruction and recorded edits; exact grown live-state or live Wave continuation is not qualified."
            (output / publication.evaluator.MANIFEST).write_bytes(raw_manifest)
        result["sealed_identity"] = identity
        result["inner_archive_filename"] = INNER
        result["sidecar_sha256"] = review.sha(output / SIDECAR)
        result["outer_inventory"] = [INNER, SIDECAR]
        review.require(review.sha(original) == ARTIFACT["sha256"], "Original outer ZIP changed during review")
        result["status"] = "passed"
        result["scope"] = "Independent full outer/inner ZIP and complete payload hashing. Actual relocated and independent Windows execution remain separate mandatory gates."
    except BaseException as error:
        result.update(status="failed", error_type=type(error).__name__, error=str(error))
        raise
    finally:
        review.write(output / "review.json", result)
        review.emit_file("MATERIAL_OWNER_ARCHIVE_REVIEW_JSON", output / "review.json")


if __name__ == "__main__":
    main()
