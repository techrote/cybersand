"""Scoped worker/segment and disabled-path reductions; no fixture relabelling."""
import re
from canonical import integer, require
from reduce_engine import reduce_report
from reduce_lifecycle import closed_inventory


def reduce_bounded(report):
    require(report.get("canonical_405_matched_cases") == "NOT_RUN", "Original fixture disposition changed")
    reduced = reduce_report(report)
    required = {"full1-moving-complete-w%d-s%d" % (w, s)
                for w in (1, 2, 4, 6) for s in (1, 2, 4, 8, 16)}
    required.update("full%d-static-complete-w1-s4" % n for n in (4, 8, 16))
    rows = reduced["transfers"]
    require(len(rows) == len(required) and {r["case_id"] for r in rows} == required,
            "Bounded actual transfer coverage incomplete")
    workers = report["worker_observations"]
    require(isinstance(workers, list) and len(workers) == len(rows), "Missing completed worker observations")
    for row, observed in zip(rows, workers):
        match = re.fullmatch(r"full(\d+)-(moving|static)-complete-w(\d+)-s(\d+)", row["case_id"])
        count, _, requested, segments = match.groups()
        require(observed["configured_workers"] == int(requested) and observed["full_bodies"] == int(count) and
                row["mechanical_segments"] == int(segments) and observed["completed_native_tick"] ==
                row["native_tick"] + row["completed_intervals"], "Bounded native/mechanical readback mismatch")
        integer(observed["last_native_interval_workers_observed"], "actual observed participants", 0, 64)
        row["worker_observation"] = observed
    reduced.update(schema="cybersand.m5.bounded-independent-reduction.v1",
                   worker_segment_combinations=20, full_body_populations=[1, 4, 8, 16],
                   active_population_sampling="Initial and final only; sustained loaded distribution not exported")
    return reduced


def reduce_disabled(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN", "Disabled campaign failed or changed scope")
    rows = report["records"]
    require(len(rows) == 4 and {r["requested_workers"] for r in rows} == {1, 2, 4, 6},
            "Disabled worker requests incomplete")
    reduced = []
    for row in rows:
        census = closed_inventory(row)
        require(row["configured_workers"] == row["requested_workers"] and row["native_intervals"] == 24 and
                row["structures_attached"] is False and row["m5_enabled"] is False,
                "Experimental ownership was admitted in disabled mode")
        require(row["disabled_request"].get("ok") is False and row["disabled_request"].get("accepted") is False,
                "Unowned experimental preparation was not refused")
        require(census["materials"] == {"1": 512, "2": 128, "43": 32}, "Unexpected ordinary material census")
        frontier = row["physical_frontier_hashes"]
        require(isinstance(frontier, list) and len(frontier) == 24 and all(isinstance(v, str) and len(v) >= 8 for v in frontier) and
                frontier == row["control_frontier_hashes"], "Disabled native state differs from ordinary control")
        actual = integer(row["last_native_interval_workers_observed"], "observed native workers", 0, 64)
        reduced.append({"case_id": row["case_id"], **census,
                        "completed_intervals": 24, "physical_state_hash_comparison": "PASS",
                        "configured_workers": row["configured_workers"], "last_interval_observed_workers": actual,
                        "m5_enabled": False, "structures_attached": False})
    return {"schema": "cybersand.m5.disabled-independent-reduction.v1", "ok": True,
            "records": reduced, "ordinary_workbench_presentation": "NOT_EXERCISED",
            "canonical_405_matched_cases": "NOT_RUN", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}
