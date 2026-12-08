#!/usr/bin/env python3
"""One source-leased dispatch of the already tested publication readback observer.

The committed intent is initially unarmed and has no stage identifiers. Arming
requires a separately reviewed source change after an actual original stage
succeeds. This helper never publishes runtimes or writes Git objects or refs.
"""
from __future__ import annotations
import argparse
import base64
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.request

import read_staged_publication as observer

ROOT = Path(__file__).resolve().parents[4]
REPOSITORY = "techrote/cybersand"
BRANCH = "codex/admission-003-completion-003-publication-dispatch"
TARGET_BRANCH = observer.OBSERVER_BRANCH
TARGET_SOURCE = "6c98c99c342cc306cff150f4be4c551c1aeddd2a"
TARGET_TREE = "26d476ded1ea3784a00e74ac841c492aadef64d6"
TARGET_WORKFLOW = ".github/workflows/admission-003-publication-readback.yml"
TARGET_WORKFLOW_ID = 446176086
TARGET_WORKFLOW_SHA256 = "cca329a624b951955956e6b57f24739ab6a4d4857726a56924cdfc76b04e6e4f"
TARGET_HELPER_SHA256 = "a6be41e26eed2fd604baf2de42b72fdfb8cefe4dec31057caf9d5f03588f6c8f"
TARGET_TEST_SHA256 = "300d6418ec495b6588658a7eb71adef436b831999d6b8af7ff37d66e4ae37aa8"
READY_RUN, READY_ATTEMPT, READY_JOB = 48178657579, 1, 147875389081
APPLICATION_SOURCE = observer.APPLICATION_SOURCE
APPLICATION_TREE = observer.APPLICATION_TREE
PRINCIPAL_BRANCH = "integration/cumulative-foundation-performance-closure-002"
PREFIX = "/repos/" + REPOSITORY
INTENT = ".github/admission-003-publication-readback-intent.json"
SELF = "tools/admission_003/completion_003/publication/dispatch_staged_readback.py"
TEST = "tools/admission_003/completion_003/publication/test_dispatch_staged_readback.py"
WORKFLOW = ".github/workflows/admission-003-publication-dispatch.yml"
OWN = (INTENT, SELF, TEST, WORKFLOW)
SHA1 = re.compile(r"[0-9a-f]{40}")
require, strict_json, write, encode = observer.require, observer.strict_json, observer.write, observer.encode

def sha(data):
    return hashlib.sha256(data).hexdigest()

def validate_intent(value):
    base = {"schema", "state", "observer_source", "observer_tree", "application_source", "application_tree"}
    require(isinstance(value, dict) and value.get("state") in ("unarmed", "armed"),
            "Unknown dispatch intent state")
    require(set(value) == base | ({"stage"} if value["state"] == "armed" else set()),
            "Unarmed intent must contain no stage fields; armed fields must be exact")
    require(value.get("schema") == "cybersand.completion003.publication-readback-intent.v1" and
            value.get("observer_source") == TARGET_SOURCE and value.get("observer_tree") == TARGET_TREE and
            value.get("application_source") == APPLICATION_SOURCE and value.get("application_tree") == APPLICATION_TREE,
            "Frozen observer/application source differs")
    if value["state"] == "armed":
        stage = value["stage"]
        require(isinstance(stage, dict) and set(stage) == {"run", "attempt", "source", "tree", "artifact_id"} and
                all(type(stage[k]) is int and stage[k] > 0 for k in ("run", "attempt", "artifact_id")) and
                all(isinstance(stage[k], str) and SHA1.fullmatch(stage[k]) for k in ("source", "tree")),
                "Actual complete stage identities required")
    return value

