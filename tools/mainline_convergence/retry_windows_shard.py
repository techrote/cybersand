#!/usr/bin/env python3
"""Retry the complete frozen Windows shard0, preserving its original failure."""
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
import urllib.request

SOURCE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
TREE = "74898038a0b34ea35bcd360a22a75b5c8103fe8f"
BRANCH = "qualification/mainline-convergence-002-evidence-001"
RUN = 47003623589
REQUEST = ".github/mainline-windows-shard-retry-request.json"
WORKFLOW = ".github/workflows/mainline-windows-shard-retry.yml"
HELPER = "tools/mainline_convergence/retry_windows_shard.py"
BUILD_JOB, PLAN_JOB, FAILED_JOB = 143903864808, 143903864572, 143909394616
ARTIFACTS = {
 "native": [15670684557, "native-candidate-windows-47003623589-1", 2521191, "239c69a0191ece8cfbe8ef24574736b98db13c34859f21f436ba1bdfec68af8b", BUILD_JOB],
 "rapier": [15670519804, "windows-lfs-runtime-47003623589-1", 3204300, "591b4c22a4298641933214d1961d86b8c1965ff973dc29a2d5b37f737f14ab61", BUILD_JOB],
 "plan": [15671920120, "godot-execution-plan-47003623589-1", 19955, "92c7e156eb76ade7de060ee0e286be1406298b00e548c6e1b3006b3107329de3", PLAN_JOB],
 "failure": [15672666313, "windows-godot-headless-0-47003623589-1", 1075293, "8efd3f78e31f7d9a706fc72ac77bdee405fc7dc7e4886f274febaf293f16bb21", FAILED_JOB],
}
NATIVE_SHA256 = "c54343507a4fa21ec7dc35f2f1541f4e584d8ad793fa47d2bad3365622d2de12"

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
    return {"schema": "mainline-exact-windows-shard-retry-v1", "expected_parent": parent,
      "application_source": SOURCE, "original_run": RUN, "failed_job": FAILED_JOB,
      "shard_index": 0, "shard_count": 34, "artifact_ids": {k:v[0] for k,v in ARTIFACTS.items()},
      "reason": "Preserve the first-draw mount deadline failure and retry the complete unchanged shard once."}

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
    names = {BUILD_JOB: "full-godot / windows x86_64", PLAN_JOB: "full-godot / complete execution budgets", FAILED_JOB: "full-godot / windows regression shard 0"}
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

def check_logs(directory, report):
    for name, digest in report.get("log_sha256", {}).items():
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
    cases = [c["name"] for c in original["shards"][0]["cases"]]
    require(len(cases) == 10 and "test_workbench_presentation_submission" in cases, "Original shard inventory differs")
    directory = args.inputs / "failure"
    failed = json.loads((directory / "windows-execution.json").read_text())
    require(failed["source_commit"] == SOURCE and failed["source_tree"] == TREE and failed["run_id"] == str(RUN) and failed["run_attempt"] == "1"
      and failed["completed"] is True and failed["status"] == "failed" and failed["assigned_cases"] == cases and failed["executed_case_count"] == len(cases), "Original failure identity differs")
    require([r["name"] for r in failed["results"] if r["status"] != "passed"] == ["test_workbench_presentation_submission"], "Different original failure")
    check_logs(directory, failed)
    output = (directory / "test_workbench_presentation_submission.log").read_text(encoding="utf-8")
    mounts = [json.loads(line.split("ACTUAL_SUBMISSION_MOUNT ",1)[1]) for line in output.splitlines() if line.startswith("ACTUAL_SUBMISSION_MOUNT ")]
    require(mounts and mounts[-1]["elapsed_ms"] >= 90000 and mounts[-1]["process_frame"] == 1 and mounts[-1]["failed"] is False
      and mounts[-1]["draws"] == 1 and not mounts[-1]["worker_error"] and not mounts[-1]["frame_error"], "Failure differs from retained first-draw deadline")
    require(sha(args.inputs / "native/cybersand_native.windows.x86_64.dll") == NATIVE_SHA256, "Original native bytes differ")
    write(args.output, {"schema": "mainline-shard-retry-plan-v1", "source": SOURCE, "tree": TREE, "cases": cases,
      "shard_count": 34, "shard_index": 0, "execution_minutes": 280, "job_minutes": 360, "first_draw_failure": mounts[-1],
      "failure_report_sha256": sha(directory / "windows-execution.json"), "native_sha256": NATIVE_SHA256, "status": "prepared-not-executed"})
    print("Exact ten-case shard0 prepared;90000ms mount and original case budgets retained")

def result(args):
    original = json.loads((args.inputs / "failure/windows-execution.json").read_text())
    path = args.results / "windows-execution.json"
    report = json.loads(path.read_text())
    require(report.get("source_commit") == SOURCE and report.get("source_tree") == TREE and report.get("run_id") == os.environ["GITHUB_RUN_ID"]
      and report.get("run_attempt") == os.environ["GITHUB_RUN_ATTEMPT"] and report.get("completed") is True
      and report.get("status") == "passed" and report.get("source_drift") == [], "Retry did not complete on original source")
    require(report["assigned_cases"] == original["assigned_cases"] and report["case_plan"] == original["case_plan"]
      and report["tested_inputs"] == original["tested_inputs"] and report["godot_identity"] == original["godot_identity"], "Cases, source, runtime inputs or engine differ")
    require(report["shard_count"] == 34 and report["shard_index"] == 0 and report["executed_case_count"] == 10
      and [r["name"] for r in report["results"]] == [r["name"] for r in original["results"]]
      and all(r["status"] == "passed" for r in report["results"]), "Retry complete inventory did not pass")
    check_logs(args.results, report)
    output = (args.results / "test_workbench_presentation_submission.log").read_text(encoding="utf-8")
    rows = re.findall(r"(?m)^ACTUAL_SUBMISSION_RESULT (\{[^\n]+\})", output)
    require(len(rows) == 1 and json.loads(rows[0])["checks"] > 2 and json.loads(rows[0])["failures"] == [], "Presentation witness did not finish")
    write(args.output, {"schema": "mainline-shard-retry-result-v1", "application_source": SOURCE, "application_tree": TREE,
      "workflow_source": args.workflow_sha, "original_run": RUN, "original_failed_job": FAILED_JOB,
      "retry_run": os.environ["GITHUB_RUN_ID"], "retry_attempt": os.environ["GITHUB_RUN_ATTEMPT"],
      "status": "passed", "executed_cases": 10, "original_failure_retained": True, "original_attempt_relabelled": False,
      "native_sha256": NATIVE_SHA256, "results_sha256": sha(path),
      "scope": "Complete unchanged Windows shard0 supplemental retry; no original-run success or physical acceptance claim."})
    print("SOURCE_MATCHED_WINDOWS_SHARD0_RETRY passed10/10; original failure remains recorded")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("admit", "prepare", "result"))
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--workflow-sha", required=True)
    parser.add_argument("--inputs", type=Path, default=Path("build/original"))
    parser.add_argument("--results", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    {"admit": admit, "prepare": prepare, "result": result}[args.command](args)

if __name__ == "__main__":
    main()
