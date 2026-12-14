#!/usr/bin/env python3
"""Resolve immutable Godot CI artifacts from actual job executions.

Retained jobs can be exposed with new job IDs and attempt numbers while
preserving their execution clocks. Never select by maximum artifact ID or
fall back from a newer failed/missing execution to an older success.
"""
import argparse
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.error

from performance_history import error_name, strict_json


class CustodyError(ValueError):
    def __init__(self, message, failure_class, custody_failure=None):
        super().__init__(message)
        self.failure_class = failure_class
        self.custody_failure = custody_failure


def require(condition, message, failure_class="invalid_evidence"):
    if not condition:
        raise CustodyError(message, failure_class)


def write_receipt(path, value):
    """Replace a derived receipt atomically; original input artifacts stay read-only."""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=path.name + ".", suffix=".tmp", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as output:
            output.write(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n")
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def failure_details(error, stage):
    """Classify only what the reducer observed, never a guessed application cause."""
    network = isinstance(error, (urllib.error.URLError, http.client.HTTPException, ConnectionError))
    if isinstance(error, CustodyError):
        failure_class = error.failure_class
    elif network:
        failure_class = "artifact_retrieval_failure"
    elif isinstance(error, FileNotFoundError):
        failure_class = "missing_evidence"
    elif isinstance(error, (TimeoutError, subprocess.TimeoutExpired)):
        failure_class = "watchdog_expired"
    else:
        failure_class = {"source_admission": "source_admission_failure",
                         "coverage_verification": "coverage_verification_failure"}.get(stage, "invalid_evidence")
    return {"stage": stage, "failure_class": failure_class,
            "error": error_name(error) if network else f"{type(error).__name__}: {error}",
            **({"custody_failure": error.custody_failure} if isinstance(error, CustodyError)
               and error.custody_failure is not None else {})}


def positive(value):
    return type(value) is int and value > 0


def inventory(client, repository, run_id, kind):
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(bool(re.fullmatch(r"[1-9][0-9]*", run_id)), "Invalid run ID")
    require(kind in ("jobs", "artifacts"), "Invalid inventory kind")
    rows = []
    # Large job pages can repeatedly return HTTP 502 for a rerun's retained
    # execution history. Keep every attempt and the original <3000-row bound;
    # smaller pages share the client's existing absolute deadline and retries.
    page_size = 30 if kind == "jobs" else 100
    for page in range(1, 3000 // page_size + 1):
        query = "filter=all&" if kind == "jobs" else ""
        payload = client.json(f"/repos/{repository}/actions/runs/{run_id}/{kind}?{query}per_page={page_size}&page={page}")
        batch = payload.get(kind)
        require(isinstance(batch, list), f"Invalid {kind} inventory")
        rows.extend(batch)
        if len(batch) < page_size:
            require(len(rows) == payload.get("total_count"), f"Incomplete or changing {kind} inventory")
            require(len({row["id"] for row in rows}) == len(rows), f"Duplicate {kind} IDs")
            return rows
    raise ValueError(f"{kind} inventory exceeds collection bound")


def execution_key(job):
    start, end = job.get("started_at"), job.get("completed_at")
    if (job.get("status") != "completed" or not isinstance(start, str) or
            not isinstance(end, str) or not start or not end):
        return ("job-id", job["id"])
    return ("execution", job["name"], start, end, job.get("conclusion"),
            job.get("runner_name"), job.get("head_sha"))


def actual_jobs(jobs, run_id, attempt):
    require(positive(attempt), "Invalid current attempt")
    seen = set()
    result = []
    for job in sorted(jobs, key=lambda row: row["run_attempt"]):
        require(str(job.get("run_id")) == run_id and positive(job.get("run_attempt")) and
                job["run_attempt"] <= attempt and positive(job.get("id")), "Foreign job identity")
        key = execution_key(job)
        if key not in seen:
            seen.add(key)
            result.append(job)
    return result


def latest_job(jobs, name, run_id, attempt):
    rows = [job for job in jobs if job.get("name") == name]
    require(rows and len({job.get("run_attempt") for job in rows}) == len(rows),
            f"Missing or ambiguous job: {name}", "incomplete_qualification")
    # Resolve the latest represented record to its actual first execution,
    # rather than accidentally selecting an unrelated execution if a retained
    # record occurs after another attempt in the API response.
    actual = actual_jobs(rows, run_id, attempt)
    current = max(rows, key=lambda row: row["run_attempt"])
    latest = next(job for job in actual if execution_key(job) == execution_key(current))
    require(latest.get("status") == "completed" and latest.get("conclusion") == "success",
            f"Latest execution not successful: {name} (status={latest.get('status')}, "
            f"conclusion={latest.get('conclusion')})", "producer_execution_not_successful")
    require(execution_key(latest)[0] == "execution", f"Missing execution clocks: {name}")
    # GitHub must never restore an older completed execution over a newer one.
    require(latest is actual[-1], f"Contradictory job history: {name}")
    return latest


def select_artifact(artifacts, job, prefix, run_id):
    name = f"{prefix}-{run_id}-{job['run_attempt']}"
    rows = [row for row in artifacts if row.get("name") == name]
    require(len(rows) == 1, f"Missing or ambiguous artifact: {name}", "artifact_retrieval_failure")
    row = rows[0]
    workflow = row.get("workflow_run") or {}
    require(positive(row.get("id")) and row.get("expired") is False and
            positive(row.get("size_in_bytes")) and str(workflow.get("id")) == run_id and
            bool(job.get("head_sha")) and workflow.get("head_sha") == job["head_sha"],
            f"Unavailable or foreign artifact: {name}", "artifact_identity_mismatch")
    return {"name": name, "artifact_id": row["id"], "producer_attempt": str(job["run_attempt"]),
            "job_id": job["id"], "job_name": job["name"],
            "started_at": job["started_at"], "completed_at": job["completed_at"],
            "api_head_sha": job["head_sha"], "artifact_digest": row.get("digest")}


def select_coverage(jobs, artifacts, *, platform, run_id, attempt, source, shard_count, job_prefix=""):
    require(platform in ("linux", "windows") and type(shard_count) is int and 1 <= shard_count <= 256,
            "Invalid coverage platform or shard count")
    require(bool(re.fullmatch(r"[0-9a-f]{40}", source)), "Invalid checkout source")
    require(bool(re.fullmatch(r"[1-9][0-9]*", run_id)), "Invalid run ID")
    require(job_prefix in ("", "full-godot / "), "Unregistered reusable-workflow job prefix")

    def select(job_name, prefix):
        return select_artifact(artifacts, latest_job(jobs, job_prefix + job_name, run_id, attempt), prefix, run_id)

    # API head_sha can denote the PR head, not the checked-out merge commit.
    # The exact checkout is independently verified in every payload.
    prefix = "linux-godot-shard" if platform == "linux" else "windows-godot-headless"
    names = {f"{job_prefix}{platform} regression shard {index}" for index in range(shard_count)}
    observed = {job["name"] for job in jobs if re.fullmatch(re.escape(job_prefix) + fr"{platform} regression shard \d+", job["name"])}
    require(observed == names, f"{platform}: job matrix differs from complete source-derived plan",
            "incomplete_qualification")
    runtime = select("linux build x86_64" if platform == "linux" else "windows x86_64",
                     "linux-runtime" if platform == "linux" else "native-candidate-windows")
    plan = select("complete execution budgets", "godot-execution-plan")
    shards = {str(index): select(f"{platform} regression shard {index}", f"{prefix}-{index}")
              for index in range(shard_count)}
    selected = [runtime, plan, *shards.values()]
    require(len({row["artifact_id"] for row in selected}) == len(selected), "Artifact ID aliases")
    require(len({row["api_head_sha"] for row in selected}) == 1, "Mixed API source identity")
    return {"schema": "godot-artifact-custody-v1", "source_sha": source, "run_id": run_id,
            "consumer_attempt": str(attempt), "platform": platform, "shard_count": shard_count,
            "runtime": runtime, "plan": plan, "shards": shards, "job_prefix": job_prefix}


def shard_attempt(custody, path, root, index, attempt):
    if custody is None:
        return attempt  # Preserve strict single-attempt contract for historical callers.
    row = custody["shards"][str(index)]
    require(path.relative_to(root).parts[0] == row["name"], "Shard report is outside its selected artifact")
    return row["producer_attempt"]


def verify_plan(custody_path, plan_path, *, platform, source, run_id, attempt, shard_count):
    import godot_job_plan
    import run_godot_regressions as runner
    import execution_telemetry
    import execution_policy

    require(platform in ("linux", "windows") and type(shard_count) is int and 1 <= shard_count <= 256 and
            isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source) is not None and
            all(isinstance(value, str) and re.fullmatch(r"[1-9][0-9]*", value) is not None
                for value in (run_id, attempt)), "Invalid coverage custody request identity")
    raw = custody_path.read_bytes()
    custody = strict_json(raw)
    require(isinstance(custody, dict) and custody.get("schema") == "godot-artifact-custody-v1" and
            custody.get("source_sha") == source and custody.get("run_id") == run_id and
            custody.get("consumer_attempt") == attempt and custody.get("platform") == platform and
            type(custody.get("shard_count")) is int and custody["shard_count"] == shard_count,
            "Coverage custody receipt identity mismatch")
    if custody.get("status") == "failed":
        require(custody.get("stage") in ("source_admission", "artifact_inventory", "artifact_selection", "consumer_outputs") and
                isinstance(custody.get("failure_class"), str) and
                re.fullmatch(r"[a-z][a-z0-9_]{0,79}", custody["failure_class"]) is not None and
                isinstance(custody.get("error"), str) and bool(custody["error"].strip()) and len(custody["error"]) <= 8192,
                "Coverage custody receipt identity mismatch: malformed failure details")
        # This records a matched upstream refusal, not an independently inferred
        # application cause. Hash and parse the same original receipt bytes.
        failure = {key: custody[key] for key in ("schema", "status", "source_sha", "run_id",
                   "consumer_attempt", "platform", "shard_count", "stage", "failure_class", "error")}
        failure["receipt_sha256"] = hashlib.sha256(raw).hexdigest()
        raise CustodyError("Artifact custody resolver failed before coverage: " + custody["error"],
                           "upstream_custody_failure", failure)
    require(custody.get("status", "resolved") == "resolved" and
            set(custody.get("shards", {})) == {str(i) for i in range(shard_count)},
            "Coverage custody receipt identity mismatch")
    prefix = "linux-godot-shard" if platform == "linux" else "windows-godot-headless"
    for index, row in custody["shards"].items():
        require(isinstance(row, dict), "Invalid selected shard identity")
        producer = row.get("producer_attempt")
        require(isinstance(producer, str) and bool(re.fullmatch(r"[1-9][0-9]*", producer)) and
                int(producer) <= int(attempt) and positive(row.get("artifact_id")) and
                row.get("name") == f"{prefix}-{index}-{run_id}-{producer}",
                "Invalid selected shard identity")
    plan = strict_json(plan_path.read_text(encoding="utf-8"))
    require(isinstance(plan, dict) and set(plan) == {"linux", "windows"},
            "Execution plan platform inventory mismatch")
    checkout = execution_telemetry.source_identity(execution_policy.ROOT)
    require(checkout["commit"] == source and checkout["tracked_delta_sha256"] is None,
            "Coverage checkout source differs")
    cases = runner.discover_cases()
    for name, value in plan.items():
        require(isinstance(value, dict), "Invalid execution plan platform")
        identity = value.get("source", {})
        require(identity.get("commit") == source and identity.get("tree") == checkout["tree"] and
                identity.get("tracked_delta_sha256") is None and identity.get("run_id") == run_id and
                identity.get("run_attempt") == custody["plan"]["producer_attempt"],
                "Execution plan source/run/producer attempt mismatch")
        derived = godot_job_plan.plan([case for case in cases if name == "linux" or
                   runner.architecture_context.windows_applicable(case)], platform=name)
        require({k: v for k, v in value.items() if k != "source"} ==
                {k: v for k, v in derived.items() if k != "source"},
                "Execution plan differs from independently derived source plan")
    require(plan[platform]["shard_count"] == shard_count, "Execution plan shard count differs")
    return custody


def main(argv=None):
    from performance_history import GitHub
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--shard-count", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--job-prefix", choices=("", "full-godot / "), default="")
    args = parser.parse_args(argv)
    receipt = {"schema": "godot-artifact-custody-v1", "status": "incomplete",
               "source_sha": os.environ.get("GITHUB_SHA"), "run_id": os.environ.get("GITHUB_RUN_ID"),
               "consumer_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "platform": args.platform,
               "shard_count": args.shard_count, "job_prefix": args.job_prefix,
               "stage": "source_admission"}
    write_receipt(args.output, receipt)
    client = None
    stage = "source_admission"
    try:
        repository, run_id = os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_RUN_ID"]
        attempt, source = int(os.environ["GITHUB_RUN_ATTEMPT"]), os.environ["GITHUB_SHA"]
        shard_count = int(args.shard_count)
        require(positive(attempt) and 1 <= shard_count <= 256 and
                bool(re.fullmatch(r"[0-9a-f]{40}", source)), "Invalid custody request identity")
        receipt["shard_count"] = shard_count
        client = GitHub(os.environ["GITHUB_TOKEN"])
        stage = "artifact_inventory"
        receipt["stage"] = stage
        write_receipt(args.output, receipt)
        jobs = inventory(client, repository, run_id, "jobs")
        artifacts = inventory(client, repository, run_id, "artifacts")
        stage = "artifact_selection"
        receipt["stage"] = stage
        write_receipt(args.output, receipt)
        selected = select_coverage(jobs, artifacts, platform=args.platform, run_id=run_id,
                                   attempt=attempt, source=source, shard_count=shard_count, job_prefix=args.job_prefix)
        stage = "consumer_outputs"
        receipt["stage"] = stage
        write_receipt(args.output, receipt)
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
            output.write("shard_ids=" + ",".join(str(row["artifact_id"]) for row in selected["shards"].values()) +
                         f"\nruntime_id={selected['runtime']['artifact_id']}\nplan_id={selected['plan']['artifact_id']}\n")
        receipt = {**selected, "status": "resolved", "read_retries": client.read_retries}
        write_receipt(args.output, receipt)
        print(f"Selected {len(receipt['shards'])} original {args.platform} shard artifacts for attempt {attempt}")
        return 0
    except (OSError, ValueError, KeyError, TypeError, http.client.HTTPException) as error:
        receipt.update(status="failed", **failure_details(error, stage))
        if client is not None:
            receipt["read_retries"] = client.read_retries
        write_receipt(args.output, receipt)
        print("GODOT_ARTIFACT_CUSTODY FAIL: " + receipt["error"])
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