def own_guard(source):
    require(isinstance(source, str) and SHA1.fullmatch(source) and
            os.environ.get("GITHUB_SHA") == source and os.environ.get("GITHUB_REPOSITORY") == REPOSITORY and
            os.environ.get("GITHUB_REF_NAME") == BRANCH and os.environ.get("GITHUB_EVENT_NAME") == "push" and
            os.environ.get("GITHUB_RUN_ATTEMPT") == "1",
            "Actual dispatcher source/route differs")
    budget = observer.Deadline(90)
    require(observer.git(ROOT, budget, "rev-parse", "HEAD").decode().strip() == source and
            observer.git(ROOT, budget, "diff", "--name-only", "HEAD").strip() == b"",
            "Dispatcher checkout changed")
    seals = {}
    for path in OWN:
        raw = (ROOT / path).read_bytes()
        require(raw == observer.git(ROOT, budget, "show", source + ":" + path), "Uncommitted dispatch support")
        seals[path] = sha(raw)
    for path, expected in ((TARGET_WORKFLOW, TARGET_WORKFLOW_SHA256),
                           (observer.OWN[0], TARGET_HELPER_SHA256), (observer.OWN[1], TARGET_TEST_SHA256)):
        raw = observer.git(ROOT, budget, "show", TARGET_SOURCE + ":" + path)
        require(sha(raw) == expected and (ROOT / path).read_bytes() == raw,
                "Already tested original observer changed")
    require(observer.git(ROOT, budget, "rev-parse", TARGET_SOURCE + "^{tree}").decode().strip() == TARGET_TREE,
            "Observer target tree differs")
    observer.git(ROOT, budget, "merge-base", "--is-ancestor", TARGET_SOURCE, source)
    changes = set(observer.git(ROOT, budget, "diff", "--name-only", TARGET_SOURCE, source).decode().splitlines())
    require(changes == set(OWN), "Dispatcher changed outside its four-file scope")
    return {"source": source, "tree": observer.git(ROOT, budget, "rev-parse", "HEAD^{tree}").decode().strip(),
            "support_sha256": seals, "intent": validate_intent(strict_json((ROOT / INTENT).read_bytes()))}

def validate_lease(pr, principal, target, own, source):
    require(pr.get("number") == 966 and pr.get("state") == "open" and pr.get("draft") is True and
            pr.get("merged") is False and pr.get("head", {}).get("sha") == APPLICATION_SOURCE and
            pr["head"].get("ref") == PRINCIPAL_BRANCH and
            pr["head"].get("repo", {}).get("full_name") == REPOSITORY,
            "Original Draft principal lease changed")
    for row, branch, expected in ((principal, PRINCIPAL_BRANCH, APPLICATION_SOURCE),
                                   (target, TARGET_BRANCH, TARGET_SOURCE), (own, BRANCH, source)):
        require(row.get("ref") == "refs/heads/" + branch and
                row.get("object", {}).get("type") == "commit" and row["object"].get("sha") == expected,
                "Exact dispatcher/observer/principal ref lease changed")
    return {"pr_head": APPLICATION_SOURCE, "draft": True, "principal_ref": principal,
            "observer_ref": target, "dispatcher_ref": own}

def leases(client, source):
    pr = client.json(PREFIX + "/pulls/966")
    refs = [client.json(PREFIX + "/git/ref/heads/" + name)
            for name in (PRINCIPAL_BRANCH, TARGET_BRANCH, BRANCH)]
    return validate_lease(pr, *refs, source)

def validate_workflow(value):
    require(value.get("id") == TARGET_WORKFLOW_ID and value.get("path") == TARGET_WORKFLOW and
            value.get("state") == "active", "Frozen observer workflow differs")

def refuse_prior(rows):
    require(isinstance(rows, list) and all(isinstance(r, dict) and type(r.get("id")) is int and r["id"] > 0 for r in rows) and
            len({r.get("id") for r in rows}) == len(rows),
            "Ambiguous prior dispatch inventory")
    prior = [r for r in rows if r.get("head_sha") == TARGET_SOURCE and r.get("event") == "workflow_dispatch"]
    require(not prior, "An observer dispatch already exists; inspect it, never retry blindly")
    return {"count": len(rows), "prior_manual_dispatches": []}

