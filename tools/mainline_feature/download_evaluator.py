#!/usr/bin/env python3
"""Download one exact published evaluator artifact without changing its bytes.

This authenticates the outer Actions archive. The portable qualifier remains
responsible for safe extraction, the inner package ledger and actual execution.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import fetch_builds  # noqa: E402

MAX_ARCHIVE_BYTES = 512 * 1024 * 1024
MAX_METADATA_BYTES = 1024 * 1024
DEADLINE_SECONDS = 600
SOCKET_TIMEOUT_SECONDS = 30
CHUNK_BYTES = 1024 * 1024
SHA1 = re.compile(r"[0-9a-f]{40}\Z")
SHA256 = re.compile(r"[0-9a-f]{64}\Z")
NAME = re.compile(r"[A-Za-z0-9_.-]{1,255}\Z")


class DownloadError(ValueError):
    """A fixed, credential-free refusal reason suitable for the receipt."""


def require(condition, reason):
    if not condition:
        raise DownloadError(reason)


def remaining(until):
    value = until - time.monotonic()
    require(value > 0, "Artifact download deadline exhausted")
    return value


def safe_https(url):
    parsed = urllib.parse.urlparse(url)
    require(parsed.scheme == "https" and parsed.hostname and not parsed.username
            and not parsed.password and parsed.port in (None, 443),
            "Artifact endpoint or redirect must retain credential-free HTTPS")


class BoundedRedirect(fetch_builds.Redirect):
    """Retain the established cross-host token stripping with a shared deadline."""

    def __init__(self, until):
        super().__init__()
        self.until = until

    def redirect_request(self, request, fp, code, message, headers, new_url):
        remaining(self.until)
        safe_https(new_url)
        return super().redirect_request(request, fp, code, message, headers, new_url)


class Client:
    def __init__(self, token, until):
        self.token, self.until = token, until
        self.opener = urllib.request.build_opener(BoundedRedirect(until))

    def open(self, endpoint):
        safe_https(endpoint)
        require(endpoint.startswith(fetch_builds.API + "/actions/artifacts/"),
                "Only the selected repository artifact API may receive the token")
        headers = {"Accept": "application/vnd.github+json",
                   "X-GitHub-Api-Version": "2022-11-28",
                   "User-Agent": "CyberSand-mainline-feature-evaluator"}
        if self.token:
            headers["Authorization"] = "Bearer " + self.token
        request = urllib.request.Request(endpoint, headers=headers, method="GET")
        return self.opener.open(request, timeout=min(SOCKET_TIMEOUT_SECONDS, remaining(self.until)))


def copy_bounded(response, destination, *, limit, until, expected_size=None):
    length = response.headers.get("Content-Length")
    if length is not None:
        require(re.fullmatch(r"[0-9]+", length) is not None, "Invalid artifact Content-Length")
        length = int(length)
        require(0 <= length <= limit, "Response Content-Length exceeds the byte bound")
        if expected_size is not None:
            require(length == expected_size, "Response size differs from provider metadata")
    total, digest = 0, hashlib.sha256()
    # HTTPResponse.read1 performs at most one underlying read. A plain read(n)
    # could keep collecting a slow response without returning to the deadline.
    read = getattr(response, "read1", response.read)
    while True:
        remaining(until)
        chunk = read(min(CHUNK_BYTES, limit + 1 - total))
        # A blocked socket may finish late, including EOF. Late bytes never pass.
        remaining(until)
        if not chunk:
            break
        total += len(chunk)
        require(total <= limit, "Response exceeds the streamed byte bound")
        destination.write(chunk)
        digest.update(chunk)
    if length is not None:
        require(total == length, "Response ended before Content-Length")
    if expected_size is not None:
        require(total == expected_size, "Downloaded size differs from provider metadata")
    return total, digest.hexdigest()


def strict_json(data):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate key in artifact metadata")
            result[key] = value
        return result

    def constant(_value):
        raise DownloadError("Nonfinite value in artifact metadata")

    try:
        result = json.loads(data, object_pairs_hook=pairs, parse_constant=constant)
    except (UnicodeError, json.JSONDecodeError) as error:
        raise DownloadError("Artifact metadata is not valid JSON") from error
    require(type(result) is dict, "Artifact metadata is not an object")
    return result


def authenticate(row, actual):
    require(type(actual.get("id")) is int, "Artifact metadata ID is not an integer")
    run = actual.get("workflow_run")
    require(type(run) is dict and type(run.get("id")) is int,
            "Artifact metadata workflow run is missing")
    try:
        fetch_builds.metadata(row, actual)
    except ValueError as error:
        raise DownloadError("Artifact ID, name, expiry, provider digest, run or source differs") from error
    size = actual.get("size_in_bytes")
    require(type(size) is int and 0 < size <= MAX_ARCHIVE_BYTES,
            "Artifact metadata size is missing or exceeds the byte bound")
    return {"id": actual["id"], "name": actual["name"], "expired": False,
            "digest": actual["digest"], "size_in_bytes": size,
            "workflow_run": {"id": run["id"], "head_sha": run["head_sha"]}}


def selected(artifact_id, name, run_id, source, digest):
    require(type(artifact_id) is int and artifact_id > 0, "Artifact ID must be a positive integer")
    require(type(run_id) is int and run_id > 0, "Run ID must be a positive integer")
    require(isinstance(name, str) and NAME.fullmatch(name), "Invalid expected artifact name")
    require(isinstance(source, str) and SHA1.fullmatch(source), "Expected source must be a full commit")
    require(isinstance(digest, str), "Expected upload digest is missing")
    digest = digest.removeprefix("sha256:")
    require(SHA256.fullmatch(digest), "Expected upload digest must be SHA-256")
    return {"artifact_id": artifact_id, "artifact_name": name, "run_id": run_id,
            "source": source, "zip_sha256": digest}


def sanitized_error(error):
    # HTTP exceptions can contain signed URLs. Never serialize their text.
    result = {"kind": type(error).__name__}
    if isinstance(error, DownloadError):
        result["reason"] = str(error)
    elif isinstance(error, urllib.error.HTTPError):
        result["http_status"] = error.code
    return result


def download(row, output, *, client_factory=Client):
    row = selected(row["artifact_id"], row["artifact_name"], row["run_id"],
                   row["source"], row["zip_sha256"])
    output = Path(output).resolve()
    output.mkdir(parents=True, exist_ok=False)
    started = time.monotonic()
    until = started + DEADLINE_SECONDS
    receipt = {"schema": "cybersand-mainline-evaluator-download-v1", "ok": False,
               "status": "running", "repository": "techrote/cybersand",
               "expected": row, "archive": "published-artifact.zip",
               "limits": {"archive_bytes": MAX_ARCHIVE_BYTES,
                          "metadata_bytes": MAX_METADATA_BYTES,
                          "admission_deadline_seconds": DEADLINE_SECONDS,
                          "socket_timeout_seconds": SOCKET_TIMEOUT_SECONDS},
               "portable_qualification": "not_executed"}
    archive = output / receipt["archive"]

    def save():
        receipt["elapsed_seconds"] = round(time.monotonic() - started, 3)
        temporary = output / "download.json.tmp"
        temporary.write_text(json.dumps(receipt, indent=2, allow_nan=False) + "\n", encoding="utf-8")
        temporary.replace(output / "download.json")

    try:
        save()
        token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN") or ""
        client = client_factory(token, until)
        endpoint = fetch_builds.API + "/actions/artifacts/" + str(row["artifact_id"])
        receipt["stage"] = "metadata"
        metadata_bytes = io.BytesIO()
        with client.open(endpoint) as response:
            copy_bounded(response, metadata_bytes, limit=MAX_METADATA_BYTES, until=until)
        actual = strict_json(metadata_bytes.getvalue())
        receipt["metadata"] = authenticate(row, actual)
        save()
        receipt["stage"] = "archive"
        with client.open(endpoint + "/zip") as response, archive.open("xb") as stream:
            size, digest = copy_bounded(response, stream, limit=MAX_ARCHIVE_BYTES,
                                        until=until, expected_size=actual["size_in_bytes"])
        receipt["archive_size"] = size
        receipt["archive_sha256"] = digest
        require(digest == row["zip_sha256"], "Original archive SHA-256 differs from upload digest")
        require(zipfile.is_zipfile(archive), "Published outer artifact is not a ZIP archive")
        remaining(until)
        receipt.update(ok=True, status="passed", stage="complete")
        save()
        return receipt
    except BaseException as error:
        receipt.update(ok=False, status="failed", error=sanitized_error(error))
        if archive.exists():
            receipt["retained_archive_bytes"] = archive.stat().st_size
        save()
        raise


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifact-id", type=int, required=True)
    parser.add_argument("--expected-name", required=True)
    parser.add_argument("--expected-run", type=int, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-digest", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    try:
        row = selected(args.artifact_id, args.expected_name, args.expected_run,
                       args.expected_source, args.expected_digest)
        receipt = download(row, args.output)
    except (Exception, KeyboardInterrupt) as error:
        print(json.dumps({"ok": False, "error": sanitized_error(error)}, sort_keys=True))
        return 1
    print(json.dumps({"ok": True, "artifact_id": receipt["expected"]["artifact_id"],
                      "archive_sha256": receipt["archive_sha256"],
                      "archive_size": receipt["archive_size"],
                      "portable_qualification": receipt["portable_qualification"]}, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
