#!/usr/bin/env python3
"""Relay one authenticated original refusal report. Never import application code."""
from __future__ import annotations
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPO = "techrote/cybersand"
BRANCH = "integration/objectshard-m4-convergence-20261129"
FAILED_SHA = "0973a8103a671cdf716884f6b88fa296a1a740be"
FAILED_RUN = 46329468674
FAILED_JOB = 141555696007
MEMBER = "records/observer-report.json"
DRIVER = ".github/workflows/objectshard-original-receipts/observer.py"
REQUEST = ".github/workflows/objectshard-original-receipts/request.json"
FILES = {DRIVER, REQUEST, ".github/workflows/objectshard-original-receipt-observer.yml"}
PIN = {"id": 15337557066,
       "name": "objectshard-original-receipt-observer-46329468674-1",
       "bytes": 124740958,
       "sha256": "8402772d7740b7e18b0e2fcb6e81893ab37665364bfd130fa51685a031713607"}
LIMIT = 512 * 1024
CHUNK = 3072
PREFIX = "OBJECTSHARD_OBSERVER_DIAGNOSTIC "

def need(ok, message):
    if not ok:
        raise ValueError(message)

def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def json_bytes(value):
    return (json.dumps(value, indent=2, sort_keys=True, ensure_ascii=True) + "\n").encode("ascii")

def write(path, raw):
    with Path(path).open("xb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())

def save(path, value):
    write(path, json_bytes(value))

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

def api(endpoint, records, label):
    need(endpoint.startswith("/repos/" + REPO + "/actions/"), "Unregistered metadata endpoint")
    token = os.environ.get("GH_TOKEN", "")
    need(bool(token), "Read-only token unavailable")
    request = urllib.request.Request("https://api.github.com" + endpoint,
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "original-refusal-diagnostic"})
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            status, raw = response.status, response.read(2 * 1024**2 + 1)
    except urllib.error.HTTPError as error:
        try:
            status, raw = error.code, error.read(2 * 1024**2 + 1)
        finally:
            error.close()
        write(records / label, raw)
        save(records / (label + ".http.json"), {"status": status, "bytes": len(raw),
             "truncated": len(raw) > 2 * 1024**2, "redirects_followed": False})
        raise ValueError("Metadata refused " + label + ": HTTP " + str(status)) from None
    except (urllib.error.URLError, OSError) as error:
        save(records / (label + ".transport.json"), {"status": None,
             "error_type": type(error).__name__, "original_body": "unavailable"})
        raise ValueError("Metadata transport failed: " + type(error).__name__) from None
    write(records / label, raw)
    save(records / (label + ".http.json"), {"status": status, "bytes": len(raw),
         "truncated": len(raw) > 2 * 1024**2, "redirects_followed": False})
    need(status == 200 and len(raw) <= 2 * 1024**2, "Incomplete metadata response")
    return json.loads(raw)

def transfer(records, incoming):
    request = urllib.request.Request(
        "https://api.github.com/repos/" + REPO + "/actions/artifacts/" + str(PIN["id"]) + "/zip",
        headers={"Authorization": "Bearer " + os.environ["GH_TOKEN"],
                 "User-Agent": "original-refusal-diagnostic"})
    try:
        response = urllib.request.build_opener(NoRedirect).open(request, timeout=60)
    except urllib.error.HTTPError as error:
        code = error.code
        if code not in (301, 302, 303, 307, 308):
            try:
                raw = error.read(2 * 1024**2 + 1)
            finally:
                error.close()
            write(records / "archive-http-refusal.body", raw)
            save(records / "archive-http-refusal.json", {"status": code, "bytes": len(raw)})
            raise ValueError("Archive request refused: HTTP " + str(code)) from None
        location = error.headers.get("Location", "")
        error.close()
    except (urllib.error.URLError, OSError) as error:
        raise ValueError("Archive redirect transport failed: " + type(error).__name__) from None
    else:
        response.close()
        raise ValueError("Original archive did not provide its expected redirect")
    parsed = urllib.parse.urlsplit(location)
    need(parsed.scheme == "https" and parsed.username is None and parsed.password is None
         and isinstance(parsed.hostname, str)
         and (parsed.hostname.endswith(".blob.core.windows.net")
              or parsed.hostname.endswith(".githubusercontent.com")
              or parsed.hostname.endswith(".actions.githubusercontent.com")),
         "Unregistered archive transfer host")
    need(shutil.disk_usage(incoming).free >= PIN["bytes"] + 2 * 1024**3,
         "Insufficient bounded diagnostic transfer reserve")
    target = incoming / "failed-observer.zip"
    partial = incoming / "failed-observer.zip.partial"
    hashed, size = hashlib.sha256(), 0
    try:
        with urllib.request.urlopen(location, timeout=60) as source, partial.open("xb") as output:
            for block in iter(lambda: source.read(1024**2), b""):
                size += len(block)
                need(size <= PIN["bytes"], "Original archive exceeded its exact byte pin")
                output.write(block)
                hashed.update(block)
            output.flush()
            os.fsync(output.fileno())
    except (urllib.error.URLError, OSError) as error:
        raise ValueError("Original archive transfer failed: " + type(error).__name__) from None
    need(size == PIN["bytes"] and hashed.hexdigest() == PIN["sha256"],
         "Original failed-observer archive differs")
    partial.rename(target)
    save(records / "archive-byte-custody.json", {**PIN, "observed_bytes": size,
         "observed_sha256": hashed.hexdigest(), "scope": "Exact original failed observer artifact only"})
    return target