def validate_ready(run, jobs, log):
    require(run.get("id") == READY_RUN and run.get("run_attempt") == READY_ATTEMPT and
            run.get("head_sha") == TARGET_SOURCE and run.get("head_branch") == TARGET_BRANCH and
            run.get("workflow_id") == TARGET_WORKFLOW_ID and run.get("event") == "push" and
            run.get("path", "").split("@", 1)[0] == TARGET_WORKFLOW and
            run.get("status") == "completed" and run.get("conclusion") == "success",
            "Mandatory actual observer tests are unavailable")
    selected = [j for j in jobs if j.get("id") == READY_JOB]
    require(len(selected) == 1 and len(jobs) == 2 and selected[0].get("run_id") == READY_RUN and
            selected[0].get("run_attempt") == READY_ATTEMPT and selected[0].get("head_sha") == TARGET_SOURCE and
            selected[0].get("name") == "Publication readback adverse controls" and
            selected[0].get("status") == "completed" and selected[0].get("conclusion") == "success",
            "Mandatory observer test job differs")
    remainder = [j for j in jobs if j.get("id") != READY_JOB]
    require(remainder[0].get("name") == "Verify stage and prepare immutable Git objects" and
            remainder[0].get("conclusion") == "skipped" and
            remainder[0].get("run_id") == READY_RUN and remainder[0].get("run_attempt") == READY_ATTEMPT and
            remainder[0].get("head_sha") == TARGET_SOURCE and remainder[0].get("status") == "completed",
            "Original push readback skip differs")
    require(re.search(r"\bRan 36 tests in ", log) and re.search(r"Z OK(?:\r?\n|$)", log),
            "Actual original 36-test terminal missing")

def remote_file(client, source, path):
    row = client.json(PREFIX + "/contents/" + path + "?ref=" + source)
    require(row.get("type") == "file" and row.get("encoding") == "base64" and
            row.get("path") == path and type(row.get("size")) is int and 0 < row["size"] <= 1024 * 1024,
            "Immutable source file metadata differs")
    raw = base64.b64decode("".join(row.get("content", "").split()), validate=True)
    require(len(raw) == row["size"] and observer.blob_oid(raw) == row.get("sha"),
            "Immutable source file bytes differ")
    return raw

