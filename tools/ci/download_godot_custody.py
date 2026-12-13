#!/usr/bin/env python3
"""Download the exact artifacts already authenticated by Godot attempt custody.

The REST artifact-ID endpoint has no run-list pagination boundary. Selection
and coverage remain owned by godot_attempt_custody and the platform verifiers.
"""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import tempfile
import zipfile

import execution_policy
from godot_attempt_custody import require
from performance_history import GitHub, strict_json

MAX_ARCHIVE = 256 * 1024 * 1024
MAX_EXPANDED = 1024 * 1024 * 1024
MAX_MEMBERS = 65536
PRODUCER_PREFIXES = ("linux-runtime", "native-candidate-windows", "windows-lfs-runtime")


def extract(data, destination):
    """Validate the whole ZIP directory before writing any member."""
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        members = archive.infolist()
        require(0 < len(members) <= MAX_MEMBERS, "Artifact member count exceeds bound")
        names, expanded, files = set(), 0, 0
        for member in members:
            name = member.orig_filename
            path = PurePosixPath(name)
            require(name == member.filename and name and not path.is_absolute() and
                    "\\" not in name and ":" not in name and
                    all(part not in ("", ".", "..") for part in name.rstrip("/").split("/")),
                    "Invalid artifact member path")
            key = name.rstrip("/").casefold()
            require(key not in names, "Duplicate artifact member")
            names.add(key)
            mode = member.external_attr >> 16
            require(stat.S_IFMT(mode) in (0, stat.S_IFREG, stat.S_IFDIR),
                    "Nonregular artifact member")
            require(not member.flag_bits & 1 and 0 <= member.file_size <= MAX_ARCHIVE,
                    "Encrypted or oversized artifact member")
            expanded += member.file_size
            require(expanded <= MAX_EXPANDED, "Expanded artifact exceeds bound")
            files += not member.is_dir()
        require(files > 0, "Artifact contains no files")
        for member in members:
            target = destination.joinpath(*PurePosixPath(member.filename).parts)
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(archive.read(member))  # Includes ZIP CRC verification.
        return files


def download(client, repository, custody, group, destination, *, run_id, source, attempt):
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(custody.get("schema") == "godot-artifact-custody-v1" and
            custody.get("run_id") == run_id and custody.get("source_sha") == source and
            custody.get("consumer_attempt") == attempt,
            "Download custody differs from current source/run/attempt")
    require(group in ("runtime", "plan", "shards"), "Unknown custody group")
    rows = list(custody["shards"].values()) if group == "shards" else [custody[group]]
    receipts = download_artifacts(client, repository, rows, destination, run_id=run_id,
                                  separate_directories=group == "shards")
    return {"schema": "godot-direct-artifact-download-v1", "run_id": run_id,
            "source_sha": source, "consumer_attempt": attempt, "group": group, "artifacts": receipts}


def download_artifacts(client, repository, rows, destination, *, run_id, separate_directories=False):
    """Acquire explicitly authenticated IDs; caller owns source/selection scope."""
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(isinstance(run_id, str) and re.fullmatch(r"[1-9][0-9]*", run_id), "Invalid artifact run ID")
    require(rows and len({row["artifact_id"] for row in rows}) == len(rows), "Missing or aliased artifact IDs")
    require(separate_directories or len(rows) == 1, "Multiple artifacts require separate directories")
    require(not destination.exists(), "Artifact destination already exists")
    destination.parent.mkdir(parents=True, exist_ok=True)
    receipts = []
    with tempfile.TemporaryDirectory(prefix="godot-artifact-", dir=destination.parent) as temporary:
        stage = Path(temporary) / "payload"
        stage.mkdir()
        for row in rows:
            artifact_id = row.get("artifact_id")
            require(type(artifact_id) is int and artifact_id > 0, "Invalid artifact ID")
            metadata = client.json(f"/repos/{repository}/actions/artifacts/{artifact_id}")
            workflow = metadata.get("workflow_run") or {}
            digest = row.get("artifact_digest")
            size = metadata.get("size_in_bytes")
            require(metadata.get("id") == artifact_id and metadata.get("name") == row["name"] and
                    metadata.get("expired") is False and str(workflow.get("id")) == run_id and
                    workflow.get("head_sha") == row["api_head_sha"] and
                    isinstance(digest, str) and re.fullmatch(r"sha256:[0-9a-f]{64}", digest) and
                    metadata.get("digest") == digest and type(size) is int and 0 < size <= MAX_ARCHIVE,
                    "Artifact metadata differs from authenticated custody")
            data = client.request(f"/repos/{repository}/actions/artifacts/{artifact_id}/zip", limit=MAX_ARCHIVE)
            require(len(data) == size and "sha256:" + hashlib.sha256(data).hexdigest() == digest,
                    "Artifact archive size or SHA-256 mismatch")
            name = row["name"]
            require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+", name)) and name not in (".", ".."),
                    "Invalid artifact directory name")
            target = stage / name if separate_directories else stage
            files = extract(data, target)
            receipts.append({"artifact_id": artifact_id, "name": name, "sha256": digest[7:],
                             "bytes": size, "files": files})
        stage.rename(destination)
    return receipts


