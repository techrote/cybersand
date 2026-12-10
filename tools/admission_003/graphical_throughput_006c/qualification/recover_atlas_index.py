#!/usr/bin/env python3
"""Read-only recovery of one authenticated existing atlas artifact; no execution."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import shutil
import stat
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPOSITORY = "techrote/cybersand"
BRANCH = "renaissance/admission-003-graphical-throughput-006c"
SOURCE = "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634"
RUN, ATTEMPT, JOB, ARTIFACT = 48569238356, 1, 149323110623, 16427257687
SIZE = 1296602643
DIGEST = "9cd00e88df7ef52d838b6eaae06f58707b807a8a7ca32aebf10166d339cd1005"
NAME = f"admission-006c-native-atlas-{SOURCE}-{RUN}-{ATTEMPT}"


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(1024 * 1024):
            result.update(block)
    return result.hexdigest()


def github(path, token):
    request = urllib.request.Request("https://api.github.com/repos/" + REPOSITORY + path,
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-006c-artifact-recovery"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        return None


def download(path, token):
    request = urllib.request.Request(f"https://api.github.com/repos/{REPOSITORY}/actions/artifacts/{ARTIFACT}/zip",
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-006c-artifact-recovery"})
    # Never forward the repository token to the artifact-storage redirect.
    opener = urllib.request.build_opener(NoRedirect)
    try:
        with opener.open(request, timeout=60):
            raise ValueError("Expected an explicit artifact-storage redirect")
    except urllib.error.HTTPError as error:
        require(error.code in (301, 302, 303, 307, 308), "Artifact API did not return an authorized download redirect")
        target = error.headers.get("Location", "")
    parsed = urllib.parse.urlparse(target)
    require(parsed.scheme == "https" and parsed.hostname is not None
            and (parsed.hostname.endswith(".blob.core.windows.net") or parsed.hostname.endswith(".actions.githubusercontent.com")),
            "Artifact redirect is outside the expected HTTPS storage owners")
    digest = hashlib.sha256()
    count = 0
    with urllib.request.urlopen(urllib.request.Request(target, headers={"User-Agent": "cybersand-006c-artifact-recovery"}), timeout=120) as response, path.open("xb") as output:
        while block := response.read(1024 * 1024):
            count += len(block)
            require(count <= SIZE, "Artifact exceeded the exact recorded ZIP size")
            digest.update(block)
            output.write(block)
    require(count == SIZE and digest.hexdigest() == DIGEST, "Complete original ZIP bytes/digest differ")
    return {"bytes": count, "sha256": digest.hexdigest(), "scope": "Entire downloaded original ZIP streamed and hashed by this recovery job"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    request_bytes = args.request.read_bytes()
    request = json.loads(request_bytes)
    expected = {"schema": "cybersand.006c.atlas-recovery-index-request.v1", "sequence": 1,
                "repository": REPOSITORY, "run_id": RUN, "attempt": ATTEMPT, "job_id": JOB,
                "source": SOURCE, "artifact_id": ARTIFACT, "artifact_name": NAME,
                "zip_bytes": SIZE, "zip_sha256": DIGEST, "mode": "complete-index-and-small-receipts"}
    require(request == expected, "Only the exact reviewed original atlas artifact request is supported")
    report = {"schema": "cybersand.006c.atlas-recovery-index.v1", "status": "running", "errors": [],
              "request": request, "request_sha256": hashlib.sha256(request_bytes).hexdigest(),
              "recovery_source": os.environ.get("GITHUB_SHA"), "recovery_run": os.environ.get("GITHUB_RUN_ID"),
              "script_sha256": sha(Path(__file__)), "graphical_execution": False,
              "original_acceptance_claim": False, "original_workloads_rerun": False,
              "scope": "Read-only retrieval/index of an already completed original artifact; raw numerical requalification remains pending"}
    began = time.monotonic()
    try:
        token = os.environ["GH_TOKEN"]
        artifact = github(f"/actions/artifacts/{ARTIFACT}", token)
        run = github(f"/actions/runs/{RUN}", token)
        job = github(f"/actions/jobs/{JOB}", token)
        require(artifact["id"] == ARTIFACT and artifact["name"] == NAME and artifact["size_in_bytes"] == SIZE
                and artifact["digest"] == "sha256:" + DIGEST and artifact["expired"] is False
                and artifact["workflow_run"]["id"] == RUN and artifact["workflow_run"]["head_sha"] == SOURCE,
                "Provider artifact identity differs")
        require(run["id"] == RUN and run["run_attempt"] == ATTEMPT and run["head_sha"] == SOURCE
                and run["head_branch"] == BRANCH and run["status"] == "completed"
                and job["id"] == JOB and job["run_id"] == RUN and job["status"] == "completed"
                and job["conclusion"] == "success"
                and job["name"] == "Original native GL visual shard and byte-exact atlas",
                "Exact original source/run/attempt/job identity differs")
        report["provider"] = {"artifact": artifact, "run": {key: run.get(key) for key in
            ("id", "run_attempt", "head_sha", "head_branch", "status", "conclusion", "created_at", "updated_at", "html_url")},
            "job": {key: job.get(key) for key in ("id", "run_id", "name", "status", "conclusion", "started_at", "completed_at", "html_url")}}
        with tempfile.TemporaryDirectory(prefix="006c-atlas-recovery-", dir=os.environ.get("RUNNER_TEMP")) as temporary:
            archive = Path(temporary) / "original.zip"
            report["verified_original_zip"] = download(archive, token)
            selected = []
            with zipfile.ZipFile(archive) as zipped:
                members, names, totals = [], set(), {}
                for item in zipped.infolist():
                    name = PurePosixPath(item.filename)
                    require(item.filename not in names and not name.is_absolute() and ".." not in name.parts
                            and "\\" not in item.filename and name.parts and ":" not in name.parts[0], "Unsafe/duplicate original ZIP member")
                    names.add(item.filename)
                    mode = item.external_attr >> 16
                    row = {"path": item.filename, "bytes": item.file_size, "compressed_bytes": item.compress_size,
                           "crc32": f"{item.CRC:08x}", "compression": item.compress_type, "mode": mode,
                           "directory": item.is_dir(), "member_bytes_independently_read": False}
                    members.append(row)
                    group = name.parts[0]
                    subtotal = totals.setdefault(group, {"members": 0, "bytes": 0, "compressed_bytes": 0})
                    subtotal["members"] += 1
                    subtotal["bytes"] += item.file_size
                    subtotal["compressed_bytes"] += item.compress_size
                    # First-stage inspection only: no arbitrary raw-image subset.
                    if not item.is_dir() and name.suffix.lower() in (".json", ".log") and item.file_size <= 8 * 1024 * 1024:
                        require(not stat.S_ISLNK(mode) and not item.flag_bits & 1, "Receipt must be an unencrypted regular ZIP member")
                        selected.append((item, row))
                index = {"schema": "cybersand.006c.complete-original-atlas-zip-index.v1", "artifact_id": ARTIFACT,
                         "complete_zip_sha256": DIGEST, "members": members, "top_level_totals": totals,
                         "scope": "Complete central directory; only explicitly marked receipt members have separately verified uncompressed CRC/SHA bytes"}
                index_path = output / "complete-index.json"
                index_path.write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
                report.update(index_sha256=sha(index_path), indexed_members=len(members), top_level_totals=totals)
                require(sum(item.file_size for item, _row in selected) <= 64 * 1024 * 1024,
                        "Small-receipt population exceeds the reviewed bound; complete index needs separate review")
                for item, row in selected:
                    path = output / "receipts" / PurePosixPath(item.filename)
                    path.parent.mkdir(parents=True, exist_ok=True)
                    with zipped.open(item) as source, path.open("xb") as target:
                        shutil.copyfileobj(source, target, length=1024 * 1024)
                    require(path.stat().st_size == item.file_size, "Receipt member length differs")
                    # ZipExtFile verifies the stored CRC when EOF is consumed.
                    row.update(member_bytes_independently_read=True, sha256=sha(path), crc_verified=True)
            index_path.write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
            report.update(index_sha256=sha(index_path), indexed_members=len(members), top_level_totals=totals,
                          copied_receipts=len(selected), copied_receipt_bytes=sum(item.file_size for item, _row in selected))
        require(args.request.read_bytes() == request_bytes, "Recovery request changed during retrieval")
        require(sha(Path(__file__)) == report["script_sha256"], "Recovery script changed during retrieval")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    (output / "recovery.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: report.get(key) for key in ("status", "seconds", "indexed_members", "top_level_totals", "copied_receipts", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
