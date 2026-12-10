#!/usr/bin/env python3
"""Replay the frozen 02ee production-policy comparisons without rewriting evidence.

The frozen application validates every original group and actual observation.
This adapter checks its imported Python source against Git and emits a compact
numerical table. ZIP, complete application and genuine producer custody remain
the independent qualification reader's responsibility.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import importlib.util
import itertools
import json
from pathlib import Path
import subprocess
import sys

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
TOOLS = "tools/admission_003/native_cadence_006b"


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate retained JSON key: " + key)
        result[key] = value
    return result


def load(path):
    require(path.stat().st_size <= 128 * 1024 * 1024, "Unbounded retained campaign")
    def refuse(value):
        raise ValueError("Nonfinite retained JSON: " + value)
    return json.loads(path.read_bytes(), object_pairs_hook=unique, parse_constant=refuse)


def frozen_driver(root, repository):
    root, repository = root.resolve(), repository.resolve()
    path = root / TOOLS / "run_production_policy_abba.py"
    sys.path.insert(0, str(path.parent))
    spec = importlib.util.spec_from_file_location("_006b_frozen_policy_replay", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    require(module.ROOT == root and Path(module.read_fixed_work.__file__).parent == path.parent
            and Path(module.read_production_policy.__file__).parent == path.parent,
            "Replay import escaped frozen application")
    files = {path}
    for item in list(sys.modules.values()):
        name = getattr(item, "__file__", None)
        if name:
            candidate = Path(name).resolve()
            if candidate.is_relative_to(root) and candidate.suffix == ".py":
                files.add(candidate)
    manifest = {}
    for candidate in sorted(files):
        relative = candidate.relative_to(root).as_posix()
        original = subprocess.check_output(["git", "-C", str(repository), "show", SOURCE + ":" + relative], timeout=60)
        require(hashlib.sha256(original).hexdigest() == sha(candidate), "Frozen imported helper differs: " + relative)
        manifest[relative] = sha(candidate)
    return module, manifest


def metrics(group, row):
    readback = row["readback"]
    result = {"platform": group["platform"], "graphical": group["graphical"],
        "fixture": group["fixture"], "workers": group["workers"], "experiment": group["candidate_mode"],
        "order": row["order"], "assigned_arm": row["requested_arm"], "execution_id": row["execution_id"],
        "elapsed_seconds": readback["elapsed_seconds"], "cadence_hz": readback["native_start_cadence_hz"],
        "worker_cpu_ms": readback["worker_cpu_ms"], "worker_cpu_percent_of_core": readback["worker_cpu_percent_of_core"],
        "worker_cycles": readback["worker_cycles"], "backlog_resets": readback["backlog_resets"],
        "shutdown_ms": readback["shutdown_ms"], "fixed_work_identity_sha256": readback["identity_sha256"],
        "raw_sha256": readback["raw_sha256"]}
    for name in ("native_start_intervals_ms", "native_computation_ms", "deadline_error_ms", "application_frame_intervals_ms"):
        for key, value in readback[name].items():
            result[name + "_" + key] = value
    observer = row["process"].get("process_tree_resources") or {}
    result["whole_process_observed_cpu_seconds"] = observer.get("observed_cpu_seconds")
    result["whole_process_peak_observed_tree_rss_bytes"] = observer.get("peak_observed_tree_rss_bytes")
    return result


def replay(campaign, root, driver, helpers):
    require(campaign["schema"] == "cybersand.006b.production-policy-campaign.v1"
            and campaign["status"] == "passed" and campaign["errors"] == [], "Incomplete or failed original campaign")
    require(campaign["source"]["commit"] == SOURCE and campaign["source"]["tree"] == TREE
            and campaign["run_id"] == "48586115226" and campaign["run_attempt"] == "1", "Unexpected production source/run")
    # Exact frozen workflow: the wait-only ablation is assigned to ANGLE;
    # headless Windows/Linux execute priority and combined-policy ABBA.
    modes = ["owner_priority", "owner_wait", "owner_combined"] if campaign["graphical_requested"] else ["owner_priority", "owner_combined"]
    plan = {"fixtures": ["wall", "sand_water"], "workers": [1, 4],
            "modes": modes, "ticks": 600, "warmup": 120,
            "order": ["A", "B", "B", "A"]}
    require(campaign["plan"] == plan, "Incomplete or different production cohort")
    for field, name in (("driver_sha256", "run_production_policy_abba.py"),
                        ("reader_sha256", "read_fixed_work.py"), ("policy_reader_sha256", "read_production_policy.py")):
        require(campaign[field] == helpers[TOOLS + "/" + name], "Original production reader source differs")
    expected = list(itertools.product(plan["fixtures"], plan["workers"], plan["modes"]))
    groups = campaign["groups"]
    require(len(groups) == len(expected) and [(g["fixture"], g["workers"], g["candidate_mode"]) for g in groups] == expected,
            "Original group population/order differs")
    numerical, comparisons = [], []
    for index, group in enumerate(groups, 1):
        require(group["status"] == "passed" and group["group_index"] == index
                and group["ticks"] == 600 and group["warmup"] == 120, "Original group failed or changed work")
        result = driver.validate_campaign_group(group, campaign["source"], campaign["engine"], campaign["runtime"],
            campaign["host"], campaign["binary_identity"], replay_root=root)
        require(result == group["comparison"], "Recomputed group differs from retained comparison")
        comparisons.append({"fixture": group["fixture"], "workers": group["workers"], "experiment": group["candidate_mode"],
                            "comparison": result})
        numerical.extend(metrics(group, row) for row in group["executions"])
    return {"schema": "cybersand.006b.frozen-production-policy-numerical-replay.v1", "status": "PASS",
        "source": SOURCE, "tree": TREE, "run_id": 48586115226, "platform": groups[0]["platform"],
        "graphical": campaign["graphical_requested"], "host": campaign["host"],
        "actual_processes": len(numerical), "actual_measured_ticks": len(numerical) * 600,
        "actual_warmup_ticks": len(numerical) * 120, "frozen_imported_helpers": helpers,
        "group_comparisons": comparisons, "metrics": numerical,
        "whole_process_cpu_scope": "Original supervisor observation includes startup and observer work; it is not the measured tick interval",
        "cpu_accounting_scope": "Actual owner CPU counter deltas; effective counter resolution remains unknown",
        "outer_zip_producer_and_complete_source_custody_independently_required": True,
        "kernel_timer_or_ready_attribution": False, "original_mature_qualification": False, "production_selection": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--application-root", type=Path, required=True)
    parser.add_argument("--repository-root", type=Path, required=True)
    parser.add_argument("--campaign", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    driver, helpers = frozen_driver(args.application_root, args.repository_root)
    report = replay(load(args.campaign), args.campaign.resolve().parent, driver, helpers)
    report["original_campaign_sha256"] = sha(args.campaign)
    report["replay_adapter_sha256"] = sha(Path(__file__))
    (args.output / "production-numerical-replay.json").write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    with (args.output / "production-metrics.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=report["metrics"][0], lineterminator="\n")
        writer.writeheader(); writer.writerows(report["metrics"])
    print(json.dumps({key: report[key] for key in ("status", "platform", "graphical", "actual_processes", "actual_measured_ticks")}))


if __name__ == "__main__":
    main()
