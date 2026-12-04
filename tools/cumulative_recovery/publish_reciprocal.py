#!/usr/bin/env python3
"""Admit an explicit leased four-path publication of qualified recovery helpers.

This helper verifies and stages the original bytes. The workflow owns the single
commit and branch-leased push. No predecessor/main ref, native library, Ready
state, product default or owner acceptance is writable through this apparatus.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import urllib.request
import zipfile

from reciprocal_renewal import BRANCH, WORKFLOW as QUALIFICATION_WORKFLOW, renewal

ROOT = renewal.ROOT
WORKFLOW = ".github/workflows/cumulative-recovery-reciprocal-publication.yml"
REQUEST = ".github/cumulative-recovery-reciprocal-publication-request.json"
PROGRAMME = "CUMULATIVE-PRODUCTION-ADMISSION-RECOVERY-002"
ROLES = {"linux": "linux", "windows_build": "windows-build", "windows": "windows"}
PATHS = ("godot/tools/gentek_reciprocal", "godot/tools/gentek_reciprocal.exe",
         "godot/tools/swarm004-runtime.linux.json", "godot/tools/swarm004-runtime.windows.json")
KEYS = {"schema", "programme", "action", "request_id", "expected_parent_sha", "qualification_source_sha",
        "qualification_run_id", "qualification_run_attempt", "artifacts"}
JOB_NAMES = {"Current-source Linux helper and original Workbench consumers",
             "Current-source pinned Windows helper and all native test binaries",
             "Actual Windows helper contracts and original Workbench consumers"}


def require(value, message):
    renewal.require(value, "publication: " + message)


def unique_object(items):
    result = {}
    for key, value in items:
        require(key not in result, "duplicate JSON key")
        result[key] = value
    return result


def read(path):
    return json.loads(path.read_bytes(), object_pairs_hook=unique_object)


def git(*args):
    return renewal.git(*args)


def verify_request(execution, event, value):
    require(re.fullmatch(r"[0-9a-f]{40}", execution or "") and
            git("rev-parse", "HEAD").decode().strip() == execution, "execution is not the actual checked-out head")
    require(event.get("ref") == "refs/heads/" + BRANCH and event.get("after") == execution
            and event.get("created") is False and event.get("deleted") is False and event.get("forced") is False,
            "ordinary non-forced request push on the recovery branch required")
    require(isinstance(value, dict) and set(value) == KEYS and type(value["schema"]) is int and value["schema"] == 1
            and value["programme"] == PROGRAMME and value["action"] == "publish-reciprocal-helpers"
            and isinstance(value["request_id"], str) and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,95}", value["request_id"]),
            "explicit publication request contract differs")
    for key in ("expected_parent_sha", "qualification_source_sha"):
        require(isinstance(value[key], str) and re.fullmatch(r"[0-9a-f]{40}", value[key]), "full source SHA required")
    for key in ("qualification_run_id", "qualification_run_attempt"):
        require(type(value[key]) is int and value[key] > 0, "positive original run/attempt required")
    require(isinstance(value["artifacts"], dict) and set(value["artifacts"]) == set(ROLES), "three original artifacts required")
    for role, item in value["artifacts"].items():
        require(isinstance(item, dict) and set(item) == {"id", "sha256", "bytes"}
                and type(item["id"]) is int and item["id"] > 0
                and type(item["bytes"]) is int and 0 < item["bytes"] <= 512 * 1024 * 1024
                and isinstance(item["sha256"], str) and re.fullmatch(r"[0-9a-f]{64}", item["sha256"]),
                "immutable artifact identity/budget invalid: " + role)
    parent, source = value["expected_parent_sha"], value["qualification_source_sha"]
    require(git("show", "--no-patch", "--format=%P", execution).decode().split() == [parent]
            and event.get("before") == parent, "request parent/branch lease differs")
    require(git("diff-tree", "--no-commit-id", "--name-only", "-r", execution).decode().splitlines() == [REQUEST],
            "publication request commit must change only its explicit request file")
    git("merge-base", "--is-ancestor", source, parent)
    # Documentation and new publication apparatus may be added after the frozen
    # run. The complete consumer product, native implementation and original
    # producer/consumer controllers must remain byte-identical.
    require(not git("diff", "--name-only", source, execution, "--", "native", "godot", "third_party",
                    ".gitattributes", "Makefile", *renewal.BUILD_HELPERS).strip(),
            "qualified product or producer/consumer controller changed after execution")
    renewal.source_identity(source)
    return {**value, "execution_sha": execution}


def current_request():
    require(os.environ.get("GITHUB_REPOSITORY") == "techrote/cybersand"
            and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH
            and os.environ.get("GITHUB_EVENT_NAME") == "push"
            and os.environ.get("GITHUB_WORKFLOW_REF") == "techrote/cybersand/" + WORKFLOW + "@refs/heads/" + BRANCH,
            "wrong actual publisher context")
    event_path = Path(os.environ["GITHUB_EVENT_PATH"])
    require(event_path.stat().st_size <= 4 * 1024 * 1024, "push event exceeds bound")
    execution = os.environ.get("GITHUB_SHA", "")
    entry = git("ls-tree", execution, "--", REQUEST).decode().split()
    require(len(entry) == 4 and entry[0] == "100644" and entry[1] == "blob" and entry[3] == REQUEST,
            "committed regular request file required")
    raw = git("show", execution + ":" + REQUEST)
    require(0 < len(raw) <= 4096, "request exceeds finite budget")
    value = verify_request(execution, read(event_path), json.loads(raw, object_pairs_hook=unique_object))
    remote = git("ls-remote", "--exit-code", "origin", "refs/heads/" + BRANCH).decode().strip()
    require(remote == execution + "\trefs/heads/" + BRANCH, "recovery branch advanced; lease refused")
    return {**value, "request_sha256": renewal.sha(raw)}


def api(path):
    require(path.startswith("/repos/techrote/cybersand/") and ".." not in path, "foreign API scope")
    request = urllib.request.Request("https://api.github.com" + path, headers={
        "Authorization": "Bearer " + os.environ["GH_TOKEN"], "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(request, timeout=45) as response:
        return json.load(response)


def verify_remote(request, run, workflow, jobs, artifacts):
    source, run_id, attempt = (request[key] for key in
                              ("qualification_source_sha", "qualification_run_id", "qualification_run_attempt"))
    require(run.get("id") == run_id and run.get("run_attempt") == attempt and run.get("head_sha") == source
            and run.get("head_branch") == BRANCH and run.get("event") in ("push", "workflow_dispatch")
            and run.get("status") == "completed" and run.get("conclusion") == "success"
            and run.get("repository", {}).get("full_name") == "techrote/cybersand"
            and run.get("head_repository", {}).get("full_name") == "techrote/cybersand"
            and workflow.get("id") == run.get("workflow_id") and workflow.get("path") == QUALIFICATION_WORKFLOW,
            "original qualification source/run/attempt/workflow incomplete or different")
    require(len(jobs) == 3 and {row.get("name") for row in jobs} == JOB_NAMES
            and all(row.get("run_id") == run_id and row.get("status") == "completed"
                    and row.get("conclusion") == "success" for row in jobs), "all three original jobs must pass")
    selected = {}
    for role, suffix in ROLES.items():
        expected = request["artifacts"][role]
        name = f"cumulative-recovery-reciprocal-{suffix}-{source}-{run_id}-{attempt}"
        matches = [row for row in artifacts if row.get("name") == name]
        require(len(matches) == 1, "original artifact missing or duplicated: " + role)
        row = matches[0]
        require(row.get("id") == expected["id"] and row.get("size_in_bytes") == expected["bytes"]
                and row.get("digest") == "sha256:" + expected["sha256"] and row.get("expired") is False
                and row.get("workflow_run", {}).get("id") == run_id
                and row.get("workflow_run", {}).get("head_sha") == source
                and row.get("workflow_run", {}).get("head_branch") == BRANCH,
                "original artifact identity or producer differs: " + role)
        selected[role] = row
    return selected


def admit():
    request = current_request()
    prefix = "/repos/techrote/cybersand/actions/"
    run = api(prefix + "runs/" + str(request["qualification_run_id"]))
    workflow = api(prefix + "workflows/" + str(run.get("workflow_id", "")))
    jobs = api(prefix + f"runs/{request['qualification_run_id']}/attempts/{request['qualification_run_attempt']}/jobs?per_page=100")
    artifacts = api(prefix + f"runs/{request['qualification_run_id']}/artifacts?per_page=100")
    require(jobs.get("total_count") == 3 and artifacts.get("total_count", 101) <= 100, "unexpected original population")
    selected = verify_remote(request, run, workflow, jobs.get("jobs", []), artifacts.get("artifacts", []))
    return {"request": request, "run": run, "workflow": workflow, "jobs": jobs["jobs"], "artifacts": selected}


def download(gate, directory):
    require(not directory.exists(), "artifact acquisition destination must be fresh")
    require(read(gate)["request"] == current_request(), "request changed before download")
    value = read(gate)
    directory.mkdir(parents=True)
    for role, identity in value["artifacts"].items():
        archive = directory / (role + ".zip")
        with archive.open("xb") as stream:
            subprocess.run(["gh", "api", "repos/techrote/cybersand/actions/artifacts/" + str(identity["id"]) + "/zip"],
                           check=True, stdout=stream, timeout=300)
        require(archive.stat().st_size == identity["size_in_bytes"] and
                "sha256:" + renewal.digest(archive) == identity["digest"], "original ZIP size/hash mismatch: " + role)
        target = directory / role
        with zipfile.ZipFile(archive) as bundle:
            members = [row for row in bundle.infolist() if not row.is_dir()]
            require(len(members) == len({row.filename for row in members}) and len(members) <= 25000
                    and sum(row.file_size for row in members) <= 2 * 1024 * 1024 * 1024,
                    "artifact inventory or expanded size exceeds bounds")
            require(bundle.testzip() is None, "original ZIP CRC mismatch")
            for row in members:
                name = PurePosixPath(row.filename)
                require(not name.is_absolute() and ".." not in name.parts and name.as_posix() == row.filename
                        and "\\" not in row.filename and ":" not in row.filename
                        and (row.external_attr >> 16) & 0o170000 != 0o120000, "unsafe artifact member")
                path = target / row.filename
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(bundle.read(row))


def stage(gate, directory, payload):
    from verify_reciprocal_consumers import verify_consumer
    value, fresh = read(gate), admit()
    require(value["request"] == fresh["request"] and value["artifacts"] == fresh["artifacts"],
            "live run/attempt/artifact/request changed before staging")
    require(not git("diff", "--name-only", "HEAD").strip(), "tracked checkout changed before publication")
    require(not payload.exists(), "publication payload must be fresh")
    source = value["request"]["qualification_source_sha"]
    layout = {
        "linux": (directory / "linux/build/reciprocal-linux", directory / "linux/evidence/reciprocal-linux",
                  directory / "linux/evidence/reciprocal-linux-consumer", directory / "linux/evidence/linux-engine.json"),
        "windows": (directory / "windows_build", directory / "windows/reciprocal-windows",
                    directory / "windows/reciprocal-windows-consumer", directory / "windows/windows-engine.json"),
    }
    reviews = {}
    for platform, paths in layout.items():
        native = renewal.verify(source, paths[0], paths[1])
        consumer = verify_consumer(source, *paths)
        require(consumer.get("status") == "passed" and consumer.get("platform") == platform,
                "independent original consumer reader refused " + platform)
        reviews[platform] = {"native": native, "consumer": consumer}
    payload.mkdir(parents=True)
    for platform, paths in layout.items():
        native = reviews[platform]["native"]
        cli = payload / renewal.swarm_check.ARTIFACTS[platform]
        cli.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(paths[0] / native["cli_payload_relative"], cli)
        if platform == "linux": cli.chmod(0o755)
        renewal.write(cli.parent / ("swarm004-runtime." + platform + ".json"), native["binding"])
    plan = {"schema": "cybersand.cumulative-recovery.reciprocal-publication.v1", "status": "verified-not-published",
            "request": value["request"], "allowed_paths": list(PATHS),
            "files_sha256": {name: renewal.digest(payload / name) for name in PATHS}, "reviews": reviews,
            "draft_hold": True, "physical_owner_acceptance": False, "ready_or_merge_authorized": False}
    renewal.write(payload / "publication-plan.json", plan)
    for name in PATHS:
        require(not (ROOT / name).is_symlink(), "symlinked publication target")
        shutil.copyfile(payload / name, ROOT / name)
        (ROOT / name).chmod(0o755 if name == PATHS[0] else 0o644)
    require(renewal.swarm_check.check(ROOT).get("status") == "passed", "materialized helper source-binding gate failed")
    print(json.dumps({"status": "staged", "source": source, "paths": list(PATHS)}))


def check_index(payload):
    request = current_request()
    plan = read(payload / "publication-plan.json")
    require(plan["request"] == request and plan["allowed_paths"] == list(PATHS)
            and set(plan["files_sha256"]) == set(PATHS), "staged plan scope differs")
    changed = git("diff", "--cached", "--name-only", "--no-renames").decode().splitlines()
    require(set(changed) == set(PATHS) and len(changed) == 4, "index exceeds or omits the four exact helper paths")
    require(set(git("diff", "--name-only", "HEAD").decode().splitlines()) == set(PATHS), "unrelated worktree changes")
    for name in PATHS:
        original = payload / name
        require(renewal.digest(original) == renewal.digest(ROOT / name) == plan["files_sha256"][name],
                "materialized payload differs from qualified bytes")
        expected = original.read_bytes()
        if name in PATHS[:2]:
            expected = ("version https://git-lfs.github.com/spec/v1\noid sha256:" + plan["files_sha256"][name]
                        + "\nsize " + str(original.stat().st_size) + "\n").encode()
        require(git("show", ":" + name) == expected, "index payload/LFS pointer differs")
        mode = git("ls-files", "--stage", "--", name).decode().split()[0]
        require(mode == ("100755" if name == PATHS[0] else "100644"), "index file mode differs")
    git("diff", "--exit-code", "--", *PATHS)
    return {"status": "passed", "allowed_paths": list(PATHS), "source": request["qualification_source_sha"]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("gate", "download", "stage", "check-index"))
    parser.add_argument("--gate", type=Path)
    parser.add_argument("--directory", type=Path)
    parser.add_argument("--payload", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.command == "gate":
        require(args.output is not None and not args.output.exists(), "fresh gate output required")
        renewal.write(args.output, admit())
    elif args.command == "download":
        require(args.gate and args.directory, "gate and download directory required")
        download(args.gate.resolve(), args.directory.resolve())
    elif args.command == "stage":
        require(args.gate and args.directory and args.payload, "gate, original artifacts and payload required")
        stage(args.gate.resolve(), args.directory.resolve(), args.payload.resolve())
    else:
        require(args.payload is not None, "verified payload required")
        print(json.dumps(check_index(args.payload.resolve())))
