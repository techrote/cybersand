"""Reproduce the original #849 measurements without rewriting original evidence.

Input is the extracted, independently downloaded artifacts from run46767083098,
with their original artifacts.json listing and adjacent ZIPs. No engine runs.
"""
from __future__ import annotations

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import subprocess

import benchmark
import draw_probe


RUN = 46767083098
SOURCE = "8f44c4fda235bdf9b845cc4792b37e524d078694"
TREE = "c62529bdf382bc23ceaf2f39f7815dea38ff8e24"
ROOT = Path(__file__).resolve().parents[2]
BASE_URL = f"https://github.com/techrote/cybersand/actions/runs/{RUN}"


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load(path: Path):
    return json.loads(path.read_bytes())


def require(value, message):
    if not value:
        raise ValueError(message)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence-root", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    root = args.evidence_root.resolve()
    require(not args.output.exists(), "Preserve existing reductions; choose a new output path")
    reducer_inputs = {}
    for name in ("benchmark.py", "common.py", "draw_probe.py"):
        path = "tools/wb_ergonomics/" + name
        committed = subprocess.check_output(["git", "-C", str(ROOT), "show", SOURCE + ":" + path], timeout=60)
        require(committed == (ROOT / path).read_bytes(), "Original evidence reader changed: " + path)
        reducer_inputs[path] = hashlib.sha256(committed).hexdigest()
    artifacts = []
    campaigns = []
    primary_counts = {"linux": {"measured_enabled": 0, "above_budget": 0},
                      "windows": {"measured_enabled": 0, "above_budget": 0}}
    populations = {"primary_including_cadence_controls": 0, "descriptive_surveys": 0,
                   "blueprint_pilots": 0, "draw_diagnostics": 0}
    for artifact in load(root / "artifacts.json")["artifacts"]:
        archive = root / (artifact["name"] + ".zip")
        folder = root / artifact["name"]
        if not archive.exists():
            continue
        require(sha(archive) == artifact["digest"].removeprefix("sha256:"), "ZIP identity differs")
        require(archive.stat().st_size == artifact["size_in_bytes"], "ZIP size differs")
        artifacts.append({"id": artifact["id"], "name": artifact["name"], "bytes": archive.stat().st_size,
                          "sha256": sha(archive), "url": BASE_URL + "/artifacts/" + str(artifact["id"])})
        for summary_path in sorted(folder.rglob("summary.json")):
            original_bytes = summary_path.read_bytes()
            original = json.loads(original_bytes)
            if "workloads" not in original and "diagnostic" not in original.get("status", ""):
                continue
            registration = load(summary_path.parent / "registration.json")
            require(registration["source"] == {"source_commit": SOURCE, "source_tree": TREE}, "Wrong original source")
            is_draw = "workloads" not in original
            verified = draw_probe.verify(summary_path.parent) if is_draw else benchmark.verify(summary_path.parent)
            require(verified["arms"] == original["arms"] and verified["errors"] == original["errors"],
                    "Replayed numerical results differ from original summary")
            require(summary_path.read_bytes() == original_bytes, "Original summary was rewritten")
            platform_name = "windows" if "windows" in artifact["name"] else "linux"
            kind = ("draw_diagnostics" if is_draw else "blueprint_pilots" if registration.get("blueprint_pilot")
                    else "descriptive_surveys" if registration.get("breadth_survey")
                    else "primary_including_cadence_controls")
            passing = [arm for arm in original["arms"] if arm["status"] == "pass"]
            populations[kind] += len(passing)
            row = {"artifact_id": artifact["id"], "artifact_url": BASE_URL + "/artifacts/" + str(artifact["id"]),
                   "summary_path": str(summary_path.relative_to(folder)), "summary_sha256": sha(summary_path),
                   "registration_sha256": sha(summary_path.parent / "registration.json"),
                   "platform": platform_name, "kind": kind, "source": registration["source"],
                   "engine": registration["engine"], "runtime": registration["runtime"],
                   "status": original["status"], "errors": original["errors"],
                   "recorded_attempts": len(original["arms"]), "measured_arms": len(passing),
                   "registered_arms": len(registration["schedule"]), "raw_summary_replay_equal": True,
                   "arms": original["arms"]}
            if not is_draw:
                row.update(presentation_mode=original["presentation_mode"], budgets=original["budgets"],
                           workloads={name: {key: value for key, value in data.items() if key != "pairs"}
                                      for name, data in original["workloads"].items()},
                           blueprint_pilot={key: value for key, value in original["blueprint_pilot"].items()
                                            if key not in ("off", "on")})
                for arm in row["arms"]:
                    if arm["status"] != "pass":
                        continue
                    raw = load(summary_path.parent / arm["id"] / "measurement.json")
                    before, after = raw["observer_start"], raw["observer_end"]
                    frames = len(raw["frame_intervals_ms"])
                    arm["elapsed_wall_regions_ms_per_callback"] = {
                        name: (after[field] - before[field]) / 1000.0 / frames
                        for name, field in (("scheduled_processing", "processing_cpu_usec"),
                                            ("sampling_nested_in_processing", "sampling_cpu_usec"),
                                            ("acquisition_nested_in_sampling", "acquisition_wall_usec"),
                                            ("model_nested_in_sampling", "model_wall_usec"),
                                            ("presentation_nested_in_processing", "presentation_cpu_usec"),
                                            ("draw_submission_separate", "draw_submission_cpu_usec"))}
                    if kind == "primary_including_cadence_controls" and arm["registered"]["overlay"] and not arm["registered"]["separated"]:
                        primary_counts[platform_name]["measured_enabled"] += 1
                        if arm["metrics"]["observer_cpu_mean_ms_per_frame"] > row["budgets"]["observer_cpu_mean_ms_per_frame"]:
                            primary_counts[platform_name]["above_budget"] += 1
            campaigns.append(row)
    require(len(campaigns) == 12 and len(artifacts) == 11, "Original measured evidence inventory is incomplete")
    require(populations == {"primary_including_cadence_controls": 116, "descriptive_surveys": 24,
                            "blueprint_pilots": 4, "draw_diagnostics": 10}, "Measured population changed")
    micro = root / "wb-modes-windows-micro-46767083098-1/mode-acquisition.json"
    failure_log = (micro / "lfs-pull-1.log").read_text()
    require("Access is denied" in failure_log, "Original Micro input failure not recovered")
    result = {"schema": "workbench-production-002-netgraph-recovered-v1",
              "recovered_utc": datetime.now(timezone.utc).isoformat(),
              "disposition": "HOLD — PERFORMANCE QUALIFICATION", "primary_workbench_adoption": False,
              "run_id": RUN, "run_url": BASE_URL, "source_commit": SOURCE, "source_tree": TREE,
              "new_engine_executions_in_this_recovery": 0,
              "scope": "Read-only verified recovery of original hosted graphical evidence. Counts are distinct evidence inventories, never pooled observations. Historical CPU-named fields measure elapsed wall regions, not operating-system CPU consumption or GPU work.",
              "reader_source_commit": SOURCE, "reader_sha256": reducer_inputs,
              "artifacts": artifacts, "campaigns": campaigns, "distinct_measured_arms": sum(populations.values()),
              "populations": populations, "primary_enabled_budget_counts": primary_counts,
              "input_preparation_failure": {"job_id": 143071699654, "artifact_id": 15549714519,
                   "job_url": BASE_URL + "/job/143071699654", "measurement_windows": 0,
                   "classification": "exact_input_materialization_failure",
                   "error": load(micro / "receipt.json")["error"], "original_lfs_stderr": failure_log,
                   "receipt_sha256": sha(micro / "receipt.json"), "lfs_log_sha256": sha(micro / "lfs-pull-1.log")},
              "laboratory_startup_failure": {"job_id": 143071699653, "artifact_id": 15553274036,
                   "job_url": BASE_URL + "/job/143071699653", "arm": "actors-pair4-off", "overlay": False,
                   "failed_assertion": "ordinary native Workbench startup", "failed_arm_measurement_windows": 0,
                   "successful_measurement_windows_before_failure": 14, "attempted_arms": 15, "registered_arms": 17,
                   "classification": "application_readiness_failure_before_timed_window; underlying cause unclassified"},
              "historical_796": {"application_commit": "421376abe3ce60b33368c9822f6b25c3d3765edd",
                   "archival_commit": "16ec87059af34637e33e438fa556a6f6792d2689", "distinct_measured_arms": 191,
                   "disposition": "REPAIR / Draft / HOLD", "windows_primary_budget_failures": 9,
                   "windows_primary_measured_enabled": 32,
                   "source_url": "https://github.com/techrote/cybersand/blob/16ec87059af34637e33e438fa556a6f6792d2689/docs/audits/2026-11-29-wb-ergonomics-002/numerical-disposition.md",
                   "adverse_results_retained": True, "controlled_before_after_speedup_established": False},
              "continuous_preflight": load(root / "continuous-precondition.json")}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"campaigns": len(campaigns), "measured_arms": result["distinct_measured_arms"],
                      "primary_enabled_budget_counts": primary_counts, "output": str(args.output)}))


if __name__ == "__main__":
    main()
