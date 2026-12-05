"""Independently bind bounded presentation reads to the full completed evidence."""
from __future__ import annotations
import copy
from canonical import require

FIELDS = ("phase", "pending", "tick", "world_identity", "native_instance_id", "held_atoms", "held_inventory",
          "microfragment_count", "microfragment_atoms", "transaction", "destination_generation", "world_credited_atoms",
          "motion_active", "debris", "motion_held", "motion_storage_lower_bound", "continuing_geometry_pending")
COMPACT = ("slot", "active", "quarantined", "inventory", "bounds", "observation", "completed_native_tick",
           "retirement_pending", "world_credited_atoms")
OMITTED = ("capture", "source_before", "source_after", "physical_before", "physical_after", "native_credit", "installed_terrain", "motion")


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and report.get("checks") == 1507,
            "Presentation witness assertion population incomplete")
    require(report.get("disposition") == "EXPERIMENTAL_DRAFT_HOLD", "Presentation disposition changed")
    rows = report.get("records", [])
    require([r.get("label") for r in rows] == ["mixed-native-and-compact", "completed-moving-population"],
            "Missing completed observation frontier")
    for row in rows:
        before, after, plain, motion = (row.get(k, {}) for k in ("before", "after", "plain", "with_motion"))
        require(before and before == after, "Presentation changed full authoritative evidence")
        require(plain.get("ok") is True and motion.get("ok") is True, "Presentation read failed")
        for field in FIELDS:
            if field in before:
                require(plain.get(field) == before[field] and motion.get(field) == before[field],
                        "Presentation value differs: " + field)
        require(not any(k in plain for k in OMITTED), "Presentation contains unrequested historical evidence")
        require(motion.get("motion") == before.get("motion"), "Requested native motion was not preserved")
        require(len(plain.get("microfragments", [])) == len(before.get("microfragments", [])) == 4,
                "Compact slot population changed")
        for compact, original in zip(plain["microfragments"], before["microfragments"]):
            require(all(compact.get(k) == original.get(k) for k in COMPACT), "Compact material/pose evidence changed")
            require("physical" not in compact and "installation" not in compact, "Unbounded compact physical evidence")
        require(row.get("reads_per_batch") == 8, "Observation batch size changed")
        for kind in ("full", "presentation"):
            values = row.get("query_batches_usec", {}).get(kind, [])
            require(len(values) == 32 and all(type(x) is int and x >= 0 for x in values), "Incomplete observation timing")
        require(type(row.get("full_bytes")) is int and type(row.get("presentation_bytes")) is int and
                row["full_bytes"] > row["presentation_bytes"] > 0, "Missing bounded serialized evidence")
    require(rows[1]["before"]["tick"] - rows[0]["before"]["tick"] == 8, "Native interval frontier changed")
    return {"ok": True, "schema": "cybersand.m5.presentation-independent.v1", "assertions": 1507,
            "scope": "completed material/pose equivalence for two observed frontiers; no FPS claim",
            "rows": [{k: r[k] for k in ("label", "full_bytes", "presentation_bytes", "query_batches_usec", "reads_per_batch")}
                     for r in rows]}


def adverse(report):
    def wrong_material(value):
        value["records"][0]["plain"]["microfragments"][0]["inventory"][0]["material"] = -7
    controls = {
        "missing_frontier": lambda v: v["records"].pop(),
        "changed_authority": lambda v: v["records"][0]["after"].update(tick=-1),
        "wrong_compact_material": wrong_material,
        "missing_native_motion": lambda v: v["records"][0]["with_motion"].pop("motion"),
        "unbounded_source_copy": lambda v: v["records"][0]["plain"].update(capture={}),
        "missing_timing": lambda v: v["records"][0]["query_batches_usec"]["presentation"].pop(),
    }
    refused = []
    for name, mutate in controls.items():
        value = copy.deepcopy(report)
        mutate(value)
        try:
            reduce_report(value)
        except (ValueError, KeyError, TypeError, IndexError):
            refused.append(name)
    require(len(refused) == len(controls), "Adverse presentation evidence was admitted")
    return refused
