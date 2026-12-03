#!/usr/bin/env python3
"""Retry the complete frozen Windows shard7, preserving its original failure."""
import argparse
from datetime import datetime
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.request

SOURCE = "6639cedf0ba6c357d871d0be56aaf5a8982a2f47"
TREE = "c06912202c8f03b495f446e6eec7f553a87fadd7"
BRANCH = "qualification/mainline-convergence-002-shard7-retry"
RUN = 47027779666
REQUEST = ".github/mainline-windows-shard7-retry-request.json"
WORKFLOW = ".github/workflows/mainline-windows-shard7-retry.yml"
HELPER = "tools/mainline_convergence/retry_windows_shard7.py"
BUILD_JOB, PLAN_JOB, FAILED_JOB = 143985224204, 143985224225, 143987609554
ARTIFACTS = {
 "native": [
  15681897632,
  "native-candidate-windows-47027779666-1",
  2521195,
  "4f5bb8704ac95d912c86f567aa458f562fb15889ee622b55a601d57bdb793009",
  143985224204
 ],
 "rapier": [
  15682381762,
  "windows-lfs-runtime-47027779666-1",
  3204296,
  "47e862c6abe182d3c3d9c5dcf69134655bf16abf72f9b557701b7e8b99013492",
  143985224204
 ],
 "plan": [
  15682213123,
  "godot-execution-plan-47027779666-1",
  19957,
  "7ef087c04dc114006bea43a1555649d48e89a1ac926d363ca24d96563d2fc38e",
  143985224225
 ],
 "failure": [
  15683195789,
  "windows-godot-headless-7-47027779666-1",
  4905486,
  "56be4ae60ec32ba92b2abb6e76fb297f2f4b418a5aefcfa9077e2f3fd6e8bbdb",
  143987609554
 ]
}
NATIVE_SHA256 = "8907bedeccf0d16c837c2fa9dde128efb8410a8eb80ae1f116029e89ab7ee5e3"

def require(value, message):
    if not value:
        raise ValueError(message)

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True, timeout=60).strip()

def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def request(parent):
    return {"schema": "mainline-exact-windows-shard7-retry-v1", "expected_parent": parent,
      "application_source": SOURCE, "original_run": RUN, "failed_job": FAILED_JOB,
      "shard_index": 7, "shard_count": 34, "artifact_ids": {k:v[0] for k,v in ARTIFACTS.items()},
      "reason": "Preserve the material-capture expiry during initial shader capture and retry the complete unchanged sixteen-case shard once."}

def api(relative):
    req = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/" + relative,
      headers={"Authorization": "Bearer " + os.environ["GITHUB_TOKEN"], "Accept": "application/vnd.github+json",
      "X-GitHub-Api-Version": "2022-11-28"})
    with urllib.request.urlopen(req, timeout=60) as response:
        return json.load(response)

def admit(args):
    root = args.root.resolve()
    require(os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH, "Unexpected evidence branch")
    require(git(root, "rev-parse", "HEAD") == args.workflow_sha, "Workflow checkout differs")
    parents = git(root, "show", "-s", "--format=%P", args.workflow_sha).split()
    require(len(parents) == 1, "Request requires one parent")
    require(json.loads((root / REQUEST).read_text()) == request(parents[0]), "Retry request differs")
    require(git(root, "diff", "--name-only", parents[0], args.workflow_sha).splitlines() == [REQUEST], "Request is not isolated")
    require(git(root, "merge-base", SOURCE, args.workflow_sha) == SOURCE, "Frozen ancestry differs")
    require(set(git(root, "diff", "--name-only", SOURCE, args.workflow_sha).splitlines()) == {REQUEST, WORKFLOW, HELPER}, "Evidence branch changes original source")
    require(not git(root, "diff", "--name-only") and not git(root, "diff", "--cached", "--name-only"), "Modified workflow source")
    names = {BUILD_JOB: "full-godot / windows x86_64", PLAN_JOB: "full-godot / complete execution budgets", FAILED_JOB: "full-godot / windows regression shard 7"}
    jobs = {key: api("actions/jobs/" + str(key)) for key in names}
    for key, job in jobs.items():
        require(job.get("id") == key and job.get("run_id") == RUN and job.get("head_sha") == SOURCE and job.get("run_attempt") == 1
          and job.get("name") == names[key] and job.get("status") == "completed"
          and job.get("conclusion") == ("failure" if key == FAILED_JOB else "success"), "Original job custody differs")
    artifacts = {}
    stamp = lambda value: datetime.fromisoformat(value.replace("Z", "+00:00"))
    for role, (ident, name, size, digest, producer) in ARTIFACTS.items():
        value = api("actions/artifacts/" + str(ident))
        require(value.get("id") == ident and value.get("name") == name and value.get("size_in_bytes") == size
          and value.get("digest") == "sha256:" + digest and value.get("expired") is False
          and value.get("workflow_run", {}).get("id") == RUN and value.get("workflow_run", {}).get("head_sha") == SOURCE, "Artifact custody differs")
        require(stamp(jobs[producer]["started_at"]) <= stamp(value["created_at"]) <= stamp(jobs[producer]["completed_at"]), "Artifact outside original producer")
        artifacts[role] = value
    write(args.output, {"schema": "mainline-shard-retry-custody-v1", "application_source": SOURCE, "application_tree": TREE,
      "workflow_source": args.workflow_sha, "retry_run": os.environ["GITHUB_RUN_ID"], "retry_attempt": os.environ["GITHUB_RUN_ATTEMPT"],
      "original_run": RUN, "jobs": jobs, "artifacts": artifacts, "status": "admitted-not-executed"})
    print("Original successful runtime/plan and failed shard authenticated; budgets unchanged")

