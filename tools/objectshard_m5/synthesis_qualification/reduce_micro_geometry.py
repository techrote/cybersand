"""Exact occupied geometry and actual same-space positive/negative point queries."""
import math
from canonical import digest_value, require
from reduce_engine import grid_integer, vector
from reduce_micro_material import inventory, reduce_compact_disposal, reduce_micro_transfer
from reduce_micro_lifecycle import partition


def reduce_micro_geometry(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual compact geometry campaign failed")
    case = "M5-supp-micro-exact-l-geometry-001"
    rows = {r["case_id"]: r for r in report["records"]}
    require(len(rows) == len(report["records"]) == 2 and set(rows) == {case, case+"-disposal"},
            "Missing or duplicate exact compact geometry observation")
    row = rows[case]
    transfer, actual = row["transfer"], row["actual_installed"]
    source, reduced = reduce_micro_transfer(transfer, actual)
    capture = source["capture"]
    require(source["count"] == 5 and len(actual["shapes"]) == 2 and
            reduced["actual_physical"]["geometry"]["occupied_collision_cells"] == 5,
            "Exact sparse compact geometry replaced by storage bounds or changed specimen")
    before, after = inventory(row["initial"]), inventory(row["final"])
    partition(before, after, source)
    require(row["initial"]["tick"] == source["tick"] and row["final"]["tick"] == source["tick"]+1,
            "Exact compact query lacks one completed shared native interval")
    roster = row["physical_full_roster"]
    resources = {digest_value(x["rid"]) for x in roster}
    resource = digest_value(actual["resource_id"])
    require(len(roster) == len(resources) == 16 and resource not in resources and source["resource"] in resources and
            all(x.get("installed") is True and x["shapes"] > 0 and digest_value(x["space"]) == source["space"] for x in roster),
            "Exact compact specimen lacks actual same-space full roster")
    pose = vector(actual["pose"], 3, "installed exact compact pose")
    require(pose[2] == 0 and all(x == 0 for x in vector(actual["velocity"], 3, "installed exact compact velocity")),
            "Registered point-query specimen requires initial stationary grid-aligned geometry")
    width = capture["bounds"][2]
    occupied = {(a["local_index"] % width, a["local_index"] // width) for a in capture["atoms"]}
    query_rows = []
    for key, should_hit in (("occupied", True), ("empty", False)):
        point = vector(row[key+"_point"], 2, key+" query point")
        local = (math.floor(point[0]-pose[0]), math.floor(point[1]-pose[1]))
        require((local in occupied) is should_hit and 0 <= local[0] < width and
                0 <= local[1] < capture["bounds"][3], "Point-query probe does not distinguish occupied matter from internal empty extent")
        hits = row[key+"_query_rids"]
        require(isinstance(hits, list) and all(digest_value(rid) > 0 for rid in hits), "Missing actual query resource observations")
        hit = resource in {digest_value(rid) for rid in hits}
        require(hit is should_hit, "Actual backend query disagrees with exact occupied geometry")
        query_rows.append({"point": point, "captured_local_cell": list(local), "actual_resource_hit": hit,
                           "observed_resource_ids": hits})
    retirement = reduce_compact_disposal(rows[case+"-disposal"], capture, resource, source["space"],
                                         transfer["owner_generation"], row["final"]["tick"], len(actual["shapes"]))
    reduced.update(case_id=case, actual_full_body_roster=16, complete_per_material_inventory="PASS",
                   retained_coherent_atom_partition="PASS", actual_point_queries=query_rows,
                   empty_storage_does_not_contribute_mass=True, physical_resource_retirement=retirement)
    return {"schema": "cybersand.m5.micro-exact-geometry-reduction.v1", "ok": True, "records": [reduced],
            "physical_scope": "One exact sparse five-cell L, actual geometry/mass readback and two same-space point queries",
            "general_collision_or_ccd_qualification": "NOT_ESTABLISHED", "canonical_405_matched_cases": "NOT_RUN",
            "runtime_custody": "Requires source-matched build and execution", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}
