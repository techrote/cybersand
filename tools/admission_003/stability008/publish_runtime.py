#!/usr/bin/env python3
"""Publish only qualified runtime paths to the exact mission008 branch.

The original runtime_publication.py remains the authority for archive custody,
full application evidence and the eight-path publication frontier. This helper
adds only hosted acquisition, staging and an atomic branch lease. It never
changes main, PR readiness, owner acceptance or the original gate populations.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import importlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import time

REPOSITORY = "techrote/cybersand"
BRANCH = "integration/cumulative-stability-and-merge-closure-008"
WORKFLOW = "cumulative-runtime-delivery-001.yml"
PREFIX = "repos/" + REPOSITORY + "/"
ROOT = Path(__file__).resolve().parents[3]
REQUEST = "tools/admission_003/stability008/runtime-request.json"
SELECTION = "tools/cumulative_mechanical/runtime-selection.json"
ORIGINAL_PUBLISHER = "tools/rapier_production/runtime_publication.py"
ORIGINAL_PUBLISHER_BLOB = "a7c5eabb05b4dbf7ab6c2efa154aedd6520d47a6"
SHA = re.compile(r"[0-9a-f]{40}")
DIGEST = re.compile(r"sha256:[0-9a-f]{64}")
SELECTED_JOBS = frozenset((
    "linux", "windows", "windows-original-retained-water", "windows-evaluator",
    "windows-independent-archive-review", "windows-independent-registry",
    "windows-cold-portable-readback",
))

def require(ok, message):
    if not ok:
        raise ValueError(message)

def run(*arguments, cwd=None, timeout=120):
    result = subprocess.run(arguments, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    require(result.returncode == 0, "Command failed: " + " ".join(arguments[:3]) + ": " + result.stderr[-4000:])
    return result.stdout.strip()

def git(root, *arguments):
    return run("git", "-C", str(root), *arguments)

def api(endpoint):
    require(endpoint.startswith(PREFIX), "Unexpected repository endpoint")
    return json.loads(run("gh", "api", endpoint))

def save(path, value):
    temporary = path.with_suffix(".tmp")
    temporary.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    temporary.replace(path)

def lease(source, reader=api):
    require(SHA.fullmatch(source), "Malformed source lease")
    value = reader(PREFIX + "git/ref/heads/" + BRANCH)
    require(value.get("ref") == "refs/heads/" + BRANCH
            and value.get("object", {}).get("type") == "commit"
            and value["object"].get("sha") == source, "Assigned branch source lease changed")
    return value

def original_publisher(root, source):
    require(git(root, "rev-parse", "HEAD") == source, "Checkout differs from selected application source")
    require(git(root, "rev-parse", source + ":" + ORIGINAL_PUBLISHER) == ORIGINAL_PUBLISHER_BLOB,
            "Original publication authority changed")
    require(git(root, "hash-object", ORIGINAL_PUBLISHER) == ORIGINAL_PUBLISHER_BLOB,
            "Uncommitted original publication authority")
    require(not git(root, "diff", "--name-only", "HEAD"), "Uncommitted source before publication")
    request = json.loads((root / REQUEST).read_text(encoding="utf-8"))
    require(request.get("schema") == "cybersand008.runtime-request.v1" and request.get("mode") == "selected",
            "Publication is only armed by a versioned selected-runtime request")
    sys.path.insert(0, str(root / "tools/rapier_production"))
    return importlib.import_module("runtime_publication"), importlib.import_module("fetch_builds")

def run_page(value, source):
    require(isinstance(value, dict) and type(value.get("total_count")) is int
            and isinstance(value.get("workflow_runs"), list)
            and value["total_count"] == len(value["workflow_runs"]) <= 100,
            "Incomplete original run inventory")
    matches = [row for row in value["workflow_runs"] if row.get("head_sha") == source
               and row.get("head_branch") == BRANCH and row.get("event") == "workflow_dispatch"
               and row.get("path", "").split("@", 1)[0] == ".github/workflows/" + WORKFLOW]
    require(len(matches) <= 1, "Ambiguous original selected run")
    return matches

def selected_run(value, source):
    require(type(value.get("id")) is int and value["id"] > 0
            and value.get("head_sha") == source and value.get("head_branch") == BRANCH
            and value.get("event") == "workflow_dispatch"
            and value.get("path", "").split("@", 1)[0] == ".github/workflows/" + WORKFLOW,
            "Original selected run identity differs")
    require(value.get("status") == "completed" and value.get("conclusion") == "success",
            "Original selected qualification did not succeed")
    require(type(value.get("run_attempt")) is int and value["run_attempt"] > 0,
            "Missing original run attempt")

def selected_jobs(value):
    require(type(value.get("total_count")) is int and isinstance(value.get("jobs"), list)
            and value["total_count"] == len(value["jobs"]), "Incomplete original job inventory")
    rows = value["jobs"]
    require(len(rows) == len(SELECTED_JOBS) + 1
            and {row.get("name") for row in rows} == SELECTED_JOBS | {"native-build"},
            "Original selected job population differs")
    for row in rows:
        expected = "skipped" if row["name"] == "native-build" else "success"
        require(row.get("status") == "completed" and row.get("conclusion") == expected,
                "Original selected gate incomplete: " + row["name"])

def wait_selected(source, output, receipt, reader=api, deadline_seconds=3600):
    deadline = time.monotonic() + deadline_seconds
    endpoint = (PREFIX + "actions/workflows/" + WORKFLOW
                + "/runs?event=workflow_dispatch&branch=" + BRANCH + "&per_page=100&page=1")
    while time.monotonic() < deadline:
        lease(source, reader)
        values = reader(endpoint)
        matches = run_page(values, source)
        receipt["original_runs"] = values
        receipt["status"] = "Waiting for exact original selected qualification"
        save(output / "publication.json", receipt)
        if matches:
            observed = reader(PREFIX + "actions/runs/" + str(matches[0]["id"]))
            receipt["original_run"] = observed
            save(output / "publication.json", receipt)
            if observed.get("status") == "completed":
                selected_run(observed, source)
                jobs = reader(PREFIX + "actions/runs/" + str(observed["id"])
                              + "/attempts/" + str(observed["run_attempt"]) + "/jobs?per_page=100&page=1")
                receipt["original_jobs"] = jobs
                save(output / "publication.json", receipt)
                selected_jobs(jobs)
                return observed
        time.sleep(15)
    raise ValueError("Original selected qualification remains outstanding at publisher deadline")

def application_artifact(page, platform, original, source):
    require(type(page.get("total_count")) is int and isinstance(page.get("artifacts"), list)
            and page["total_count"] == len(page["artifacts"]) <= 100, "Incomplete original artifact inventory")
    name = "rapier-production-application-" + platform + "-" + str(original["id"]) + "-" + str(original["run_attempt"])
    matches = [row for row in page["artifacts"] if row.get("name") == name]
    require(len(matches) == 1, "Original application archive is missing or ambiguous: " + platform)
    row = matches[0]
    require(type(row.get("id")) is int and row["id"] > 0 and row.get("expired") is False
            and isinstance(row.get("digest"), str) and DIGEST.fullmatch(row["digest"])
            and type(row.get("size_in_bytes")) is int and 0 < row["size_in_bytes"] <= 2 * 1024**3
            and row.get("workflow_run", {}).get("id") == original["id"]
            and row["workflow_run"].get("head_sha") == source,
            "Original application archive metadata differs")
    return row

def download_original(fetch, metadata, destination):
    endpoint = fetch.API + "/actions/artifacts/" + str(metadata["id"]) + "/zip"
    total = 0
    with fetch.request(endpoint) as response, destination.open("xb") as stream:
        while data := response.read(1024 * 1024):
            total += len(data)
            require(total <= metadata["size_in_bytes"], "Original archive download exceeds declared size")
            stream.write(data)
    require(total == metadata["size_in_bytes"]
            and hashlib.sha256(destination.read_bytes()).hexdigest() == metadata["digest"][7:],
            "Original application archive size or hash differs")

def stage_platform(root, pub, archive_path, metadata, platform, output):
    review = output / (platform + "-prepared")
    prepared = pub.prepare(root, archive_path, metadata, platform, review, selection_path=SELECTION)
    outer = pub.OriginalArchive(archive_path)
    for kind in ("backend", "native"):
        raw_manifest = (review / (kind + "-" + platform + ".json")).read_bytes()
        manifest = json.loads(raw_manifest)
        nested = pub.OriginalArchive(io.BytesIO(outer.read("candidates/" + kind + "-original.zip")))
        member = manifest["build_custody"]["original_manifest_member"]
        relative = pub.RUNTIMES[kind][platform]
        runtime = nested.read(str(PurePosixPath(member).parent / PurePosixPath(relative).name))
        require(len(runtime) == manifest["size"]
                and hashlib.sha256(runtime).hexdigest() == manifest["sha256"],
                "Prepared manifest and original runtime differ")
        target = root / relative
        require(not target.is_symlink(), "Linked runtime target")
        target.write_bytes(runtime)
        provenance = root / pub.PROVENANCE[kind][platform]
        require(not provenance.is_symlink(), "Linked provenance target")
        provenance.write_bytes(raw_manifest)
        observed = pub.verify_provenance(root, manifest, platform, kind)
        require(observed["application_qualification_matches_current"]
                and observed["materialization"] == "materialized and hash-verified",
                "Staged runtime is not qualified for this source")
    return prepared

def staged_paths(changed, allowed):
    require(bool(changed) and set(changed) <= set(allowed), "Staged publication changed non-runtime source")

def push_arguments(source):
    require(SHA.fullmatch(source), "Malformed atomic publication lease")
    return ["git", "push", "--force-with-lease=refs/heads/" + BRANCH + ":" + source,
            "origin", "HEAD:refs/heads/" + BRANCH]

def verified_origin(root):
    destinations = git(root, "remote", "get-url", "--push", "--all", "origin").splitlines()
    require(len(destinations) == 1 and destinations[0] in (
        "https://github.com/" + REPOSITORY, "https://github.com/" + REPOSITORY + ".git"),
        "Publication remote must be the single authorized GitHub repository")
    return {"repository": REPOSITORY, "url": destinations[0]}

def publish(root, source, output, wait_seconds=3600):
    require(SHA.fullmatch(source), "Malformed requested source")
    output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand008.qualified-runtime-publication.v1", "source": source,
               "branch": BRANCH, "repository": REPOSITORY, "created_utc": datetime.now(timezone.utc).isoformat(),
               "status": "Preparing; no publication attempted", "publication_attempted": False, "publication_performed": False,
               "owner_physical_acceptance": False, "merge_authorized": False, "disposition": "Draft/HOLD"}
    path = output / "publication.json"
    save(path, receipt)
    try:
        pub, fetch = original_publisher(root, source)
        receipt["initial_push_remote"] = verified_origin(root)
        receipt["initial_ref"] = lease(source)
        original = wait_selected(source, output, receipt, deadline_seconds=wait_seconds)
        pub.publication_frontier(root, source)
        receipt["artifacts"] = api(PREFIX + "actions/runs/" + str(original["id"]) + "/artifacts?per_page=100&page=1")
        receipt["preparation"] = {}
        for platform in ("linux", "windows"):
            metadata = application_artifact(receipt["artifacts"], platform, original, source)
            archive = output / (platform + "-original-application.zip")
            save(output / (platform + "-original-metadata.json"), metadata)
            download_original(fetch, metadata, archive)
            lease(source)
            receipt["preparation"][platform] = stage_platform(root, pub, archive, metadata, platform, output)
            save(path, receipt)
        pub.publication_frontier(root, source)
        # The retained source registration guard is not relaxed for publication.
        operation_seconds = int(run(sys.executable, "tools/ci/execution_policy.py", "seconds", "operation_seconds", cwd=root))
        receipt["material_compatibility_budget_seconds"] = operation_seconds
        receipt["material_compatibility"] = run(sys.executable, "tools/material_catalogue/compatibility.py", "--check", cwd=root, timeout=operation_seconds)
        run("git", "lfs", "install", "--local", cwd=root)
        run("git", "add", "--", *pub.PUBLICATION_FILES, cwd=root)
        changed = git(root, "diff", "--cached", "--name-only").splitlines()
        staged_paths(changed, pub.PUBLICATION_FILES)
        require(not git(root, "diff", "--name-only"), "Unstaged tracked inputs remain")
        run("git", "diff", "--check", "--cached", cwd=root)
        for kind in ("native", "backend"):
            for platform in ("linux", "windows"):
                manifest = json.loads((root / pub.PROVENANCE[kind][platform]).read_text(encoding="utf-8"))
                expected = ("version https://git-lfs.github.com/spec/v1\n"
                            + "oid sha256:" + manifest["sha256"] + "\nsize " + str(manifest["size"]) + "\n")
                indexed = subprocess.check_output(["git", "-C", str(root), "show", ":" + pub.RUNTIMES[kind][platform]])
                require(indexed == expected.encode(), "Staged runtime is not the exact qualified LFS object")
        receipt["changed_paths"] = changed
        receipt["pre_commit_ref"] = lease(source)
        run("git", "config", "user.name", "github-actions[bot]", cwd=root)
        run("git", "config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com", cwd=root)
        run("git", "commit", "-m", "008: publish source-qualified cumulative Linux and Windows runtimes", cwd=root)
        published = git(root, "rev-parse", "HEAD")
        require(git(root, "rev-list", "--parents", "-n", "1", "HEAD") == published + " " + source,
                "Publication must append exactly one child to the qualified source")
        pub.publication_frontier(root, source)
        receipt["publication_commit"] = published
        receipt["pre_push_ref"] = lease(source)
        receipt["push_remote"] = verified_origin(root)
        receipt["status"] = "Push attempted; outcome unknown; do not retry"
        receipt["publication_attempted"] = True
        receipt["publication_performed"] = None
        save(path, receipt)
        # Standard LFS pre-push uploads the actual staged objects. The exact
        # one-parent proof plus lease cannot overwrite concurrent branch work.
        pushed = subprocess.run(push_arguments(source), cwd=root, capture_output=True, text=True, timeout=600)
        receipt["push"] = {"returncode": pushed.returncode, "stdout": pushed.stdout, "stderr": pushed.stderr}
        save(path, receipt)
        require(pushed.returncode == 0, "Publication push failed or uncertain; do not retry")
        receipt["publication_performed"] = True
        save(path, receipt)
        receipt["published_ref"] = lease(published)
        receipt["status"] = "Runtime publication completed; committed checkout qualification pending"
        save(path, receipt)
        # A GITHUB_TOKEN push does not trigger push workflows. Dispatch the
        # unchanged original committed-checkout observer explicitly.
        receipt["checkout_dispatch"] = run(sys.executable, "-B",
            "tools/admission_003/stability008/dispatch_runtime.py", "--expected-source", published,
            "--output", str(output / "committed-checkout-dispatch"), cwd=root, timeout=240)
        save(path, receipt)
        receipt["art_workbench_dispatch"] = run(sys.executable, "-B",
            "tools/admission_003/stability008/dispatch_runtime.py", "--published-art",
            "--expected-source", published,
            "--output", str(output / "art-workbench-dispatch"), cwd=root, timeout=240)
        save(path, receipt)
        return receipt
    except BaseException as error:
        receipt["error"] = type(error).__name__ + ": " + str(error)
        save(path, receipt)
        raise

def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--wait-seconds", type=int, default=3600)
    args = parser.parse_args(argv)
    require(1 <= args.wait_seconds <= 7200, "Invalid original qualification wait limit")
    result = publish(ROOT, args.expected_source, args.output.resolve(), args.wait_seconds)
    print(json.dumps({key: result[key] for key in ("source", "publication_commit", "publication_performed",
                                                  "status", "owner_physical_acceptance", "merge_authorized")}))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
