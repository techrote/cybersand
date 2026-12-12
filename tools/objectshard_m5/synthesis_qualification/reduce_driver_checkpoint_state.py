#!/usr/bin/env python3
"""Reduce the bounded Water-driver checkpoint comparison independently."""

from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path


CASES = {
    "unconfigured_immediate": (0, False, False),
    "unconfigured_delayed": (7, False, False),
    "configured_disabled_delayed": (7, True, False),
    "unconfigured_delayed_restart": (7, False, True),
}
DEFECTS = {"nonbool_string", "nonbool_integer", "settings", "phase", "last_tick",
           "ticks", "applied_flux", "last_delta", "last_result"}
QUANTITY = "25924320"
DEFAULT_SETTINGS = {"amplitude": 0.0, "current": 0.0, "enabled": False,
                    "period_ticks": 180, "region": "[P: (0, 0), S: (0, 0)]"}
ENABLED_SETTINGS = {"amplitude": 6.0, "current": 0.25, "enabled": True,
                    "period_ticks": 96, "region": "[P: (416, 256), S: (8, 96)]"}
SOURCE_KEYS = ("before_capture", "reopened_source", "before_enable_source", "enabled_source")


def require(condition: bool, reason: str) -> None:
    if not condition:
        raise ValueError(reason)


def observation(value: dict) -> None:
    require(set(value) == {"hash", "water", "phase", "driver_ticks", "last_delta_flux",
                           "applied_flux", "settings"}, "Actual native/actuator observation is incomplete")
    require(isinstance(value["hash"], str) and len(value["hash"]) == 16
            and all(c in "0123456789abcdef" for c in value["hash"]), "Native physical hash is absent")
    require(value["water"] == QUANTITY, "Actual native Water custody changed")
    require(all(type(value[k]) is int and value[k] >= 0 for k in
                ("phase", "driver_ticks", "last_delta_flux", "applied_flux")),
            "Observed actuator phase or counters are absent")
    require(isinstance(value["settings"], dict), "Observed driver configuration is absent")


def population(report: dict, checks: int) -> dict:
    require(report.get("checks") == checks and report.get("failures") == [],
            "Engine setup or explicit assertion failed")
    rows = report["records"]
    require(len(rows) == 4 and {r["label"] for r in rows} == set(CASES),
            "The original four-case population is missing or duplicated")
    result = {r["label"]: r for r in rows}
    for label, row in result.items():
        dormant, configured, restart = CASES[label]
        require(row["dormant_ticks_after_reopen"] == dormant
                and row["configured_disabled"] is configured and row["restart"] is restart
                and row["capture_tick"] == 24, "Original capture and first-enable case changed")
        command = dict(ENABLED_SETTINGS)
        if restart:
            command["restart"] = True
        require(row["same_enable_command"] == command, "The actual enable input changed")
        for key in SOURCE_KEYS + ("reopened_target", "before_enable_target", "enabled_target"):
            observation(row[key])
        require(row["before_capture"] == row["reopened_source"] == row["reopened_target"],
                "Capture or initial reopen changed native or actuator state")
        before_settings = dict(ENABLED_SETTINGS, enabled=False) if configured else DEFAULT_SETTINGS
        require(row["before_capture"]["settings"] == before_settings
                and row["before_capture"]["phase"] == (24 if configured else 0)
                and row["before_enable_source"]["phase"] == (31 if configured else 0)
                and row["enabled_source"]["phase"] == (31 if configured else 0)
                and row["enabled_source"]["settings"] == ENABLED_SETTINGS,
                "Source configuration or first-enable phase changed")
        steps = row["continued"]
        require(len(steps) == 4 and [s["step"] for s in steps] == [1, 2, 3, 4],
                "Four actual native continuation steps are required")
        for step in steps:
            observation(step["source"])
            observation(step["target"])
            require(step["source"]["driver_ticks"] == step["step"]
                    and step["source"]["phase"] == row["enabled_source"]["phase"] + step["step"]
                    and step["source"]["settings"] == ENABLED_SETTINGS,
                    "Source semantic driver trajectory differs")
    return result


def paired(rows: dict) -> None:
    for row in rows.values():
        for stage in ("reopened", "before_enable", "enabled"):
            require(row[stage + "_source"] == row[stage + "_target"],
                    f"{row['label']}: restored {stage} phase/native observation differs")
        for step in row["continued"]:
            require(step["source"] == step["target"],
                    f"{row['label']}: actual continued native/actuator state differs")


