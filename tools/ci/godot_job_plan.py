#!/usr/bin/env python3
"""Plan complete Godot matrices by expected cost, with separate safety ceilings."""

import argparse
import json
import math
import os
from pathlib import Path

import execution_policy as policy
import execution_telemetry
import run_godot_regressions as runner
import godot_scheduling as scheduling


def case_allowance(case: runner.Case) -> float:
    return scheduling.case_allowance(case.timeout)


def plan(cases: list[runner.Case], *, platform: str) -> dict:
    cases = runner.applicable_cases(runner.platform_cases(cases, platform), platform)
    values = policy.identity()["watchdogs"]
    job_seconds = values["godot_job_minutes"] * 60
    execution_seconds = scheduling.execution_seconds()
    if not cases:
        raise ValueError("A complete platform suite must contain cases")
    if len(cases) > 256 * scheduling.MAX_CASES_PER_SHARD:
        raise ValueError("Complete suite exceeds the hosted matrix case-capacity limit")
    import_seconds = values["godot_import_seconds"] + policy.godot_process_cleanup_seconds()
    metadata_seconds = values["godot_metadata_seconds"]
    available = execution_seconds - import_seconds - metadata_seconds
    if available <= 0 or max(map(case_allowance, cases)) > available:
        raise ValueError("A child watchdog does not fit its hosted parent")
    if any(not scheduling.finite_positive(case.weight) for case in cases):
        raise ValueError("Scheduling weights must be finite and positive")
    if max(case.weight for case in cases) > available:
        raise ValueError("An estimated case exceeds the hosted execution boundary")
    runner.validate_shard_plan(cases, [cases])
    units = runner.architecture_context.scheduling_units(cases)
    largest_unit = max(scheduling.Load().adding(unit).seconds for unit in units)
    if largest_unit > available:
        raise ValueError("An estimated indivisible unit exceeds the hosted execution boundary")
    # No fan-out can execute an indivisible producer/reopen component faster
    # than its own expected work. Counting that tail as several 300s jobs adds
    # setup/import jobs without splitting it. Preserve its full estimate, but
    # use the unavoidable unit cost as the lower bound on the target makespan.
    # Case capacity and the independent full-watchdog admission still apply.
    # Aim the other shards below that unit, so ordinary variation between hosted
    # machines does not make them the last to finish. Only one wave is ever planned.
    target = max(scheduling.TARGET_CASE_SECONDS, 0.7 * largest_unit)
    # A long indivisible fixture already fixes the earliest possible completion.
    # Reserve its bin when coalescing cheap cases so the larger case cap cannot
    # force an avoidable tail behind that fixture. The original child deadlines
    # remain independent of these scheduling estimates.
    critical_units = [unit for unit in units if largest_unit > scheduling.TARGET_CASE_SECONDS
                      and scheduling.Load().adding(unit).seconds == largest_unit]
    critical_capacity = len(critical_units) + math.ceil(
        (len(cases) - sum(len(unit) for unit in critical_units)) / scheduling.MAX_CASES_PER_SHARD)
    maximum = min(len(cases), 256)
    minimum = min(maximum, max(1,
        # A critical unit fills one shard by itself, not several target-sized ones.
        len(critical_units) + math.ceil(scheduling.Load().adding(
            [case for unit in units if unit not in critical_units for case in unit]).work / target),
        math.ceil(len(cases) / scheduling.MAX_CASES_PER_SHARD), critical_capacity))
    # Prefer one wave of jobs. The loop below still adds shards when case capacity
    # or the hosted execution boundary needs them.
    minimum = min(minimum, max(scheduling.PARALLEL_JOBS[platform], math.ceil(len(cases) / scheduling.MAX_CASES_PER_SHARD)))
    # Leave room to place the few cases whose evidence nearly fills a shard by itself.
    minimum = min(maximum, max(minimum, math.ceil(
        sum(case.evidence_mb for case in cases) / (0.8 * scheduling.EVIDENCE_MB_PER_SHARD))))
    minimum = min(maximum, max(minimum, math.ceil(scheduling.Load().adding(cases).work / available)))
    for count in range(minimum, maximum + 1):
        try:
            shards, estimates = runner.build_shard_plan(cases, count)
        except runner.ShardCapacityError:
            continue
        budgets = [sum(map(case_allowance, shard)) for shard in shards]
        if all(shards) and max(estimates) <= available:
            break
    else:
        raise ValueError("Complete suite cannot fit the hosted matrix limit")
    return {"schema": "godot-hosted-job-plan-v2", "platform": platform,
        "scheduling": scheduling.profile_identity(),
        "execution_policy": policy.identity(), "source": execution_telemetry.source_identity(policy.ROOT),
        "case_count": len(cases), "shard_count": count,
        "job_minutes": math.ceil(job_seconds / 60),
        "setup_artifact_seconds": values["godot_setup_seconds"],
        "aggregate_headroom_seconds": values["aggregate_headroom_seconds"],
        "import_with_cleanup_seconds": import_seconds,
        "metadata_seconds": metadata_seconds,
        "execution_seconds": execution_seconds,
        "execution_minutes": math.ceil(execution_seconds / 60),
        "expected_case_seconds": sum(estimates),
        "expected_critical_shard_seconds": max(estimates),
        "largest_unit_estimate_seconds": largest_unit,
        "planning_target_seconds": target,
        "aggregate_admission": "Reserve full next-case ceiling and final metadata; unstarted cases fail incomplete",
        "matrix": {"shard": list(range(count))},
        "shards": [{"index": index, "case_budget_seconds": budgets[index],
            "watchdog_sum_is_execution_deadline": False,
            "largest_case_allowance_seconds": max(map(case_allowance, shard)),
            "estimated_seconds": estimates[index],
            "cases": [runner.case_dict(case) for case in shard]}
            for index, shard in enumerate(shards)]}


def platform_plan(platform: str) -> dict:
    """Derive one platform's complete plan from source, whatever host asks for it."""
    return plan([case for case in runner.discover_cases(platform=platform)
                 if platform == "linux" or runner.architecture_context.windows_applicable(case)], platform=platform)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    plans = {platform: platform_plan(platform) for platform in ("linux", "windows")}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(plans, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    for platform, value in plans.items():
        print(f"{platform}: {value['case_count']} cases in {value['shard_count']} complete shards; "
              f"execution {value['execution_minutes']}m inside {value['job_minutes']}m parent")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
            for platform, value in plans.items():
                for key in ("matrix", "shard_count", "job_minutes", "execution_minutes", "execution_seconds"):
                    output.write(f"{platform}_{key}={json.dumps(value[key], separators=(',', ':'))}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