def download_producer(client, repository, destination, *, artifact_id, prefix, digest,
                      producer_attempt, producer_source, run_id, source, attempt):
    """Consume an exact successful prerequisite's immutable upload outputs.

    ``needs`` supplies the ID, upload digest and actual producer attempt. A
    rerun may retain an older successful producer, but never a different source
    or run. Do not list run artifacts: the completed full campaign exceeds the
    provider's first 100 entries before its last consumers start.
    """
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(type(artifact_id) is int and artifact_id > 0 and prefix in PRODUCER_PREFIXES,
            "Invalid producer artifact identity")
    require(all(isinstance(value, str) and re.fullmatch(r"[1-9][0-9]*", value)
                for value in (run_id, attempt, producer_attempt)) and
            int(producer_attempt) <= int(attempt), "Invalid producer run or attempt")
    require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source) and
            producer_source == source, "Producer source differs from consumer checkout")
    require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest),
            "Producer upload SHA-256 is required")
    run = client.json(f"/repos/{repository}/actions/runs/{run_id}")
    require(str(run.get("id")) == run_id and type(run.get("run_attempt")) is int and
            run["run_attempt"] == int(attempt) and
            isinstance(run.get("head_sha"), str) and re.fullmatch(r"[0-9a-f]{40}", run["head_sha"]),
            "Producer workflow run identity changed")
    # A PR run's API head is its source head, while GITHUB_SHA can be the tested
    # merge commit. Authenticate both without silently treating them as equal.
    row = {"artifact_id": artifact_id, "name": f"{prefix}-{run_id}-{producer_attempt}",
           "api_head_sha": run["head_sha"], "artifact_digest": "sha256:" + digest}
    custody = {"schema": "godot-artifact-custody-v1", "run_id": run_id,
               "source_sha": source, "consumer_attempt": attempt, "runtime": row}
    receipt = download(client, repository, custody, "runtime", destination,
                       run_id=run_id, source=source, attempt=attempt)
    receipt.update(producer_attempt=producer_attempt, producer_source=producer_source,
                   api_head_sha=run["head_sha"], selection="successful-prerequisite-upload-outputs")
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    identity = parser.add_mutually_exclusive_group(required=True)
    identity.add_argument("--custody", type=Path)
    identity.add_argument("--producer-id", type=int)
    parser.add_argument("--group", choices=("runtime", "plan", "shards"))
    parser.add_argument("--producer-prefix", choices=PRODUCER_PREFIXES)
    parser.add_argument("--producer-digest")
    parser.add_argument("--producer-attempt")
    parser.add_argument("--producer-source")
    parser.add_argument("--destination", type=Path, required=True)
    parser.add_argument("--receipt", type=Path)
    args = parser.parse_args()
    producer_values = (args.producer_prefix, args.producer_digest, args.producer_attempt, args.producer_source)
    require((args.custody is not None and args.group is not None and all(v is None for v in producer_values)) or
            (args.producer_id is not None and args.group is None and all(v is not None for v in producer_values)),
            "Select complete aggregate custody or exact prerequisite outputs, never a mixture")
    # A complete 34/36-shard cohort shares the established dependency allowance.
    # Singletons keep the ordinary operation allowance; no gameplay gate changes.
    budget = "dependency_prepare_seconds" if args.group == "shards" else "operation_seconds"
    client = GitHub(os.environ["GITHUB_TOKEN"], timeout=execution_policy.watchdog_seconds(budget))
    current = {"run_id": os.environ["GITHUB_RUN_ID"], "source": os.environ["GITHUB_SHA"],
               "attempt": os.environ["GITHUB_RUN_ATTEMPT"]}
    if args.custody is not None:
        receipt = download(client, os.environ["GITHUB_REPOSITORY"],
                           strict_json(args.custody.read_bytes()), args.group, args.destination, **current)
    else:
        receipt = download_producer(client, os.environ["GITHUB_REPOSITORY"], args.destination,
                                    artifact_id=args.producer_id, prefix=args.producer_prefix,
                                    digest=args.producer_digest, producer_attempt=args.producer_attempt,
                                    producer_source=args.producer_source, **current)
    output = args.receipt or args.destination.with_name(args.destination.name + "-downloads.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Downloaded {len(receipt['artifacts'])} exact {receipt['group']} artifact(s); SHA-256 and ZIP verified")


if __name__ == "__main__":
    main()
