"""Independent actual continuing-cut receipt, geometry and custody boundary oracle."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path
import sys

from canonical import digest_value, integer, require
from reduce_engine import close, grid_integer, reduce_source_partition, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_reuse import selected_transfer
from reduce_micro_roster import roster_inventory
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "native_debris"))
from reduce_renaissance_native import check_transfer, motion, owner_identity, snapshot_payload

MARKER = "M5_RENAISSANCE_CUT_GEOMETRY_RESULT "
CASE = "M5-R8-actual-continuing-geometry-boundaries-001"
PREINSTALL = ("legacy_value_ack", "missing_source", "foreign_source", "uninstalled_geometry",
              "pending_interval", "pending_second_edit", "stale_generation", "stale_geometry_revision",
              "stale_body_generation", "stale_payload", "wrong_retirement_kind",
              "stale_owner_generation", "pending_world_reset")
PROBES = PREINSTALL + ("actual_partial_shape", "duplicate_acknowledgement",
                      "late_old_source_acknowledgement", "last_structural_cell")


def payload_map(snapshot):
    payload = snapshot_payload(snapshot)
    require(all(value[:5] == (43, 0, 0, 200, 1) for value in payload.values()),
            "Managed-cut source departed ambient zero-state structural RedBrick domain")
    return payload


def source_identity(before, after):
    for key in ("id", "generation", "session", "body_generation", "width", "height"):
        require(digest_value(before[key]) == digest_value(after[key]), "Continuing cut changed source identity: "+key)


def exact_cut(before, after, cell, receipt):
    require(receipt.get("ok") is True, "Actual source cut was refused")
    source_identity(before, after)
    left, right = payload_map(before), payload_map(after)
    cell = integer(cell, "actual erased local cell", 0, 16383)
    require(cell in left and right == {key: value for key, value in left.items() if key != cell},
            "Managed cut did not erase exactly its one selected existing material cell")
    sinks = receipt["authored_sinks"]
    require(receipt["removed_cells"] == 1 and receipt.get("motion_witnesses_reconciled") is True and len(sinks) == 1 and
            digest_value(sinks[0]["source_id"]) == digest_value(before["id"]) and
            sinks[0]["source_index"] == sinks[0]["local_index"] == cell and
            tuple(sinks[0][key] for key in ("material", "state_a", "state_b", "temperature", "role", "incarnation")) == left[cell],
            "Actual authored sink receipt differs from its exact source payload")
    for key in ("material_revision", "topology_revision", "geometry_revision"):
        require(digest_value(after[key]) > digest_value(before[key]), "Committed cut failed revision fence: "+key)
    require(digest_value(before["payload_digest"]) != digest_value(after["payload_digest"]),
            "Actual cut did not change source payload identity")
    return right


def actual_full(record, snapshot, original, exact=True):
    payload = payload_map(snapshot)
    width = integer(snapshot["width"], "source width", 1, 16384)
    height = integer(snapshot["height"], "source height", 1, 16384)
    for key in ("resource_id", "instance_id", "space_id"):
        require(digest_value(record[key]) == digest_value(original[key]) > 0,
                "Actual full-body resource identity changed during managed geometry installation")
    require(digest_value(record["id"]) == digest_value(snapshot["id"]), "Physical full resource attributed to wrong parent")
    for observed, wanted in zip(vector(record["pose"], 6, "actual full pose"), vector(original["pose"], 6, "completed original full pose")):
        close(observed, wanted, "managed edit consumes no physical motion")
    coverage, shape_ids = {}, set()
    for shape in record["shapes"]:
        identity = digest_value(shape["shape_rid"])
        require(identity > 0 and identity not in shape_ids, "Missing or duplicate actual full collision shape")
        shape_ids.add(identity)
        x, y, w, h = [grid_integer(value, "actual full rectangle") for value in vector(shape["rectangle"], 4, "full rectangle")]
        require(w > 0 and h > 0 and x >= 0 and y >= 0 and x+w <= width and y+h <= height,
                "Installed full shape leaves actual source storage")
        for yy in range(y, y+h):
            for xx in range(x, x+w):
                key = yy*width+xx
                coverage[key] = coverage.get(key, 0)+1
    require(len(shape_ids) <= 512, "Ordinary full shape capacity changed")
    if exact:
        require(set(coverage) == set(payload) and all(value == 1 for value in coverage.values()),
                "Actual installed full collision geometry differs from exact occupied cells")
        points = [(index % width+.5, index//width+.5) for index in payload]
        mass = len(points)
        require(mass > 0, "Unsupported actual empty-body retirement")
        com = [sum(point[axis] for point in points)/mass for axis in (0, 1)]
        inertia = sum((point[0]-com[0])**2+(point[1]-com[1])**2+1/6 for point in points)
        close(record["mass"], mass, "actual managed source mass")
        close(record["inertia"], inertia, "actual managed source inertia")
        for observed, wanted in zip(vector(record["com"], 2, "actual full COM"), com):
            close(observed, wanted, "actual managed source COM")
    return coverage


def independent_native(row, status_key="status"):
    status = row[status_key]
    normalized = dict(status)
    if status.get("pending") is True:
        require(status.get("continuing_geometry_pending") is True and
                status.get("held_atoms") == status.get("committed_atoms") == status.get("world_credited_atoms") == 0,
                "Only pending zero-material managed geometry acknowledgement can preserve a paused claim view")
        normalized["pending"] = False
    observed = motion(normalized)
    require(row["motion"] == status["motion"], "Reported motion differs from actual owner status")
    direct = row["native_readback"]
    require(len(direct) == len(observed), "Incomplete direct native claim observations")
    seen = set()
    for cell in direct:
        serial = digest_value(cell["serial"])
        require(serial in observed and serial not in seen, "Unknown or duplicated actual native cell")
        seen.add(serial)
        position, _, material = observed[serial]
        actual = cell["actual"]
        require((cell["x"], cell["y"]) == position and cell["mask"] == 0 and
                cell["stored_material"] == material and actual.get("ok") is True and actual.get("owner") == "World" and
                tuple(actual[key] for key in ("material", "state_a", "state_b", "temperature")) == (material, 0, 0, 200),
                "Managed geometry boundary changed actual native material or protected occupancy")
    return observed, owner_identity(status)


def compact_cohort(inventory, rows, source, observation, tick, step, paused):
    tx = digest_value(observation["transaction"])
    require(set(inventory["compact"]) == {tx} and len(rows) == 1 and not inventory["held"],
            "Existing exact compact material cohort lost or duplicated during edit")
    slot, payload = inventory["compact"][tx]
    current = slot["observation"]
    require(payload == source["capture"]["atoms"] and slot["slot"] == 0 and
            slot.get("retirement_pending") is False and
            digest_value(current["resource_id"]) == digest_value(observation["resource_id"]) and
            digest_value(current["destination_generation"]) == digest_value(observation["destination_generation"]) and
            digest_value(slot["completed_native_tick"]) == tick and
            digest_value(current["completed_tick"]) == tick-1 and digest_value(current["physics_step"]) == step,
            "Existing compact payload, identity or completed physical frontier changed")
    if paused:
        require(current == observation, "No-time managed geometry operation changed earlier compact completed observation")
    raw_physical(rows[0], source["capture"], digest_value(current["resource_id"]), source["space"],
                 vector(current["pose"], 6, "completed compact pose"))
    return current


def check_inventory(value, expected_full, expected_native, expected_complete, source, observation, rows, tick, step, paused=True):
    result = roster_inventory(value)
    require(result["full"] == expected_full and result["native"] == expected_native and
            result["complete"] == expected_complete and len({key[0] for key in result["full"]}) == 16,
            "Managed cut/refusal changed an unregistered source, sink or complete material partition")
    compact_cohort(result, rows, source, observation, tick, step, paused)
    return result


def apply_debit(full, complete, snapshot, cell):
    key = (digest_value(snapshot["id"]), cell)
    expected = payload_map(snapshot)
    require(key in full and full[key] == expected[cell], "Global full inventory does not own exact authored erase")
    del full[key]; complete[43] -= 1


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [], "Actual continuing-cut boundary campaign failed")
    require(len(report["records"]) == 1 and report["records"][0]["case_id"] == CASE, "Missing registered actual cut-boundary specimen")
    row = report["records"][0]
    native = row["native_transfer"]; compact = selected_transfer(row["compact_transfer"])
    native_source = reduce_source_partition(native)
    _, initial_serials = check_transfer(native, {}, 43)
    require(len(row["initial_actual_compact"]) == 1, "Missing actual compact installation readback before motion")
    compact_source, compact_reduced = reduce_micro_transfer(compact, row["initial_actual_compact"][0])
    require(native_source["space"] == compact_source["space"] and native["world_identity"] == compact["world_identity"] and
            native["transaction"] != compact["transaction"] and native_source["capture"]["source_id"] != compact_source["capture"]["source_id"],
            "Initial mixed representations do not have separate exact custody in one admitted World/space")
    initial = roster_inventory(row["initial"])
    expected_complete = [0]*256; expected_complete[1] = 2048; expected_complete[43] = 302
    expected_native = [0]*256; expected_native[1] = 2048; expected_native[43] = 9
    require(initial["complete"] == expected_complete and initial["native"] == expected_native and not initial["held"] and
            len(initial["compact"]) == 1 and len({key[0] for key in initial["full"]}) == 16,
            "Initial complete actual mixed material inventory changed")
    for source in (native_source, compact_source):
        parent = digest_value(source["capture"]["source_id"])
        retained = {atom["source_index"]: tuple(atom[key] for key in
                    ("material", "state_a", "state_b", "temperature", "role", "incarnation")) for atom in source["source_after"]}
        require({index: payload for (identifier, index), payload in initial["full"].items() if identifier == parent} == retained,
                "Initial retained full body differs from exact canonical transfer debit")
    tick = integer(row["native_tick"], "paused completed native tick", 1, (1 << 63)-1)
    step = integer(row["physics_step"], "paused physical frontier", 1, (1 << 63)-1)
    require(tick == native_source["tick"]+2 and step == digest_value(compact["microfragment"]["observation"]["physics_step"])+8,
            "Initial native/compact populations did not complete the same two shared intervals")
    observation = next(iter(initial["compact"].values()))[0]["observation"]
    compact_cohort(initial, row["before_actual_compact"], compact_source, observation, tick, step, True)
    initial_motion, identity = independent_native({"status":row["before_status"], "motion":row["before_motion"],
                                                  "native_readback":row["before_native_readback"]})
    require(set(initial_motion) == initial_serials and len(initial_motion) == 9 and identity == owner_identity(native),
            "Earlier native claims disappeared or changed owner before continuing cuts")
    require(all(value[2] == 43 for value in initial_motion.values()), "Existing native material changed identity")
    before, pending = row["before_source"], row["pending_source"]
    target = digest_value(before["id"]); before_payload = payload_map(before)
    require(target not in {digest_value(native_source["capture"]["source_id"]), digest_value(compact_source["capture"]["source_id"])} and
            {index: payload for (identifier,index),payload in initial["full"].items() if identifier == target} == before_payload,
            "Continuing target is not the independently captured retained full source")
    actual_full(row["before_physical"], before, row["before_physical"])
    width, height = before["width"], before["height"]
    bridge = (height//2)*width+width//2
    exact_cut(before, pending, bridge, row["cut"])
    expected_full = dict(initial["full"]); apply_debit(expected_full, expected_complete, before, bridge)
    check_inventory(row["pending_inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, row["before_actual_compact"], tick, step)
    probes = row["probes"]
    require(len(probes) == len(PROBES) and tuple(probe["name"] for probe in probes) == PROBES,
            "Missing, reordered or duplicated consequential actual-owner refusal boundary")
    probe_by_name = {probe["name"]:probe for probe in probes}
    reasons = {"missing_source":"m5_cut_geometry_source_identity", "foreign_source":"m5_cut_geometry_source_identity",
               "uninstalled_geometry":"m5_cut_geometry_actual_readback", "actual_partial_shape":"m5_cut_geometry_actual_readback",
               "stale_generation":"m5_cut_geometry_stale_receipt", "stale_geometry_revision":"m5_cut_geometry_stale_receipt",
               "stale_body_generation":"m5_cut_geometry_stale_receipt", "stale_payload":"m5_cut_geometry_stale_receipt",
               "wrong_retirement_kind":"m5_cut_geometry_kind", "stale_owner_generation":"stale_owner_identity",
               "duplicate_acknowledgement":"m5_cut_geometry_boundary", "late_old_source_acknowledgement":"m5_cut_geometry_source_identity",
               "last_structural_cell":"m5_cut_retained_geometry_required"}
    for probe in probes:
        receipt = probe["receipt"]
        require(receipt.get("accepted", receipt.get("ok", False)) is False and
                probe["native_tick"] == tick and probe["physics_step"] == step,
                "Refused operation changed authoritative time or was accepted")
        if probe["name"] in reasons:
            require(receipt.get("reason") == reasons[probe["name"]], "Wrong actual refusal boundary: "+probe["name"])
        claims, owner = independent_native(probe)
        require(claims == initial_motion and owner == identity, "Refusal altered an earlier live native claim or its owner")
    for name in PREINSTALL:
        probe = probe_by_name[name]
        require(probe["pending"] is True and digest_value(probe["pending_source_id"]) == target and
                payload_map(probe["source"]) == payload_map(pending), "Refusal consumed or replaced pending geometry material")
        check_inventory(probe["inventory"], expected_full, expected_native, expected_complete, compact_source,
                        observation, probe["actual_compact"], tick, step)
        actual_full(probe["source_physical"], before, row["before_physical"])
    require(row["installed"].get("accepted") is True, "Actual selected-backend geometry installation missing")
    actual_full(row["installed_physical"], pending, row["before_physical"])
    partial = probe_by_name["actual_partial_shape"]
    require(partial["pending"] is True and digest_value(partial["pending_source_id"]) == target and
            payload_map(partial["source"]) == payload_map(pending), "Partial installation lost pending source authority")
    check_inventory(partial["inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, partial["actual_compact"], tick, step)
    coverage = actual_full(partial["source_physical"], pending, row["before_physical"], False)
    wanted = payload_map(pending)
    require(len(partial["source_physical"]["shapes"]) == len(row["installed_physical"]["shapes"])-1 and
            set(coverage) < set(wanted) and all(value == 1 for value in coverage.values()),
            "Actual partial-shape refusal was not caused by a real missing installed shape")
    actual_full(row["restored_physical"], pending, row["before_physical"])
    acknowledged = row["acknowledged"]
    require(acknowledged.get("accepted") is True and acknowledged.get("motion_witnesses_reconciled") is True and
            digest_value(acknowledged["completed_tick"]) == tick and
            digest_value(acknowledged["source_id"]) == target and
            digest_value(acknowledged["source_generation"]) == digest_value(pending["generation"]) and
            digest_value(acknowledged["geometry_revision"]) == digest_value(pending["geometry_revision"]) and
            digest_value(acknowledged["payload_digest"]) == digest_value(pending["payload_digest"]),
            "Successful acknowledgement lacks the actual exact source geometry/material receipt")
    actual_full({**acknowledged["source_physical"], "id":target}, pending, row["before_physical"])
    require(len(acknowledged["compact_physical_cohort"]) == 1 and
            digest_value(acknowledged["compact_physical_cohort"][0]["resource_id"]) == digest_value(observation["resource_id"]),
            "Exact geometry acknowledgement omitted the existing actual compact resource")
    duplicate = probe_by_name["duplicate_acknowledgement"]
    require(duplicate["pending"] is False and payload_map(duplicate["source"]) == payload_map(pending),
            "Duplicate acknowledgement changed completed source or recreated pending authority")
    check_inventory(duplicate["inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, duplicate["actual_compact"], tick, step)
    actual_full(duplicate["source_physical"], pending, row["before_physical"])
    require(payload_map(row["after_source"]) == payload_map(pending), "Geometry acknowledgement changed source material")
    check_inventory(row["after_inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, duplicate["actual_compact"], tick, step)
    actual_full(row["after_physical"], row["after_source"], row["before_physical"])

    later_before, later_after = row["late_source_before"], row["late_source_after"]
    later_id = digest_value(later_before["id"]); later_cell = min(payload_map(later_before))
    require(later_id != target and {index: payload for (identifier,index),payload in expected_full.items()
                                   if identifier == later_id} == payload_map(later_before),
            "Later pending source does not match complete retained material")
    exact_cut(later_before, later_after, later_cell, row["late_cut"])
    apply_debit(expected_full, expected_complete, later_before, later_cell)
    late = probe_by_name["late_old_source_acknowledgement"]
    require(late["pending"] is True and digest_value(late["pending_source_id"]) == later_id and
            payload_map(late["source"]) == payload_map(later_after),
            "Old-source acknowledgement consumed the new source's pending authority")
    check_inventory(late["inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, late["actual_compact"], tick, step)
    actual_full(late["source_physical"], later_before, late["source_physical"])
    serial = row["serial_cuts"]
    require(len(serial) == 18, "Missing continuing per-cell destruction population")
    single_id = digest_value(serial[0]["before"]["id"])
    require(single_id not in {target,later_id} and len(payload_map(serial[0]["before"])) == 19,
            "Serial cuts do not begin from a separate complete full source")
    physical_origin = serial[0]["actual_physical"]
    prior_source = serial[0]["before"]
    for offset, cut in enumerate(serial):
        before, after = cut["before"], cut["after"]
        require(payload_map(before) == payload_map(prior_source) and digest_value(before["id"]) == single_id and
                cut["cell"] == min(payload_map(before)) and len(payload_map(before)) == 19-offset,
                "Serial cut reused a stale source, selected a missing cell or skipped a source state")
        require({index: payload for (identifier,index),payload in expected_full.items()
                 if identifier == single_id} == payload_map(before), "Serial source differs from full authoritative inventory")
        exact_cut(before, after, cut["cell"], cut["cut"])
        require(cut["installed"].get("accepted") is True and cut["native_tick"] == tick and cut["physics_step"] == step,
                "Serial source geometry was not acknowledged at the same paused frontier")
        apply_debit(expected_full, expected_complete, before, cut["cell"])
        check_inventory(cut["inventory"], expected_full, expected_native, expected_complete, compact_source,
                        observation, cut["actual_compact"], tick, step)
        actual_full(cut["actual_physical"], after, physical_origin)
        claims, owner = independent_native(cut)
        require(claims == initial_motion and owner == identity and not cut["status"].get("pending",False),
                "Serial acknowledged geometry changed earlier native motion or retained pending custody")
        prior_source = after
    last = row["last_cell_before"]; last_probe = probe_by_name["last_structural_cell"]
    require(len(payload_map(last)) == 1 and payload_map(last) == payload_map(prior_source) == payload_map(last_probe["source"]) and
            last_probe["pending"] is False, "Unsupported final-body retirement erased its last authoritative atom")
    check_inventory(last_probe["inventory"], expected_full, expected_native, expected_complete, compact_source,
                    observation, last_probe["actual_compact"], tick, step)
    actual_full(last_probe["source_physical"], last, physical_origin)
    require(expected_complete[43] == 282, "Explicit authored sink ledger does not contain exactly twenty new erasures")
    before_release = roster_inventory(row["before_fresh_release"])
    require(before_release["full"] == expected_full and before_release["native"] == expected_native and
            before_release["complete"] == expected_complete and not before_release["held"] and
            row["before_fresh_motion"] == row["before_motion"], "Unobserved material or motion before fresh release")
    fresh = row["fresh_native_transfer"]
    fresh_source = reduce_source_partition(fresh)
    _, added = check_transfer(fresh, row["before_status"], 43)
    fresh_motion = motion(fresh)
    require(len(added) == 9 and set(fresh_motion) == set(initial_motion)|added and
            digest_value(fresh_source["capture"]["source_id"]) == target and fresh_source["tick"] == tick and
            fresh_source["space"] == compact_source["space"] and owner_identity(fresh) == identity and
            {atom["source_index"]:tuple(atom[key] for key in ("material","state_a","state_b","temperature","role","incarnation"))
             for atom in fresh_source["source_before"]} == payload_map(row["after_source"]),
            "Later native release is not the exact recaptured successfully acknowledged cut source")
    for atom in fresh_source["capture"]["atoms"]:
        key = (target,atom["source_index"])
        require(expected_full.pop(key,None) == tuple(atom[key] for key in
                ("material","state_a","state_b","temperature","role","incarnation")), "Fresh native source debit lost exact custody")
        expected_native[atom["material"]] += 1
    require(expected_native[43] == 18, "Fresh release did not add exactly nine native material cells")
    continuation = row["continuation"]
    require(len(continuation) == 12, "Missing actual mixed continuation after managed receipt boundaries")
    previous_claims, retired = fresh_motion, set()
    for offset, sample in enumerate(continuation,1):
        require(sample["native_tick"] == tick+offset and sample["physics_step"] == step+4*offset and
                sample["full_body_count"] == 16, "Mixed owner skipped/repeated time or changed ordinary coherent capacity")
        current = check_inventory(sample["inventory"], expected_full, expected_native, expected_complete,
                                  compact_source,observation,sample["actual_compact"],tick+offset,step+4*offset,False)
        require(sample["compact_observation"] == next(iter(current["compact"].values()))[0]["observation"],
                "Displayed compact cohort differs from actual material owner")
        claims, owner = independent_native(sample)
        require(owner == identity and all(serial in fresh_motion and serial not in retired and value[2] == 43
                                         for serial,value in claims.items()),
                "Later mixed interval invented, changed or resurrected native motion")
        retired.update(set(previous_claims)-set(claims)); previous_claims=claims
        require(digest_value(sample["status"]["debris"]["admitted"]) == 18 and
                digest_value(sample["status"]["debris"]["deposited"]) == len(retired),
                "Completed native motion lifetime count changed")
    final = roster_inventory(row["final"])
    require(final == roster_inventory(continuation[-1]["inventory"]) and row["final_status"] == continuation[-1]["status"],
            "Unobserved material mutation after final completed mixed frontier")
    disposal = row["whole_owner_retirement"]["m5_micro_resource_retirement"]
    require(row["helper_resources_retired"] is True and disposal.get("all_bodies_freed") is True and
            len(disposal["resources"]) == 1, "Existing compact raw resource did not retire at actual owner shutdown")
    freed = disposal["resources"][0]
    require(digest_value(freed["resource_id"]) == digest_value(observation["resource_id"]) and freed["body_freed"] is True and
            freed["natural_material_retirement"] is False and freed["scope"] == "explicit_whole_owner_disposal" and
            digest_value(freed["completed_tick"]) == tick+12, "Invalid or mislabelled physical disposal")
    return {"schema":"cybersand.m5.renaissance-cut-geometry-boundaries-reduction.v1","ok":True,"case_id":CASE,
            "ordinary_full_bodies":16,"existing_material_owning_compacts":1,"earlier_native_claims":9,
            "actual_individual_refusal_boundaries":list(PROBES),"actual_missing_shape_refusal":"PASS",
            "exact_source_and_same_resource_geometry":"PASS","complete_material_custody":"PASS",
            "serial_acknowledged_cuts":18,"registered_new_erased_redbrick":20,"final_total_redbrick":282,
            "fresh_native_release_atoms":9,"post_release_native_population":18,"subsequent_shared_intervals":12,
            "native_ticks_during_cut_and_refusal":0,"physical_steps_during_cut_and_refusal":0,
            "actual_compact_disposal":"PASS","BodyRetired_admission":"UNSUPPORTED",
            "exceptional_crash_durability":"UNSUPPORTED","common_405_matched_cases":"NOT_RUN",
            "source_runtime_custody":"REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS","disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    reduce_report(report)
    def row(value): return value["records"][0]
    def probe(value,name): return next(p for p in row(value)["probes"] if p["name"]==name)
    controls = {
        "missing_refusal":lambda d:row(d)["probes"].pop(),
        "foreign_source_accepted":lambda d:probe(d,"foreign_source")["receipt"].update(accepted=True),
        "partial_shape_accepted":lambda d:probe(d,"actual_partial_shape")["receipt"].update(accepted=True),
        "fake_missing_shape":lambda d:probe(d,"actual_partial_shape").update(source_physical=copy.deepcopy(row(d)["installed_physical"])),
        "changed_installed_mass":lambda d:row(d)["installed_physical"].update(mass=999),
        "replaced_actual_full_resource":lambda d:row(d)["restored_physical"].update(resource_id="999999"),
        "stale_acknowledgement_payload":lambda d:row(d)["acknowledged"].update(payload_digest="0"),
        "early_pending_release":lambda d:probe(d,"missing_source").update(pending=False),
        "lost_compact_material":lambda d:probe(d,"pending_interval")["inventory"]["micro_slots"][0]["inventory"].pop(),
        "changed_compact_generation":lambda d:probe(d,"pending_interval")["inventory"]["micro_slots"][0]["observation"].update(destination_generation="99999"),
        "lost_earlier_native_claim":lambda d:probe(d,"pending_interval")["status"]["motion"].pop(),
        "changed_actual_native_payload":lambda d:probe(d,"pending_interval")["native_readback"][0]["actual"].update(temperature=201),
        "protected_native_claim":lambda d:probe(d,"pending_interval")["native_readback"][0].update(mask=1),
        "changed_owner_identity":lambda d:probe(d,"pending_interval")["status"].update(owner_generation="99999"),
        "invented_sink":lambda d:row(d)["serial_cuts"][0]["cut"].update(removed_cells=2),
        "stale_serial_capture":lambda d:row(d)["serial_cuts"][1].update(before=copy.deepcopy(row(d)["serial_cuts"][0]["before"])),
        "cut_consumes_native_time":lambda d:probe(d,"pending_second_edit").update(native_tick=99999),
        "last_cell_erasure_accepted":lambda d:probe(d,"last_structural_cell")["receipt"].update(accepted=True),
        "fresh_transfer_changed_payload":lambda d:row(d)["fresh_native_transfer"]["native_credit"][0].update(material=7),
        "duplicated_mechanical_step":lambda d:row(d)["continuation"][1].update(physics_step=row(d)["continuation"][0]["physics_step"]),
        "invented_full_capacity":lambda d:row(d)["continuation"][0].update(full_body_count=17),
        "missing_actual_resource_free":lambda d:row(d)["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][0].update(body_freed=False),
    }
    rejected=[]
    for name,mutate in controls.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:
            reduce_report(changed)
        except (AssertionError,ValueError,KeyError,TypeError,IndexError):
            rejected.append(name)
        else:
            raise ValueError("Adverse managed geometry evidence accepted: "+name)
    return rejected


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log",type=Path);parser.add_argument("--output",type=Path);parser.add_argument("--adverse",action="store_true")
    args=parser.parse_args()
    matches=[json.loads(line.split(MARKER,1)[1]) for line in args.log.read_text(encoding="utf-8",errors="strict").splitlines() if MARKER in line]
    require(len(matches)==1,"Exactly one actual continuing geometry report required")
    result=reduce_report(matches[0])
    if args.adverse:result["adverse_controls"]=adverse(matches[0])
    rendered=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if args.output:args.output.write_text(rendered,encoding="utf-8")
    else:print(rendered,end="")


if __name__=="__main__":
    main()
