#!/usr/bin/env python3
"""Offline advisory scheduling models; never dispatch workflows or grant qualification.

Measured job durations and build/plan completion times stay fixed. Only the two
GDExtension regression matrices are rescheduled. Shared slots and other demand
are explicit assumptions; provider delay and changed machine performance are
not predicted. Original failed attempts remain failures.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import heapq
import json
import math
from pathlib import Path
import re
import statistics

import ci_run_metrics as metrics
import performance_history

SCHEMA = "ci-regression-schedule-model-v1"
PLATFORMS = ("linux", "windows")
BUILDS = {"linux": "linux build x86_64", "windows": "windows x86_64"}
REDUCERS = {"linux": "linux x86_64", "windows": "windows sharded execution coverage"}


def integer(value, name):
    if isinstance(value, str) and re.fullmatch(r"[1-9][0-9]*", value):
        value = int(value)
    if type(value) is not int or value <= 0:
        raise ValueError(f"{name} must be a positive integer")
    return value


def seconds(value, name, *, zero=False):
    if (type(value) not in (int, float) or not math.isfinite(value)
            or value < 0 or (not zero and value == 0)):
        raise ValueError(f"{name} must be finite and {'nonnegative' if zero else 'positive'}")
    return float(value)


def identity(value):
    if not isinstance(value, dict):
        raise ValueError("Missing source identity")
    for key in ("commit", "tree"):
        if not isinstance(value.get(key), str) or not re.fullmatch(r"[0-9a-f]{40}", value[key]):
            raise ValueError(f"Invalid source {key}")
    return {"commit": value["commit"], "tree": value["tree"],
            "run_id": integer(value.get("run_id"), "source run"),
            "run_attempt": integer(value.get("run_attempt"), "source attempt")}


def validate_plan(plan):
    """Validate the registered inventory without changing case obligations."""
    if not isinstance(plan, dict) or set(plan) != set(PLATFORMS):
        raise ValueError("Require both original platform execution plans")
    source = None
    for platform in PLATFORMS:
        part = plan[platform]
        if (not isinstance(part, dict) or part.get("schema") != "godot-hosted-job-plan-v2"
                or part.get("platform") != platform):
            raise ValueError("Unsupported or contradictory platform plan")
        found = identity(part.get("source"))
        if source is not None and found != source:
            raise ValueError("Platform plans differ in source/run/attempt")
        source = found
        count = integer(part.get("shard_count"), "shard count")
        shards = part.get("shards")
        if (not isinstance(shards, list) or len(shards) != count
                or any(not isinstance(s, dict) or type(s.get("index")) is not int for s in shards)
                or sorted(s["index"] for s in shards) != list(range(count))
                or part.get("matrix") != {"shard": list(range(count))}):
            raise ValueError("Missing, duplicate or contradictory shard indices")
        names = []
        for shard in shards:
            if not isinstance(shard.get("cases"), list) or not shard["cases"]:
                raise ValueError("Empty or missing planned cases")
            for case in shard["cases"]:
                if not isinstance(case, dict) or not isinstance(case.get("name"), str) or not case["name"]:
                    raise ValueError("Invalid planned case")
                names.append(case["name"])
                seconds(case.get("estimated_seconds"), "case estimate")
                seconds(case.get("timeout_seconds"), "case watchdog")
                if (type(case.get("requires_display")) is not bool or not isinstance(case.get("flags"), list)
                        or any(not isinstance(f, str) for f in case["flags"])):
                    raise ValueError("Missing case command or display requirement")
        if len(names) != integer(part.get("case_count"), "case count") or len(set(names)) != len(names):
            raise ValueError("Missing or duplicate planned case inventory")
    return source


def interval(job):
    start, end = metrics.stamp(job.get("started_at")), metrics.stamp(job.get("completed_at"))
    if start is None or end is None or end <= start:
        raise ValueError(f"Invalid positive job interval: {job.get('name')}")
    return start, end


def unique_success(jobs, name):
    found = [j for j in jobs if j.get("name") == name]
    if len(found) != 1 or found[0].get("conclusion") != "success":
        raise ValueError(f"Require one successful prerequisite/reducer: {name}")
    interval(found[0])
    return found[0]


def workload(run, pages, plan, attempt):
    """Require a complete successful original attempt, not retained retry aliases."""
    source = validate_plan(plan)
    if run.get("id") != source["run_id"] or integer(attempt, "attempt") != source["run_attempt"]:
        raise ValueError("Requested run/attempt differs from plan")
    if (run.get("run_attempt") != attempt or run.get("status") != "completed"
            or run.get("conclusion") != "success"
            or not re.fullmatch(r"[0-9a-f]{40}", str(run.get("head_sha", "")))):
        raise ValueError("Require successful completed original attempt metadata with API source identity")
    all_jobs = metrics.flatten_pages(pages, "jobs")
    if any(j.get("run_id") != source["run_id"] for j in all_jobs):
        raise ValueError("Job inventory contains another run")
    if any(j.get("head_sha") != run["head_sha"] for j in all_jobs):
        raise ValueError("Job API source differs from original run metadata")
    jobs = [j for j in all_jobs if j.get("run_attempt") == attempt]
    if not jobs or any(j.get("status") != "completed" for j in jobs):
        raise ValueError("Only complete terminal attempts supply model inputs")
    origin = metrics.stamp(run.get("run_started_at"))
    planner = interval(unique_success(jobs, "complete execution budgets"))
    if origin is None or planner[0] < origin:
        raise ValueError("Attempt start/prerequisite mismatch; use original attempt metadata")
    tasks, observed = [], {}
    for platform in PLATFORMS:
        selected = [j for j in jobs if metrics.platform_group(j.get("name", "")) == platform + "_regression"]
        if sorted(int(j["name"].rsplit(" ", 1)[1]) for j in selected) != list(range(plan[platform]["shard_count"])):
            raise ValueError(f"Incomplete, duplicate or unexpected {platform} job inventory")
        if any(j.get("conclusion") != "success" for j in selected):
            raise ValueError(f"Failed {platform} jobs are evidence, not successful timing samples")
        build = interval(unique_success(jobs, BUILDS[platform]))
        reducer = interval(unique_success(jobs, REDUCERS[platform]))
        ready = max(build[1], planner[1])
        spans = [interval(j) for j in selected]
        if build[0] < origin or any(start < ready for start, _ in spans):
            raise ValueError("Jobs predate prerequisites; retained retries are not a clean attempt")
        first, last = min(a for a, _ in spans), max(b for _, b in spans)
        if reducer[0] < last:
            raise ValueError("Coverage reducer predates a required shard")
        for job, (start, end) in zip(selected, spans):
            tasks.append({"id": str(job["id"]), "platform": platform,
                          "shard": int(job["name"].rsplit(" ", 1)[1]),
                          "duration_seconds": end - start, "ready_seconds": ready - origin,
                          "observed_start_seconds": start - origin, "observed_end_seconds": end - origin})
        observed[platform] = {"cases": plan[platform]["case_count"], "shards": len(selected),
            "ready_seconds": ready - origin, "build_job_seconds": build[1] - build[0],
            "build_complete_to_first_shard_seconds": first - build[1],
            "plan_complete_to_first_shard_seconds": first - planner[1],
            "first_shard_seconds": first - origin, "last_shard_seconds": last - origin,
            "shard_span_seconds": last - first,
            "coverage_complete_seconds": reducer[1] - origin,
            "build_complete_to_coverage_seconds": reducer[1] - build[1],
            "post_shard_coverage_tail_seconds": reducer[1] - last,
            "runner_seconds": sum(b - a for a, b in spans), "peak_active_jobs": metrics.peak_active(selected),
            "job_created_to_started_seconds": metrics.distribution([
                d for j in selected if (d := metrics.elapsed(j.get("created_at"), j.get("started_at"))) is not None])}
    return {"identity": source, "api_head_sha": run.get("head_sha"),
            "tasks": sorted(tasks, key=lambda t: (t["platform"], t["shard"])), "actual_platforms": observed,
            "actual_peak_regression_jobs": metrics.peak_active([j for j in jobs if metrics.platform_group(j.get("name", "")) != "other"])}


def simulate(tasks, *, caps, slots, reserved=0, order="observed"):
    """Nonpreemptive discrete-event model; completion frees slots before dispatch."""
    if not tasks or set(caps) != set(PLATFORMS):
        raise ValueError("Require both platform caps and nonempty workload")
    slots = integer(slots, "shared slots")
    if type(reserved) is not int or not 0 <= reserved < slots:
        raise ValueError("Reserved slots must be an integer between zero and shared slots minus one")
    caps = {p: integer(caps[p], p + " cap") for p in PLATFORMS}
    if order not in ("observed", "index", "longest-first"):
        raise ValueError("Unsupported dispatch order")
    ids = [t.get("id") for t in tasks]
    if any(not isinstance(i, str) or not i for i in ids) or len(set(ids)) != len(ids):
        raise ValueError("Missing or duplicate task IDs")
    for task in tasks:
        if task.get("platform") not in PLATFORMS:
            raise ValueError("Unknown task platform")
        seconds(task.get("duration_seconds"), "task duration")
        seconds(task.get("ready_seconds"), "task readiness", zero=True)
        seconds(task.get("observed_start_seconds"), "observed start", zero=True)
        if type(task.get("shard")) is not int or task["shard"] < 0:
            raise ValueError("Invalid task shard")
    remaining, active, counts, trace = list(tasks), [], Counter(), []
    available = slots - reserved
    clock, peak = min(t["ready_seconds"] for t in tasks), 0
    def priority(task):
        prefix = (task["observed_start_seconds"] if order == "observed" else
                  -task["duration_seconds"] if order == "longest-first" else task["ready_seconds"])
        return prefix, task["shard"], task["platform"], task["id"]
    while remaining or active:
        while active and active[0][0] <= clock:
            _, _, platform = heapq.heappop(active)
            counts[platform] -= 1
        while len(active) < available:
            eligible = [t for t in remaining if t["ready_seconds"] <= clock and counts[t["platform"]] < caps[t["platform"]]]
            if not eligible:
                break
            task = min(eligible, key=priority)
            remaining.remove(task)
            end = clock + task["duration_seconds"]
            trace.append({"id": task["id"], "platform": task["platform"], "shard": task["shard"],
                          "start_seconds": clock, "end_seconds": end,
                          "wait_after_ready_seconds": clock - task["ready_seconds"]})
            heapq.heappush(active, (end, task["id"], task["platform"]))
            counts[task["platform"]] += 1
            peak = max(peak, len(active))
        events = ([active[0][0]] if active else []) + [t["ready_seconds"] for t in remaining if t["ready_seconds"] > clock]
        if not events:
            if remaining:
                raise ValueError("Schedule made no progress")
            break
        clock = min(events)
    finish = max(r["end_seconds"] for r in trace)
    first_ready = min(t["ready_seconds"] for t in tasks)
    duration = sum(t["duration_seconds"] for t in tasks)
    platforms = {}
    for platform in PLATFORMS:
        rows = [r for r in trace if r["platform"] == platform]
        if not rows:
            raise ValueError("Both platform workloads must be represented")
        platforms[platform] = {"jobs": len(rows), "first_start_seconds": min(r["start_seconds"] for r in rows),
            "last_finish_seconds": max(r["end_seconds"] for r in rows),
            "wait_after_ready_seconds": metrics.distribution([r["wait_after_ready_seconds"] for r in rows])}
    return {"caps": caps, "shared_slots_assumption": slots, "reserved_slots_assumption": reserved,
            "available_regression_slots": available, "dispatch_order_assumption": order,
            "finish_from_attempt_start_seconds": finish, "span_from_first_ready_seconds": finish - first_ready,
            "peak_regression_jobs": peak, "runner_seconds_fixed": duration, "runner_minutes_fixed": duration / 60,
            "occupancy_fraction": duration / (available * (finish - first_ready)),
            "platform_finish_skew_seconds": abs(platforms["linux"]["last_finish_seconds"] - platforms["windows"]["last_finish_seconds"]),
            "platforms": platforms, "schedule": trace}


def case_balance(plan, rows):
    """Assess original assignments; never split fixtures with dependency ordering."""
    source, cases = validate_plan(plan), {p: {} for p in PLATFORMS}
    for row in rows:
        if not isinstance(row, dict):
            raise ValueError("Malformed telemetry row")
        if row.get("phase") != "case":
            continue
        platform = row.get("host", {}).get("platform", "").lower()
        if platform not in cases or identity(row.get("source")) != source:
            raise ValueError("Case telemetry has wrong platform/source/run/attempt")
        name = row.get("fixture")
        if not isinstance(name, str) or not name or name in cases[platform]:
            raise ValueError("Missing or duplicate case telemetry")
        if row.get("result") != "passed" or row.get("natural_completion") is not True or row.get("watchdog_reached") is not False:
            raise ValueError("Failed or incomplete natural execution is not a successful timing sample")
        cases[platform][name] = seconds(row.get("wall_seconds"), "case wall time")
    result = {}
    for platform in PLATFORMS:
        expected = {c["name"] for s in plan[platform]["shards"] for c in s["cases"]}
        if set(cases[platform]) != expected:
            raise ValueError(f"Missing or unexpected {platform} case observations")
        shards = [{"index": s["index"], "case_count": len(s["cases"]),
                   "estimated_case_seconds": sum(c["estimated_seconds"] for c in s["cases"]),
                   "observed_case_seconds": sum(cases[platform][c["name"]] for c in s["cases"])}
                  for s in sorted(plan[platform]["shards"], key=lambda s: s["index"])]
        values = [s["observed_case_seconds"] for s in shards]
        result[platform] = {"case_count": len(expected), "shards": shards,
            "observed_shard_case_seconds": metrics.distribution(values),
            "max_over_mean_case_load": max(values) / statistics.mean(values),
            "unconstrained_case_only_lower_bound_seconds": max(sum(values) / len(values), max(cases[platform].values())),
            "lower_bound_ignores_setup_and_indivisible_dependency_units": True,
            "case_assignment_changed": False,
            "largest_observed_cases": [{"name": name, "seconds": value} for name, value in
                sorted(cases[platform].items(), key=lambda pair: (-pair[1], pair[0]))[:10]]}
    return result


def model_report(work, configurations, *, slots, reserved, order):
    if not configurations:
        raise ValueError("At least one cap configuration is required")
    models = [simulate(work["tasks"], caps=caps, slots=slots, reserved=reserved, order=order) for caps in configurations]
    control = models[0]["finish_from_attempt_start_seconds"]
    for model in models:
        model["change_from_first_model_seconds"] = control - model["finish_from_attempt_start_seconds"]
        model["change_from_first_model_percent"] = 100 * model["change_from_first_model_seconds"] / control
        model["fixed_reducer_tail_projection_seconds"] = {
            p: model["platforms"][p]["last_finish_seconds"] + work["actual_platforms"][p]["post_shard_coverage_tail_seconds"]
            for p in PLATFORMS}
    return {"schema": SCHEMA, "status": "modelled-not-qualification", "source": work["identity"],
            "api_head_sha": work["api_head_sha"], "actual_observations": work["actual_platforms"],
            "actual_peak_regression_jobs": work["actual_peak_regression_jobs"], "models": models,
            "limitations": [
                "Model deltas compare fixed-duration simulations, not measured hosted speedups.",
                "Only regression matrices are rescheduled. Measured build and plan completion times stay fixed.",
                "Reserved slots are scenario assumptions, not observed account-wide demand or a reservation request.",
                "No provider dispatch/provisioning delay is added. API waiting does not identify its cause.",
                "Host, CPU, network and filesystem variability are not causal cap effects.",
                "Runner-seconds do not change: the same complete jobs execute once in every model.",
                "Fixed reducer-tail projections do not model reducer contention or other required gates.",
                "API PR head may differ from tested merge source; plan source identity is separate.",
                "This tool does not authenticate producer artifacts or grant test, merge, runtime or owner acceptance."]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", type=Path, required=True, help="Original selected-attempt metadata")
    parser.add_argument("--job-pages", type=Path, nargs="+", required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--attempt", type=int, required=True)
    parser.add_argument("--telemetry", type=Path)
    parser.add_argument("--caps", action="append", help="Repeat literal Linux:Windows caps")
    parser.add_argument("--slots", type=int, default=40)
    parser.add_argument("--reserved", type=int, default=0)
    parser.add_argument("--order", choices=("observed", "index", "longest-first"), default="observed")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        inputs = [args.run, *args.job_pages, args.plan] + ([args.telemetry] if args.telemetry else [])
        # Hash precisely the snapshot parsed below. A collector may replace
        # an input file while this read-only reduction is running.
        buffers = {p: p.read_bytes() for p in dict.fromkeys(inputs)}
        hashes = {str(p): hashlib.sha256(data).hexdigest() for p, data in buffers.items()}
        pages = []
        for path in args.job_pages:
            value = performance_history.strict_json(buffers[path])
            pages.extend(value if isinstance(value, list) else [value])
        plan = performance_history.strict_json(buffers[args.plan])
        work = workload(performance_history.strict_json(buffers[args.run]), pages, plan, args.attempt)
        configs = []
        for pair in args.caps or ("8:8", "12:12", "16:16", "14:18"):
            if not re.fullmatch(r"[1-9][0-9]*:[1-9][0-9]*", pair):
                raise ValueError("Caps must be literal positive Linux:Windows integers")
            configs.append(dict(zip(PLATFORMS, map(int, pair.split(":")))))
        result = model_report(work, configs, slots=args.slots, reserved=args.reserved, order=args.order)
        result["input_file_sha256"] = hashes
        if args.telemetry:
            rows = [performance_history.strict_json(line) for line in buffers[args.telemetry].splitlines() if line.strip()]
            result["case_balance"] = case_balance(plan, rows)
    except (ValueError, TypeError, KeyError, OSError) as error:
        result = {"schema": SCHEMA, "status": "invalid-input", "error": str(error), "qualification_status": "not-evaluated"}
    metrics.write(args.output, result)
    print(json.dumps({k: result[k] for k in ("schema", "status", "error") if k in result}))
    return 2 if result["status"] == "invalid-input" else 0


if __name__ == "__main__":
    raise SystemExit(main())