def custody(value: dict, tick: int, reservation: int) -> None:
    observation(value["native"])
    require(type(value["generation"]) is int and value["generation"] > 0
            and value["native_mask_reserved"] == reservation,
            "Live generation or native occupancy reservation differs")
    require(value["flooding"] == {"cell_count": 168, "generation": value["generation"],
                                 "owners": [], "quantity": 0, "tick": tick, "version": 1},
            "Dry compartment custody or completed frontier differs")


def validate(evidence: dict) -> dict:
    baseline = population(evidence["baseline_probe"], 199)
    candidate = population(evidence["candidate_probe"], 199)
    state = evidence["candidate_state"]
    population(state, 312)
    paired(candidate)
    require(state["records"] == evidence["candidate_probe"]["records"],
            "The focused fixture differs from the unchanged original comparison")

    # Preserve the observed negative: engine exit and setup assertions never
    # established first-enable equality on the frozen predecessor.
    delayed = baseline["unconfigured_delayed"]
    require(delayed["before_enable_source"]["phase"] == 0
            and delayed["before_enable_target"]["phase"] == 7
            and delayed["before_enable_source"]["hash"] == delayed["before_enable_target"]["hash"],
            "The authentic delayed first-enable counterexample is absent")
    require([(r["source"]["last_delta_flux"], r["target"]["last_delta_flux"])
             for r in delayed["continued"]] == [(1024, 8192), (2048, 9216), (3072, 10240), (4096, 11264)]
            and all(r["source"]["hash"] != r["target"]["hash"] for r in delayed["continued"]),
            "The observed baseline actuator and native divergence was lost")
    try:
        paired(baseline)
    except ValueError as error:
        baseline_rejection = str(error)
    else:
        raise ValueError("Independent continuity oracle accepted the original exit0 negative")

    # The correction may change the restored unconfigured actuator; it cannot
    # change the original World, the unaffected controls or the submitted input.
    for label, before in baseline.items():
        after = candidate[label]
        require(all(before[k] == after[k] for k in SOURCE_KEYS)
                and [s["source"] for s in before["continued"]] == [s["source"] for s in after["continued"]],
                "Candidate changed an original source trajectory")
        require(before["reopened_target"] == after["reopened_target"],
                "Candidate changed the initial native reopen")
        if label in ("unconfigured_immediate", "configured_disabled_delayed"):
            require(before == after, "An unaffected native/driver control changed")
        else:
            expected = dict(before["before_enable_target"], phase=0)
            require(after["before_enable_target"] == expected,
                    "Dormant correction changed more than the unconfigured phase")
        if label == "unconfigured_delayed_restart":
            require(before["enabled_target"] == after["enabled_target"]
                    and before["continued"] == after["continued"], "Explicit restart control changed")

    refusals = state["refusals"]
    rows = refusals["rows"]
    require(len(rows) == 9 and {r["defect"] for r in rows} == DEFECTS,
            "Malformed configured-state population is missing or duplicated")
    retained = rows[0]["before"]
    custody(retained, 16, 224)
    require(retained["native"]["phase"] == retained["native"]["driver_ticks"]
            == retained["native"]["last_delta_flux"] == retained["native"]["applied_flux"] == 0
            and retained["native"]["settings"] == DEFAULT_SETTINGS,
            "Canonical false marker did not restore an unconfigured actuator")
    for row in rows:
        custody(row["before"], 16, 224)
        custody(row["after"], 16, 224)
        require(type(row["token"]) is int and row["token"] == 0
                and row["before"] == row["after"] == retained,
                "Malformed capsule was admitted or mutated actual live custody")
        expected_reason = "must be boolean" if row["defect"].startswith("nonbool_") else "canonical defaults and zero counters"
        require(isinstance(row["reason"], str) and expected_reason in row["reason"],
                "Configured-state refusal does not report its actual boundary")

    next_tick = refusals["next_tick"]
    custody(next_tick["source"], 17, 512 * 512)
    custody(next_tick["target"], 17, 224)
    require(next_tick["source"]["native"] == next_tick["target"]["native"]
            and next_tick["source"]["flooding"] == next_tick["target"]["flooding"]
            and next_tick["target"]["generation"] == retained["generation"]
            and next_tick["target"]["native"]["phase"] == 0,
            "Refusals changed the subsequent native or actuator continuation")

    legacy = refusals["legacy"]
    require(type(legacy["token"]) is int and legacy["token"] > 0
            and legacy["before"] == retained, "Missing-marker legacy checkpoint was not restored")
    custody(legacy["after"], 18, 224)
    require(legacy["after"]["generation"] == legacy["before"]["generation"]
            and legacy["after"]["native"]["phase"] == 2
            and legacy["after"]["native"]["driver_ticks"] == 0
            and legacy["after"]["native"]["last_delta_flux"] == 0
            and legacy["after"]["native"]["applied_flux"] == 0
            and legacy["after"]["native"]["settings"] == DEFAULT_SETTINGS,
            "Missing-marker legacy configured semantics changed")
    return {"schema": "cybersand.water-driver-checkpoint.independent-reduction.v1", "ok": True,
            "original_probe_checks": 199, "focused_engine_checks": 312,
            "actual_cases": 4, "exact_enabled_native_continuation_steps": 16,
            "original_source_observations_preserved": 32, "malformed_capsules_refused": 9,
            "actual_native_water_quantity": int(QUANTITY), "next_tick_after_refusals_exact": True,
            "legacy_missing_marker_phase_after_two_ticks": 2,
            "baseline_exit0_negative_rejected": True, "baseline_rejection": baseline_rejection}


