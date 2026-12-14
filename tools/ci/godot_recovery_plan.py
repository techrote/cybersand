#!/usr/bin/env python3
"""Identify bounded same-run Godot producer renewals without declaring coverage.

Read-only: never dispatches a job, modifies a receipt, substitutes sources or
turns a historical failure into a pass. Download authentication and original
platform reducers remain mandatory after any proposed renewal.
"""

import argparse
import hashlib
import json
from pathlib import Path
import re

import godot_attempt_custody as custody
import godot_coverage_contract as contracts
from performance_history import strict_json


CASE_STEPS = {
    "linux": "Run isolated regression shard with actual rendered-pixel tests",
    "windows": "Verify retained runtime and execute every applicable Windows case",
}
PRODUCERS = {"linux": ("linux build x86_64", "linux-runtime"),
             "windows": ("windows x86_64", "native-candidate-windows")}
PREFIXES = {"linux": "linux-godot-shard", "windows": "windows-godot-headless"}
RETRYABLE_SETUP_STEPS = {
    # Exact canonical checkout names observed in the preserved published run.
    # Download/install/harness steps also enforce substantive digests, ABI and
    # source contracts, so a failed step name alone cannot classify them as a
    # transient acquisition problem.
    "linux": frozenset({"Check out exact source"}),
    "windows": frozenset({"Check out exact tested source"}),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def latest_execution(jobs, name, run_id, attempt):
    rows = [job for job in jobs if job.get("name") == name]
    require(rows and len({job.get("run_attempt") for job in rows}) == len(rows),
            "Missing or ambiguous job: " + name)
    actual = custody.actual_jobs(rows, run_id, attempt)
    current = max(rows, key=lambda row: row["run_attempt"])
    latest = next(job for job in actual if custody.execution_key(job) == custody.execution_key(current))
    require(latest is actual[-1], "Contradictory job history: " + name)
    return latest


def successful_artifact(jobs, artifacts, name, prefix, run_id, attempt):
    row = custody.select_artifact(artifacts, custody.latest_job(jobs, name, run_id, attempt), prefix, run_id)
    require(re.fullmatch(r"sha256:[0-9a-f]{64}", str(row.get("artifact_digest", ""))),
            "Producer artifact lacks a provider digest: " + name)
    return row


def classify_failure(job, platform):
    """Only skipped execution after an observed checkout failure is retriable.

    A missing step, started child, timeout, unknown harness or test failure needs
    investigation. It is never guessed to be a transient setup failure.
    """
    steps = job.get("steps")
    if not isinstance(steps, list) or not all(isinstance(step, dict) for step in steps):
        return "case_or_harness_failure"
    matches = [index for index, step in enumerate(steps) if step.get("name") == CASE_STEPS[platform]]
    if len(matches) != 1:
        return "case_or_harness_failure"
    offset = matches[0]
    failed_setup = [step for step in steps[:offset] if step.get("conclusion") == "failure"]
    if (steps[offset].get("status") == "completed" and steps[offset].get("conclusion") == "skipped"
            and failed_setup and all(step.get("name") in RETRYABLE_SETUP_STEPS[platform]
                                     for step in failed_setup)):
        return "setup_failed_before_case_execution"
    return "case_or_harness_failure"


def recovery_plan(snapshot, execution_plan, *, repository, source, run_id, attempt, job_prefix=""):
    require(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository), "Invalid repository")
    require(re.fullmatch(r"[1-9][0-9]*", run_id) and type(attempt) is int and attempt > 0,
            "Invalid run or attempt identity")
    require(job_prefix in ("", "full-godot / "), "Unregistered job prefix")
    plans = contracts.inventory(execution_plan, expected_source=source)
    require(isinstance(snapshot, dict), "Invalid Actions inventory")
    run, jobs, artifacts = snapshot.get("run"), snapshot.get("jobs"), snapshot.get("artifacts")
    require(isinstance(run, dict) and str(run.get("id")) == run_id
            and type(run.get("run_attempt")) is int and run["run_attempt"] == attempt,
            "Foreign workflow run")
    require(isinstance(run.get("repository", {}), dict), "Invalid workflow repository identity")
    remote_repository = run.get("repository", {}).get("full_name")
    require(remote_repository == repository or (remote_repository is None
            and snapshot.get("api_root") == f"https://api.github.com/repos/{repository}"
            and run.get("html_url") == f"https://github.com/{repository}/actions/runs/{run_id}"),
            "Foreign workflow repository")
    api_source = run.get("head_sha")
    require(re.fullmatch(r"[0-9a-f]{40}", str(api_source)), "Missing API source")
    require(isinstance(jobs, list) and jobs and all(isinstance(job, dict) for job in jobs)
            and len({job.get("id") for job in jobs}) == len(jobs),
            "Incomplete or duplicate job inventory")
    require(isinstance(artifacts, list) and all(isinstance(row, dict) for row in artifacts)
            and len({row.get("id") for row in artifacts}) == len(artifacts),
            "Duplicate artifact inventory")
    require(all(job.get("head_sha") == api_source for job in jobs), "Mixed job source identities")
    custody.actual_jobs(jobs, run_id, attempt)
    for platform in contracts.PLATFORMS:
        identity = plans[platform]["plan"]["source"]
        require(str(identity.get("run_id")) == run_id
                and re.fullmatch(r"[1-9][0-9]*", str(identity.get("run_attempt", "")))
                and int(identity["run_attempt"]) <= attempt, "Execution plan run identity differs")
    result = {"schema": "godot-bounded-recovery-plan-v1", "status": "planned",
              "qualification_status": "not_evaluated", "read_only": True,
              "repository": repository, "run_id": run_id, "consumer_attempt": attempt,
              "source_sha": source, "api_head_sha": api_source,
              "workflow_status": run.get("status"), "workflow_conclusion": run.get("conclusion"),
              "plan_contract_sha256": contracts.canonical_digest(execution_plan),
              "retained_successful_producers": [], "renewals": [], "blocked": [], "pending": [],
              "original_failures": [{"job_id": job["id"], "name": job["name"],
                                     "attempt": job["run_attempt"], "conclusion": job.get("conclusion"),
                                     "started_at": job.get("started_at"), "completed_at": job.get("completed_at")}
                                    for job in jobs if job.get("conclusion") in ("failure", "timed_out", "cancelled")],
              "boundary": "Job/API metadata identifies renewal candidates only. It does not validate case results, "
                          "source equivalence, runtime bytes, logs or archive contents. Re-run the unchanged canonical "
                          "custody and platform coverage reducers after renewal; original failures remain evidence."}
    try:
        result["plan_producer"] = successful_artifact(jobs, artifacts, job_prefix + "complete execution budgets",
                                                     "godot-execution-plan", run_id, attempt)
        require(result["plan_producer"]["producer_attempt"] == str(execution_plan["linux"]["source"]["run_attempt"]),
                "Original plan producer attempt differs")
    except (ValueError, KeyError, TypeError) as error:
        result["status"] = "blocked"
        result["blocked"].append({"kind": "plan_producer_unavailable", "error": str(error)})
        return result
    for platform in contracts.PLATFORMS:
        plan = plans[platform]["plan"]
        expected = {job_prefix + f"{platform} regression shard {index}" for index in range(plan["shard_count"])}
        observed = {job["name"] for job in jobs if re.fullmatch(re.escape(job_prefix) + platform + r" regression shard \d+", job["name"])}
        require(observed == expected, "Observed job matrix differs from original plan: " + platform)
        producer_name, producer_prefix = PRODUCERS[platform]
        try:
            runtime = successful_artifact(jobs, artifacts, job_prefix + producer_name, producer_prefix, run_id, attempt)
        except (ValueError, KeyError, TypeError) as error:
            result["blocked"].append({"platform": platform, "kind": "runtime_producer_unavailable", "error": str(error)})
            continue
        result.setdefault("runtime_producers", {})[platform] = runtime
        for index in range(plan["shard_count"]):
            name = job_prefix + f"{platform} regression shard {index}"
            job = latest_execution(jobs, name, run_id, attempt)
            row = {"platform": platform, "shard_index": index, "job_id": job["id"],
                   "job_name": name, "producer_attempt": job["run_attempt"],
                   "cases": [case["name"] for case in plan["shards"][index]["cases"]],
                   "status": job.get("status"), "conclusion": job.get("conclusion")}
            if job.get("status") != "completed":
                result["pending"].append(row)
                continue
            if job.get("conclusion") == "success":
                artifact_name = f"{PREFIXES[platform]}-{index}-{run_id}-{job['run_attempt']}"
                matching = [artifact for artifact in artifacts if artifact.get("name") == artifact_name]
                if not matching or (len(matching) == 1 and matching[0].get("expired") is True):
                    row["reason"] = "successful_producer_artifact_unavailable"
                    result["renewals"].append(row)
                else:
                    artifact = successful_artifact(jobs, artifacts, name, f"{PREFIXES[platform]}-{index}", run_id, attempt)
                    result["retained_successful_producers"].append({**row, "artifact": artifact})
            elif job.get("conclusion") == "failure" and classify_failure(job, platform) == "setup_failed_before_case_execution":
                row["reason"] = "setup_failed_before_case_execution"
                result["renewals"].append(row)
            else:
                row["reason"] = "case_or_harness_failure_requires_investigation"
                result["blocked"].append(row)
    if result["blocked"]:
        result["status"] = "blocked"
    elif result["pending"]:
        result["status"] = "waiting"
    for row in result["renewals"]:
        row["command"] = f"gh run rerun {run_id} --job {row['job_id']} --repo {repository}"
    result["counts"] = {"reference_cases": sum(plan["plan"]["case_count"] for plan in plans.values()),
                        "reference_shards": sum(plan["plan"]["shard_count"] for plan in plans.values()),
                        "renewal_shards": len(result["renewals"]),
                        "renewal_cases": sum(len(row["cases"]) for row in result["renewals"]),
                        "retained_successful_producers": len(result["retained_successful_producers"]),
                        "blocked": len(result["blocked"]), "pending": len(result["pending"])}
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", type=Path, required=True, help="Complete captured Actions run/jobs/artifacts JSON")
    parser.add_argument("--execution-plan", type=Path, required=True, help="Original downloaded execution-plan.json")
    parser.add_argument("--plan-sha256", required=True, help="SHA-256 of the original extracted plan file")
    parser.add_argument("--source", required=True)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--run-id", required=True)
    parser.add_argument("--attempt", type=int, required=True)
    parser.add_argument("--job-prefix", choices=("", "full-godot / "), default="")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    result = {"schema": "godot-bounded-recovery-plan-v1", "status": "failed", "qualification_status": "not_evaluated"}
    try:
        raw_plan, raw_inventory = args.execution_plan.read_bytes(), args.inventory.read_bytes()
        require(re.fullmatch(r"[0-9a-f]{64}", args.plan_sha256)
                and hashlib.sha256(raw_plan).hexdigest() == args.plan_sha256, "Original plan file digest differs")
        result = recovery_plan(strict_json(raw_inventory), strict_json(raw_plan), repository=args.repository,
                               source=args.source, run_id=args.run_id, attempt=args.attempt, job_prefix=args.job_prefix)
        result["input_sha256"] = {"execution_plan": args.plan_sha256,
                                  "actions_inventory": hashlib.sha256(raw_inventory).hexdigest()}
    except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
        result["error"] = f"{type(error).__name__}: {error}"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({key: result.get(key) for key in ("status", "qualification_status", "counts", "error")}, sort_keys=True))
    return int(result["status"] not in ("planned", "waiting"))


if __name__ == "__main__":
    raise SystemExit(main())
