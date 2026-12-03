#!/usr/bin/env python3
"""Observe published ordinary Workbench admission, callbacks and process resources."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys

from native_worker_scaling import host_metadata
from published_runtime import ROOT, PublishedAdapter, digest, git, require, verify_publication

# The whole retained runner/reducer and its source-staging dependencies remain
# byte-bound. No original process or observation acceptance gate is replaced.
DRIVER_INPUTS = (
    "tools/mainline_convergence/published_runtime.py",
    "tools/mainline_convergence/prepare_observation_engine.py",
    "tools/mainline_convergence/run_workbench_admission.py",
    "tools/mainline_convergence/native_worker_scaling.py",
    "tools/mainline_convergence/verify_windows_results.py",
    "tools/simulation_qualification/performance.py",
    "tools/pubpres_mainline/common.py", "tools/pubpres_mainline/run_spawn.py",
    "tools/pubpres_mainline/spawn_latency.gd", "tools/pubpres003/run_focus.py",
    "tools/pubpres_recovery_windows/owner_start.gd",
    "tools/pubpres_final_observers/execute_with_resources.py",
    "tools/pubpres_final_observers/execution_contract.py",
    "tools/pubpres_final_observers/resource_sampler.py",
    "tools/pubpres_final_observers/process_discovery.py",
    "tools/pubpres_playability/run_campaign.py", "tools/pubpres_playability/results.py",
    "tools/pubpres_playability/results_same_frame.py", "tools/pubpres_playability/campaign.json",
    "tools/pubpres_playability_build/build_runtime.py", "tools/pubpres_playability_build/process_owner.py",
    "tools/pubpres_playability_build/dependency_custody.py",
)


def bind_driver(publication):
    result = {}
    for relative in DRIVER_INPUTS:
        path = ROOT / relative
        require(path.read_bytes().replace(b"\r\n", b"\n") == git(ROOT, "show", publication + ":" + relative),
                "Measurement dependency differs from committed bytes: " + relative)
        result[relative] = digest(path)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--publication-sha", required=True)
    parser.add_argument("--implementation-sha", required=True)
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    require(run_id.isdecimal(), "A concrete producing workflow run is required")
    workflow_run = "https://github.com/techrote/cybersand/actions/runs/" + run_id
    custody = verify_publication(ROOT, args.publication_sha, args.implementation_sha, workflow_run)
    inputs = bind_driver(args.publication_sha)
    output = args.output.resolve()
    require(not output.is_relative_to(ROOT), "Keep all staged observation outputs outside the source checkout")
    output.mkdir(parents=True, exist_ok=False)
    (output / "PUBLISHED-CUSTODY.json").write_text(json.dumps(custody, indent=2) + "\n", encoding="utf-8")
    (output / "host.json").write_text(json.dumps(host_metadata(args.publication_sha), indent=2) + "\n", encoding="utf-8")
    sys.path.insert(0, str(ROOT / "tools/pubpres_mainline"))
    import common
    import run_spawn
    adapter = PublishedAdapter(ROOT, custody, common.OVERRIDE)
    original_install, original_observe = common.install_runtime, common.observed_runtime
    # This adapter replaces only the historical PUBPRES build-bundle reader.
    # The published manifest itself, workload, staging, lifetime owner, timeouts,
    # six-case checks, recorder and cadence reducer are retained unchanged.
    common.install_runtime = adapter.install_runtime
    common.observed_runtime = adapter.observed_runtime
    original_driver = run_spawn.driver_identity

    def driver_identity():
        value = original_driver()
        value["published_observer_inputs"] = inputs
        value["implementation_sha"] = args.implementation_sha
        value["publication_sha"] = args.publication_sha
        return value

    run_spawn.driver_identity = driver_identity
    summaries = []
    try:
        for index, order in enumerate(("on-off", "off-on"), 1):
            folder = output / ("repeat-" + str(index))
            sys.argv = [str(ROOT / "tools/pubpres_mainline/run_spawn.py"),
                "--source-root", str(ROOT), "--runtime", str(ROOT / "godot/addons/cybersand_native"),
                "--engine", str(args.engine.resolve()), "--output", str(folder), "--source", args.publication_sha,
                "--scene", "mixed2048", "--scene", "wave512", "--recording", "both", "--recording-order", order]
            code = run_spawn.main()
            summary = json.loads((folder / "SUMMARY.json").read_text(encoding="utf-8"))
            require(code == 0 and summary.get("pass") is True, "Published graphical admission observation failed")
            summaries.append({"repeat": index, "recording_order": order, "summary_sha256": digest(folder / "SUMMARY.json")})
        require(bind_driver(args.publication_sha) == inputs, "Measurement source changed during execution")
        require(verify_publication(ROOT, args.publication_sha, args.implementation_sha, workflow_run) == custody,
                "Published runtime changed during execution")
        result = {"status": "passed", "publication_sha": args.publication_sha,
                  "implementation_sha": args.implementation_sha, "repeats": summaries,
                  "processes": 8, "admission_cases": 48, "physical_owner_acceptance": False,
                  "scope": "Hosted graphical cumulative-only observations. CPU draw callbacks are not display scanout or GPU time. Process memory, Godot static bytes and native allocation are distinct. No predecessor comparison or 250ms owner target claim."}
        (output / "COMPLETE.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        print(json.dumps(result, sort_keys=True))
        return 0
    finally:
        common.install_runtime, common.observed_runtime = original_install, original_observe
        run_spawn.driver_identity = original_driver


if __name__ == "__main__":
    raise SystemExit(main())