def download(args):
    root=args.root.resolve()
    sys.path.insert(0,str(root/"tools/ci"))
    downloader=importlib.import_module("download_godot_custody")
    client=downloader.GitHub(os.environ["GITHUB_TOKEN"],timeout=1200)
    destination=args.inputs.resolve()
    require(not destination.exists(),"Original input destination already exists")
    destination.parent.mkdir(parents=True,exist_ok=True)
    receipts={}
    with tempfile.TemporaryDirectory(prefix="shard7-original-",dir=destination.parent) as temporary:
        stage=Path(temporary)/"payload";stage.mkdir()
        for role,(ident,name,size,digest,producer) in ARTIFACTS.items():
            data=client.request(f"/repos/techrote/cybersand/actions/artifacts/{ident}/zip",
                                limit=downloader.MAX_ARCHIVE)
            require(len(data)==size and hashlib.sha256(data).hexdigest()==digest,
                    "Downloaded original archive differs")
            target=stage/role;target.mkdir()
            count=downloader.extract(data,target)
            receipts[role]={"artifact_id":ident,"name":name,"bytes":size,"sha256":digest,
                            "original_producer_job":producer,"extracted_files":count}
        stage.rename(destination)
    write(args.output,{"status":"downloaded","source":SOURCE,"original_run":RUN,
        "scope":"Actual direct-ID downloads, exact four authenticated original archives",
        "artifacts":receipts})
    print("Four original archives downloaded directly and SHA-256 verified")


def check_logs(directory, report):
    rows=report.get("results",[])
    logs=report.get("log_sha256")
    require(isinstance(logs,dict) and rows and len(logs)==len(rows)
            and logs=={row["log"]:row["log_sha256"] for row in rows},
            "Complete nonempty per-result log inventory differs")
    for name, digest in logs.items():
        relative = Path(name)
        require(not relative.is_absolute() and ".." not in relative.parts, "Unsafe log path")
        require(sha(directory / relative) == digest, "Log bytes differ: " + name)

def prepare(args):
    root = args.root.resolve()
    require(git(root, "rev-parse", "HEAD") == SOURCE and git(root, "rev-parse", "HEAD^{tree}") == TREE, "Frozen application checkout differs")
    sys.path.insert(0, str(root / "tools/ci"))
    planner = importlib.import_module("godot_job_plan")
    runner = importlib.import_module("run_godot_regressions")
    original = json.loads((args.inputs / "plan/execution-plan.json").read_text())["windows"]
    derived = planner.plan([c for c in runner.discover_cases() if runner.architecture_context.windows_applicable(c)], platform="windows")
    require({k:v for k,v in original.items() if k != "source"} == {k:v for k,v in derived.items() if k != "source"}, "Complete source plan differs")
    identity = original["source"]
    require(identity["commit"] == SOURCE and identity["tree"] == TREE and identity["run_id"] == str(RUN) and identity["run_attempt"] == "1", "Original plan producer differs")
    require(original["shard_count"] == 34 and original["job_minutes"] == 360 and original["execution_minutes"] == 280, "Original budgets differ")
    cases = [c["name"] for c in original["shards"][7]["cases"]]
    require(len(cases) == 16 and "test_batch_lab_ui" in cases, "Original shard inventory differs")
    directory = args.inputs / "failure"
    failed = json.loads((directory / "windows-execution.json").read_text())
    require(failed["source_commit"] == SOURCE and failed["source_tree"] == TREE and failed["run_id"] == str(RUN) and failed["run_attempt"] == "1"
      and failed["completed"] is True and failed["status"] == "failed" and failed["assigned_cases"] == cases and failed["executed_case_count"] == len(cases), "Original failure identity differs")
    require([r["name"] for r in failed["results"] if r["status"] != "passed"] == ["test_batch_lab_ui"], "Different original failure")
    check_logs(directory, failed)
    output = (directory / "test_batch_lab_ui.log").read_text(encoding="utf-8")
    rows = re.findall(r"(?m)^BATCH_LAB_UI_RESULT (\{[^\n]+\})", output)
    require(len(rows)==1,"Missing original Batch Lab completion record")
    batch=json.loads(rows[0])
    expected_failures=["2x2 tile 2 is native completed","2x2 tile 2 retains actual changed cells",
                       "2x2 tile 2 uses captured shader image"]
    require(batch["checks"]==164 and batch["complete"] is False and batch["failures"]==expected_failures
            and batch["timings_ms"]["grid_2x2_ms"]==44360
            and batch["timings_ms"]["initial_shader_capture_ms"]==45306.608,
            "Original Batch Lab failure changed")
    session=directory/"architecture-context/batch/ui/session.json"
    require(sha(session)=="0ae64a71920e1df1c7841f2aafcb573d8820947a5be391d1d712c1c5e8ff5a6d",
            "Retained original attempt ledger changed")
    attempt=json.loads(session.read_text())["attempts"][2]
    require(attempt["attempt_id"]=="3-a3f7f15243e0" and attempt["state"]=="refused"
            and attempt["reason"]=="Material capture timed out; previous authoring history is retained."
            and attempt["timings"]["capture_ms"]==42235 and attempt["timings"]["total_ms"]==43128.875
            and attempt["timings"]["native_ms"]==0 and attempt["timings"]["compile_ms"]==0
            and attempt["metrics"]["changed"]==0 and attempt["metrics"]["checked"]==0
            and attempt["receipts"]==[],"Original material-capture expiry differs")
    require(sha(args.inputs / "native/cybersand_native.windows.x86_64.dll") == NATIVE_SHA256, "Original native bytes differ")
    write(args.output, {"schema": "mainline-shard7-retry-plan-v1", "source": SOURCE, "tree": TREE, "cases": cases,
      "shard_count": 34, "shard_index": 7, "execution_minutes": 280, "job_minutes": 360,
      "original_batch_failure":batch,"original_failed_attempt":attempt,
      "failure_report_sha256": sha(directory / "windows-execution.json"), "native_sha256": NATIVE_SHA256, "status": "prepared-not-executed"})
    print("Exact sixteen-case shard7 prepared;15s capture/90s owner/180s settle and original case budgets retained")

