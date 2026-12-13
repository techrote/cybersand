#!/usr/bin/env python3
"""Source-leased original GitHub workflow dispatch and literal readback relay.

One dispatch per registered workflow. Uncertain writes are retained and never
retried. Readback is separate and can be repeated without dispatching again.
No Ready, merge, runtime promotion or Git reference mutation is performed.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import subprocess
import sys

from coverage_inventory import RUNTIME_PATHS, digest, require, strict_json

REPOSITORY = "techrote/cybersand"
BRANCH = "integration/cumulative-foundation-performance-closure-002"
SUPPORT = ("workflow_relay.py", "coverage_inventory.py")
PHASES = {
    "candidate": [("cumulative-foundation-full-002.yml", {}),
        ("cumulative-foundation-001.yml", {}), ("foundation-presentation-002.yml", {}),
        ("foundation-full-history-cost-002.yml", {}),
        ("cumulative-runtime-delivery-001.yml", {"use_committed_selection": "false"}),
        ("issue49-water-apparatus.yml", {}), ("documentation.yml", {})],
    "selection": [("cumulative-runtime-delivery-001.yml", {"use_committed_selection": "true"})],
    "full-history": [("foundation-full-history-cost-002.yml", {})],
    "published": [("cumulative-production-published-runtime.yml", {}), ("documentation.yml", {})],
}


def validate_remote(pr, ref, source):
    require(pr.get("number") == 966 and pr.get("state") == "open"
            and pr.get("head", {}).get("ref") == BRANCH and pr.get("head", {}).get("sha") == source,
            "Principal PR/head changed; do not dispatch stale source")
    require(ref.get("ref") == "refs/heads/" + BRANCH and ref.get("object", {}).get("sha") == source,
            "Principal branch lease changed")


def new_runs(rows, prior_ids, source, workflow):
    return [row for row in rows if row.get("id") not in prior_ids and row.get("head_sha") == source
            and row.get("head_branch") == BRANCH and row.get("event") == "workflow_dispatch"
            and row.get("path", "").split("@", 1)[0] == ".github/workflows/" + workflow]


def write_new(path, data):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(data, stream, indent=2, sort_keys=True)
        stream.write("\n")


def gh_json(endpoint):
    process = subprocess.run(["gh", "api", endpoint], capture_output=True, text=True, timeout=90)
    require(process.returncode == 0, "GitHub read failed: " + process.stderr[-2000:])
    return json.loads(process.stdout)


def current_guard(source):
    pr = gh_json(f"repos/{REPOSITORY}/pulls/966")
    ref = gh_json(f"repos/{REPOSITORY}/git/ref/heads/{BRANCH}")
    validate_remote(pr, ref, source)
    return {"pr": pr, "ref": ref}


def prepare(args):
    import yaml
    from coverage_inventory import untracked_source
    repo = args.repo.resolve(strict=True)
    def git(*arguments):
        return subprocess.check_output(["git", "-C", str(repo), *arguments], text=True, timeout=60).strip()
    require(git("rev-parse", "HEAD") == args.expected_source and git("rev-parse", "HEAD^{tree}") == args.expected_tree,
            "Frozen relay source/tree differs")
    require(not git("diff", "--name-only", "HEAD", "--", ".", *(":!" + path for path in RUNTIME_PATHS), ":!godot/.godot"),
            "Uncommitted relay source")
    sys.path.insert(0, str(repo / "tools/ci"))
    require(not untracked_source(repo), "Untracked source must be committed before freezing relay")
    workflows = {}
    for name in sorted({name for rows in PHASES.values() for name, _ in rows}):
        path = repo / ".github/workflows" / name
        data = yaml.load(path.read_text(), Loader=yaml.BaseLoader)
        require("workflow_dispatch" in data.get("on", {}), "Original workflow has no manual dispatch: " + name)
        workflows[name] = {"sha256": digest(path), "jobs": data["jobs"], "events": data["on"]}
    args.output.mkdir(parents=True, exist_ok=False)
    manifest = {"schema": "cybersand.admission003.workflow-relay.v1", "repository": REPOSITORY,
        "branch": BRANCH, "source": args.expected_source, "tree": args.expected_tree,
        "workflows": workflows, "phases": PHASES, "disposition": "Experimental / Draft / HOLD",
        "relay_support_sha256": {name: digest(Path(__file__).parent / name) for name in SUPPORT},
        "notes": ["candidate executes fresh default same-source native/runtime/evaluator producers",
            "selection is separate input-custody qualification, not fresh final-source production",
            "full-history executes only the original cold/visual/natural workflow; it supplements the complete campaign",
            "published runs only after original eight-path publication verification at that separately frozen head",
            "branch-guarded/Ready-only prerequisites remain required and cannot be waived by isolated successes",
            "dispatch acceptance is not an observed run or qualified aggregate"]}
    write_new(args.output / "relay-plan.json", manifest)
    (args.output / "Run-Candidate-CI.ps1").write_text(POWERSHELL, encoding="utf-8")
    print("Frozen workflow relay:", args.output / "relay-plan.json")


def dispatch(args):
    plan = strict_json(args.plan)
    require(plan.get("schema") == "cybersand.admission003.workflow-relay.v1"
            and plan.get("repository") == REPOSITORY and plan.get("branch") == BRANCH,
            "Relay plan identity differs")
    require(plan.get("phases", {}).get(args.phase) == [list(row) for row in PHASES[args.phase]],
            "Registered workflow phase changed")
    require(plan.get("relay_support_sha256") == {name: digest(Path(__file__).parent / name) for name in SUPPORT},
            "Relay support changed after freezing")
    args.output.mkdir(parents=True, exist_ok=False)
    receipt = {"schema": "cybersand.admission003.workflow-dispatch.v1", "source": plan["source"],
        "tree": plan["tree"], "plan_sha256": digest(args.plan), "phase": args.phase,
        "created_utc": datetime.now(timezone.utc).isoformat(), "rows": [], "qualification_complete": False}
    path = args.output / "dispatch.json"
    def save():
        path.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n")
    receipt["initial_guard"] = current_guard(plan["source"])
    save()
    for workflow, inputs in PHASES[args.phase]:
        current_guard(plan["source"])
        endpoint = f"repos/{REPOSITORY}/actions/workflows/{workflow}/runs?event=workflow_dispatch&per_page=100"
        previous = gh_json(endpoint)
        row = {"workflow": workflow, "inputs": inputs,
            "prior_run_ids": [item["id"] for item in previous["workflow_runs"]],
            "status": "write_attempted; outcome not yet known"}
        receipt["rows"].append(row)
        save()  # Persist before mutation; interruption must not silently cause a retry.
        command = ["gh", "workflow", "run", workflow, "--repo", REPOSITORY, "--ref", BRANCH]
        for key, value in inputs.items():
            command.extend(["--raw-field", key + "=" + value])
        row["command"] = command
        try:
            process = subprocess.run(command, capture_output=True, text=True, timeout=90)
            row.update(returncode=process.returncode, stdout=process.stdout, stderr=process.stderr,
                       status="request_accepted; run readback pending" if process.returncode == 0 else "request_failed_or_uncertain")
        except (OSError, subprocess.TimeoutExpired) as error:
            row.update(status="request_uncertain; do not retry", error=type(error).__name__ + ": " + str(error))
            save()
            raise
        save()
        require(process.returncode == 0, "Dispatch failed or uncertain; preserve receipt, do not retry blindly")
        current_guard(plan["source"])
    print("Dispatch requests recorded:", path)
    print("Run readback separately; request acceptance is not a terminal result")


def readback(args):
    receipt = strict_json(args.receipt)
    require(receipt.get("schema") == "cybersand.admission003.workflow-dispatch.v1", "Dispatch receipt differs")
    args.output.mkdir(parents=True, exist_ok=False)
    rows, observation = [], {"runs": []}
    for request in receipt["rows"]:
        workflow = request["workflow"]
        page = gh_json(f"repos/{REPOSITORY}/actions/workflows/{workflow}/runs?event=workflow_dispatch&per_page=100")
        selected = new_runs(page["workflow_runs"], request["prior_run_ids"], receipt["source"], workflow)
        row = {"workflow": workflow, "matching_new_run_ids": [item["id"] for item in selected]}
        rows.append(row)
        if len(selected) != 1:
            row["status"] = "not_yet_observed" if not selected else "ambiguous; retain all IDs and reconcile"
            continue
        run = gh_json(f"repos/{REPOSITORY}/actions/runs/{selected[0]['id']}")
        run_path = args.output / f"run-{run['id']}.json"
        write_new(run_path, run)
        item = {"run": {"path": run_path.name, "sha256": digest(run_path)}}
        for kind in ("jobs", "artifacts"):
            item[kind] = []
            total, count = None, 0
            for number in range(1, 31):
                query = "filter=all&" if kind == "jobs" else ""
                data = gh_json(f"repos/{REPOSITORY}/actions/runs/{run['id']}/{kind}?{query}per_page=100&page={number}")
                require(total is None or total == data["total_count"], "Moving API inventory; retain and reread separately")
                total = data["total_count"]
                target = args.output / f"run-{run['id']}-{kind}-page{number}.json"
                write_new(target, data)
                item[kind].append({"path": target.name, "sha256": digest(target), "page": number})
                count += len(data[kind])
                if len(data[kind]) < 100:
                    break
            require(total == count, "Incomplete API inventory")
        observation["runs"].append(item)
        row.update(status=run["status"], conclusion=run.get("conclusion"), attempt=run["run_attempt"])
    write_new(args.output / "observations.json", observation)
    write_new(args.output / "readback.json", {"source": receipt["source"], "rows": rows,
        "qualification_complete": False, "scope": "Literal API state only; original artifact readers and aggregates required"})
    print(json.dumps(rows, indent=2))


POWERSHELL = r'''param(
    [Parameter(Mandatory=$true)][string]$SourceRoot,
    [Parameter(Mandatory=$true)][string]$OutputRoot,
    [ValidateSet("candidate","selection","full-history","published")][string]$Phase="candidate",
    [string]$Python="python"
)
$ErrorActionPreference="Stop"
$script=Join-Path $SourceRoot "tools/admission_003/completion_002/qualification/workflow_relay.py"
$plan=Join-Path $PSScriptRoot "relay-plan.json"
& $Python -B $script dispatch --plan $plan --phase $Phase --output $OutputRoot
exit $LASTEXITCODE
'''


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    prepare_parser = sub.add_parser("prepare")
    prepare_parser.add_argument("--repo", type=Path, required=True)
    prepare_parser.add_argument("--expected-source", required=True)
    prepare_parser.add_argument("--expected-tree", required=True)
    prepare_parser.add_argument("--output", type=Path, required=True)
    dispatch_parser = sub.add_parser("dispatch")
    dispatch_parser.add_argument("--plan", type=Path, required=True)
    dispatch_parser.add_argument("--phase", choices=PHASES, default="candidate")
    dispatch_parser.add_argument("--output", type=Path, required=True)
    readback_parser = sub.add_parser("readback")
    readback_parser.add_argument("--receipt", type=Path, required=True)
    readback_parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    return {"prepare": prepare, "dispatch": dispatch, "readback": readback}[args.command](args)


if __name__ == "__main__":
    raise SystemExit(main())
