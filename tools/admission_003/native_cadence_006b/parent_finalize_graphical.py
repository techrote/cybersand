#!/usr/bin/env python3
"""Assemble original graphical adjudication from retained qualified receipts.

This additive summary never replaces the original watchdog, semantic readers,
failure statuses or independent source/binary/capture admission.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
APPLICATION = "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
ROUTES = (
    ("focused-megaflora", 16432030951,
     "evidence/parent/original-focused-02ee-phases.json",
     "evidence/qualification/graphical-02ee-focused-independent-v2.json",
     "FOUR_ORIGINAL_NATURAL_COMPLETIONS"),
    ("explicit-domain-off", 16430224440,
     "evidence/parent/original-domain-off-02ee-phases.json",
     "evidence/qualification/graphical-02ee-domain-off-independent.json",
     "TWO_NATURAL_CANDIDATE_COMPLETIONS_TWO_CENSORED_REFERENCE_FAILURES"),
)

def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--created-utc", required=True)
    a = p.parse_args()
    root = a.workspace.resolve()
    receipts, routes = {}, []

    def read(relative):
        path = root / relative
        before = digest(path)
        value = json.loads(path.read_text())
        assert digest(path) == before
        receipts[relative] = {"sha256": before, "bytes": path.stat().st_size}
        return value

    for route, artifact, phase_path, qualification_path, status in ROUTES:
        campaign_path = f"evidence/hosted/graphical-48586115226/{artifact}/original-policy-abba/original-policy-abba.json"
        raw = read(campaign_path)
        phases = read(phase_path)
        q = read(qualification_path)
        assert raw["source"] == phases["source"] == q["source"] == SOURCE
        assert q["tree"] == TREE and q["status"] == status
        assert raw["route"] == phases["route"] == route
        assert raw["original_watchdog_seconds"] == q["original_watchdog_seconds"] == 1200
        assert q["original_campaign_sha256"] == phases["campaign_sha256"] == receipts[campaign_path]["sha256"]
        assert q["artifact"]["id"] == artifact and q["actual_processes"] == 4
        assert len(raw["executions"]) == len(phases["rows"]) == len(q["executions"]) == 4
        rows = []
        for i, (arm, phase) in enumerate(zip(raw["executions"], phases["rows"])):
            assert arm["order"] == phase["order"] == i
            expected_policy = ("normal", "owner_plus_one", "owner_plus_one", "normal")[i]
            assert arm["owner_policy"] == phase["owner_policy"] == expected_policy
            process, summary = arm["process"], phase["phase_summary"]
            assert process["timeout_seconds"] == 1200
            assert process["seconds"] == phase["seconds"]
            assert process["status"] == phase["supervisor_status"]
            assert arm["failed"] == phase["original_arm_failed"]
            assert arm["log_sha256"] == summary["log_sha256"]
            assert arm["selected_environment"]["CYBERSAND_NATIVE_CADENCE_MODE"] == "published_poll"
            completed = process["natural_completion"] is True and process["status"] == "passed"
            row = {
                "arm": ("A1", "B1", "B2", "A2")[i],
                "owner_policy": expected_policy, "original_status": process["status"],
                "natural_completion": completed,
                "observed_process_seconds": process["seconds"],
                "complete_terminal_available": summary["original_terminal_present"],
                "original_failure_preserved": arm["failed"],
                "original_errors": arm["errors"],
                "original_log_sha256": arm["log_sha256"],
                "observed_process_tree_cpu_seconds": phase["sampled_whole_process_tree_cpu_seconds"],
                "cpu_scope": "Observed process-tree counters across the original supervised case, with startup/retirement as observed; not phase or equal-work energy",
            }
            if completed:
                assert not arm["failed"] and summary["reported_ok"] and not summary["failures"]
                assert summary["checks"] == arm["original_mature_terminal"]["checks"]
                assert len(summary["captures"]) == 5
                trace = arm["owner_scope_trace"]
                assert trace["complete_scope_count"] == 1
                row.update(
                    original_checks=summary["checks"],
                    authenticated_captures=summary["captures"],
                    original_watchdog_margin_seconds=round(1200 - process["seconds"], 6),
                    original_growth_windows=summary["play_windows"],
                    adaptive_work_counts=summary["physical_work_counts"],
                    literal_rest_steps=summary["literal_rest_steps"],
                    completed_owner_lifecycle=True,
                )
                if expected_policy == "owner_plus_one":
                    finished = [r for r in trace["raw_rows"] if r["event"] == "finished"]
                    assert len(finished) == 1
                    native = finished[0]["policy"]["native"]
                    assert native["restore_verified"] and native["relative_priority_restored"] and native["handle_closed"]
                    row["applied_policy_restoration_verified"] = True
                else:
                    row["applied_policy_restoration_verified"] = None
            else:
                assert route == "explicit-domain-off" and expected_policy == "normal"
                assert process["status"] == "timeout" and not summary["original_terminal_present"]
                assert arm["failed"] and arm["errors"] == ["ValueError: unfinished original owner scope"]
                row.update(
                    cpu_scope="Observed process-tree counter lower bound from a censored supervised case; no aligned terminal, completed-work CPU, or energy comparison",
                    cpu_bound_kind="lower_bound_without_aligned_terminal",
                    last_retained_progress=summary["last_observed_progress"],
                    last_progress_is_exact_deadline_snapshot=False,
                    actual_final_work_total_available=False,
                    completed_owner_lifecycle=False,
                    applied_policy_restoration_verified=None,
                    censored_reference_completion_seconds=None,
                    diagnostic_clock_limit="Application engine timestamps and supervisor deadline have distinct origins; final log rows can include timeout diagnostic work",
                )
            rows.append(row)
        assert all(r["natural_completion"] for r in rows if r["owner_policy"] == "owner_plus_one")
        routes.append({
            "route": route, "source": SOURCE, "artifact_id": artifact,
            "independent_adjudication": status,
            "original_campaign_status": raw["status"],
            "qualification_receipt": qualification_path,
            "two_candidate_natural_completions": True, "rows": rows,
            "equal_physical_work_speedup_claim": False,
            "same_host_balanced_order": ["normal", "owner_plus_one", "owner_plus_one", "normal"],
        })

    focused_path = "evidence/qualification/quiescence-33617-focused-independent-v2.json"
    q = read(focused_path)
    detail_path = "evidence/hosted/quiescence-focused-detail.json"
    detail = read(detail_path)
    assert q["status"] == "ORIGINAL_FOCUSED_NATURALLY_PASSED"
    assert q["application_source"] == detail["application_source"] == APPLICATION
    assert q["compiled_source"] == detail["compiled_source"] == SOURCE
    assert q["natural_duration_seconds"] == detail["process_seconds"] == 918.481
    assert q["original_campaign_sha256"] == detail["campaign_sha256"]
    assert q["original_watchdog_seconds"] == detail["watchdog_seconds"] == 1200
    result = {
        "schema": "cybersand.006b.parent-original-graphical-adjudication.v1",
        "status": "ADJUDICATED_WITH_ORIGINAL_REFERENCE_FAILURES_PRESERVED",
        "created_utc": a.created_utc,
        "primary_run": 48586115226,
        "primary_original_workflow_conclusion": "failure",
        "original_watchdog_seconds": 1200,
        "primary_actual_processes": 8,
        "primary_natural_completions": sum(r["natural_completion"] for route in routes for r in route["rows"]),
        "primary_censored_reference_failures": 2,
        "selected_policy_candidate_completions": 4,
        "repeatable_candidate_completion_on_both_original_routes": True,
        "all_original_arms_passed": False,
        "routes": routes,
        "separate_quiescent_focused": {
            "run": 48596112930, "application_source": APPLICATION, "compiled_source": SOURCE,
            "observer": detail["observer_source"], "status": q["status"],
            "actual_processes": 1, "seconds": 918.481,
            "checks": detail["checks"], "authenticated_captures": len(detail["captures"]),
            "watchdog_margin_seconds": detail["deadline_margin_seconds"],
            "qualification_receipt": focused_path, "detail_receipt": detail_path,
            "same_host_equal_work_speedup_claim": False, "isolated_quiescence_causal_credit": False,
        },
        "fixed_work_equality_or_speedup_ratio_claimed_for_original_routes": False,
        "unmodified_B_pass_claimed": False,
        "source_watchdog_original_status_or_capture_bytes_modified": False,
        "physical_owner_platform_acceptance": False,
        "reference_timeouts_converted_to_completion_estimates": False,
        "required_pacing_and_completed_image_authority_preserved": True,
        "receipts": receipts,
        "reader_sha256": digest(Path(__file__)),
    }
    assert result["primary_natural_completions"] == 6
    assert result["separate_quiescent_focused"]["authenticated_captures"] == 5
    a.output.parent.mkdir(parents=True, exist_ok=True)
    assert not a.output.exists(), "Preserve any earlier final adjudication separately"
    a.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"output": str(a.output), "sha256": digest(a.output), "status": result["status"]}))

if __name__ == "__main__":
    main()
