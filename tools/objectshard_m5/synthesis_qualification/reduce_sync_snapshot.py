"""Independently compare bounded synchronization exports with full actual values.

This is an exact exported-value/current-carrier gate. Original ownership,
chemistry, partial-credit and mechanical qualification remain separate gates.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

from canonical import require

MARKER = "M5_SYNC_SNAPSHOT_RESULT "
OMITTED = ("world_material_counts", "accounting", "metrics", "metrics_scope",
           "lifetime_metrics", "lifetime_metrics_scope")
CARRIERS = ("materials", "rgba", "render_cells", "states_a", "states_b",
            "temperature", "roles", "incarnations")
STABLE = tuple(f"{population}:{stage}" for population in ("coherent-0", "coherent-2", "mixed")
               for stage in ("initial", "completed-1", "completed-4"))
FULL = ("geometry-install-pending", "transfer-prepared", "CommittedHeld",
        "SourceGeometryInstalled", "DestinationReserved", "native-partial-credit")
BOUNDED = STABLE + ("changed-payload", "changed-geometry", "transfer-completed")


def stable(value):
    result = copy.deepcopy(value)
    result.pop("metrics", None)
    result.pop("lifetime_metrics", None)
    return result


def project(value):
    result = stable(value)
    for field in OMITTED:
        result.pop(field, None)
    for shard in result["shards"]:
        for field in CARRIERS:
            del shard[field]
    result["evidence_scope"] = "synchronization"
    return result


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            type(report.get("checks")) is int and report["checks"] > 1000,
            "Missing complete actual snapshot witness")
    rows = report.get("records")
    require(isinstance(rows, list) and len(rows) == 20, "Incomplete snapshot frontier population")
    observations = {row.get("label"): row for row in rows if row.get("kind") == "projection"}
    require(set(observations) == set(FULL + BOUNDED), "Missing or duplicate actual snapshot frontier")
    for label, row in observations.items():
        require(row.get("forced_full") is (label in FULL), "Changed registered full-evidence frontier")
        before, after, actual = row["full_before"], row["full_after"], stable(row["returned"])
        require(before == after, "Public payload/geometry changed during bounded observation mutation")
        require(before.get("ok") is True and "evidence_scope" not in before and
                "accounting" in before and "world_material_counts" in before,
                "Public full observation was replaced by an incomplete private frame")
        for shard in before["shards"]:
            area = shard["width"] * shard["height"]
            require(area > 0 and all(field in shard for field in CARRIERS), "Missing complete public carriers")
            for field in CARRIERS:
                multiplier = 4 if field == "rgba" else (2 if field == "render_cells" else 1)
                require(len(shard[field]) == area * multiplier, "Incomplete actual material carrier extent")
        expected = before if label in FULL else project(before)
        require(actual == expected, "Bounded export differs from exact current full projection")
        require(row.get("complete_lookup") == (before["shards"][0] if before["shards"] else {}),
                "Retained authoring/policy lookup returned an incomplete or stale source")
        require(all(row[field] == row[field + "_after"] for field in
                    ("tick", "step", "world_hash", "census")),
                "Observation consumed authority time, changed material or native World")
        require(before["tick"] == row["tick"], "Snapshot is not bound to actual completed native tick")
        require(row.get("foreign_started") is True and row.get("foreign_result") == {},
                "Off-owner snapshot inspection was accepted or not actually requested")
        if label in FULL:
            require(before.get("paused") is True or before.get("quarantined") is True,
                    "Forced full witness lacks an actual paused/quarantined authority barrier")
    changes = {row.get("kind"): row for row in rows if row.get("kind") != "projection"}
    require(set(changes) == {"changed-payload", "changed-geometry"}, "Missing actual post-cache mutation")
    old, new = changes["changed-payload"]["before"], changes["changed-payload"]["after"]
    cell = changes["changed-payload"]["cell"]
    require(type(cell) is int and 0 <= cell < len(old["materials"]), "Invalid native ignition target")
    expected_b = list(old["states_b"])
    expected_b[cell] = 240
    require(old["id"] == new["id"] and old["generation"] == new["generation"] and
            old["material_revision"] < new["material_revision"] and old["payload_digest"] != new["payload_digest"] and
            old["geometry_revision"] == new["geometry_revision"] and old["rectangles"] == new["rectangles"] and
            old["materials"] == new["materials"] and old["materials"].count(7) == 3 and
            old["materials"][cell] == 7 and old["states_b"][cell] == 0 and new["states_b"] == expected_b and
            old["states_a"] == new["states_a"] and old["states_a"][cell] == 71 and
            old["temperature"] == new["temperature"] and old["temperature"][cell] == 900,
            "Payload-only ignition is stale, reconstructed or not current native state")
    current = observations["changed-payload"]["full_after"]["shards"]
    require(next(row for row in current if row["id"] == new["id"]) == new,
            "Payload change is not the complete current public observation")
    old, new = changes["changed-geometry"]["before"], changes["changed-geometry"]["after"]
    cell = changes["changed-geometry"]["cell"]
    require(type(cell) is int and 0 <= cell < len(old["materials"]), "Invalid native debit target")
    require(old["id"] == new["id"] and old["generation"] == new["generation"] and
            old["geometry_revision"] < new["geometry_revision"] and old["rectangles"] != new["rectangles"] and
            old["materials"].count(43) == 19 and new["materials"].count(43) == 18 and
            old["materials"][cell] == 43 and new["materials"][cell] == 0 and
            old["payload_digest"] != new["payload_digest"], "Geometry/payload debit is not current native state")
    current = observations["changed-geometry"]["full_after"]["shards"]
    require(next(row for row in current if row["id"] == new["id"]) == new,
            "Geometry change is not the complete current public observation")
    return {"schema": "cybersand.m5.sync-snapshot-reduction.v1", "ok": True,
            "actual_checks": report["checks"], "exact_projection_frontiers": len(observations),
            "bounded_success_frontiers": len(BOUNDED), "forced_full_custody_frontiers": len(FULL),
            "changed_payload_and_geometry": "PASS", "caller_mutation_isolation": "PASS",
            "clock_and_material_preservation": "PASS", "off_owner_refusals": len(observations),
            "scope": "Exact current export and public carrier isolation; no general mechanical equivalence claim"}


def adverse_controls(report):
    samples = {}
    def changed(name, edit):
        value = copy.deepcopy(report)
        edit(value)
        samples[name] = value
    def row(value, label):
        return next(item for item in value["records"] if item.get("label") == label)
    changed("missing_frontier", lambda value: value["records"].pop())
    changed("changed_tick", lambda value: row(value, "mixed:initial").__setitem__("tick_after", -1))
    changed("foreign_inspection", lambda value: row(value, "native-partial-credit").__setitem__("foreign_result", {"paused": True}))
    changed("changed_census", lambda value: row(value, "mixed:initial").__setitem__("census_after", -1))
    changed("changed_world", lambda value: row(value, "mixed:initial").__setitem__("world_hash_after", "other"))
    changed("missing_full_carrier", lambda value: row(value, "transfer-prepared")["returned"]["shards"][0].pop("materials"))
    changed("unexpected_bounded_carrier", lambda value: row(value, "mixed:initial")["returned"]["shards"][0].__setitem__("materials", []))
    changed("changed_terrain", lambda value: row(value, "mixed:initial")["returned"]["terrain_chunks"].pop())
    changed("changed_identity", lambda value: row(value, "mixed:initial")["returned"]["shards"][0].__setitem__("body_generation", -1))
    changed("changed_geometry", lambda value: row(value, "mixed:initial")["returned"]["shards"][0]["rectangles"].pop())
    changed("bounded_source_lookup", lambda value: row(value, "mixed:initial")["complete_lookup"].pop("materials"))
    changed("partial_credit_omitted", lambda value: row(value, "native-partial-credit").__setitem__("forced_full", False))
    payload_cell = next(r for r in report["records"] if r.get("kind") == "changed-payload")["cell"]
    geometry_cell = next(r for r in report["records"] if r.get("kind") == "changed-geometry")["cell"]
    changed("stale_public_payload", lambda value: row(value, "changed-payload")["full_after"]["shards"][0]["states_b"].__setitem__(payload_cell, 0))
    changed("wrong_ignition", lambda value: next(r for r in value["records"] if r.get("kind") == "changed-payload")["after"]["states_b"].__setitem__(payload_cell, 239))
    changed("wrong_debit", lambda value: next(r for r in value["records"] if r.get("kind") == "changed-geometry")["after"]["materials"].__setitem__(geometry_cell, 43))
    for name, value in samples.items():
        try:
            reduce_report(value)
        except (ValueError, KeyError, StopIteration, AssertionError):
            continue
        raise ValueError("Altered snapshot evidence accepted: " + name)
    return {"count": len(samples), "refused": list(samples)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    reports = [json.loads(line[len(MARKER):]) for line in args.log.read_text().splitlines() if line.startswith(MARKER)]
    require(len(reports) == 1, "Missing or duplicate actual-engine terminal")
    result = reduce_report(reports[0])
    result["adverse_controls"] = adverse_controls(reports[0])
    text = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(text)
    else:
        print(text, end="")


if __name__ == "__main__":
    main()
