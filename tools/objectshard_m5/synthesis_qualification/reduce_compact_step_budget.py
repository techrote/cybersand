"""Independently verify actual compact child installation operation bounds."""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
from canonical import digest_value, require
from reduce_compact_recut import snapshot, unchanged, plan, transition, whole_retirement

MARKER = "M5_COMPACT_STEP_BUDGET_RESULT "
PHASES = {
    1: ["Prepared", "Reserved", "Frozen", "Frozen", "Frozen", "Installed", "Credited", "ResourceRetired", "Complete", "Complete"],
    2: ["Reserved", "Frozen", "Installed", "ResourceRetired", "Complete"],
    10: ["Complete"],
}


def read_log(path):
    reports = []
    for line in Path(path).open(encoding="utf-8"):
        require(not line.lstrip().startswith(("SCRIPT ERROR:", "ERROR:", "FATAL:", "Parse Error:")),
                "Unregistered engine diagnostic")
        if line.startswith(MARKER):
            reports.append(json.loads(line[len(MARKER):]))
    require(len(reports) == 1, "Missing or duplicate budget terminal")
    return reports[0]


def installed(state):
    return {digest_value(r["transaction"]) for r in state["raw_resources"] if r["installed"]}


def reduce_case(record):
    budget = record["budget"]
    require(budget in PHASES and record["case_id"] == "M5-R3-compact-step-budget-%d" % budget,
            "Unregistered operation budget")
    initial, prepared, final = record["initial"], record["prepared"], record["final"]
    snapshot(initial); snapshot(prepared); snapshot(final)
    unchanged(initial, prepared)
    require(record["prepared_receipt"]["accepted"] and prepared["owner_pending"] and prepared["split_pending"],
            "Missing authoritative prepared frontier")
    plan(record["prepared_receipt"]["compact_split"], initial)
    require([row["after"]["m5"]["compact_split"]["phase"] for row in record["steps"]] == PHASES[budget],
            "Incomplete operation sequence or multiple installations hidden in one operation")
    previous = prepared
    additions = []
    elapsed = []
    for step in record["steps"]:
        before, after, receipt = step["before"], step["after"], step["receipt"]
        require(before == previous, "Operation source is not the previous completed frontier")
        snapshot(before); snapshot(after); unchanged(initial, after, allow_raw=True)
        delta = len(installed(after) - installed(before))
        require(step["new_installed_children"] == delta and 0 <= delta <= budget,
                "Physical child installation exceeds requested owner operation budget")
        if budget == 1 and delta:
            require(before["m5"]["compact_split"]["phase"] == after["m5"]["compact_split"]["phase"] == "Frozen" and
                    before["inventory"] == after["inventory"] and after["owner_pending"] and after["split_pending"],
                    "Child installation also acknowledged or committed material in the same operation")
        if receipt.get("accepted"):
            require(not after["owner_pending"] and not after["split_pending"] and
                    after["m5"]["compact_split"]["phase"] == "Complete", "Premature successful continuation")
        else:
            require(receipt.get("deferred") and receipt.get("reason") == "micro_split_forward_completion_deferred" and
                    after["owner_pending"] and after["split_pending"], "Pending continuation lacks explicit deferred custody")
        require(isinstance(step["elapsed_usec"], int) and step["elapsed_usec"] >= 0, "Invalid actual operation duration")
        additions.append(delta); elapsed.append(step["elapsed_usec"])
        previous = after
    require(previous == final and sum(additions) == 2 and not final["owner_pending"] and not final["split_pending"],
            "Incomplete child installation or owner acknowledgement")
    completed = transition(initial, record["steps"][-1]["receipt"], final)
    whole_retirement(record, final)
    return {"case_id": record["case_id"], "budget": budget, "continuation_calls": len(additions),
            "new_installed_children_per_call": additions, "operation_usec": elapsed,
            "maximum_call_usec": max(elapsed), "actual_child_installations": 2,
            "unchanged_native_tick_and_physics_step": True, "material_and_resource_transition": completed,
            "physical_disposition": "PASS_BOUNDED_RECORDED_DOMAIN"}


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.compact-step-budget.v1" and report.get("ok") is True and
            report.get("failures") == [], "Actual bounded-step execution failed")
    require([r["budget"] for r in report["records"]] == [1, 2, 10], "Budget witness population changed")
    cases = [reduce_case(row) for row in report["records"]]
    return {"schema": "cybersand.m5.compact-step-budget-reduction.v1", "ok": True,
            "evidence_reduction": "PASS", "actual_engine_assertions": report["checks"], "case_count": 3,
            "cases": cases, "physical_disposition": "PASS_BOUNDED_RECORDED_DOMAIN",
            "eight_ms_indivisible_objective": "MEASURED_NOT_ADMISSION_GATE",
            "original405_equivalence": "NOT_RUN", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    controls = [
        ("dropped_budget_population", lambda d:d["records"].pop()),
        ("increased_requested_budget", lambda d:d["records"][0].update(budget=2)),
        ("missing_installation_frontier", lambda d:d["records"][0]["steps"].pop(3)),
        ("invented_installation_count", lambda d:d["records"][0]["steps"][3].update(new_installed_children=0)),
        ("native_time_crossed_barrier", lambda d:d["records"][0]["steps"][3]["after"].update(tick=999)),
        ("early_material_commit", lambda d:d["records"][0]["steps"][3]["after"]["inventory"]["complete_material_counts"].__setitem__(43,0)),
        ("premature_success", lambda d:d["records"][0]["steps"][3]["receipt"].update(accepted=True)),
        ("missing_deferred_custody", lambda d:d["records"][0]["steps"][3]["receipt"].update(deferred=False)),
        ("missing_pending_fence", lambda d:d["records"][0]["steps"][3]["after"].update(owner_pending=False)),
        ("missing_actual_retirement", lambda d:d["records"][0]["whole_owner_retirement"].update(accepted=False)),
        ("pooled_shape_leak", lambda d:d["records"][0].update(helper_empty=False)),
        ("hidden_actual_failure", lambda d:d.update(ok=False,failures=["actual operation bound failed"])),
    ]
    rejected = []
    for name, change in controls:
        altered = copy.deepcopy(report); change(altered)
        try: reduce_report(altered)
        except (ValueError, KeyError, IndexError, TypeError, AssertionError, StopIteration): rejected.append(name)
        else: raise ValueError("Corrupt bounded-step evidence accepted: " + name)
    return rejected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path); parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--adverse", action="store_true"); args = parser.parse_args()
    report = read_log(args.log); result = reduce_report(report)
    result["adverse_controls"] = adverse(report) if args.adverse else []
    result["log_sha256"] = hashlib.file_digest(args.log.open("rb"), "sha256").hexdigest()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n")
    print(json.dumps({key:result[key] for key in ("ok", "case_count", "actual_engine_assertions", "physical_disposition")}))


if __name__ == "__main__":
    main()