def self_inputs(root):
    rows = {}
    listing = git(root, "ls-tree", "-rz", "HEAD", "--", *sorted(FILES))
    for item in listing.split(b"\0"):
        if not item:
            continue
        metadata, name = item.split(b"\t", 1)
        mode, kind, oid = metadata.decode("ascii").split()
        name = name.decode("utf-8")
        need(name in FILES and mode == "100644" and kind == "blob", "Foreign diagnostic source entry")
        path = root / name
        need(path.is_file() and not path.is_symlink(), "Missing regular diagnostic source")
        raw = path.read_bytes()
        need(hashlib.sha1(("blob " + str(len(raw))).encode("ascii") + b"\0" + raw).hexdigest() == oid,
             "Diagnostic source differs from committed LF bytes")
        rows[name] = {"git_blob": oid, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
    need(set(rows) == FILES, "Diagnostic source population differs")
    return rows

def emit(value):
    print(PREFIX + json.dumps(value, sort_keys=True, ensure_ascii=True, separators=(",", ":")), flush=True)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("observer", "request", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    root, output = args.observer.resolve(strict=True), args.output.resolve()
    need(not output.exists() and not output.is_relative_to(root), "Use a new external diagnostic directory")
    output.mkdir(parents=True)
    records, incoming = output / "records", output / "incoming"
    records.mkdir()
    incoming.mkdir()
    state = {"schema": "objectshard-original-observer-diagnostic-v1", "status": "running",
             "failed_run": FAILED_RUN, "failed_job": FAILED_JOB, "failed_source": FAILED_SHA,
             "original_artifact": PIN, "original_member": MEMBER,
             "application_execution": False, "application_requalification": False,
             "original_observer_repaired": False}
    raw, binding = None, None
    try:
        request = json.loads(args.request.read_bytes())
        save(records / "request.json", request)
        need(request.get("schema") == "objectshard-original-observer-diagnostic-request-v1",
             "Wrong diagnostic request schema")
        need(request.get("ready_for_execution") is True, "Prepared diagnostic is not authorized for execution")
        head = git(root, "rev-parse", "HEAD").decode().strip()
        need(os.environ.get("GITHUB_REPOSITORY") == REPO
             and os.environ.get("GITHUB_EVENT_NAME") == "push"
             and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH
             and os.environ.get("GITHUB_SHA") == head,
             "Diagnostic source/repository/push/ref mismatch")
        need(not any(os.environ.get(key) for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE")),
             "Foreign Git routing")
        need(git(root, "show", "-s", "--format=%P", "HEAD").decode().strip() == FAILED_SHA
             and request.get("diagnostic_parent_sha") == FAILED_SHA,
             "The failed observer is not the preserved direct parent")
        need(set(git(root, "diff-tree", "--no-commit-id", "--name-only", "-r", "HEAD").decode().splitlines()) == FILES,
             "Diagnostic child changed another path")
        need(Path(__file__).resolve() == root / DRIVER
             and args.request.resolve(strict=True) == root / REQUEST, "Foreign executing diagnostic file")
        initial = self_inputs(root)
        need(request.get("source_sha256") == {name: row["sha256"] for name, row in initial.items() if name != REQUEST},
             "Diagnostic workflow/driver pins differ")
        need(request.get("failed_run_id") == FAILED_RUN and request.get("failed_job_id") == FAILED_JOB
             and request.get("failed_observer_source") == FAILED_SHA and request.get("artifact") == PIN
             and request.get("member") == MEMBER, "Diagnostic target differs from exact original refusal")
        state["diagnostic_commit"] = head
        save(records / "diagnostic-source.json", {"head": head, "parent": FAILED_SHA, "files": initial})
        index = root / ".git/index"
        need(index.is_file() and not index.is_symlink(), "Diagnostic Git index unavailable")
        index_hash = digest(index)
        run = api("/repos/" + REPO + "/actions/runs/" + str(FAILED_RUN), records, "failed-run.json")
        need(run.get("id") == FAILED_RUN and run.get("head_sha") == FAILED_SHA
             and run.get("head_branch") == BRANCH and run.get("event") == "push"
             and run.get("path") == ".github/workflows/objectshard-original-receipt-observer.yml"
             and run.get("run_attempt") == 1 and run.get("status") == "completed"
             and run.get("conclusion") == "failure",
             "Original observer run is not the exact completed failure")
        jobs = api("/repos/" + REPO + "/actions/runs/" + str(FAILED_RUN) + "/attempts/1/jobs?per_page=100",
                   records, "failed-jobs.json")
        need(jobs.get("total_count") == len(jobs.get("jobs", [])) <= 100, "Incomplete failed job population")
        selected = [row for row in jobs["jobs"] if row.get("id") == FAILED_JOB]
        need(len(selected) == 1 and selected[0].get("head_sha") == FAILED_SHA
             and selected[0].get("run_id") == FAILED_RUN and selected[0].get("status") == "completed"
             and selected[0].get("conclusion") == "failure", "Original failed job identity differs")
        meta = api("/repos/" + REPO + "/actions/artifacts/" + str(PIN["id"]), records, "failed-artifact.json")
        need(meta.get("id") == PIN["id"] and meta.get("name") == PIN["name"]
             and meta.get("size_in_bytes") == PIN["bytes"] and meta.get("digest") == "sha256:" + PIN["sha256"]
             and meta.get("expired") is False and meta.get("workflow_run", {}).get("id") == FAILED_RUN
             and meta["workflow_run"].get("head_sha") == FAILED_SHA
             and meta["workflow_run"].get("head_branch") == BRANCH, "Original failed artifact identity differs")
        archive = transfer(records, incoming)
        with zipfile.ZipFile(archive) as bundle:
            items = bundle.infolist()
            need(len(items) <= 1000, "Unexpected diagnostic artifact member population")
            matches = [item for item in items if item.filename.casefold() == MEMBER.casefold()]
            need(len(matches) == 1, "Original observer report is missing or ambiguous")
            item = matches[0]
            mode = item.external_attr >> 16
            need(item.filename == item.orig_filename == MEMBER and not item.is_dir()
                 and not item.flag_bits & 1 and not stat.S_ISLNK(mode)
                 and stat.S_IFMT(mode) in (0, stat.S_IFREG) and 0 < item.file_size <= LIMIT,
                 "Original report is not one bounded canonical regular member")
            with bundle.open(item) as stream:
                raw = stream.read(LIMIT + 1)
                extra = stream.read(1)
            need(not extra and len(raw) == item.file_size, "Incomplete original report/CRC read")
            observed = json.loads(raw.decode("utf-8", errors="strict"))
            need(isinstance(observed, dict), "Original observer report is not a JSON object")
            # Optional report fields are data, never additional admission gates.
            binding = {"source_observer": FAILED_SHA, "run_id": FAILED_RUN, "job_id": FAILED_JOB,
                       "artifact": PIN, "member": MEMBER, "bytes": len(raw),
                       "sha256": hashlib.sha256(raw).hexdigest(), "zip_crc32": item.CRC,
                       "archive_member_count": len(items)}
        write(records / "original-observer-report.json", raw)
        save(records / "original-report-custody.json", binding)
        need(digest(archive) == PIN["sha256"] and archive.stat().st_size == PIN["bytes"],
             "Original diagnostic archive changed during reading")
        need(self_inputs(root) == initial and digest(index) == index_hash
             and git(root, "rev-parse", "HEAD").decode().strip() == head, "Diagnostic source/index changed")
        state.update(status="original_failed_observer_report_relayed", binding=binding,
                     original_status=observed.get("status"),
                     original_error_fields_present=[name for name in
                         ("admission_error", "immutability_error", "observer_only_relay_error") if name in observed],
                     source_index_sha256=index_hash,
                     scope="Exact original refusal-report custody only; no original application readers executed")
    except BaseException as error:
        state.update(status="diagnostic_refused", diagnostic_error=type(error).__name__ + ": " + str(error))
    save(records / "diagnostic-report.json", state)
    good = state["status"] == "original_failed_observer_report_relayed"
    if good:
        emit({"kind": "begin", "schema": "objectshard-original-refusal-relay-v1", **binding})
        for number, offset in enumerate(range(0, len(raw), CHUNK)):
            block = raw[offset:offset + CHUNK]
            emit({"kind": "chunk", "number": number, "offset": offset, "bytes": len(block),
                  "sha256": hashlib.sha256(block).hexdigest(),
                  "base64": base64.b64encode(block).decode("ascii")})
        emit({"kind": "complete", **binding, "chunks": (len(raw) + CHUNK - 1) // CHUNK,
              "diagnostic_report_sha256": digest(records / "diagnostic-report.json")})
    print(json.dumps(state, sort_keys=True, ensure_ascii=True), flush=True)
    return 0 if good else 1

if __name__ == "__main__":
    raise SystemExit(main())
