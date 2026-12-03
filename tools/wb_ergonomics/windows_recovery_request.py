"""Admit only a separately activated original Windows Micro/Laboratory campaign.

This prepares exact source and population custody. It neither runs an engine nor
changes an original measurement, budget, denominator, timeout or failure policy.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import urllib.request

import benchmark
import common as c


BASELINE = "8f44c4fda235bdf9b845cc4792b37e524d078694"
ACCEPTED_MAIN = "7b991938a2b66e3d82e062873eac654eada02282"
BRANCH = "specialist/workbench-production-002-netgraph"
REQUEST = ".github/workbench-netgraph-windows-recovery-run.json"
MODES = ("micro", "laboratory")
ORIGINAL_INPUTS = (
    "godot/tests/measure_workbench_netgraph.gd",
    "tools/wb_ergonomics/benchmark.py",
    "tools/wb_ergonomics/common.py",
    "tools/wb_ergonomics/setup_engine.py",
    "tools/pubpres_mainline/common.py",
)
ACQUISITION_INPUTS = (
    "tools/ci/materialize_lfs.py",
    "tools/ci/execution_policy.py",
    "tools/ci/godot_timeout_diagnostics.py",
)
RUNTIME_POINTERS = (
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/tools/gentek_reciprocal.exe",
)


def validate_request(request):
    c.need(isinstance(request, dict), "A bounded request object is required")
    c.need(request == {
        "schema": "workbench-production-002-netgraph-windows-recovery-v1",
        "run_epoch": request.get("run_epoch"), "modes": list(MODES),
        "source_baseline": BASELINE, "disposition": "Draft/HOLD",
        "scope": "original-windows-micro-and-laboratory-populations",
        "native_changes": False, "physical_owner_acceptance": False,
    }, "Unrecognized Windows recovery request")
    c.need(type(request["run_epoch"]) is int and 1 <= request["run_epoch"] <= 4,
           "Invalid bounded request epoch")
    c.need(request["native_changes"] is False and request["physical_owner_acceptance"] is False,
           "No native change or physical acceptance is admitted")
    return request


def pinned_inputs():
    result = {}
    for reference, paths in ((BASELINE, ORIGINAL_INPUTS), (ACCEPTED_MAIN, ACQUISITION_INPUTS)):
        for name in paths:
            expected = c.git(c.ROOT, "show", reference + ":" + name)
            actual = (c.ROOT / name).read_bytes()
            c.need(actual == expected, "Original measurement/acquisition contract changed: " + name)
            result[name] = {"reference": reference, "sha256": hashlib.sha256(actual).hexdigest()}
    for name in RUNTIME_POINTERS:
        expected = c.git(c.ROOT, "show", BASELINE + ":" + name)
        actual = c.git(c.ROOT, "show", "HEAD:" + name)
        c.need(actual == expected, "Retained Windows runtime pointer changed: " + name)
        result[name] = {"reference": BASELINE, "pointer_sha256": hashlib.sha256(actual).hexdigest(),
                        "pointer": actual.decode("ascii")}
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--mode", choices=MODES, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    c.need(not args.output.exists(), "Preserve original request evidence in a fresh output file")
    identity = c.identity()
    c.need(identity["source_commit"] == args.expected_source, "Requested source differs from checkout")
    c.git(c.ROOT, "merge-base", "--is-ancestor", BASELINE, args.expected_source)
    c.need(not c.git(c.ROOT, "diff", "--name-only", "HEAD").strip(), "Dirty tracked campaign source")
    request = validate_request(json.loads((c.ROOT / REQUEST).read_bytes()))
    inputs = pinned_inputs()
    if os.environ.get("GITHUB_ACTIONS") == "true":
        c.need(os.environ.get("GITHUB_EVENT_NAME") == "push"
               and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH
               and os.environ.get("GITHUB_SHA") == args.expected_source,
               "Foreign campaign event, branch or source")
        headers = {"Accept": "application/vnd.github+json",
                   "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"],
                   "X-GitHub-Api-Version": "2022-11-28"}
        url = "https://api.github.com/repos/techrote/cybersand/pulls/882"
        with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=60) as response:
            pr = json.load(response)
        c.need(pr["state"] == "open" and pr["draft"] is True
               and pr["head"]["ref"] == BRANCH and pr["head"]["sha"] == args.expected_source
               and pr["base"]["ref"] == "performance/netgraph-observer-cost-001"
               and pr["base"]["sha"] == BASELINE,
               "Keep the exact optional successor open and Draft/HOLD against the frozen donor")
    record = {"schema": "workbench-production-002-netgraph-windows-plan-v1",
              "source": identity, "request": request, "mode": args.mode,
              "original_inputs": inputs, "schedule": benchmark.schedule(mode=args.mode),
              "pairs_per_workload": benchmark.PAIRS, "workloads": benchmark.WORKLOADS,
              "warmup_seconds": benchmark.WARMUP, "measurement_seconds": benchmark.DURATION,
              "required_on_history_entries": benchmark.HISTORY_ENTRIES,
              "observer_mean_ms_per_engine_callback_budget": benchmark.MODE_BUDGETS[args.mode],
              "paired_frame_interval_and_native_throughput_target_percent": benchmark.PAIRED_PERCENT_TARGET,
              "native_worker_request": 2, "acquisition_allowance_seconds": 600,
              "production_admission": False, "engine_executed": False,
              "scope": "Original fresh-process Off/On protocol; no same-host predecessor comparison or continuous-use claim"}
    c.write_json(args.output, record)
    print(json.dumps({"admitted_request": True, "source": identity, "mode": args.mode,
                      "registered_arms": len(record["schedule"]), "production_admission": False}))


if __name__ == "__main__":
    main()
