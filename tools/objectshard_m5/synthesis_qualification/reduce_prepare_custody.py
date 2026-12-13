"""Independent external-custody and actual-resource oracle for preparation."""
from __future__ import annotations

import copy

from canonical import integer, require
from reduce_engine import reduce_transfer
from reduce_micro_material import inventory, reduce_micro_transfer
from reduce_fast_return import additional_receipt_assertions

MARKER = "M5_PREPARE_CUSTODY_RESULT"
CASES = ("native_complete", "compact_complete", "native_refusal_retry")


def exact_external(result, actual):
    require(actual.get("ok") is True and "observation_scope" not in result,
            "External preparation custody is not a full current observation")
    for key, value in actual.items():
        if key != "ok":
            require(key in result and result[key] == value,
                    "External preparation custody differs: " + key)


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual preparation custody assertions failed")
    rows = report["records"]
    require(isinstance(rows, list) and tuple(r.get("case") for r in rows) == CASES,
            "Missing, duplicate or reordered preparation specimens")
    receipt_additions=sum(additional_receipt_assertions(row[key]) for row in rows
        for key in ("actual","retry_actual") if key in row)
    expected_checks=1176+receipt_additions
    require(integer(report.get("checks"),"fixture assertions",expected_checks,expected_checks)==expected_checks,
            "Original preparation checks or independently counted receipt fields changed")
    transfers = []
    for row in rows:
        initial, after = inventory(row["before"]), inventory(row["after"])
        require(initial["complete"] == after["complete"] and initial["complete"][43] == 303
                and initial["held"] == initial["micro"] == [],
                "Preparation changed complete material custody")
        require(row["physics_step_before"] == row["physics_step_after"] == 0
                and row["before"]["tick"] == row["after"]["tick"],
                "Preparation consumed a simulation interval")
        result, actual = row["result"], row["actual"]
        exact_external(result, actual)
        if row["case"] == "native_refusal_retry":
            require(result.get("ok") is False and result.get("accepted") is False
                    and result.get("reason") == "actual_source_installation_readback"
                    and actual.get("phase") == "Idle" and actual.get("enabled") is False,
                    "Changed actual source mass did not refuse native preparation")
            require(row["before"] == row["after"] and row["resource_before"] == row["resource_after"]
                    and row["resource_before"]["mass"] == row["original_mass"] + 1,
                    "Preparation refusal changed actual source or inventory")
            result = row["retry"]
            exact_external(result, row["retry_actual"])
            require(inventory(row["retry_inventory"])["complete"] == initial["complete"],
                    "Repaired retry changed complete material census")
        require(result.get("accepted") is True and result.get("phase") == "Complete"
                and result.get("pending") is False,
                "Preparation did not return completed external custody")
        if row["case"] == "compact_complete":
            _, transfer = reduce_micro_transfer(result, row["compact_physical"])
        else:
            transfer = reduce_transfer(result)
        transfers.append({"case": row["case"], "transfer": transfer})
    return {"schema": "cybersand.m5.prepare-custody-reduction.v1", "ok": True,
            "fixture_checks": expected_checks, "historical_fixture_checks":1176,
            "additional_receipt_checks":receipt_additions,"cases": list(CASES), "transfers": transfers,
            "limits": "Full original interruption and physical programmes remain independent obligations"}


def adverse_controls(report):
    controls = [
        ("missing_original_assertion",lambda r:r.update(checks=r["checks"]-1)),
        ("boolean_assertion_count",lambda r:r.update(checks=True)),
        ("missing_capture", lambda r: r["records"][0]["result"].pop("capture")),
        ("bounded_external_receipt", lambda r: r["records"][0]["result"].update(observation_scope="bounded")),
        ("missing_compact_physical", lambda r: r["records"][1].update(compact_physical={})),
        ("accepted_mass_fault", lambda r: r["records"][2]["result"].update(accepted=True)),
        ("refusal_material_loss", lambda r: r["records"][2]["after"]["coherent_atoms"].pop()),
        ("missing_fresh_retry_source", lambda r: r["records"][2]["retry"].pop("source_after")),
    ]
    if "native_contact" in report["records"][0]["actual"]:
        controls.extend([
            ("unknown_native_contact_contract",lambda r:r["records"][0]["actual"]["native_contact"].update(contract="unqualified")),
            ("missing_native_contact_frontier",lambda r:r["records"][0]["actual"].pop("motion_preparation_pending")),
        ])
    rejected = []
    for name, mutate in controls:
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (AssertionError, KeyError, ValueError, TypeError):
            rejected.append(name)
        else:
            raise AssertionError("Adverse preparation evidence accepted: " + name)
    return rejected
