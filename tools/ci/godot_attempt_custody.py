#!/usr/bin/env python3
"""Resolve immutable Godot CI artifacts from actual job executions.

Retained jobs can be exposed with new job IDs and attempt numbers while
preserving their execution clocks. Never select by maximum artifact ID or
fall back from a newer failed/missing execution to an older success.
"""
import argparse
import json
import os
from pathlib import Path
import re


def require(condition, message):
    if not condition:
        raise ValueError(message)


def positive(value):
    return type(value) is int and value > 0


def inventory(client, repository, run_id, kind):
    require(bool(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)), "Invalid repository")
    require(bool(re.fullmatch(r"[1-9][0-9]*", run_id)), "Invalid run ID")
    require(kind in ("jobs", "artifacts"), "Invalid inventory kind")
    rows = []
    for page in range(1, 31):
        query = "filter=all&" if kind == "jobs" else ""
        payload = client.json(f"/repos/{repository}/actions/runs/{run_id}/{kind}?{query}per_page=100&page={page}")
        batch = payload.get(kind)
        require(isinstance(batch, list), f"Invalid {kind} inventory")
        rows.extend(batch)
        if len(batch) < 100:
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
            f"Missing or ambiguous job: {name}")
    # Resolve the latest represented record to its actual first execution,
    # rather than accidentally selecting an unrelated execution if a retained
    # record occurs after another attempt in the API response.
    actual = actual_jobs(rows, run_id, attempt)
    current = max(rows, key=lambda row: row["run_attempt"])
    latest = next(job for job in actual if execution_key(job) == execution_key(current))
    require(latest.get("status") == "completed" and latest.get("conclusion") == "success",
            f"Latest execution not successful: {name}")
    require(execution_key(latest)[0] == "execution", f"Missing execution clocks: {name}")
    # GitHub must never restore an older completed execution over a newer one.
    require(latest is actual[-1], f"Contradictory job history: {name}")
    return latest


def select_artifact(artifacts, job, prefix, run_id):
    name = f"{prefix}-{run_id}-{job['run_attempt']}"
    rows = [row for row in artifacts if row.get("name") == name]
    require(len(rows) == 1, f"Missing or ambiguous artifact: {name}")
    row = rows[0]
    workflow = row.get("workflow_run") or {}
    require(positive(row.get("id")) and row.get("expired") is False and
            positive(row.get("size_in_bytes")) and str(workflow.get("id")) == run_id and
            bool(job.get("head_sha")) and workflow.get("head_sha") == job["head_sha"],
            f"Unavailable or foreign artifact: {name}")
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
    require(observed == names, f"{platform}: job matrix differs from complete source-derived plan")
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

    custody = json.loads(custody_path.read_text(encoding="utf-8"))
    require(custody.get("schema") == "godot-artifact-custody-v1" and
            custody.get("source_sha") == source and custody.get("run_id") == run_id and
            custody.get("consumer_attempt") == attempt and custody.get("platform") == platform and
            custody.get("shard_count") == shard_count and
            set(custody.get("shards", {})) == {str(i) for i in range(shard_count)},
            "Coverage custody receipt identity mismatch")
    prefix = "linux-godot-shard" if platform == "linux" else "windows-godot-headless"
    for index, row in custody["shards"].items():
        producer = row.get("producer_attempt")
        require(isinstance(producer, str) and bool(re.fullmatch(r"[1-9][0-9]*", producer)) and
                int(producer) <= int(attempt) and positive(row.get("artifact_id")) and
                row.get("name") == f"{prefix}-{index}-{run_id}-{producer}",
                "Invalid selected shard identity")
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    require(set(plan) == {"linux", "windows"}, "Execution plan platform inventory mismatch")
    checkout = execution_telemetry.source_identity(execution_policy.ROOT)
    require(checkout["commit"] == source and checkout["tracked_delta_sha256"] is None,
            "Coverage checkout source differs")
    cases = runner.discover_cases()
    for name, value in plan.items():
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


def main():
    from performance_history import GitHub
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--shard-count", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--job-prefix", choices=("", "full-godot / "), default="")
    args = parser.parse_args()
    repository, run_id = os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_RUN_ID"]
    attempt, source = int(os.environ["GITHUB_RUN_ATTEMPT"]), os.environ["GITHUB_SHA"]
    client = GitHub(os.environ["GITHUB_TOKEN"])
    receipt = select_coverage(inventory(client, repository, run_id, "jobs"),
                              inventory(client, repository, run_id, "artifacts"),
                              platform=args.platform, run_id=run_id, attempt=attempt,
                              source=source, shard_count=args.shard_count, job_prefix=args.job_prefix)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
        output.write("shard_ids=" + ",".join(str(row["artifact_id"]) for row in receipt["shards"].values()) + "\n")
        output.write(f"runtime_id={receipt['runtime']['artifact_id']}\n")
        output.write(f"plan_id={receipt['plan']['artifact_id']}\n")
    print(f"Selected {len(receipt['shards'])} original {args.platform} shard artifacts for attempt {attempt}")


if __name__ == "__main__":
    main()