def adverse_controls(evidence: dict) -> list[str]:
    controls = [
        ("missing_case", lambda e: e["candidate_probe"]["records"].pop()),
        ("duplicate_case", lambda e: e["candidate_probe"]["records"][1].__setitem__("label", "unconfigured_immediate")),
        ("changed_dormant_interval", lambda e: e["candidate_probe"]["records"][1].__setitem__("dormant_ticks_after_reopen", 0)),
        ("changed_capture_tick", lambda e: e["candidate_probe"]["records"][0].__setitem__("capture_tick", 0)),
        ("changed_enable_command", lambda e: e["candidate_probe"]["records"][3]["same_enable_command"].__setitem__("restart", False)),
        ("restored_wrong_phase", lambda e: e["candidate_probe"]["records"][1]["before_enable_target"].__setitem__("phase", 7)),
        ("continued_native_divergence", lambda e: e["candidate_probe"]["records"][1]["continued"][0]["target"].__setitem__("hash", "0" * 16)),
        ("continued_water_loss", lambda e: e["candidate_probe"]["records"][1]["continued"][0]["target"].__setitem__("water", "0")),
        ("continued_input_divergence", lambda e: e["candidate_probe"]["records"][1]["continued"][0]["target"].__setitem__("last_delta_flux", 8192)),
        ("source_trajectory_changed", lambda e: alter_both_source_and_target(e)),
        ("missing_continued_step", lambda e: e["candidate_probe"]["records"][0]["continued"].pop()),
        ("focused_probe_disagreement", lambda e: e["candidate_state"]["records"][0]["continued"][0]["target"].__setitem__("phase", 99)),
        ("missing_refusal", lambda e: e["candidate_state"]["refusals"]["rows"].pop()),
        ("malformed_capsule_admitted", lambda e: e["candidate_state"]["refusals"]["rows"][0].__setitem__("token", 1)),
        ("refusal_changed_native", lambda e: e["candidate_state"]["refusals"]["rows"][0]["after"]["native"].__setitem__("hash", "0" * 16)),
        ("refusal_changed_generation", lambda e: e["candidate_state"]["refusals"]["rows"][0]["after"].__setitem__("generation", 99)),
        ("refusal_lost_reservation", lambda e: e["candidate_state"]["refusals"]["rows"][0]["after"].__setitem__("native_mask_reserved", 0)),
        ("refusal_changed_compartments", lambda e: e["candidate_state"]["refusals"]["rows"][0]["after"]["flooding"].__setitem__("quantity", 1)),
        ("next_native_tick_diverged", lambda e: e["candidate_state"]["refusals"]["next_tick"]["target"]["native"].__setitem__("hash", "0" * 16)),
        ("legacy_semantics_changed", lambda e: e["candidate_state"]["refusals"]["legacy"]["after"]["native"].__setitem__("phase", 0)),
    ]
    rejected = []
    for name, mutate in controls:
        changed = copy.deepcopy(evidence)
        mutate(changed)
        try:
            validate(changed)
        except (KeyError, TypeError, ValueError):
            rejected.append(name)
        else:
            raise ValueError(f"Independent reducer accepted corrupt evidence: {name}")
    return rejected


def alter_both_source_and_target(evidence: dict) -> None:
    # Change both sides consistently, including the repeated focused record:
    # paired equality alone must not establish preservation of the source law.
    for key in ("candidate_probe", "candidate_state"):
        step = evidence[key]["records"][1]["continued"][0]
        step["source"]["hash"] = step["target"]["hash"] = "0" * 16


def reduce_evidence(evidence: dict) -> dict:
    result = validate(evidence)
    result["corrupt_evidence_controls"] = adverse_controls(evidence)
    result["corrupt_evidence_controls_rejected"] = len(result["corrupt_evidence_controls"])
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("evidence", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = reduce_evidence(json.loads(args.evidence.read_text(encoding="utf-8")))
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    print(encoded, end="")


if __name__ == "__main__":
    main()
