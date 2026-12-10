#!/usr/bin/env python3
"""Assemble the donor handoff from named, independently retained receipts.

This records adjudication and source custody. It does not replace any original
admission reader or convert a historical replay into a new execution.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess


BASE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
NATIVE = "02ee99eb882890301af2946c4566ab8b64e587eb"
APPLICATION = "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
PRODUCTION_PATHS = (
    "godot/native_extension/register_types.cpp",
    "godot/native_extension/cyber_native_cadence_wait.hpp",
    "godot/native_extension/cyber_native_owner_policy.hpp",
    "godot/native_extension/scheduler_deadline_wait.hpp",
    "godot/native_extension/worker_owner_priority_scope.hpp",
    "godot/scripts/simulation_worker.gd",
)
RECEIPTS = {
    "original72_parent_replay": "evidence/parent/originals-02ee-independent-v2.json",
    "genuine_producers": "evidence/qualification/production-02ee-independent-producers-v3.json",
    "production112_outer": "evidence/qualification/production-02ee-all-independent.json",
    "primary_step1024_outer": "evidence/qualification/step-02ee-independent-custody-v2.json",
    "actual_world64_outer": "evidence/qualification/population-02ee-independent-v2.json",
    "quiescent_windows_outer": "evidence/qualification/quiescence-33617-production-independent-v2.json",
    "original_focused_policy_outer": "evidence/qualification/graphical-02ee-focused-independent-v2.json",
    "original_domain_off_policy_outer": "evidence/qualification/graphical-02ee-domain-off-independent.json",
    "separate_quiescent_focused_outer": "evidence/qualification/quiescence-33617-focused-independent-v2.json",
    "native_guard_sanitizers": "evidence/qualification/owner-policy-native-final-comment/qualification.json",
    "final_deadline_helper_sanitizers": "evidence/qualification/deadline-promoted/qualification.json",
    "final_deadline_helper_applicability": "evidence/qualification/deadline-final-source-applicability.json",
    "scientific_native_source_join": "evidence/qualification/scientific-02ee99eb/scientific-source-result-join.json",
    "scientific_gds_source_join": "evidence/qualification/scientific-33617b3f/scientific-source-result-join.json",
    "actual_reversal": "evidence/hosted/priority-reversal-independent-review.json",
    "quiescent_linux_initial": "evidence/scheduler/pause-quiescence-local/qualification.json",
    "quiescent_linux_strict": "evidence/scheduler/pause-quiescence-local/strict-step-replay.json",
    "quiescent_linux_cost": "evidence/scheduler/pause-quiescence-cost/cost-summary.json",
    "quiescent_native157_equivalence": "evidence/scheduler/quiescence-native157-equivalence.json",
    "separate_step_source_cause": "evidence/parent/step-pause-source-join.json",
    "recovery_verifier_controls": "evidence/scheduler/recovery-verifier-raw-history-controls.json",
    "historical_recovery_pack_verification": "evidence/scheduler/historical-intake-pack-verification.json",
    "recovery_verifier_independent_source_review": "evidence/qualification/recovery-verifier-independent-source-review.json",
}


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--workspace", type=Path, required=True)
    p.add_argument("--repo", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--created-utc", required=True)
    p.add_argument("--graphical-adjudication", type=Path)
    p.add_argument("--final", action="store_true")
    args = p.parse_args()
    root, repo = args.workspace.resolve(), args.repo.resolve()

    def git(*words: str) -> bytes:
        return subprocess.check_output(["git", *words], cwd=repo)

    def sha(path: Path) -> str:
        with path.open("rb") as f:
            return hashlib.file_digest(f, "sha256").hexdigest()

    def identity(commit: str) -> dict:
        return {"commit": commit, "tree": git("rev-parse", commit + "^{tree}").decode().strip()}

    receipts = {name: {"path": relative, "bytes": (root / relative).stat().st_size,
                       "sha256": sha(root / relative)} for name, relative in RECEIPTS.items()}
    provenance_path = root / "evidence/hosted/production-48586115226/16425640956/candidate-provenance.json"
    provenance = json.loads(provenance_path.read_text())
    assert provenance["source_commit"] == provenance["build_commit"] == NATIVE
    assert len(provenance["source_inputs"]) == 157
    inputs = provenance["source_inputs"]
    for path, expected in inputs.items():
        assert hashlib.sha256(git("show", APPLICATION + ":" + path)).hexdigest() == expected, path
    production = [{"path": path, "git_blob": git("rev-parse", APPLICATION + ":" + path).decode().strip(),
                   "sha256": hashlib.sha256(git("show", APPLICATION + ":" + path)).hexdigest()}
                  for path in PRODUCTION_PATHS]
    population = json.loads((root / RECEIPTS["actual_world64_outer"]).read_text())
    assert population["all_protected_fields_equal"] is False
    differences = population["participation_differences_preserved"]
    assert [x["width"] for x in differences] == [8, 10, 12, 13, 21, 26, 32]
    profile = json.loads((repo / "tools/admission_003/native_cadence_006b/qualification_windows_profile.json").read_text())
    graphical = {"status": "PENDING", "original_watchdog_seconds": 1200,
                 "original_routes": ["focused-megaflora", "explicit-domain-off"],
                 "primary_run": 48586115226, "separate_quiescent_followup_run": 48596112930}
    if args.graphical_adjudication:
        graphical = json.loads(args.graphical_adjudication.read_text())
        receipts["final_graphical_adjudication"] = {"path": str(args.graphical_adjudication.resolve().relative_to(root)),
            "sha256": sha(args.graphical_adjudication), "bytes": args.graphical_adjudication.stat().st_size}
    assert not args.final or graphical["status"] != "PENDING", "Do not finalize while original graphical outcomes are pending"
    result = {
        "schema": "cybersand.admission003.native-cadence006b.handoff.v1",
        "mission": "ADMISSION-003-NATIVE-CADENCE-RENAISSANCE-006B",
        "created_utc": args.created_utc,
        "document_state": "FINAL_DONOR_HANDOFF" if args.final else "WORKING_HANDOFF_PENDING_ORIGINAL_GRAPHICAL_ADJUDICATION",
        "disposition": "Experimental / Draft / HOLD",
        "repository": "https://github.com/techrote/cybersand",
        "assigned_branch": "renaissance/admission-003-native-cadence-006b",
        "principal_pr": 966,
        "principal_admission_granted": False,
        "merge_or_ready_performed": False,
        "principal_or_sibling_branches_changed": False,
        "canonical_runtime_pointers_changed": False,
        "separate_codex_or_work_mission_launched": False,
        "actual_specialist_count": 3,
        "sources": {
            "baseline_application": identity(BASE),
            "baseline_genuine_native": "5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
            "retained_rapier": "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52",
            "qualified_cadence_application_and_compiled_source": identity(NATIVE),
            "separate_selected_step_application": identity(APPLICATION),
            "local_quiescence_application": identity("011fd93ae861f56dea075a405c91184202ea966c"),
            "local_cost_observer_application": identity("8fb73be009113ebe4e40646659a8a6b7466afee3"),
            "windows_quiescence_observer": identity("87be82aea6195a9af18a098f096df35d8f1395b0"),
            "traced_causal_application": identity("3d15bff1bc6cb6c0016a041f552d9fb77f1de0f9"),
            "evidence_assembly_basis": identity(git("rev-parse", "HEAD").decode().strip()),
            "separation": "Actual application, compiled native inputs, external observers and later evidence commits are independent identities; no old binary is attributed to changed native inputs.",
        },
        "native_build": {
            "run_id": 48586115226, "source": NATIVE,
            "compiled_input_count": 157, "compiled_inputs": inputs,
            "fresh_translation_units_per_platform": 19,
            "fresh_links_per_platform": 1,
            "windows": {"artifact_id": 16425640956, "bytes": 7984640,
                "sha256": "f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad",
                "artifact_sha256": "92dd80caf90e9e14a266f01a5daa8b3351b77142d7a4baf8370576752d36978c"},
            "linux": {"artifact_id": 16424516814, "bytes": 6827600,
                "sha256": "f40a3147e54539359e92b10c0c3f914de0cc91f26eac8b246983892e244ec314",
                "artifact_sha256": "97afc98db49bc5ea7e7113f7181ef815b219fe52f57092aa2828e041bc6798a3"},
            "gds_followup_rebuild_claimed": False,
            "gds_followup_reuse": "Unchanged strict verifier on sealed02ee plus separate equality of all157 native inputs/support and four actual binaries in33617; immutable manifest not rewritten.",
        },
        "production_files": production,
        "configuration": {
            "unchanged_defaults": {"owner_policy": "normal", "cadence_mode": "published_poll", "step_quiescence": False, "scope_trace": False},
            "recommended_windows_cadence_donor": {"CYBERSAND_NATIVE_OWNER_POLICY": "owner_plus_one", "CYBERSAND_NATIVE_CADENCE_MODE": "published_poll"},
            "separate_step_owner_status_option": {"CYBERSAND_NATIVE_STEP_QUIESCENCE": "1"},
            "remaining_deadline_wait": {"mode": "interruptible_remaining_deadline", "selection": "Experimental independent option; not globally selected"},
            "other_retained_discriminators": ["native_inner_poll", "interruptible_sliced_deadline"],
            "default_or_canonical_promotion": False,
        },
        "causal_findings": {
            "actual_timer_path_run": 48559922878,
            "successful_helper_calls_arms_waits": 884537,
            "fallback_entries": 0,
            "high_resolution_timer_already_present": True,
            "actual_owner_reversal_run": 48582678820,
            "wall_ready_to_running_p99_ms_before_active_restored": [58.3314, 0.0348, 58.4104],
            "complete_scheduler_chains_independently_replayed": 16500,
            "kernel_timer_expiration_timestamp_observed": False,
            "every_historical_gap_attributed": False,
            "required_pacing_preserved": True,
        },
        "production_fixed_work": {
            "application": NATIVE, "run_id": 48586115226,
            "actual_processes": 112, "same_host_abba_groups": 28,
            "measured_ticks": 67200, "warmup_ticks": 13440,
            "windows_angle_processes": 48, "windows_headless_processes": 32, "linux_headless_processes": 32,
            "physical_work_equal_within_each_group": True,
            "actual_owner_policy_populations": {
                "windows_applied_plus_one": {"processes": 48, "all_measured_work_covered": True, "all_restored": True},
                "windows_normal": {"processes": 32, "policy_applied": False, "applied_scope_coverage_claimed": False, "read_only_policy_queries": "normal"},
                "linux_inapplicable": {"processes": 32, "normal_requested": 16, "plus_one_requested": 16,
                    "policy_applied": False, "applied_scope_coverage_claimed": False, "observed_windows_policy_available": False},
            },
            "wall_w1_start_gap_p95_ms": {"reference": [59.102, 59.248], "candidate": [17.081, 17.093]},
            "wall_w1_deadline_error_p95_ms": {"reference": [43.731, 44.726], "candidate": [0.773, 0.833]},
            "sandwater_w1_cadence_hz": {"reference": [57.516, 57.874], "candidate": [59.997, 59.998]},
            "sandwater_w1_fixed_work_throughput_ratio": 1.039353649,
            "universal_cpu_frame_or_energy_benefit": False,
            "observed_adverse_results": ["Wall1 owner CPU and cycles increased", "Wall4 and SandWater4 retained frame regressions", "One SandWater4 candidate59.692Hz with one debt reset", "Two policy-only retirements about47ms", "Remaining-wait incremental benefit is mixed"],
            "measurement_scopes": "Native ticks, owner CPU/cycles, broad frame samples, whole-process CPU and ETW states are separately scoped; cycles are not elapsed time or energy.",
        },
        "original_affected_qualification": {
            "cadence_application": NATIVE, "actual_cases": 72,
            "original_cases_per_platform_mode": 18, "platforms": ["Windows", "Linux"],
            "modes": ["published_poll", "interruptible_remaining_deadline"],
            "separate_preflight_processes": 48, "original_registry_authenticated": 705,
            "all705_cases_rerun": False, "duplicate_complete_campaign_launched": False,
            "unchanged_fixture_profile": profile,
            "workbench_wave_assertions": 1274, "workbench_wave_native_ticks": 35,
            "completed_image_step_checks": 33,
            "gds_followup_windows_original_cases": 18, "gds_followup_additional_protocol_checks": 600,
            "gds_local_seven_original_bodies": "Separate bounded local supervisor; not represented as literal original Windows ceilings",
        },
        "native_sanitizers": {
            "final_owner_guard_checks": 11442,
            "final_production_deadline_helper_checks": 687,
            "deadline_applicability": "Actual production include path, six retained binaries/logs and final helper/test/shim bytes freshly joined; no earlier prototype attribution or new execution claim",
            "builds": ["normal", "ASan/UBSan", "TSan"],
            "scope": "Portable and Win32 API-source native harnesses, including actual1..32 concurrent scopes; original unchanged pool/deadline proof separately source-joined",
            "full_godot_or_rapier_sanitizer_claim": False,
            "api_stub_is_windows_kernel_evidence": False,
            "leak_sanitizer_qualified": False,
            "asan_leak_detection": "detect_leaks=0; no LSan acceptance claimed",
        },
        "primary_step_policy_observation": {
            "run_id": 48589240923, "actual_steps": 1024, "actual_processes": 8,
            "observer_render_hz": 60,
            "original_collector_status": "failed: known diagnostic_error false-versus-null observer predicate",
            "derived_addendum_status": "CORRECTED_REPLAY_PASSED",
            "known_refusal_adverse_controls": 71, "original_artifacts_modified": False,
            "angle_water_upload_call_mean_ms_range": [121.90, 138.35],
            "gpu_only_time_claimed": False, "precise_ack_timestamp_claimed": False,
        },
        "quiescent_step_followup": {
            "application": APPLICATION, "compiled_source": NATIVE, "run_id": 48596112930,
            "observer_render_hz": 1,
            "windows_actual_processes": 8, "windows_actual_steps": 1024,
            "linux_two_separate_cohort_steps": 1024,
            "windows_work_image_identity": "8c93693398d858be0eb24de09b4e5211e9562e9189b67137534523f40c7f36c8",
            "headless_false_gallery_per128": {"reference": [125, 124], "candidate": [0, 0]},
            "angle_false_gallery_per128": {"reference": [2, 1], "candidate": [0, 0]},
            "angle_direct_successors": [22, 33], "angle_ordinary_paused_coalescences": [106, 95],
            "linux_helper_median_ms_range": [0.530, 0.742], "linux_helper_elapsed_worst_ms": 12.536,
            "windows_partial_handoff_successor_worst_ms": 75.746,
            "windows_partial_interval_is_full_clone_or_mutex_cost": False,
            "angle_water_owner_cpu_ms": {"reference": [1281.250, 1265.625], "candidate": [1515.625, 1531.250],
                "scope": "Original phase hash-boundary owner accounting, wider than request-to-ACK; Windows counter resolution unknown"},
            "latency_or_cpu_saving_claimed": False,
            "immutable_ticking_predecessor_and_old_pause_ack_preserved": True,
            "new_native_tick_or_render_exchange": False,
            "sibling_unticketed_observations_unresolved": 11,
        },
        "scientific_applicability": {
            "fresh_native_and_gds_input_result_joins": True,
            "unchanged_native_core_files": 117, "unchanged_direct_scientific_inputs": 85,
            "historical_process_rows_replayed": 48,
            "historical_rows_are_new_candidate_executions": False,
            "approved_historical_spill_pins": {"primary": 12, "additional": 4},
            "approved_dated_default_off_equalities": 24,
            "approved_dated_checkpoint_physical_hash_equalities": 72,
            "catalogue_bound_liquid_policy_identity_bytes": 32,
            "historical_failures_and_goldens_unchanged": True,
            "historical_participation_differences_retained": 4,
            "new_authorization_inferred": False,
        },
        "actual_world_widths": {
            "run_id": 48590716573, "widths": list(range(1,33)), "actual_processes": 64,
            "within_width_pairs": 32, "measured_ticks": 11520, "warmup_ticks": 7680,
            "physical_work_equal_within_each_pair": True, "all_protected_fields_equal": False,
            "observed_participation_differences": differences,
            "difference_pairs": 7, "individual_counter_inequalities": 10,
            "normalized": False, "additional_scientific_exception": False,
            "cross_width_equality_or_balanced_abba_performance_claim": False,
        },
        "original_graphical_adjudication": graphical,
        "protected_interfaces": {
            "cell_bytes": 8, "rectangle_cap": 32768, "simulation_hz": 60,
            "deadline_interval_usec": 16667, "debt_reset_intervals": 3,
            "native_physical_rules_edited": False,
            "main_live_godot_and_rapier_authority": "unchanged",
            "publication": "Completed image/native generation and physical work retained; optional separately fenced owner-status successor with old pause ACK unchanged",
            "copied_read_only_getters": ["native_cadence_wait_status()", "get_owner_policy_status()"],
            "notification_authority": "A notification only triggers the original authoritative predicate recheck; it never authorizes a tick or acknowledgement",
            "water_solvers_and_accessible_controls": "unchanged",
            "006A": "No shader/compiler/startup ownership changes",
            "006C": "No Main texture/resource/composition edits; explicit upload-call and Step-gallery handoff supplied",
            "007": "Owns merge review, actual canonical runtime selection, combined qualification and final owner admission",
        },
        "unresolved_conditions": [
            "Seven new within-width observed-participation differences; no historical exception broadened",
            "Eleven sibling unticketed Step-gallery observations remain separately unresolved",
            "Workload-specific CPU/frame/retirement costs and owner-status clone/lock tails remain",
            "No direct kernel timer-expiration timestamp or universal host cadence guarantee",
            "Hosted Windows software ANGLE is not physical TITAN RTX owner acceptance",
            "Full graphical adjudication is in its separate section; fixed-work results never stand in for it",
            "Convergence owns default/runtime promotion and combined sibling integration",
        ],
        "receipts": receipts,
        "recovery": {
            "required_base_history": BASE,
            "bundle": "source/006B-B-prerequisite.bundle",
            "manifest": "006B-RECOVERY-MANIFEST.json",
            "archive_hash_and_independent_verification": "Supplied by separate006B-DELIVERY-RECEIPT.json after archive freeze; no circular self-hash",
            "original_bytes_and_refusals_preserved": True,
            "complete_changed_file_inventory": "source/changed-files.json in recovery; selected157 compiled inputs also embedded above",
        },
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False)+"\n")
    print(json.dumps({"path": str(args.output.resolve()), "sha256": sha(args.output), "state": result["document_state"]}))


if __name__ == "__main__":
    main()
