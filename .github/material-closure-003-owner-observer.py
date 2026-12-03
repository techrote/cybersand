#!/usr/bin/env python3
"""Read the actual sealed owner archive without publication or native execution.

Observer code belongs to its own workflow commit. The unchanged publication
consumer verifier is loaded and executed from the explicit frozen candidate.
Only authenticated artifacts from the explicit primary run/attempt are read.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import gzip
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPOSITORY = "techrote/cybersand"
BRANCH = "integration/material-renaissance-convergence-002"
WORKFLOW = ".github/workflows/megaflora-performance-001.yml"
PREFIXES = {"owner": "megaflora-performance-001-owner-windows",
            "consumer": "megaflora-performance-001-independent-windows",
            "relocated": "megaflora-performance-001-windows-evidence"}
PRODUCERS = {"owner": "Assemble immutable cumulative Windows evaluator",
             "consumer": "Independently downloaded Windows archive and shipped commands",
             "relocated": "Qualified Windows assembly and relocated offline evaluator"}
FULL_REPLAY_STEP = "Replay complete publication consumer contract against the actual archive"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, file, code, message, headers, newurl):
        return None


class API:
    def __init__(self, token):
        require(isinstance(token, str) and token, "Read-only GitHub Actions token is required")
        self.token = token

    def request(self, path):
        require(path.startswith("/repos/techrote/cybersand/"), "Unexpected API repository")
        return urllib.request.Request("https://api.github.com" + path, headers={
            "Authorization": "Bearer " + self.token, "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-material-read-only-owner-observer"})

    def json(self, path):
        with urllib.request.urlopen(self.request(path), timeout=120) as response:
            return json.loads(response.read())

    def download(self, metadata, target):
        # The bearer token stays on api.github.com. Follow the authenticated
        # storage redirect with a separate request containing no authorization.
        opener = urllib.request.build_opener(NoRedirect())
        try:
            response = opener.open(self.request("/repos/" + REPOSITORY + "/actions/artifacts/" +
                                               str(metadata["id"]) + "/zip"), timeout=120)
        except urllib.error.HTTPError as error:
            require(error.code in (301, 302, 303, 307, 308), "Artifact download did not return its storage redirect")
            location = error.headers.get("Location", "")
            parsed = urllib.parse.urlparse(location)
            require(parsed.scheme == "https" and parsed.netloc and not parsed.username and not parsed.password,
                    "Artifact storage redirect is not an HTTPS address")
            error.close()
            response = urllib.request.urlopen(urllib.request.Request(location), timeout=600)
        with response, target.open("xb") as output:
            digest, size = hashlib.sha256(), 0
            while block := response.read(1024 * 1024):
                output.write(block)
                digest.update(block)
                size += len(block)
        require(size == metadata["size_in_bytes"] and "sha256:" + digest.hexdigest() == metadata["digest"],
                "Downloaded outer artifact differs from GitHub's complete original byte identity")
        return {"sha256": digest.hexdigest(), "bytes": size}


def artifact_identity(value, role, source, run_id, attempt, artifact_id):
    run = value.get("workflow_run", {})
    expected_name = "{}-{}-{}-{}".format(PREFIXES[role], source, run_id, attempt)
    require(value.get("id") == artifact_id and value.get("name") == expected_name and value.get("expired") is False and
            type(value.get("size_in_bytes")) is int and value["size_in_bytes"] > 0 and
            isinstance(value.get("digest"), str) and re.fullmatch(r"sha256:[0-9a-f]{64}", value["digest"]) and
            run.get("id") == run_id and run.get("head_sha") == source and run.get("head_branch") == BRANCH and
            run.get("repository_id") == run.get("head_repository_id") == 1350077435,
            "Artifact is not the exact selected producer/source/run/attempt: " + role)
    return value


def producer_jobs(jobs, source, run_id, attempt):
    selected = {}
    for role, name in PRODUCERS.items():
        matches = [job for job in jobs if job.get("name") == name]
        require(len(matches) == 1, "Missing or duplicate exact producer job: " + role)
        job = matches[0]
        require(job.get("run_id") == run_id and job.get("run_attempt") == attempt and
                job.get("head_sha") == source and job.get("status") == "completed" and
                job.get("conclusion") == "success", "Producer did not complete successfully for this exact source: " + role)
        if role == "consumer":
            steps = [step for step in job.get("steps", []) if step.get("name") == FULL_REPLAY_STEP]
            require(len(steps) == 1 and steps[0].get("status") == "completed" and steps[0].get("conclusion") == "success",
                    "Actual independent Windows execution and full original consumer replay must precede this observer")
        selected[role] = {key: job[key] for key in ("id", "name", "run_id", "run_attempt", "head_sha", "status", "conclusion", "html_url")}
    return selected


def unpack(path, destination, pub, inventory_path):
    members = {}
    with zipfile.ZipFile(path) as zipped:
        pub.evaluator.safe_members(zipped)
        for item in zipped.infolist():
            name = item.filename
            mode = (item.external_attr >> 16) & 0xFFFF
            require(not stat.S_ISLNK(mode) and not item.flag_bits & 1,
                    "Aliased or encrypted original artifact member")
            if item.is_dir():
                continue
            require(stat.S_IFMT(mode) in (0, stat.S_IFREG), "Nonregular original artifact member")
            target = destination / PurePosixPath(name)
            target.parent.mkdir(parents=True, exist_ok=True)
            with zipped.open(item) as original, target.open("xb") as output:
                digest, size = hashlib.sha256(), 0
                while block := original.read(1024 * 1024):
                    output.write(block)
                    digest.update(block)
                    size += len(block)
            require(size == item.file_size, "Incomplete original member extraction")
            members[name] = {"sha256": digest.hexdigest(), "bytes": size}
    write(inventory_path, members)
    return members


def one(directory, basename):
    rows = list(directory.rglob(basename))
    require(len(rows) == 1 and rows[0].is_file(), "Expected one original " + basename)
    return rows[0]


def retain_native_bundle(zipped, manifest, evidence):
    """Retain bounded raw members after the complete frozen verifier passes."""
    retained = {}
    for name in ("manifest.json", "control-megaflora-scale.exe", "candidate-megaflora-scale.exe"):
        member = "native-comparison/" + name
        target = evidence / member
        target.parent.mkdir(parents=True, exist_ok=True)
        info = zipped.getinfo(member)
        with zipped.open(info) as original, target.open("xb") as output:
            shutil.copyfileobj(original, output, 1024 * 1024)
        digest = sha(target)
        require(target.stat().st_size == info.file_size and manifest["files_sha256"].get(member) == digest,
                "Retained raw native bundle member differs from the complete archive manifest: " + member)
        retained[member] = {"bytes": info.file_size, "sha256": digest}
    return retained


def observe(args):
    root, evidence = args.root.resolve(), args.output.resolve()
    require(re.fullmatch(r"[0-9a-f]{40}", args.source_sha) and args.run_id > 0 and args.attempt > 0 and
            args.owner_artifact_id > 0 and args.consumer_artifact_id > 0 and args.relocated_artifact_id > 0,
            "Explicit frozen source/run/attempt and all three actual artifact IDs are required")
    require(not evidence.exists(), "Observer evidence must be a fresh directory")
    require(os.environ.get("GITHUB_REPOSITORY") == REPOSITORY, "Unexpected observer repository")
    evidence.mkdir(parents=True)
    report = {"schema": "cybersand.material-closure.independent-sealed-owner-byte-review.v1",
        "status": "running", "observed_utc": datetime.now(timezone.utc).isoformat(),
        "candidate_source_commit": args.source_sha, "primary_run_id": args.run_id, "primary_run_attempt": args.attempt,
        "observer_workflow_commit": os.environ.get("GITHUB_SHA"), "observer_workflow_ref": os.environ.get("GITHUB_WORKFLOW_REF"),
        "observer_run_id": os.environ.get("GITHUB_RUN_ID"), "observer_run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "observer_sha256": sha(Path(__file__)), "runtime_publication_performed": False,
        "new_target_execution": False, "physical_owner_acceptance": False, "disposition": "Draft/HOLD"}
    try:
        path = root / "tools/material_convergence/publication.py"
        module_spec = importlib.util.spec_from_file_location("material_frozen_owner_publication", path)
        require(module_spec is not None and module_spec.loader is not None, "Frozen publication verifier is missing")
        pub = importlib.util.module_from_spec(module_spec)
        sys.modules[module_spec.name] = pub
        module_spec.loader.exec_module(pub)
        original_source = pub.custody.source_identity(root)
        require(original_source["source_commit"] == args.source_sha, "Observer checkout is not the explicit candidate source")
        report["candidate_source_tree"] = original_source["source_tree"]
        report["frozen_publication_validator_sha256"] = sha(path)
        report["frozen_delivery_reviewer_sha256"] = sha(root / "tools/material_convergence/delivery_review.py")
        api = API(os.environ.get("GH_TOKEN", ""))
        prefix = "/repos/" + REPOSITORY + "/actions/runs/" + str(args.run_id) + "/attempts/" + str(args.attempt)
        run = api.json(prefix)
        require(run.get("id") == args.run_id and run.get("run_attempt") == args.attempt and
                run.get("head_sha") == args.source_sha and run.get("head_branch") == BRANCH and
                run.get("event") == "push" and run.get("path") == WORKFLOW,
                "Primary run is not the explicit candidate campaign")
        write(evidence / "primary-run.json", run)
        jobs, page = [], 1
        while True:
            require(page <= 30, "Original job inventory exceeds the bounded pagination window")
            value = api.json(prefix + "/jobs?per_page=100&page=" + str(page))
            write(evidence / ("primary-jobs-page-" + str(page) + ".json"), value)
            rows = value.get("jobs")
            require(isinstance(rows, list) and type(value.get("total_count")) is int,
                    "Incomplete original job inventory")
            jobs += rows
            if len(jobs) >= value["total_count"]:
                require(len(jobs) == value["total_count"], "Duplicate original job population")
                break
            require(bool(rows), "Truncated original job inventory")
            page += 1
        require(len({job.get("id") for job in jobs}) == len(jobs), "Duplicate original job inventory IDs")
        report["original_producers"] = producer_jobs(jobs, args.source_sha, args.run_id, args.attempt)
        metadata = {}
        for role, artifact_id in (("owner", args.owner_artifact_id), ("consumer", args.consumer_artifact_id),
                                  ("relocated", args.relocated_artifact_id)):
            value = api.json("/repos/" + REPOSITORY + "/actions/artifacts/" + str(artifact_id))
            metadata[role] = artifact_identity(value, role, args.source_sha, args.run_id, args.attempt, artifact_id)
            write(evidence / (role + "-artifact.json"), value)
        with tempfile.TemporaryDirectory(prefix="material-owner-byte-review-", dir=os.environ.get("RUNNER_TEMP")) as temporary:
            temporary = Path(temporary)
            require(shutil.disk_usage(temporary).free > 2 * metadata["owner"]["size_in_bytes"] + 512 * 1024 * 1024,
                    "Insufficient hosted disk for the complete actual owner archive")
            report["artifacts"] = {}
            for role in ("owner", "consumer", "relocated"):
                outer = temporary / (role + "-artifact.zip")
                archive_identity = api.download(metadata[role], outer)
                members = unpack(outer, temporary / role, pub, evidence / (role + "-artifact-members.json"))
                require(sha(outer) == archive_identity["sha256"], "Original outer archive changed after extraction")
                report["artifacts"][role] = {"id": metadata[role]["id"], **archive_identity,
                    "regular_members": len(members), "members_sha256": sha(evidence / (role + "-artifact-members.json"))}
                outer.unlink()  # Only this observer's verified temporary transport copy.
            archive = one(temporary / "owner", "CyberSand-Megaflora-Performance-001-Windows.zip")
            sidecar_path = one(temporary / "owner", "CyberSand-Megaflora-Performance-001-Windows.identity.json")
            sidecar = json.loads(sidecar_path.read_text(encoding="utf-8"))
            require(sidecar.get("source_commit") == args.source_sha and sidecar.get("archive_bytes") == archive.stat().st_size,
                    "Original owner sidecar belongs to another candidate")
            original_execution = one(temporary / "consumer", "independent-execution.json")
            original_replay = one(temporary / "consumer", "publication-consumer-review.json")
            prior = json.loads(original_replay.read_text(encoding="utf-8"))
            require(prior.get("status") == "passed" and prior.get("source_commit") == args.source_sha and
                    prior.get("archive_sha256") == sidecar["archive_sha256"] and
                    prior.get("complete_verify_independent_executed") is True and
                    prior.get("runtime_publication_performed") is False,
                    "Original Windows consumer omitted the complete frozen publication replay")
            for origin, target in ((sidecar_path, "owner-identity.json"), (original_execution, "original-independent-execution.json"),
                                   (original_replay, "original-publication-consumer-review.json")):
                shutil.copyfile(origin, evidence / target)
            command = [sys.executable, "-B", str(root / "tools/material_convergence/delivery_review.py"),
                "--source-sha", args.source_sha, "--archive", str(archive), "--archive-sha256", sidecar["archive_sha256"],
                "--evidence", str(original_execution.parent), "--output", str(evidence / "complete-consumer-review.json")]
            completed = subprocess.run(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=2700)
            (evidence / "complete-consumer-review.log").write_bytes(completed.stdout)
            write(evidence / "complete-consumer-process.json", {"command": command, "exit_code": completed.returncode,
                "log_sha256": sha(evidence / "complete-consumer-review.log"), "timeout_seconds": 2700})
            require(completed.returncode == 0, "Frozen complete consumer verifier refused the actual original archive")
            with zipfile.ZipFile(archive) as zipped:
                manifest_raw = zipped.read(pub.evaluator.MANIFEST)
                manifest = json.loads(manifest_raw)
                candidate_raw = zipped.read("qualification/candidate/" + pub.custody.MANIFEST)
                candidate = json.loads(candidate_raw)
                canonical = pub.verify_archive_source_inputs(zipped, manifest, candidate, pub.custody)
                report["retained_raw_native_bundle"] = retain_native_bundle(zipped, manifest, evidence)
            relocated_path = one(temporary / "relocated", "relocated-package/package-execution.json")
            relocated = pub.verify_relocated(relocated_path.parent, archive, candidate,
                                              hashlib.sha256(candidate_raw).hexdigest())
            shutil.copyfile(relocated_path, evidence / "original-relocated-execution.json")
            write(evidence / "complete-relocated-review.json", {
                "status": "passed", "source_commit": args.source_sha,
                "native_sha256": candidate["native_sha256"],
                "archive_sha256": sidecar["archive_sha256"],
                "original_relocated_receipt_sha256": sha(relocated_path),
                "original_relocated_status": relocated["status"],
                "complete_verify_relocated_executed": True,
                "frozen_publication_validator_sha256": sha(path),
                "new_target_execution": False, "runtime_publication_performed": False})
            write(evidence / "raw-and-canonical-source-review.json", canonical)
            (evidence / "original-owner-manifest.json.gz").write_bytes(gzip.compress(manifest_raw, compresslevel=9, mtime=0))
            require(sha(archive) == sidecar["archive_sha256"] and pub.custody.source_identity(root) == original_source,
                    "Original source or archive changed during independent byte review")
            report.update(status="passed", native_sha256=candidate["native_sha256"],
                original_owner_archive_sha256=sidecar["archive_sha256"], original_owner_archive_bytes=archive.stat().st_size,
                original_owner_manifest_sha256=hashlib.sha256(manifest_raw).hexdigest(),
                payload_files=len(manifest["files_sha256"]), longest_relative_path=max(map(len, manifest["files_sha256"])),
                execution_inputs=canonical["checked_inputs"], normalization_count=len(canonical["normalizations"]),
                complete_frozen_consumer_replay_executed=True,
                complete_frozen_relocated_replay_executed=True, complete_actual_archive_reread=True,
                scope="Distinct hosted read-only observer: actual original archive, raw members, canonical source inputs, runtime, native control bundle and both original Windows consumers' execution receipts revalidated by unchanged frozen-source tooling. No new Windows execution, publication, gate waiver or physical acceptance.")
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        write(evidence / "review.json", report)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--run-id", type=int, required=True)
    parser.add_argument("--attempt", type=int, required=True)
    parser.add_argument("--owner-artifact-id", type=int, required=True)
    parser.add_argument("--consumer-artifact-id", type=int, required=True)
    parser.add_argument("--relocated-artifact-id", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = observe(args)
    print(json.dumps({key: result[key] for key in ("status", "candidate_source_commit", "primary_run_id", "primary_run_attempt")}))


if __name__ == "__main__":
    main()
