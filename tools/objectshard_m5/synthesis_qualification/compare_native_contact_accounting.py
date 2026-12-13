#!/usr/bin/env python3
"""Compare original actual-engine contact observations across the accounting fix.

The original contact reducer and its adverse controls remain authoritative.
This additional comparison proves that the former raw contact multiplicity is
still reported and that the observed material and physical trajectory did not
change. It does not substitute for external source/runtime custody.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "native_debris"))
from reduce_native_contact_support import adverse_controls, reduce_report


def require(ok, message):
    if not ok:
        raise ValueError(message)


def physical(value):
    # Runtime resource handles are independently authenticated by the original
    # reducer within each process; their numeric allocation is process-local.
    return {
        key: ([{k: v for k, v in shape.items() if k != "shape"}
               for shape in item] if key == "geometry" else item)
        for key, item in value.items() if key not in ("resource", "space")
    }


def snapshot(value):
    lane = value["status"]["debris"]
    return {
        "tick": value["tick"],
        "physics_step": value["physics_step"],
        "source": value["source"],
        "physical": physical(value["physical"]),
        "material_counts": value["material_counts"],
        "material_readback": value["material_readback"],
        "native_readback": value["native_readback"],
        "status": {key: item for key, item in value["status"].items()
                   if key not in ("debris", "native_instance_id", "world_identity")},
        "debris": {key: item for key, item in lane.items()
                   if key not in ("contacts", "contact_events", "qualified_support_contacts", "prepared_support_contacts",
                                  "motion_ns", "native_ns", "publication_ns")},
    }


def compare(baseline, candidate):
    require(baseline.get("ok") is True and baseline.get("failures") == [],
            "Baseline engine did not complete its original checks")
    require(len(baseline["records"]) == len(candidate["records"]) == 6,
            "Six original actual-engine contact cases required")
    results = []
    for before, after in zip(baseline["records"], candidate["records"]):
        case = before["case_id"]
        require(case == after["case_id"], "Original contact case order/identity changed")
        for key in ("material", "geometry", "mechanical_segments", "initial_source", "before_cut", "after_cut",
                    "cut_index", "barrier", "deposited", "launch_command", "stop_command",
                    "unsupported_retained_observations", "barrier_contact_observations",
                    "unsupported_barrier_retention_observations"):
            require(before[key] == after[key], case + ": changed source, command, barrier, support or final payload: " + key)
        for key in ("initial_physical", "moving_physical"):
            require(physical(before[key]) == physical(after[key]), case + ": changed initial physical state: " + key)
        require(len(before["samples"]) == len(after["samples"]), case + ": interval count changed")
        left = [before["before"], *before["samples"], before["final"]]
        right = [after["before"], *after["samples"], after["final"]]
        raw_events = contacts = prepared_support = payload_reads = 0
        for index, (old, new) in enumerate(zip(left, right)):
            require(snapshot(old) == snapshot(new), case + ": changed physical/material observation at snapshot " + str(index))
            old_raw = int(old["status"]["debris"]["contacts"])
            new_raw = int(new["status"]["debris"]["contact_events"])
            new_contacts = int(new["status"]["debris"]["contacts"])
            require(old_raw == new_raw, case + ": raw contact event multiplicity lost or invented")
            require(0 <= new_contacts <= new_raw, case + ": invalid contacted carrier count")
            old_support = int(old["status"]["debris"]["qualified_support_contacts"])
            new_support = int(new["status"]["debris"]["qualified_support_contacts"])
            prepared_support = int(new["status"]["debris"]["prepared_support_contacts"])
            require(new_support == old_support + prepared_support,
                    case + ": support accounting changed outside the omitted prepared subset")
            # All nine original inert claims finish on directly observed hard
            # support, with no withdrawal. The original reducer independently
            # authenticates every removed serial, final payload and support.
            retired = 9 - len(new["status"]["motion"])
            require(old_support == 0 and prepared_support == retired,
                    case + ": prepared support count differs from independently observed claim retirement")
            raw_events, contacts = new_raw, new_contacts
            payload_reads += len(new["native_readback"])
        results.append({"case_id": case, "completed_intervals": len(before["samples"]),
                        "compared_snapshots": len(left), "compared_active_payload_readbacks": payload_reads,
                        "contacted_carrier_commits": contacts, "preserved_raw_contact_events": raw_events,
                        "newly_accounted_prepared_support_commits": prepared_support})
    require(any(row["preserved_raw_contact_events"] > row["contacted_carrier_commits"] for row in results),
            "Comparison does not exercise repeated events on a single carrier")
    return results


def comparison_adverse_controls(baseline, candidate):
    mutations = {
        "lost_raw_event": lambda row: row["records"][0]["samples"][-1]["status"]["debris"].update(contact_events="0"),
        "changed_exact_native_phase": lambda row: row["records"][0]["samples"][0]["status"]["motion"][0].update(position_residual=257),
        "changed_peer_impulse_accounting": lambda row: row["records"][0]["samples"][0]["status"]["debris"].update(peer_impulse_events="999"),
        "invented_prepared_support": lambda row: row["records"][0]["samples"][0]["status"]["debris"].update(prepared_support_contacts="1"),
        "invented_qualified_support": lambda row: row["records"][0]["samples"][0]["status"]["debris"].update(qualified_support_contacts="1"),
    }
    result = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(candidate)
        mutate(changed)
        try:
            compare(baseline, changed)
        except (ValueError, KeyError, TypeError, IndexError):
            result.append({"case": name, "refused": True})
        else:
            raise ValueError("Adverse comparison evidence accepted: " + name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    baseline = json.loads(args.baseline.read_text(encoding="utf-8"))
    candidate = json.loads(args.candidate.read_text(encoding="utf-8"))
    try:
        reduce_report(baseline)
    except ValueError as error:
        require(str(error) == "Actual contact counter differs", "Unexpected original baseline reduction failure: " + str(error))
    else:
        raise ValueError("Original baseline contact-counter failure was not reproduced")
    independent = reduce_report(candidate)
    original_controls = adverse_controls(candidate)
    result = {
        "schema": "cybersand.m5.contact-accounting-comparison.v1", "ok": True,
        "baseline_terminal_sha256": hashlib.sha256(args.baseline.read_bytes()).hexdigest(),
        "candidate_terminal_sha256": hashlib.sha256(args.candidate.read_bytes()).hexdigest(),
        "baseline_original_reduction": "Actual contact counter differs",
        "candidate_original_reduction": independent["ok"],
        "original_adverse_controls": original_controls,
        "comparison_adverse_controls": comparison_adverse_controls(baseline, candidate),
        "cases": compare(baseline, candidate),
        "source_runtime_custody": "MATCHED_EXTERNAL_BUILD_REQUIRED",
        "scope": "Original six engine contact specimens only; no general representation or CCD qualification",
    }
    encoded = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.write_text(encoded, encoding="utf-8")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
