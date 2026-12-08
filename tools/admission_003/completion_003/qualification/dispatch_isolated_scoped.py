#!/usr/bin/env python3
"""One fixed5fe isolated source request to the unchanged original scoped qualification workflow.

This separate route never weakens the principal-only publication relay. It creates
no Git objects or refs, performs no publication and cannot claim qualification.
An attempted write is recorded before execution and is never retried here.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess

REPOSITORY = "techrote/cybersand"
BRANCH = "codex/admission-003-completion-003-wave-integration"
TARGET_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
TARGET_TREE = "93d62fc4cb7436d8690ed5b91daaa82dd3882b71"
WORKFLOW = "admission-003-completion-002.yml"
ORIGINAL_WORKFLOW_SHA256 = "04b4a556fb45232c09a2014e55ae47877e946f38a8a3ead4a348a0d9b154c6f3"
ROOT = Path(__file__).resolve().parents[4]
SUPPORT = (
    ".github/workflows/admission-003-completion-003-isolated-scoped.yml",
    "tools/admission_003/completion_003/qualification/dispatch_isolated_scoped.py",
    "tools/admission_003/completion_003/qualification/test_dispatch_isolated_scoped.py",
    ".github/workflows/" + WORKFLOW,
)
SHA = re.compile(r"[0-9a-f]{40}")
PREFIX = "repos/" + REPOSITORY + "/"

def require(ok, message):
    if not ok:
        raise ValueError(message)

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=30)

def identity(root, source):
    require(SHA.fullmatch(source), "Expected source must be a full lowercase SHA")
    require(git(root, "rev-parse", "HEAD").decode().strip() == source, "Checkout is not the requested source")
    tree = git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    require(SHA.fullmatch(tree), "Malformed checkout tree")
    hashes = {}
    for relative in SUPPORT:
        data = (root / relative).read_bytes()
        require(data == git(root, "show", source + ":" + relative), "Uncommitted dispatch support: " + relative)
        hashes[relative] = hashlib.sha256(data).hexdigest()
    require(hashes[".github/workflows/" + WORKFLOW] == ORIGINAL_WORKFLOW_SHA256,
            "Original scoped workflow bytes changed")
    require(git(root, "rev-parse", TARGET_SOURCE + "^{tree}").decode().strip() == TARGET_TREE,
            "Pinned target source tree changed")
    target_workflow = git(root, "show", TARGET_SOURCE + ":.github/workflows/" + WORKFLOW)
    require(hashlib.sha256(target_workflow).hexdigest() == ORIGINAL_WORKFLOW_SHA256,
            "Pinned original target workflow changed")
    return {"source": source, "tree": tree, "support_sha256": hashes,
            "target_source": TARGET_SOURCE, "target_tree": TARGET_TREE}

def api(endpoint):
    require(endpoint.startswith(PREFIX), "Unexpected API repository")
    p = subprocess.run(["gh", "api", endpoint], capture_output=True, text=True, timeout=60)
    require(p.returncode == 0, "GitHub read failed: " + p.stderr[-2000:])
    return json.loads(p.stdout)

def post(request_path):
    return subprocess.run(
        ["gh", "api", "--method", "POST", PREFIX + "actions/workflows/" + WORKFLOW + "/dispatches",
         "--input", str(request_path)], capture_output=True, text=True, timeout=60)

def validate_ref(row, source):
    require(row.get("ref") == "refs/heads/" + BRANCH and row.get("object", {}).get("type") == "commit"
            and row["object"].get("sha") == source, "Isolated source branch lease changed")

def validate_runs(data):
    require(isinstance(data, dict) and type(data.get("total_count")) is int
            and isinstance(data.get("workflow_runs"), list)
            and data["total_count"] == len(data["workflow_runs"]) <= 100,
            "Incomplete isolated workflow run inventory")
    rows = data["workflow_runs"]
    require(all(isinstance(row, dict) and type(row.get("id")) is int and row["id"] > 0
                for row in rows), "Malformed workflow run identity")
    require(len({row.get("id") for row in rows}) == len(rows), "Duplicate workflow run identity")
    return rows

def matching_runs(rows, source):
    return [row for row in rows
            if row.get("head_sha") == source and row.get("head_branch") == BRANCH
            and row.get("event") == "workflow_dispatch"
            and row.get("path", "").split("@", 1)[0] == ".github/workflows/" + WORKFLOW]

def dispatch(root, source, output, reader=api, writer=post):
    # The observer checkout and the frozen target source retain distinct identities.
    exact = identity(root, source)
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand.completion003.isolated-original-scoped-dispatch.v1",
               **exact, "repository": REPOSITORY, "branch": BRANCH, "workflow": WORKFLOW,
               "inputs": {},
               "created_utc": datetime.now(timezone.utc).isoformat(),
               "status": "preparing; no write attempted",
               "qualification_complete": False, "accepted_runtime_publication": False,
               "principal_ref_mutated": False, "physical_acceptance": False}
    path = output / "dispatch.json"
    def save():
        temporary = path.with_suffix(".tmp")
        temporary.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        temporary.replace(path)
    save()
    ref_endpoint = PREFIX + "git/ref/heads/" + BRANCH
    runs_endpoint = (PREFIX + "actions/workflows/" + WORKFLOW
                     + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100&page=1")
    try:
        workflow = reader(PREFIX + "actions/workflows/" + WORKFLOW)
        require(workflow.get("path") == ".github/workflows/" + WORKFLOW
                and workflow.get("state") == "active", "Original workflow is unavailable")
        receipt["workflow_metadata"] = workflow
        receipt["initial_ref"] = reader(ref_endpoint)
        validate_ref(receipt["initial_ref"], TARGET_SOURCE)
        commit = reader(PREFIX + "git/commits/" + TARGET_SOURCE)
        require(commit.get("sha") == TARGET_SOURCE and commit.get("tree", {}).get("sha") == TARGET_TREE,
                "Remote checkout tree differs")
        receipt["remote_commit"] = commit
        receipt["prior_runs"] = reader(runs_endpoint)
        previous = validate_runs(receipt["prior_runs"])
        require(not matching_runs(previous, TARGET_SOURCE),
                "An original workflow dispatch already exists for this isolated source; read it back instead")
        receipt["pre_write_ref"] = reader(ref_endpoint)
        validate_ref(receipt["pre_write_ref"], TARGET_SOURCE)
        request = {"ref": BRANCH}
        request_path = output / "request.json"
        request_path.write_text(json.dumps(request, sort_keys=True) + "\n", encoding="utf-8")
        receipt["request_sha256"] = hashlib.sha256(request_path.read_bytes()).hexdigest()
        receipt["status"] = "write_attempted; outcome not yet known; do not retry"
        save()
        try:
            process = writer(request_path)
        except (OSError, subprocess.TimeoutExpired) as error:
            receipt["status"] = "write_uncertain; do not retry"
            receipt["write_error"] = type(error).__name__ + ": " + str(error)
            save()
            raise
        receipt["write"] = {"returncode": process.returncode, "stdout": process.stdout, "stderr": process.stderr}
        receipt["status"] = ("request_accepted; run readback pending" if process.returncode == 0
                             else "request_failed_or_uncertain; do not retry")
        save()
        require(process.returncode == 0, "Dispatch failed or uncertain; do not retry")
        receipt["post_write_ref"] = reader(ref_endpoint)
        validate_ref(receipt["post_write_ref"], TARGET_SOURCE)
        receipt["post_runs"] = reader(runs_endpoint)
        following = validate_runs(receipt["post_runs"])
        ids = {row["id"] for row in previous}
        observed = [row for row in matching_runs(following, TARGET_SOURCE) if row["id"] not in ids]
        require(len(observed) <= 1, "Ambiguous new original workflow dispatches; preserve all and reconcile")
        receipt["observed_new_run_ids"] = [row["id"] for row in observed]
        receipt["status"] = ("request_accepted; exact new run observed" if observed
                             else "request_accepted; exact new run not yet observed; read back without dispatch")
        save()
        return receipt
    except BaseException as error:
        receipt["error"] = type(error).__name__ + ": " + str(error)
        save()
        raise

def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args(argv)
    result = dispatch(ROOT, args.expected_source, args.output.resolve())
    print(json.dumps({k: result[k] for k in ("source", "tree", "target_source", "target_tree", "status", "observed_new_run_ids",
                                           "qualification_complete", "accepted_runtime_publication")}))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