def result(args):
    original = json.loads((args.inputs / "failure/windows-execution.json").read_text())
    path = args.results / "windows-execution.json"
    report = json.loads(path.read_text())
    require(report.get("source_commit") == SOURCE and report.get("source_tree") == TREE and report.get("run_id") == os.environ["GITHUB_RUN_ID"]
      and report.get("run_attempt") == os.environ["GITHUB_RUN_ATTEMPT"] and report.get("completed") is True
      and report.get("status") == "passed" and report.get("source_drift") == [], "Retry did not complete on original source")
    require(report["assigned_cases"] == original["assigned_cases"] and report["case_plan"] == original["case_plan"]
      and report["tested_inputs"] == original["tested_inputs"] and report["godot_identity"] == original["godot_identity"], "Cases, source, runtime inputs or engine differ")
    require(report["shard_count"] == 34 and report["shard_index"] == 7 and report["executed_case_count"] == 16
      and [r["name"] for r in report["results"]] == [r["name"] for r in original["results"]]
      and all(r["status"] == "passed" for r in report["results"]), "Retry complete inventory did not pass")
    check_logs(args.results, report)
    require(report["cybersand_runtime"]["sha256"]==NATIVE_SHA256
            and report["rapier_runtime"]["sha256"]==original["rapier_runtime"]["sha256"],
            "Actual retry runtime bytes differ")
    for row in report["results"]:
        require(row.get("natural_completion") is True and type(row.get("returncode")) is int
                and row["returncode"]==0 and not any(row.get(key) for key in
                ("diagnostic_error","launch_error","capture_error","skip_messages","timeout_kind")),
                "Retry case did not complete naturally")
    output = (args.results / "test_batch_lab_ui.log").read_text(encoding="utf-8")
    rows = re.findall(r"(?m)^BATCH_LAB_UI_RESULT (\{[^\n]+\})", output)
    require(len(rows)==1 and json.loads(rows[0])["checks"]==164
            and json.loads(rows[0])["complete"] is True and json.loads(rows[0])["failures"]==[],
            "Complete Batch Lab graphical witness did not finish")
    write(args.output, {"schema": "mainline-shard-retry-result-v1", "application_source": SOURCE, "application_tree": TREE,
      "workflow_source": args.workflow_sha, "original_run": RUN, "original_failed_job": FAILED_JOB,
      "retry_run": os.environ["GITHUB_RUN_ID"], "retry_attempt": os.environ["GITHUB_RUN_ATTEMPT"],
      "status": "passed", "executed_cases": 16, "original_failure_retained": True, "original_attempt_relabelled": False,
      "native_sha256": NATIVE_SHA256, "results_sha256": sha(path), "batch_result":json.loads(rows[0]),
      "scope": "Complete unchanged Windows shard7 supplemental retry; no original-run success or physical acceptance claim."})
    print("SOURCE_MATCHED_WINDOWS_SHARD7_RETRY passed16/16; original failure remains recorded")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("admit", "download", "prepare", "result"))
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--workflow-sha", required=True)
    parser.add_argument("--inputs", type=Path, default=Path("build/original"))
    parser.add_argument("--results", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    {"admit": admit, "download":download, "prepare": prepare, "result": result}[args.command](args)

if __name__ == "__main__":
    main()
