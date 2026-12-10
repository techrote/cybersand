#!/usr/bin/env python3
"""Join four unchanged original cases without assuming equal physical work."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics

from original_routes import BASELINE, git
from read_hosted_mature import PRODUCTION, replay
from read_mature_phases import TERMINAL, strict_json, require

CANDIDATE = "bde1651a7f2c596b8236dd5b1b0c444438cef0f2"
HOSTED_PRODUCTION = "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634"
OBSERVER = "649be16e370d0298d7cbcfe1547dc8e642c32780e59e8fe1ec97277557a56030"
CONFIGURATION = {"CYBERSAND_VAPOUR_NATIVE_SCAN": "1", "CYBERSAND_EXACT_MATERIAL_UPLOAD": "1",
                 "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE": "1", "CYBERSAND_EMISSION_REUSE_TRACE": "1"}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def distribution(values, units):
    if not values:
        return {"n": 0, "units": units}
    require(all(type(x) in (float, int) and math.isfinite(x) and x >= 0 for x in values), "Nonfinite or negative measurement")
    values = sorted(values)
    return {"n": len(values), "units": units, "mean": statistics.fmean(values),
            "p50": statistics.median(values), "p95": values[math.ceil(len(values) * .95) - 1],
            "p99": values[math.ceil(len(values) * .99) - 1], "worst": values[-1], "minimum": values[0],
            "percentile_scope": "nearest-rank p95/p99, median p50; two process observations per source are not stable tail estimates"}


def sampled_resources(resource):
    if resource.get("available") is not True:
        return {"available": False, "cpu_seconds": None, "rss_bytes": None}
    rows = resource["samples"]
    require(resource["sample_count"] == len(rows) and rows and not resource["observation_errors"], "Original sampler population incomplete")
    identities = set()
    maximum_cpu = {}
    times = []
    rss = []
    for row in rows:
        times.append(row["elapsed_seconds"])
        row_identities = [(item["pid"], item["start_id"]) for item in row["processes"]]
        require(len(row_identities) == len(set(row_identities)) and
                all(type(item["rss_bytes"]) is int and item["rss_bytes"] >= 0 for item in row["processes"]),
                "Duplicated process identity or invalid RSS")
        require(row["tree_rss_bytes"] == sum(item["rss_bytes"] for item in row["processes"]), "Sampled RSS aggregation differs")
        for item in row["processes"]:
            key = (item["pid"], item["start_id"])
            require(item["cpu_seconds"] >= maximum_cpu.get(key, 0), "PID-identity CPU regressed")
            maximum_cpu[key] = item["cpu_seconds"]
            identities.add(key)
        require(abs(row["tree_cpu_seconds_observed"] - sum(maximum_cpu.values())) < 1e-6, "Observed CPU identity accumulation differs")
        rss.append(row["tree_rss_bytes"])
    require(times == sorted(times) and len(set(times)) == len(times), "Original sampler times differ")
    require(identities == {tuple(x) for x in resource["process_identities"]}
            and abs(resource["observed_cpu_seconds"] - sum(maximum_cpu.values())) < 1e-6
            and resource["peak_observed_tree_rss_bytes"] == max(rss), "Original sampler summary differs from actual rows")
    return {"available": True, "cpu_seconds": resource["observed_cpu_seconds"],
            "rss_bytes": distribution(rss, "bytes"), "samples": len(rows),
            "first_sample_seconds": times[0], "last_sample_seconds": times[-1],
            "sample_interval_seconds": resource["sample_interval_seconds"],
            "observer_wall_seconds": resource["observer_wall_seconds"],
            "scope": "Original case's sampled process tree, all CPU threads; excludes separate import/Xorg/observer processes; sampling can miss short-lived children and unsampled RSS peaks"}


def read(directory, root):
    plan_path = directory / "plan.json"
    balanced_path = directory / "balanced.json"
    plan = strict_json(plan_path.read_bytes())
    balanced = strict_json(balanced_path.read_bytes())
    require(plan["schema"] == "cybersand.006c.whole-original-balanced-plan.v1"
            and plan["order"] == ["B", "C", "C", "B"] and plan["baseline"] == BASELINE
            and plan["candidate"] == CANDIDATE and plan["candidate_production_equal_to"] == HOSTED_PRODUCTION
            and plan["route"] == "mature-domain-off" and plan["platform"] == "linux"
            and plan["case_deadline_seconds"] == 1200 and plan["outer_orchestration_timeout_seconds"] == 2700
            and plan["original_fixture_changed"] is False and plan["native_runtime_changed"] is False,
            "Unknown original source or protocol")
    require(balanced["schema"] == "cybersand.006c.whole-original-bccb.v1" and balanced["plan"] == plan
            and balanced["observer_sha256"] == OBSERVER and balanced["performance_claim"] is False,
            "Balanced source receipt differs")
    require(0 <= len(balanced["arms"]) <= 4, "Unexpected arm population")
    for name in PRODUCTION:
        path = "godot/scripts/" + name
        require(git(root, "show", CANDIDATE + ":" + path) == git(root, "show", HOSTED_PRODUCTION + ":" + path),
                "Candidate production differs from hosted qualification")
    configs = {}
    for arm in ("B", "C"):
        config_path = directory / (arm + "-configuration.json")
        config = strict_json(config_path.read_bytes())
        require(config == ({} if arm == "B" else CONFIGURATION), "Literal baseline or opt-in candidate selectors differ")
        configs[arm] = {"value": config, "sha256": sha(config_path)}
    arms = []
    previous_end = 0
    for index, outer in enumerate(balanced["arms"]):
        arm = plan["order"][index]
        source = BASELINE if arm == "B" else CANDIDATE
        folder = directory / f"{index:02d}-{arm}"
        launch_path = folder / "launch.json"
        launch = strict_json(launch_path.read_bytes())
        process_path = folder / "process/process.json"
        process = strict_json(process_path.read_bytes())
        receipt_path = folder / "original/original-observer.json"
        receipt = strict_json(receipt_path.read_bytes())
        require(outer["index"] == index and outer["arm"] == arm and outer["source"] == source
                and all(outer[k] == v for k, v in launch.items()), "Original launch identity differs")
        require(previous_end <= outer["started_epoch"] < outer["finished_epoch"]
                and abs(outer["finished_epoch"] - outer["started_epoch"] - outer["seconds"]) < .5,
                "Original balanced runs overlap or elapsed wall differs")
        previous_end = outer["finished_epoch"]
        require(outer["receipt_sha256"] == sha(receipt_path)
                and outer["observer_sha256"] == receipt["observer"]["run_originals.py"] == OBSERVER
                and receipt["configuration"] == configs[arm]["value"]
                and receipt["configuration_source"]["sha256"] == configs[arm]["sha256"], "Executed original/configuration custody differs")
        metrics_path = "tools/ci/strata_process_metrics.py"
        metrics_digest = hashlib.sha256(git(root, "show", BASELINE + ":" + metrics_path)).hexdigest()
        # The original tested_inputs dictionary does not enumerate this
        # sampler separately. Its tools/ path is covered by the unchanged
        # original source_identity clean-tree gate before and after each arm.
        # Preserve that distinction rather than inventing an executed hash.
        require(hashlib.sha256(git(root, "show", source + ":" + metrics_path)).hexdigest() == metrics_digest
                and receipt["source"]["inputs"].get(metrics_path, metrics_digest) == metrics_digest,
                "Original process sampler source changed")
        require(receipt["host"]["node"] == balanced["host"]["node"]
                and receipt["host"]["platform"] == balanced["host"]["platform"], "Same-host original identity differs")
        command = launch["command"]
        require(command[command.index("--timeout") + 1] == "2700"
                and process["command"] == command[command.index("--") + 1:]
                and process["physical_gpu"] is False and process["returncode"] == outer["returncode"], "Outer original supervisor differs")
        require(process["log_sha256"] == sha(folder / "process/process.log")
                and process["log_bytes"] == (folder / "process/process.log").stat().st_size, "Actual wrapper log changed")
        report = replay(folder / "original", root, source, "linux")
        item = {"index": index, "arm": arm, "source": source, "status": report["status"],
                "case_seconds": report["case_seconds"], "route_seconds": report["route_seconds"], "outer_seconds": outer["seconds"],
                "receipt_sha256": sha(receipt_path), "launch_sha256": sha(launch_path), "wrapper_sha256": sha(process_path),
                "original_report": report,
                "outer_resources": {k: outer.get(k) for k in ("cpu_user_seconds", "cpu_system_seconds", "peak_resident_kib",
                    "voluntary_context_switches", "involuntary_context_switches", "resource_scope")},
                "outer_resources_qualification": "SUPPLEMENTAL_UNQUALIFIED",
                "outer_resources_source_gap": "The inline orchestrator was not saved before execution. Parent recalls per-child os.wait4, but exact executed source is unavailable. These CPU/RSS/context-switch fields are retained without comparative qualification; only the unchanged original case sampler supplies quantitative resource comparison.",
                "original_case_sampler_sha256": metrics_digest,
                "sampler_source_custody": "Git source equals B and tools/ is protected by original before/after clean-source gates; the original input-hash dictionary does not list this sampler separately"}
        case = receipt["cases"][1]
        item["case_resources"] = sampled_resources(case["process"].get("process_tree_resources", {}))
        if report["status"] == "PASS":
            raw = (folder / "original" / case["relative_directory"] / case["process"]["log"]).read_text()
            require("llvmpipe" in raw and "SCRIPT ERROR:" not in raw and "\nERROR:" not in raw, "Actual software NativeGL log differs")
            terminal = [strict_json(line[len(TERMINAL):]) for line in raw.splitlines() if line.startswith(TERMINAL)][0]
            item["observed_work"] = report["phase_account"]["work"]
            growth = report["phase_account"]["phases"]["growth"]
            item["original_growth_frame_observation"] = {
                "play_seconds": growth["wall_seconds"],
                "observed_native_ticks": item["observed_work"]["growth"]["completed_ticks"],
                "frame_distribution": growth["frame_distribution"],
                "latest_tick_samples": growth["latest_tick_samples"],
                "scope": "Original process-frame intervals observed during unchanged Play; neither GPU execution durations nor physical display-present counts. No raw interval vector or p99 is available."}
            item["manual_counter_sequences"] = {}
            for phase in ("mature-before-cut", "damage-response", "mature-after-cut"):
                samples = [sample for sample in terminal["samples"] if sample["phase"] == phase]
                keys = ("visited_cells", "scheduled_jobs", "eligible_cores", "moves")
                item["manual_counter_sequences"][phase] = {
                    "steps": len(samples), "counter_only_sequence_sha256": digest([{k: sample[k] for k in keys} for sample in samples]),
                    "actual_tick_sequence_sha256": digest([sample["tick"] for sample in samples]),
                    "work_totals": {k: sum(sample[k] for sample in samples) for k in keys}}
        arms.append(item)
    complete = len(arms) == 4
    passes = all(x["status"] == "PASS" for x in arms)
    comparable = complete and passes
    work_same = comparable and len({digest(x["observed_work"]) for x in arms}) == 1
    manual_same = comparable and len({digest(x["manual_counter_sequences"]) for x in arms}) == 1
    populations = {}
    for arm in ("B", "C"):
        selected = [x for x in arms if x["arm"] == arm]
        populations[arm] = {"original_passes": sum(x["status"] == "PASS" for x in selected),
                           "case_seconds": distribution([x["case_seconds"] for x in selected], "seconds"),
                           "case_cpu_seconds": distribution([x["case_resources"]["cpu_seconds"] for x in selected
                               if x["case_resources"]["available"]], "CPU seconds across all process threads"),
                           "duration_scope": "All available observed outcomes, including adverse/censored cases; not an equal-work speedup estimate"}
    return {"schema": "cybersand.006c.independent-whole-original-bccb.v1",
            "status": "INCOMPLETE" if not complete else "ALL_ORIGINALS_PASS" if passes else "ORIGINAL_ADVERSE_OUTCOME",
            "independent_reader_sha256": sha(Path(__file__)), "plan_sha256": sha(plan_path), "balanced_sha256": sha(balanced_path),
            "host": balanced["host"], "arms": arms, "populations": populations,
            "original_growth_frame_observations": [{"index": item["index"], "arm": item["arm"],
                **item["original_growth_frame_observation"]} for item in arms if "original_growth_frame_observation" in item],
            "balance_custody": "Same-host identity and sequential source/launch/process receipts are joined; the inline outer controller's exact source is not archived. This limitation does not alter the original source-pinned case runner or its process sampler.",
            "balanced_population_complete": complete, "all_observed_work_summaries_identical": work_same,
            "all_complete_manual_counter_sequences_identical": manual_same,
            "full_native_8_byte_cell_state_identity_available": False,
            "same_host_equal_work_causal_speedup_qualified": False,
            "scope": "Unchanged original Linux domain OFF Mature cases, same-host B/C/C/B, original 1200-second deadline. Independent actual source/runtime/config/PNG/work replay. Physical NVIDIA and Windows ANGLE acceptance remain separate.",
            "causal_limit": "Original growth samples only the latest native publication once per frame; material censuses and selected cut regions are not full 8-byte Cell identity. Differences in actual growth ticks, damage Steps, manual counters or physical summaries disqualify equal-work application acceleration. Even matching retained summaries do not supply missing complete physical/native-work identities.",
            "timing_limit": "Original growth retains p50/p95/worst but no raw frame vector or p99. Step residual includes native pacing and owner/render observation. Sampled case CPU and outer descendant CPU have distinct scopes; neither is GPU execution time."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = read(args.directory.resolve(), args.source_root.resolve())
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n")
    print(json.dumps({k: result[k] for k in ("status", "balanced_population_complete", "all_observed_work_summaries_identical",
        "all_complete_manual_counter_sequences_identical", "same_host_equal_work_causal_speedup_qualified")}))
