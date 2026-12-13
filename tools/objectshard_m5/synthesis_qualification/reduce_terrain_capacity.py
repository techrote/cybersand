"""Refused global terrain admission preserves existing actual resources."""
from canonical import digest_value, require
from reduce_lifecycle import counts


def reduce_terrain_capacity(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual terrain capacity control failed")
    row = report["record"]
    require(row["case_id"] == "M5-supp-terrain-global-capacity-001" and row["global_limit"] == 32768 and
            row["maximum_per_chunk"] == 4096 and row["attempted_rectangles"] == 9*4096 > row["global_limit"],
            "Terrain capacity control changed the preserved production limit")
    require(row["refusal"].get("accepted") is False and row["refusal"].get("reason") == "material_terrain_global_capacity",
            "Global terrain overcapacity lacks attributable refusal")
    before, after = row["before"], row["after"]
    require(isinstance(before, list) and before and before == after, "Refused terrain admission changed installed resources")
    body_ids, spaces, shape_count = set(), set(), 0
    for body in before:
        resource, space = digest_value(body["body_resource"]), digest_value(body["space"])
        require(resource > 0 and resource not in body_ids and space > 0 and body["layer"] == body["mask"] == 1,
                "Invalid actual installed terrain body or collision policy")
        body_ids.add(resource); spaces.add(space)
        require(isinstance(body["shapes"], list), "Missing installed terrain shape roster")
        for shape in body["shapes"]:
            require(digest_value(shape["resource"]) > 0 and isinstance(shape["data"], str) and shape["data"] and
                    isinstance(shape["transform"], str) and shape["transform"], "Missing actual terrain shape readback")
            shape_count += 1
    require(len(spaces) == 1 and 0 < shape_count <= 32768, "Installed terrain space or admitted shape population invalid")
    material_before, material_after = counts(row["complete_material_before"]), counts(row["complete_material_after"])
    require(material_before == material_after, "Terrain preflight refusal changed authoritative material census")
    roster = row["physical_roster"]
    resources = {digest_value(body["rid"]) for body in roster}
    require(len(roster) == len(resources) == 16 and not resources.intersection(body_ids) and
            all(body["installed"] is True and body["shapes"] > 0 and digest_value(body["space"]) in spaces for body in roster),
            "Global terrain refusal lacks the actual preserved full-body roster")
    return {"schema": "cybersand.m5.terrain-capacity-reduction.v1", "ok": True, "case_id": row["case_id"],
            "global_limit": 32768, "requested_rectangles": 36864, "request_scope": "Source-authenticated nine-chunk synthetic request into actual owner",
            "installed_terrain_bodies": len(body_ids), "installed_terrain_shapes": shape_count,
            "actual_resource_space_shape_and_collision_policy_unchanged": True,
            "complete_per_material_inventory_unchanged": True, "actual_full_body_roster": 16,
            "geometry_scope": "Readback equality only; this control does not construct 36864 authoritative native terrain rectangles",
            "source_runtime_custody": "Requires external exact-source manifests", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}
