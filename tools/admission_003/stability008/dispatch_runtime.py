#!/usr/bin/env python3
"""Request one unchanged original qualification workflow for the exact 008 source.

The versioned request selects a mode, never a substitute source identity. The
hosted checkout SHA and live remote branch/tree bind the actual source. This
adapter creates no refs and publishes no runtime. Ambiguous writes never retry.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

REPOSITORY = "techrote/cybersand"
BRANCH = "integration/cumulative-stability-and-merge-closure-008"
ROOT = Path(__file__).resolve().parents[3]
REQUEST = "tools/admission_003/stability008/runtime-request.json"
PUBLICATION_FILES = frozenset((
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
))
MODES = {
    "fresh": ("cumulative-runtime-delivery-001.yml",
              "b5f2a588e60d800f8e6c33b8cc5dbab8ae6ab1211d39df8cdc37ff9fd824b026",
              {"use_committed_selection": "false"}),
    "selected": ("cumulative-runtime-delivery-001.yml",
                 "b5f2a588e60d800f8e6c33b8cc5dbab8ae6ab1211d39df8cdc37ff9fd824b026",
                 {"use_committed_selection": "true"}),
    "published-checkout": ("cumulative-production-published-runtime.yml",
                           "0605e5e3b6f0f56999857d71066eb646eec93e80418f73f491cfb652fa9224d6",
                           {}),
    "art-workbench": ("art-session-logging.yml",
                      "6beb0b08c0a53ff7b0c72e4ac808452da88704db7b234cc842a36d8a64d08ae4",
                      {}),
}
MODE = "fresh"
WORKFLOW, ORIGINAL_WORKFLOW_SHA256, INPUTS = MODES[MODE]

def configure(mode):
    global MODE, WORKFLOW, ORIGINAL_WORKFLOW_SHA256, INPUTS
    require(mode in MODES, "Unsupported original qualification mode")
    MODE = mode
    WORKFLOW, ORIGINAL_WORKFLOW_SHA256, INPUTS = MODES[mode]

def support():
    return (
        ".github/workflows/cumulative-stability008-runtime-dispatch.yml",
        "tools/admission_003/stability008/dispatch_runtime.py",
        "tools/admission_003/stability008/test_dispatch_runtime.py",
        REQUEST,
        ".github/workflows/" + WORKFLOW,
    )

SHA = re.compile(r"[0-9a-f]{40}")
PREFIX = "repos/" + REPOSITORY + "/"

def require(ok, message):
    if not ok:
        raise ValueError(message)

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=30)

def resolved_mode(root, source, requested):
    # A publication-only commit must not change the qualified request file.
    # Reuse its selected request and dispatch the original committed checkout
    # observer. That observer still verifies all provenance and frontier rules.
    changed = set(git(root, "diff-tree", "--no-commit-id", "--name-only", "-r", source).decode().splitlines())
    if requested == "selected" and changed and changed <= PUBLICATION_FILES:
        return "published-checkout"
    return requested

def requested_mode(root, source, requested, published_art=False):
    require(requested in ("fresh", "selected", "published-checkout"), "Unsupported versioned runtime mode")
    resolved = resolved_mode(root, source, requested)
    if published_art:
        require(requested == "selected" and resolved == "published-checkout",
                "Art dispatch requires the original eight-path publication-only source")
        return "art-workbench"
    return resolved

def identity(root, source):
    require(SHA.fullmatch(source), "Expected source must be a full lowercase SHA")
    require(git(root, "rev-parse", "HEAD").decode().strip() == source, "Checkout is not the requested source")
    tree = git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    require(SHA.fullmatch(tree), "Malformed checkout tree")
    hashes = {}
    for relative in support():
        data = (root / relative).read_bytes()
        require(data == git(root, "show", source + ":" + relative), "Uncommitted dispatch support: " + relative)
        hashes[relative] = hashlib.sha256(data).hexdigest()
    require(hashes[".github/workflows/" + WORKFLOW] == ORIGINAL_WORKFLOW_SHA256,
            "Original qualification workflow bytes changed")
    return {"source": source, "tree": tree, "support_sha256": hashes}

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
    exact = identity(root, source)
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand008.original-runtime-dispatch.v1",
               **exact, "repository": REPOSITORY, "branch": BRANCH, "workflow": WORKFLOW,
               "inputs": INPUTS, "mode": MODE,
               "created_utc": datetime.now(timezone.utc).isoformat(),
               "status": "preparing; no write attempted",
               "qualification_complete": False, "accepted_runtime_publication": False,
               "principal_ref_mutated": False, "physical_acceptance": False, "merge_authorized": False}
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
        validate_ref(receipt["initial_ref"], source)
        commit = reader(PREFIX + "git/commits/" + source)
        require(commit.get("sha") == source and commit.get("tree", {}).get("sha") == exact["tree"],
                "Remote checkout tree differs")
        receipt["remote_commit"] = commit
        receipt["prior_runs"] = reader(runs_endpoint)
        previous = validate_runs(receipt["prior_runs"])
        require(not matching_runs(previous, source),
                "An original workflow dispatch already exists for this source; read it back instead")
        receipt["pre_write_ref"] = reader(ref_endpoint)
        validate_ref(receipt["pre_write_ref"], source)
        request = {"ref": BRANCH, "inputs": INPUTS}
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
        validate_ref(receipt["post_write_ref"], source)
        receipt["post_runs"] = reader(runs_endpoint)
        following = validate_runs(receipt["post_runs"])
        ids = {row["id"] for row in previous}
        observed = [row for row in matching_runs(following, source) if row["id"] not in ids]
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
    p.add_argument("--published-art", action="store_true",
                   help="Dispatch the unchanged Art observer only after an eight-path publication")
    args = p.parse_args(argv)
    request = json.loads((ROOT / REQUEST).read_text(encoding="utf-8"))
    require(set(request) == {"schema", "mode", "sequence", "purpose"}
            and request["schema"] == "cybersand008.runtime-request.v1"
            and isinstance(request["sequence"], int) and request["sequence"] > 0,
            "Unsupported runtime request")
    configure(requested_mode(ROOT, args.expected_source, request["mode"], args.published_art))
    result = dispatch(ROOT, args.expected_source, args.output.resolve())
    print(json.dumps({k: result[k] for k in ("source", "tree", "status", "observed_new_run_ids",
                                           "qualification_complete", "accepted_runtime_publication")}))
    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with Path(github_output).open("a", encoding="utf-8") as stream:
            stream.write("mode=" + MODE + "\nsource=" + result["source"] + "\n")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
