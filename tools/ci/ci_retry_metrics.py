#!/usr/bin/env python3
"""Read-only cost accounting over complete Actions attempt history.

GitHub may represent retained jobs with new IDs/attempts and old execution
clocks. Sum actual executions once; preserve original failures after retries.
This report does not qualify source, runtimes, cases, packages or owner gates.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

from ci_json import read_json_pinned
from ci_run_metrics import elapsed, flatten_pages, peak_active, platform_group, stamp, step_seconds
from ci_run_metrics import summarize as summarize_attempt
from godot_attempt_custody import execution_key

INPUT_SCHEMA = "github-actions-attempt-history-v1"
SCHEMA = "github-actions-retry-cost-v1"
CONCLUSIONS = {"success", "failure", "cancelled", "timed_out", "action_required",
               "neutral", "stale", "startup_failure"}


def validate_history(history: dict) -> tuple[list[dict], list[str], dict]:
    if (not isinstance(history, dict) or history.get("schema") != INPUT_SCHEMA or
            not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", str(history.get("repository", "")))):
        raise ValueError("Invalid attempt history schema/repository")
    entries = history.get("attempts")
    if not isinstance(entries, list) or not 1 <= len(entries) <= 100:
        raise ValueError("History requires one to 100 consecutive attempts")
    required = history.get("required_jobs", [])
    if (not isinstance(required, list) or any(not isinstance(x, str) or not x for x in required)
            or len(set(required)) != len(required)):
        raise ValueError("Required job names must be unique nonempty strings")
    base = entries[0].get("run") if isinstance(entries[0], dict) else None
    if (not isinstance(base, dict) or type(base.get("id")) is not int or base["id"] < 1 or
            not re.fullmatch(r"[0-9a-f]{40}", str(base.get("head_sha", ""))) or
            stamp(base.get("created_at")) is None):
        raise ValueError("Incomplete run/source identity")
    return entries, required, base


def validate_attempt(entry: dict, number: int, base: dict, repository: str) -> tuple[dict, list[dict], dict]:
    if not isinstance(entry, dict) or not isinstance(entry.get("run"), dict):
        raise ValueError("Malformed attempt record")
    run = entry["run"]
    if (type(run.get("run_attempt")) is not int or run["run_attempt"] != number or
            run.get("status") != "completed" or run.get("conclusion") not in CONCLUSIONS or
            any(run.get(k) != base.get(k) for k in ("id", "head_sha", "event", "path", "head_branch"))):
        raise ValueError("Incomplete, changing or nonconsecutive run/source/attempt history")
    repository_info = run.get("repository") or {}
    if not isinstance(repository_info, dict) or repository_info.get("full_name", repository) != repository:
        raise ValueError("Foreign repository")
    # Even the original attempt endpoint can report created_at a second after
    # run_started_at. This makes the event origin uncertain, not the complete
    # per-job execution clocks. Preserve that observation in report().
    if stamp(run.get("created_at")) is None or stamp(run.get("run_started_at")) is None:
        raise ValueError("Missing or invalid attempt start clock")
    jobs = flatten_pages(entry.get("job_pages", []), "jobs")
    view = summarize_attempt(run, jobs, number)
    if not view["metrics_complete"] or len({j["name"] for j in jobs}) != len(jobs):
        raise ValueError("Missing execution clocks or ambiguous job names")
    return run, jobs, view


def summarize(history: dict) -> dict:
    entries, required, base = validate_history(history)
    canonical, clock_keys, ids, latest = {}, {}, {}, {}
    attempts, originals = [], []
    final_jobs = []
    for number, entry in enumerate(entries, 1):
        run, jobs, view = validate_attempt(entry, number, base, history["repository"])
        new, retained = [], []
        for job in jobs:
            if job.get("conclusion") == "skipped":
                continue
            if (type(job.get("id")) is not int or job["id"] < 1 or
                    not isinstance(job.get("runner_name"), str) or not job["runner_name"] or
                    job.get("conclusion") not in CONCLUSIONS):
                raise ValueError("Incomplete execution producer identity")
            key = execution_key(job)
            clock = (job["name"], job["started_at"], job["completed_at"])
            if clock in clock_keys and clock_keys[clock] != key:
                raise ValueError("Contradictory retained execution identity")
            clock_keys[clock] = key
            if job["id"] in ids and ids[job["id"]] != key:
                raise ValueError("Job ID reused for contradictory executions")
            ids[job["id"]] = key
            if key in canonical:
                original, record = canonical[key]
                # Retention rewrites IDs, attempts, creation clocks and runner
                # group IDs, but cannot rewrite actual completed step results.
                if original.get("steps") != job.get("steps") or original.get("labels") != job.get("labels"):
                    raise ValueError("Contradictory retained step/runner metadata")
                if latest[job["name"]] != key:
                    raise ValueError("Older execution restored over a newer result")
                record["represented_in_attempts"].append(number)
                retained.append(record)
            else:
                if stamp(job["started_at"]) < stamp(run["run_started_at"]):
                    raise ValueError("Unresolved retained execution predates its claimed producer attempt")
                record = {"producer_job_id": job["id"], "producer_attempt": number,
                          "name": job["name"], "group": platform_group(job["name"]),
                          "conclusion": job["conclusion"], "started_at": job["started_at"],
                          "completed_at": job["completed_at"],
                          "execution_seconds": elapsed(job["started_at"], job["completed_at"]),
                          "represented_in_attempts": [number]}
                canonical[key] = (job, record)
                latest[job["name"]] = key
                originals.append((job, record))
                new.append(record)
        attempts.append({"attempt": number, "original_conclusion": run["conclusion"],
                         "api_attempt_created_at": run["created_at"],
                         "api_creation_to_start_seconds": elapsed(run["created_at"], run["run_started_at"]),
                         "run_started_at": run["run_started_at"], "represented_jobs": len(jobs),
                         "new_executions": len(new), "retained_executions": len(retained),
                         "skipped_records": sum(j.get("conclusion") == "skipped" for j in jobs),
                         "represented_runner_seconds": view["total_runner_execution_seconds"],
                         "new_runner_seconds": round(sum(r["execution_seconds"] for r in new), 3),
                         "retained_runner_seconds": round(sum(r["execution_seconds"] for r in retained), 3)})
        attempts[-1]["step_clock_limitations"] = view["step_clock_limitations"]
        final_jobs = jobs
    return report(history, base, required, final_jobs, attempts, originals)


def report(history, base, required, final_jobs, attempts, originals):
    original_jobs = [job for job, _ in originals]
    records = [record for _, record in originals]
    requirements = []
    for name in required:
        matches = [job for job in final_jobs if job["name"] == name]
        job = matches[0] if len(matches) == 1 else None
        requirements.append({"name": name, "conclusion": job.get("conclusion") if job else "missing",
                             "completed_at": job.get("completed_at") if job else None})
    reported_success = (bool(required) and attempts[-1]["original_conclusion"] == "success" and
                        all(row["conclusion"] == "success" for row in requirements))
    failed_steps = [(job, step) for job in original_jobs
        if job["conclusion"] not in {"success", "neutral"} for step in job.get("steps", [])
        if step.get("conclusion") in {"failure", "timed_out", "cancelled"}]
    failure_clocks_complete = all(step_seconds(job, step) is not None for job, step in failed_steps)
    failed_clocks = [step["completed_at"] for job, step in failed_steps
                     if step_seconds(job, step) is not None]
    first_failure = min(failed_clocks, key=stamp, default=None)
    last = max((row["completed_at"] for row in records), key=stamp, default=None)
    total = round(sum(row["execution_seconds"] for row in records), 3)
    event_clock_known = elapsed(base["created_at"], base["run_started_at"]) is not None
    clock_limitations = [{"code": "api-attempt-creation-after-start", "attempt": row["attempt"],
                          "created_at": row["api_attempt_created_at"], "run_started_at": row["run_started_at"]}
                         for row in attempts if row["api_creation_to_start_seconds"] is None]
    clock_limitations.extend({**item, "attempt": row["attempt"]}
                             for row in attempts for item in row["step_clock_limitations"])
    return {"schema": SCHEMA, "repository": history["repository"], "run_id": base["id"],
            "api_head_sha": base["head_sha"], "created_at": base["created_at"],
            "event_clock_status": "consistent-api-observation" if event_clock_known else "unavailable-api-origin-after-start",
            "clock_limitations": clock_limitations,
            "selected_attempt": len(attempts), "attempts": attempts,
            "actual_executions": len(records), "actual_runner_seconds": total,
            "actual_runner_minutes": round(total / 60, 6),
            "duplicated_representation_seconds": round(sum(row["retained_runner_seconds"] for row in attempts), 3),
            "actual_peak_active_jobs": peak_active(original_jobs),
            "event_to_last_observed_completion_seconds": elapsed(base["created_at"], last) if event_clock_known else None,
            "failed_step_clock_status": ("unavailable-invalid-step-envelope" if not failure_clocks_complete else
                                         "consistent-api-observation" if failed_steps else "no-failed-step-observed"),
            "event_to_first_failed_step_seconds": elapsed(base["created_at"], first_failure) if event_clock_known and failure_clocks_complete else None,
            "required_jobs": requirements,
            "required_metadata_status": "reported-success" if reported_success else "incomplete-or-blocked",
            "event_to_required_metadata_seconds": elapsed(base["created_at"], max((row["completed_at"] for row in requirements), key=stamp)) if reported_success and event_clock_known else None,
            "original_non_success_executions": [row for row in records if row["conclusion"] != "success"],
            "executions": records,
            "qualification": "not-established-by-metadata",
            "limitations": ["Unweighted runner time from one-second API clocks is not billed minutes or money.",
                "Complete attempt history is mandatory; retention uses accepted #845 execution identity.",
                "An API event origin after the original attempt start leaves event intervals unavailable; complete per-job execution costs remain countable.",
                "API trigger SHA is not proof of checked-out source/tree, runtime identity, case coverage or human acceptance.",
                "First failed step is an observation, not a source/infrastructure failure classification.",
                "Required job names are caller-registered metadata requirements, not inferred programme acceptance."]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--history", type=Path, required=True,
                        help="complete original attempt metadata and paginated jobs, starting with attempt 1")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        history, digest = read_json_pinned(args.history)
        result = summarize(history)
        result["input_sha256"] = digest
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
        print(json.dumps({key: result[key] for key in ("run_id", "selected_attempt", "actual_executions",
            "actual_runner_seconds", "duplicated_representation_seconds", "qualification")}, sort_keys=True))
        return 0
    except (ValueError, TypeError, KeyError, OSError) as error:
        print(json.dumps({"status": "refused", "error": str(error)}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