def original_stage(client, intent, out):
    stage = intent["stage"]
    commit = client.json(PREFIX + "/git/commits/" + stage["source"])
    require(commit.get("sha") == stage["source"] and commit.get("tree", {}).get("sha") == stage["tree"],
            "Actual stage source tree differs")
    helper = remote_file(client, stage["source"], observer.RELAY_PATH)
    workflow = remote_file(client, stage["source"], observer.RELAY_WORKFLOW)
    require(sha(helper) == observer.RELAY_SHA256 and sha(workflow) == observer.RELAY_WORKFLOW_SHA256,
            "Original relay source changed")
    relay_path = out / "original-exact-source-relay.py"
    relay_path.write_bytes(helper)
    spec = importlib.util.spec_from_file_location("cybersand_original_stage_dispatch_review", relay_path)
    require(spec is not None and spec.loader is not None, "Original relay reader unavailable")
    original = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(original)
    request = original.validate_request(strict_json(remote_file(client, stage["source"],
        ".github/admission-003-exact-source-request.json")))
    require(request["phase"] == "stage-lfs" and request["source"] == APPLICATION_SOURCE and
            request["tree"] == APPLICATION_TREE, "Stage targets another application")
    run = client.json(PREFIX + "/actions/runs/" + str(stage["run"]))
    jobs = observer.pages(client, PREFIX + "/actions/runs/" + str(stage["run"]) + "/attempts/" +
                          str(stage["attempt"]) + "/jobs", "jobs")
    candidates = [j for j in jobs if j.get("name") == "stage-lfs"]
    require(len(candidates) == 1, "Actual original stage job missing")
    log = client.request(PREFIX + "/actions/jobs/" + str(candidates[0]["id"]) + "/logs",
                         limit=32 * 1024 * 1024)
    artifact = client.json(PREFIX + "/actions/artifacts/" + str(stage["artifact_id"]))
    custody = observer.provider_join(run, jobs, artifact, log.decode("utf-8-sig"),
        run_id=stage["run"], attempt=stage["attempt"], stage_source=stage["source"], artifact_id=stage["artifact_id"])
    (out / "original-stage-job.log").write_bytes(log)
    preflights = {}
    for prefix, fresh in (("qualification", False), ("fresh", True)):
        run_id, attempt = request[prefix + "_run"], request[prefix + "_attempt"]
        actual = client.json(PREFIX + "/actions/runs/" + str(run_id))
        rows = observer.pages(client, PREFIX + "/actions/runs/" + str(run_id) +
                              "/attempts/" + str(attempt) + "/jobs", "jobs")
        scope = original.validate_run(actual, rows, APPLICATION_SOURCE, run_id, attempt, fresh)
        require(actual.get("status") == "completed" and actual.get("conclusion") == "success",
                "Both whole original principal preflights must succeed")
        preflights[prefix] = {"run": actual, "jobs": rows, "original_scope": scope}
    return {"request": request, "run": run, "jobs": jobs, "artifact": artifact, "custody": custody,
            "preflights": preflights, "original_helper_sha256": sha(helper),
            "original_workflow_sha256": sha(workflow)}

def once(intent, out, token, *, opener=None):
    require(intent["state"] == "armed", "Unarmed intent cannot dispatch")
    stage = intent["stage"]
    body = {"ref": TARGET_BRANCH, "inputs": {"stage_run": str(stage["run"]),
            "stage_attempt": str(stage["attempt"]), "stage_source": stage["source"],
            "artifact_id": str(stage["artifact_id"])}}
    endpoint = PREFIX + "/actions/workflows/" + str(TARGET_WORKFLOW_ID) + "/dispatches"
    attempt = {"endpoint": endpoint, "method": "POST", "body": body,
               "status": "attempted; outcome unknown", "retry_permitted": False}
    path = out / "attempted-dispatch.json"
    require(not path.exists(), "Dispatch was already attempted")
    write(path, attempt)
    request = urllib.request.Request("https://api.github.com" + endpoint, data=encode(body), method="POST",
        headers={"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
                 "Content-Type": "application/json", "X-GitHub-Api-Version": "2022-11-28",
                 "User-Agent": "CyberSand-original-stage-observer-dispatch"})
    client = opener or urllib.request.build_opener(observer.NoRedirect())
    with client.open(request, timeout=60) as response:
        require(response.status == 204 and response.read(1025) == b"",
                "Dispatch response is uncertain; inspect the provider and never retry")
    attempt["status"] = "accepted; independently observe the resulting run"
    write(path, attempt)
    return attempt

