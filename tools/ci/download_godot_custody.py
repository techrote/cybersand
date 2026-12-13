#!/usr/bin/env python3
"""Download the exact artifacts already authenticated by Godot attempt custody.

The REST artifact-ID endpoint has no run-list pagination boundary. Selection
and coverage remain owned by godot_attempt_custody and the platform verifiers.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import tempfile
import threading
import zipfile

import artifact_log_chunks
from artifact_log_chunks import MAX_ARCHIVE, MAX_EXPANDED, MAX_MEMBERS
import execution_policy
from godot_attempt_custody import require
from performance_history import GitHub, strict_json

MAX_WORKERS = 4
PRODUCER_PREFIXES = ("linux-runtime", "native-candidate-windows", "windows-lfs-runtime")


def extract(data, destination, *, until=None):
    """Validate the whole ZIP directory before writing any member."""
    artifact_log_chunks.check_deadline(until)
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        members = archive.infolist()
        require(0 < len(members) <= MAX_MEMBERS, "Artifact member count exceeds bound")
        names, expanded, files = set(), 0, 0
        for member in members:
            artifact_log_chunks.check_deadline(until)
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
        require(not destination.is_symlink() and
                (not destination.exists() or destination.is_dir() and not any(destination.iterdir())),
                "Artifact extraction destination is not empty")
        restored = artifact_log_chunks.restore(archive, destination, until=until,
                                               max_member=MAX_ARCHIVE, max_expanded=MAX_EXPANDED)
        if restored is not None:
            return restored
        for member in members:
            artifact_log_chunks.check_deadline(until)
            target = destination.joinpath(*PurePosixPath(member.filename).parts)
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(member) as source, target.open("xb") as output:
                    # Streaming retains ZIP CRC verification without allocating
                    # an entire member, and shares the acquisition deadline.
                    artifact_log_chunks.copy_exact(source, output, member.file_size, until)
                    require(not source.read(1), "ZIP member exceeds declared bytes")
        artifact_log_chunks.check_deadline(until)
        return files


def download(client, repository, custody, group, destination, *, run_id, source, attempt, workers=1):
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(custody.get("schema") == "godot-artifact-custody-v1" and
            custody.get("run_id") == run_id and custody.get("source_sha") == source and
            custody.get("consumer_attempt") == attempt,
            "Download custody differs from current source/run/attempt")
    require(group in ("runtime", "plan", "shards"), "Unknown custody group")
    rows = list(custody["shards"].values()) if group == "shards" else [custody[group]]
    receipts = download_artifacts(client, repository, rows, destination, run_id=run_id,
                                  separate_directories=group == "shards", workers=workers)
    return {"schema": "godot-direct-artifact-download-v1", "run_id": run_id,
            "source_sha": source, "consumer_attempt": attempt, "group": group, "artifacts": receipts}


def download_artifacts(client, repository, rows, destination, *, run_id, separate_directories=False,
                       workers=1):
    """Acquire exact IDs with bounded overlap and atomic whole-set publication.

    Receipts retain the caller's order, independent of transfer completion order.
    The serial library default is retained; the CLI overlaps up to four shard
    transfers. Workers have independent HTTP openers and share the caller's
    original absolute deadline. A failure cancels queued work, waits for owned
    active work and discards the complete unpublished staging directory.
    """
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(isinstance(run_id, str) and re.fullmatch(r"[1-9][0-9]*", run_id), "Invalid artifact run ID")
    require(type(workers) is int and 1 <= workers <= MAX_WORKERS, "Invalid artifact worker bound")
    require(rows and len({row["artifact_id"] for row in rows}) == len(rows), "Missing or aliased artifact IDs")
    require(separate_directories or len(rows) == 1, "Multiple artifacts require separate directories")
    names = set()
    for row in rows:
        require(type(row.get("artifact_id")) is int and row["artifact_id"] > 0, "Invalid artifact ID")
        name = row.get("name")
        require(isinstance(name, str) and bool(re.fullmatch(r"[A-Za-z0-9_.-]+", name)) and
                name not in (".", ".."), "Invalid artifact directory name")
        require(name.casefold() not in names, "Aliased artifact directory names")
        names.add(name.casefold())
    worker_count = min(workers, len(rows))
    require(worker_count == 1 or callable(getattr(client, "fork", None)),
            "Parallel artifact client must preserve the collection deadline when forked")
    require(not destination.exists(), "Artifact destination already exists")
    destination.parent.mkdir(parents=True, exist_ok=True)
    receipts = [None] * len(rows)
    local = threading.local()
    with tempfile.TemporaryDirectory(prefix="godot-artifact-", dir=destination.parent) as temporary:
        stage = Path(temporary) / "payload"
        stage.mkdir()

        def acquire(row):
            if worker_count == 1:
                reader = client
            else:
                if not hasattr(local, "client"):
                    local.client = client.fork()
                reader = local.client
            artifact_id = row["artifact_id"]
            metadata = reader.json(f"/repos/{repository}/actions/artifacts/{artifact_id}")
            workflow = metadata.get("workflow_run") or {}
            digest = row.get("artifact_digest")
            size = metadata.get("size_in_bytes")
            require(metadata.get("id") == artifact_id and metadata.get("name") == row["name"] and
                    metadata.get("expired") is False and str(workflow.get("id")) == run_id and
                    workflow.get("head_sha") == row["api_head_sha"] and
                    isinstance(digest, str) and re.fullmatch(r"sha256:[0-9a-f]{64}", digest) and
                    metadata.get("digest") == digest and type(size) is int and 0 < size <= MAX_ARCHIVE,
                    "Artifact metadata differs from authenticated custody")
            data = reader.request(f"/repos/{repository}/actions/artifacts/{artifact_id}/zip", limit=MAX_ARCHIVE)
            require(len(data) == size and "sha256:" + hashlib.sha256(data).hexdigest() == digest,
                    "Artifact archive size or SHA-256 mismatch")
            name = row["name"]
            target = stage / name if separate_directories else stage
            files = extract(data, target, until=getattr(reader, "until", None))
            return {"artifact_id": artifact_id, "name": name, "sha256": digest[7:],
                    "bytes": size, "files": files}

        if worker_count == 1:
            receipts = [acquire(row) for row in rows]
        else:
            pool = ThreadPoolExecutor(max_workers=worker_count, thread_name_prefix="godot-artifact")
            futures = {}
            try:
                futures = {pool.submit(acquire, row): index for index, row in enumerate(rows)}
                for future in as_completed(futures):
                    receipts[futures[future]] = future.result()
            finally:
                # Never delete staging while an owned worker can still write it.
                # Active reads retain the same original deadline; queued reads
                # have no entitlement to run after any integrity failure.
                pool.shutdown(wait=True, cancel_futures=True)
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
    parser.add_argument("--workers", type=int, default=MAX_WORKERS,
                        help="Independent shard transfers (1..4; default 4); singletons stay serial")
    args = parser.parse_args()
    producer_values = (args.producer_prefix, args.producer_digest, args.producer_attempt, args.producer_source)
    require((args.custody is not None and args.group is not None and all(v is None for v in producer_values)) or
            (args.producer_id is not None and args.group is None and all(v is not None for v in producer_values)),
            "Select complete aggregate custody or exact prerequisite outputs, never a mixture")
    require(1 <= args.workers <= MAX_WORKERS, "Invalid artifact worker bound")
    # A complete source-derived cohort shares the established dependency allowance.
    # Singletons keep the ordinary operation allowance; no gameplay gate changes.
    budget = "dependency_prepare_seconds" if args.group == "shards" else "operation_seconds"
    client = GitHub(os.environ["GITHUB_TOKEN"], timeout=execution_policy.watchdog_seconds(budget))
    current = {"run_id": os.environ["GITHUB_RUN_ID"], "source": os.environ["GITHUB_SHA"],
               "attempt": os.environ["GITHUB_RUN_ATTEMPT"]}
    if args.custody is not None:
        receipt = download(client, os.environ["GITHUB_REPOSITORY"],
                           strict_json(args.custody.read_bytes()), args.group, args.destination,
                           workers=args.workers, **current)
    else:
        receipt = download_producer(client, os.environ["GITHUB_REPOSITORY"], args.destination,
                                    artifact_id=args.producer_id, prefix=args.producer_prefix,
                                    digest=args.producer_digest, producer_attempt=args.producer_attempt,
                                    producer_source=args.producer_source, **current)
    output = args.receipt or args.destination.with_name(args.destination.name + "-downloads.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    workers = min(args.workers, len(receipt["artifacts"])) if args.custody is not None else 1
    print(f"Downloaded {len(receipt['artifacts'])} exact {receipt['group']} artifact(s); "
          f"SHA-256 and ZIP verified; transfer_workers={workers}, shared_collection_deadline=true")


if __name__ == "__main__":
    main()
