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
    require(rows and len({row["artifact_id"] for row in rows}) == len(rows), "Missing or aliased artifact IDs")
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
            target = stage / name if group == "shards" else stage
            files = extract(data, target)
            receipts.append({"artifact_id": artifact_id, "name": name, "sha256": digest[7:],
                             "bytes": size, "files": files})
        stage.rename(destination)
    return {"schema": "godot-direct-artifact-download-v1", "run_id": run_id,
            "source_sha": source, "consumer_attempt": attempt, "group": group, "artifacts": receipts}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--custody", type=Path, required=True)
    parser.add_argument("--group", choices=("runtime", "plan", "shards"), required=True)
    parser.add_argument("--destination", type=Path, required=True)
    args = parser.parse_args()
    # A complete 34/36-shard cohort shares the established dependency allowance.
    # Singletons keep the ordinary operation allowance; no gameplay gate changes.
    budget = "dependency_prepare_seconds" if args.group == "shards" else "operation_seconds"
    client = GitHub(os.environ["GITHUB_TOKEN"], timeout=execution_policy.watchdog_seconds(budget))
    receipt = download(client, os.environ["GITHUB_REPOSITORY"],
                       strict_json(args.custody.read_bytes()), args.group, args.destination,
                       run_id=os.environ["GITHUB_RUN_ID"], source=os.environ["GITHUB_SHA"],
                       attempt=os.environ["GITHUB_RUN_ATTEMPT"])
    output = args.destination.with_name(args.destination.name + "-downloads.json")
    output.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(f"Downloaded {len(receipt['artifacts'])} exact {args.group} artifact(s); SHA-256 and ZIP verified")


if __name__ == "__main__":
    main()