def dispatch(args):
    require(sys.platform.startswith("linux") and os.getpid() == os.getpgrp(),
            "Dispatcher needs its original supervised Linux process group")
    out = args.output.resolve()
    require(not out.exists(), "Dispatch output exists")
    out.mkdir(parents=True)
    identity = own_guard(args.expected_source)
    intent = identity["intent"]
    require(intent["state"] == "armed", "No stage has been armed")
    sys.path.insert(0, str(ROOT / "tools/ci"))
    from performance_history import GitHub
    token = os.environ.get("GH_TOKEN", "")
    require(token, "GitHub token missing")
    client = GitHub(token, timeout=540)
    result = {"schema": "cybersand.completion003.publication-readback-dispatch.v1",
              "status": "preparing", "source": identity, "runtime_publication": False,
              "git_object_write": False, "ref_mutation": False, "admission": False}
    try:
        result["initial_lease"] = leases(client, args.expected_source)
        metadata = client.json(PREFIX + "/actions/workflows/" + str(TARGET_WORKFLOW_ID))
        validate_workflow(metadata)
        target = client.json(PREFIX + "/git/commits/" + TARGET_SOURCE)
        require(target.get("sha") == TARGET_SOURCE and target.get("tree", {}).get("sha") == TARGET_TREE,
                "Observer target commit tree differs")
        ready = client.json(PREFIX + "/actions/runs/" + str(READY_RUN))
        ready_jobs = observer.pages(client, PREFIX + "/actions/runs/" + str(READY_RUN) +
                                    "/attempts/" + str(READY_ATTEMPT) + "/jobs", "jobs")
        ready_log = client.request(PREFIX + "/actions/jobs/" + str(READY_JOB) + "/logs", limit=1024 * 1024)
        validate_ready(ready, ready_jobs, ready_log.decode("utf-8-sig"))
        (out / "original-observer-tests.log").write_bytes(ready_log)
        result["original_test_proof"] = {"run": ready, "jobs": ready_jobs, "raw_log_sha256": sha(ready_log)}
        endpoint = PREFIX + "/actions/workflows/" + str(TARGET_WORKFLOW_ID) + "/runs?head_sha=" + TARGET_SOURCE
        first = observer.pages(client, endpoint, "workflow_runs")
        refuse_prior(first)
        result["initial_inventory"] = first
        result["stage"] = original_stage(client, intent, out)
        require(own_guard(args.expected_source) == identity, "Dispatcher source changed before write")
        result["prewrite_lease"] = leases(client, args.expected_source)
        latest = observer.pages(client, endpoint, "workflow_runs")
        refuse_prior(latest)
        result["prewrite_inventory"] = latest
        write(out / "dispatch.json", result)
        result["attempt"] = once(intent, out, token)
        result["status"] = "accepted; independent exact-source readback pending"
        write(out / "dispatch.json", result)
        print("PUBLICATION_READBACK_DISPATCH " + json.dumps({"status": result["status"],
              "intent": intent, "request": result["attempt"]["body"], "retry_permitted": False}, sort_keys=True))
        return 0
    except BaseException as error:
        result.update(status="failed or uncertain; no retry", error_type=type(error).__name__)
        write(out / "dispatch.json", result)
        raise

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("intent", "supervise", "dispatch"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.mode == "intent":
        identity = own_guard(args.expected_source)
        armed = identity["intent"]["state"] == "armed"
        destination = os.environ.get("GITHUB_OUTPUT")
        require(destination, "Workflow output path absent")
        with open(destination, "a", encoding="utf-8") as stream:
            stream.write("armed=" + ("true" if armed else "false") + "\n")
        print(json.dumps({"armed": armed, "intent": identity["intent"]}, sort_keys=True))
        return 0
    require(args.output is not None, "Output required")
    if args.mode == "supervise":
        sys.path.insert(0, str(ROOT / "tools/ci"))
        from bounded_campaign_process import run_campaign
        owner = args.output.resolve().with_name(args.output.name + "-owner.json")
        owner.parent.mkdir(parents=True, exist_ok=True)
        command = [sys.executable, "-B", str(ROOT / SELF), "dispatch", *sys.argv[2:]]
        process = run_campaign(command, cwd=ROOT, timeout=900, record_path=owner)
        require(process.returncode == 0, "One-shot observer dispatch failed")
        receipt = strict_json(owner.read_bytes())
        require(receipt.get("retired") is True and receipt.get("status") == "retired" and
                receipt.get("returncode") == 0 and receipt.get("timed_out") is False and
                not receipt.get("parent_left_descendants") and not receipt.get("original_error") and
                not receipt.get("retirement_error"), "Dispatcher did not retire naturally")
        return 0
    return dispatch(args)

if __name__ == "__main__":
    raise SystemExit(main())
