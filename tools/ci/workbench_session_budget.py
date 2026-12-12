#!/usr/bin/env python3
"""Bind session admission to the current hosted job's remaining parent time.

The API observation is collected in a separate credential-scoped workflow step.
The runner reuses godot_scheduling.ExecutionBudget; child watchdogs are unchanged.
A missing, stale, ambiguous or incompatible observation refuses application work.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
import hashlib
import json
import math
import os
from pathlib import Path
import re
import time
import urllib.request

import execution_policy
import godot_scheduling as scheduling

SCHEMA = "workbench-session-parent-budget-v1"
MAX_API_BYTES = 2 * 1024 * 1024
MAX_RECEIPT_BYTES = 64 * 1024
CLOCK_MARGIN_SECONDS = 1.0


def canonical_parent_minutes() -> int:
    value = execution_policy.identity()["watchdogs"]["hosted_job_minutes"]
    minutes = math.ceil(value)
    if not 1 <= minutes <= 360:
        raise ValueError("Canonical hosted parent must fit the six-hour service limit")
    return minutes


def context(environment: dict | None = None) -> dict:
    environment = os.environ if environment is None else environment
    if environment.get("GITHUB_ACTIONS") != "true":
        raise ValueError("A hosted parent observation requires GitHub Actions context")
    repository = environment.get("GITHUB_REPOSITORY", "")
    source = environment.get("GITHUB_SHA", "")
    runner = environment.get("RUNNER_NAME", "")
    job_key = environment.get("GITHUB_JOB", "")
    if (not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)
            or not re.fullmatch(r"[0-9a-f]{40}", source)
            or not runner or not job_key):
        raise ValueError("Incomplete current repository, source, job or runner identity")
    numbers = {}
    for key in ("GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT"):
        text = environment.get(key, "")
        if not re.fullmatch(r"[1-9][0-9]*", text):
            raise ValueError("Invalid current run/attempt identity")
        numbers[key] = int(text)
    return {"repository": repository, "run_id": numbers["GITHUB_RUN_ID"],
            "run_attempt": numbers["GITHUB_RUN_ATTEMPT"], "source_commit": source,
            "job_key": job_key, "runner_name_sha256": hashlib.sha256(runner.encode()).hexdigest()}


def utc(value: str) -> datetime:
    if not isinstance(value, str):
        raise ValueError("Missing UTC parent timestamp")
    try:
        result = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError as error:
        raise ValueError("Invalid UTC parent timestamp") from error
    if result.tzinfo is None or result.utcoffset().total_seconds() != 0:
        raise ValueError("Parent timestamp must be UTC")
    return result


def finite_nonnegative(value) -> bool:
    return type(value) in (int, float) and math.isfinite(value) and value >= 0


def observation(payload: dict, server_date: str, monotonic_before: float,
                parent_minutes: int, *, environment: dict | None = None,
                response_sha256: str) -> dict:
    environment = os.environ if environment is None else environment
    current = context(environment)
    if type(parent_minutes) is not int or parent_minutes != canonical_parent_minutes():
        raise ValueError("Declared job timeout differs from the canonical hosted parent")
    if not finite_nonnegative(monotonic_before):
        raise ValueError("Invalid monotonic parent observation")
    jobs = payload.get("jobs") if isinstance(payload, dict) else None
    if (not isinstance(jobs, list) or type(payload.get("total_count")) is not int
            or payload["total_count"] != len(jobs) or len(jobs) > 100):
        raise ValueError("Current-attempt job inventory is incomplete")
    matches = [job for job in jobs if isinstance(job, dict)
               and job.get("status") == "in_progress"
               and job.get("runner_name") == environment["RUNNER_NAME"]]
    if len(matches) != 1:
        raise ValueError("Current running job is missing or ambiguous")
    job = matches[0]
    if (job.get("run_id") != current["run_id"]
            or job.get("run_attempt") != current["run_attempt"]
            or job.get("head_sha") != current["source_commit"]
            or type(job.get("id")) is not int or job["id"] <= 0):
        raise ValueError("Current job does not match this source and attempt")
    try:
        server = parsedate_to_datetime(server_date)
    except (TypeError, ValueError) as error:
        raise ValueError("Missing authenticated API Date") from error
    if server is None or server.tzinfo is None:
        raise ValueError("Missing authenticated API Date")
    started = utc(job.get("started_at"))
    server = server.astimezone(timezone.utc)
    elapsed = (server - started).total_seconds()
    if elapsed < 0 or elapsed + CLOCK_MARGIN_SECONDS >= parent_minutes * 60:
        raise ValueError("Parent job clock is inconsistent or already exhausted")
    if not isinstance(response_sha256, str) or not re.fullmatch(r"[0-9a-f]{64}", response_sha256):
        raise ValueError("Missing original API response identity")
    policy = execution_policy.identity()
    return {"schema": SCHEMA, "context": current,
            "job": {"id": job["id"], "name": job.get("name"), "started_at": job["started_at"]},
            "observation": {"server_utc": server.isoformat(), "server_date_header": server_date,
                            "monotonic_before_request": monotonic_before,
                            "response_sha256": response_sha256},
            "parent_minutes": parent_minutes, "clock_margin_seconds": CLOCK_MARGIN_SECONDS,
            "policy": {"sha256": policy["sha256"], "scale": policy["scale"]}}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, new_url):
        return None


def collect(parent_minutes: int) -> tuple[dict, bytes]:
    current = context()
    token = os.environ.get("GITHUB_TOKEN", "")
    if not token:
        raise ValueError("The parent observation step requires its read-only Actions token")
    endpoint = (f"https://api.github.com/repos/{current['repository']}/actions/runs/"
                f"{current['run_id']}/attempts/{current['run_attempt']}/jobs?per_page=100")
    request = urllib.request.Request(endpoint, headers={
        "Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28", "Cache-Control": "no-cache",
        "User-Agent": "cybersand-workbench-session-parent-budget"})
    started = time.monotonic()
    with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
        body = response.read(MAX_API_BYTES + 1)
        server_date = response.headers.get("Date")
    if len(body) > MAX_API_BYTES:
        raise ValueError("Current-attempt job inventory exceeds its bounded receipt")
    document = observation(json.loads(body), server_date, started, parent_minutes,
                           response_sha256=hashlib.sha256(body).hexdigest())
    return document, body


def from_observation(document: dict, *, environment: dict | None = None) -> scheduling.ExecutionBudget:
    current = context(environment)
    if not isinstance(document, dict) or document.get("schema") != SCHEMA:
        raise ValueError("Unsupported parent-budget receipt")
    if document.get("context") != current:
        raise ValueError("Parent-budget receipt belongs to another source, attempt, job or runner")
    policy = execution_policy.identity()
    if (document.get("policy") != {"sha256": policy["sha256"], "scale": policy["scale"]}
            or type(document.get("parent_minutes")) is not int
            or document["parent_minutes"] != canonical_parent_minutes()
            or document.get("clock_margin_seconds") != CLOCK_MARGIN_SECONDS):
        raise ValueError("Parent-budget policy or job allowance changed")
    observed, job = document.get("observation"), document.get("job")
    if not isinstance(observed, dict) or not isinstance(job, dict):
        raise ValueError("Incomplete parent-budget observation")
    anchor = observed.get("monotonic_before_request")
    now = time.monotonic()
    if not finite_nonnegative(anchor) or now < anchor:
        raise ValueError("Parent-budget receipt cannot share this monotonic clock")
    if (type(job.get("id")) is not int or job["id"] <= 0
            or not re.fullmatch(r"[0-9a-f]{64}", str(observed.get("response_sha256", "")))):
        raise ValueError("Incomplete original parent job identity")
    elapsed = (utc(observed.get("server_utc")) - utc(job.get("started_at"))).total_seconds()
    seconds = document["parent_minutes"] * 60 - elapsed - CLOCK_MARGIN_SECONDS
    if elapsed < 0 or seconds <= 0:
        raise ValueError("Parent job clock is inconsistent or already exhausted")
    # Capture before the network request, not after it. API/network and inter-step
    # time therefore consume the allowance; loading the receipt cannot restart it.
    seconds = min(seconds, scheduling.execution_seconds(hosted=True))
    budget = scheduling.ExecutionBudget(seconds, started=anchor)
    if budget.remaining() <= 0:
        raise ValueError("Parent job allowance expired before the session runner")
    return budget


def load_budget(path: Path | None) -> tuple[scheduling.ExecutionBudget, dict]:
    if path is None:
        if os.environ.get("GITHUB_ACTIONS") == "true":
            raise ValueError("Hosted session execution requires --parent-budget")
        budget = scheduling.ExecutionBudget()
        return budget, {"scope": "local-policy-envelope", "hosted_job_deadline_claimed": False}
    with path.open("rb") as stream:
        raw = stream.read(MAX_RECEIPT_BYTES + 1)
    if len(raw) > MAX_RECEIPT_BYTES:
        raise ValueError("Parent-budget receipt exceeds its bound")
    document = json.loads(raw)
    budget = from_observation(document)
    api_path = path.with_suffix(".api-response.json")
    with api_path.open("rb") as stream:
        api_bytes = stream.read(MAX_API_BYTES + 1)
    if len(api_bytes) > MAX_API_BYTES:
        raise ValueError("Original parent API response exceeds its bound")
    api_hash = hashlib.sha256(api_bytes).hexdigest()
    if api_hash != document["observation"]["response_sha256"]:
        raise ValueError("Original parent API response does not match its receipt")
    replayed = observation(json.loads(api_bytes), document["observation"].get("server_date_header"),
                           document["observation"]["monotonic_before_request"],
                           document["parent_minutes"], response_sha256=api_hash)
    if replayed != document:
        raise ValueError("Original API job observation and parent receipt contradict each other")
    return budget, {"scope": "current-hosted-job", "receipt_sha256": hashlib.sha256(raw).hexdigest(),
                    "api_response": {"file": api_path.name, "sha256": api_hash}, "receipt": document}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--parent-minutes", required=True, type=int)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    try:
        api_path = args.output.with_suffix(".api-response.json")
        if args.output.exists() or api_path.exists():
            raise ValueError("Retain the previous parent observation; choose a fresh output path")
        document, api_bytes = collect(args.parent_minutes)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        with api_path.open("xb") as stream:
            stream.write(api_bytes)
        with args.output.open("x", encoding="utf-8", newline="\n") as stream:
            json.dump(document, stream, indent=2, sort_keys=True)
            stream.write("\n")
        print(json.dumps({"parent_budget": str(args.output), "api_response": str(api_path),
                          "job_id": document["job"]["id"],
                          "parent_minutes": document["parent_minutes"]}))
        return 0
    except (OSError, ValueError) as error:
        parser.error(str(error))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
