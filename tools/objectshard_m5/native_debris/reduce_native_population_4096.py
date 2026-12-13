#!/usr/bin/env python3
"""Independent 4,096-cell native population and complete custody oracle.

Each component retains original canonical transfer verification. Supplemental
retained-payload SHA256 observations exclude due schedules and are never common
fragment identities. Native/owner timings exclude separate raw diagnostics.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
import struct
from pathlib import Path
from reduce_renaissance_native import (
    amount, atoms, check_transfer, counts, digest_value, full_roster, grid_integer,
    motion, owner_identity, require, snapshot_payload, timing,
)
from reduce_native_material_chemistry import closed_mechanical

MARKER = "M5_RENAISSANCE_NATIVE_4096 "
CASE = "renaissance-native-simultaneous-population-4096-v1"
CONTRACT = "cybersand.m5.observed-payload-le-i64-sha256.v1"
MOTION_CONTRACT = "cybersand.m5.observed-motion-le-i64-sha256.v1"
OBSERVER_CONTRACT = "cybersand.m5.native-population-compact-observer.v1"
CLAIM_COLUMNS = ["serial","x","y","vx_q256","vy_q256","claim_material","stored_material",
                 "inspected_material","state_a","state_b","temperature","mask","owner_is_world"]


def payload_hash(width, height, values):
    words = [width,height]
    for index, cell in sorted(values.items()):
        words.extend((index,*cell))
    return hashlib.sha256(b"".join(struct.pack("<q", value) for value in words)).hexdigest()


def payload_census(values):
    totals = {}
    for value in values.values():
        totals[value[0]] = totals.get(value[0],0)+1
    return [[material,population] for material,population in sorted(totals.items())]


def source_summary(source):
    values = snapshot_payload(source)
    width, height = amount(source["width"],"source width",1,16384), amount(source["height"],"source height",1,16384)
    return {"id":str(digest_value(source["id"])),"generation":str(digest_value(source["generation"])),
            "width":width,"height":height,"material_revision":str(digest_value(source["material_revision"])),
            "geometry_revision":str(digest_value(source["geometry_revision"])),
            "topology_revision":str(digest_value(source["topology_revision"])),
            "structural":amount(source["structural"],"source structural count"),"owns_inventory":source["owns_inventory"],
            "observation_payload_sha256":payload_hash(width,height,values),"material_census":payload_census(values)}


def source_cohort(rows):
    require(isinstance(rows,list) and len(rows) == 16,"Complete raw sixteen-source cohort required")
    result = {}
    for row in rows:
        identity = digest_value(row["id"])
        require(identity > 0 and identity not in result,"Duplicated authoritative source identity")
        result[identity] = row
    return result


def summaries(rows):
    require(isinstance(rows,list) and len(rows) == 16,"Complete retained source cohort required")
    result = {}
    for row in rows:
        identity = digest_value(row["id"])
        require(identity > 0 and identity not in result and row["owns_inventory"] is True,
                "Changed, repeated or non-owning retained source observation")
        require(digest_value(row["generation"]) > 0 and
                all(digest_value(row[key]) > 0 for key in ("material_revision","geometry_revision","topology_revision")),
                "Missing actual source generation/revisions")
        result[identity] = row
    return result


def inventory(value, expected_sources):
    require(value["payload_observation_contract"] == CONTRACT and value["held_inventory"] == [],
            "Unknown observation scheme or retained committed custody")
    actual_sources = summaries(value["coherent"])
    require(actual_sources == expected_sources,"Retained source payload/revision cohort changed")
    total = counts(value["native_material_counts"])
    for source in actual_sources.values():
        for material, population in source["material_census"]:
            total[amount(material,"coherent material",1,255)] += amount(population,"coherent population",1,16384)
    return total


def atoms_payload(source):
    return {atom["source_index"]:tuple(atom[key] for key in
            ("material","state_a","state_b","temperature","role","incarnation")) for atom in atoms(source["atoms"])}


def after_transfer(previous, source):
    values = atoms_payload(source)
    updated = copy.deepcopy(previous)
    for key in ("id","generation","material_revision","geometry_revision","topology_revision"):
        updated[key] = str(digest_value(source[key]))
    updated["owns_inventory"] = source["owns_inventory"]
    updated["structural"] = sum(cell[4] == 1 for cell in values.values())
    updated["material_census"] = payload_census(values)
    updated["observation_payload_sha256"] = payload_hash(updated["width"],updated["height"],values)
    return updated


def actual_claims(value):
    rows = value["claims"]
    require(isinstance(rows,list) and len(rows) <= 4096,"Missing bounded direct native motion observations")
    status = copy.deepcopy(value["status"])
    status["motion"] = []
    for cell in rows:
        require(isinstance(cell,list) and len(cell) == len(CLAIM_COLUMNS),"Changed direct claim tuple contract")
        serial,x,y,vx,vy = (grid_integer(cell[index],"actual motion coordinate/velocity") for index in range(5))
        require(0 < serial <= 4096 and 0 <= x < 512 and 0 <= y < 220 and
                cell[5:12] == [43,43,43,0,0,200,0] and cell[12] is True,
                "Actual native claim changed payload, crossed support or entered protected occupancy")
        status["motion"].append({"serial":str(serial),"position":[x,y],"velocity_q":[vx,vy],"material":cell[5]})
    return status,motion(status)


def final_native(rows):
    require(isinstance(rows,list) and len(rows) == 4096,"Complete final actual native material grid required")
    result = set()
    for cell in rows:
        require(isinstance(cell,list) and len(cell) == 8,"Malformed final native payload row")
        at = (amount(cell[0],"final native x",0,511),amount(cell[1],"final native y",0,219))
        require(at not in result and cell[2:7] == [43,0,0,200,0] and cell[7] is True,
                "Duplicated or changed final actual native material")
        result.add(at)
    return result


def compact_observer(sample, claims, expected_sources, expected):
    measured = sample["compact_observer"]
    before, after = measured["before"], measured["after"]
    require(before == after,"Read-only compact observer changed actual time, material, claims or native state")
    require(before["tick"] == sample["tick"] and before["physics_step"] == sample["physics_step"] and
            before["status"] == sample["status"] and before["inventory"] == sample["inventory"] and
            counts(before["material_counts"]) == expected == inventory(before["inventory"],expected_sources),
            "Compact observer boundary differs from its actual completed loaded interval")
    state_hash = before["world_hash"]
    require(isinstance(state_hash,str) and len(state_hash) == 16 and all(c in "0123456789abcdef" for c in state_hash),
            "Compact observer lacks actual native physical-state hash")
    words = [len(claims)]
    for serial,(position,velocity,material) in sorted(claims.items()):
        words.extend((serial,*position,*velocity,material))
    observed_hash = hashlib.sha256(b"".join(struct.pack("<q",value) for value in words)).hexdigest()
    require(before["motion_observation_contract"] == MOTION_CONTRACT and
            before["motion_count"] == len(claims) and before["motion_sha256"] == observed_hash,
            "Compact observer claim digest differs from independent complete actual claim tuples")
    response = measured["response"]
    require(set(response) == {"schema","ok","accepted","owns_material","world_identity","world_incarnation",
            "owner_generation","completed_tick","physics_step","slots","admission_granted","scope","owner_operation_usec"},
            "Bounded compact observer copied undeclared material/motion populations or changed its schema")
    require(response["schema"] == "cybersand.m5.compact-frontier.v1" and response["ok"] is True and
            response["accepted"] is True and response["owns_material"] is False and response["admission_granted"] is False and
            response["slots"] == [{"slot":i,"active":False} for i in range(4)],
            "Cold observation fabricated an active compact, extra slot or material/admission authority")
    for name in ("world_identity","world_incarnation","owner_generation"):
        require(digest_value(response[name]) == digest_value(sample["status"][name]),"Compact observer changed owner identity")
    require(digest_value(response["completed_tick"]) == sample["tick"] and
            digest_value(response["physics_step"]) == sample["physics_step"],"Compact observer reports a different semantic frontier")
    encoded = measured["serialized_response"]
    size = amount(measured["serialized_bytes"],"bounded serialized compact response bytes",1,4096)
    require(isinstance(encoded,str) and len(encoded.encode("utf8")) == size and json.loads(encoded) == response,
            "Serialized observer byte count or actual value differs")
    duration = amount(measured["operation_usec"],"complete cold observer operation duration")
    require(amount(response["owner_operation_usec"],"nested native observer duration") <= duration <=
            amount(sample["diagnostic_usec"],"containing evidence duration"),
            "Cold observer duration exceeds its containing measured scope")
    return duration,size,len(claims)


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN",
            "Actual large specimen failed or was relabelled as original common coverage")
    rows = report["records"]
    require(isinstance(rows,list) and len(rows) == 1 and rows[0]["case_id"] == CASE,
            "Exactly one registered actual large population specimen required")
    row = rows[0]
    require((row["experimental_claim_limit"],row["atoms_per_transfer"],row["ordinary_full_body_limit"]) == (4096,256,16) and
            row["workers_requested"] == 4 and row["mechanical_segments"] == 4 and row["maximum_loaded_intervals"] == 400 and
            row["claim_row_contract"] == CLAIM_COLUMNS and row["payload_observation_contract"] == CONTRACT,
            "Population evidence changes an unqualified budget or observation contract")
    authored = source_cohort(row["authored_sources"])
    initial = source_cohort(row["initial_sources"])
    require(set(authored) == set(initial),"Authored/initial source identities differ")
    expected_sources = {identifier:source_summary(source) for identifier,source in initial.items()}
    require({amount(body["id"],"physical body identity",1) for body in row["physical_full_roster"]} == set(initial),
            "Material identities differ from actual full-body resources")
    cuts = row["bridge_cuts"]
    require(isinstance(cuts,list) and len(cuts) == 16,"Sixteen actual source bridge cuts required")
    cut_ids, coordinates = set(), set()
    for cut in cuts:
        identity = digest_value(cut["id"])
        require(identity in initial and identity not in cut_ids and cut["receipt"].get("ok") is True and cut["installed"] is True,
                "Missing, duplicate or unacknowledged source bridge cut")
        cut_ids.add(identity)
        before, after = snapshot_payload(authored[identity]), snapshot_payload(initial[identity])
        index = amount(cut["index"],"actual cut local index",0,16383)
        require(index in before and before[index][:5] == (43,0,0,200,1) and len(before) == 513 and
                after == {at:value for at,value in before.items() if at != index},
                "Source cut changed more than the exact bridge cell")
        width = amount(authored[identity]["width"],"authored source width",1,16384)
        at = (grid_integer(authored[identity]["position_x"],"source completed x")+index%width,
              grid_integer(authored[identity]["position_y"],"source completed y")+index//width)
        require(at == (cut["x"],cut["y"]) and at not in coordinates,"Cut source/world coordinates disagree")
        coordinates.add(at)
        require(digest_value(cut["generation"]) == digest_value(authored[identity]["generation"]) ==
                digest_value(initial[identity]["generation"]),"Actual cut changed source generation")
    require(coordinates == {(36+column*100,32+column_row*42) for column in range(4) for column_row in range(4)},
            "Original large population authoring geometry changed")
    authored_counts = counts(row["authored_material_counts"])
    expected = counts(row["initial_material_counts"])
    expected_from_authored = list(authored_counts)
    expected_from_authored[43] -= 16
    require(expected == expected_from_authored and expected[43] == 8192 and expected[1] == 2048 and
            sum(expected) == 10240 and inventory(row["initial_inventory"],expected_sources) == expected and
            counts(row["initial_inventory"]["native_material_counts"])[43] == 0,
            "Source creation/cuts or complete initial native/coherent census do not close")
    published = {}
    require(isinstance(report["completed_transfers"],list) and len(report["completed_transfers"]) == 16,
            "Exactly sixteen independent actual 256-cell transfers required")
    for entry in report["completed_transfers"]:
        receipt = entry["transfer"]
        key = (digest_value(receipt["world_identity"]),digest_value(receipt["transaction"]))
        require(key not in published,"Repeated canonical transfer receipt")
        published[key] = receipt
    transitions = row["transitions"]
    require(isinstance(transitions,list) and len(transitions) == 16,"Missing actual admission timing/inventory boundaries")
    consumed, used_sources, admitted_ids = set(), set(), set()
    previous, first_identity, first_tick = None,None,None
    admission_times = []
    stages_recorded = "admission_stage_contract" in row
    operations = ("prepare","frozen","geometry","reserve_placement","commit_placement","terrain")
    stage_times = {name:[] for name in operations}
    outside_bridge = []
    if stages_recorded:
        require(row["admission_stage_contract"] == "cybersand.m5.native-owner-admission-stages.v1",
                "Unknown actual native admission stage contract")
    for offset, boundary in enumerate(transitions,1):
        key = (digest_value(boundary["world_identity"]),digest_value(boundary["transaction"]))
        require(key in published and key not in consumed,"Unknown or duplicated actual admission transaction")
        consumed.add(key)
        receipt = published[key]
        if stages_recorded:
            stages = boundary["operation_timings"]
            require(isinstance(stages,list) and [s["operation"] for s in stages] == list(operations),
                    "Missing/reordered measured native owner operation")
            nested = 0
            for measured in stages:
                require(measured["accepted"] is True and digest_value(measured["transaction"]) == key[1],
                        "Stage duration belongs to a refused or different transaction")
                duration = amount(measured["duration_usec"],"nested native bridge microseconds")
                stage_times[measured["operation"]].append(duration)
                nested += duration
            whole = amount(boundary["admission_usec"],"whole actual admission microseconds")
            require(nested <= whole,"Sequential nested native operations exceed containing admission")
            outside_bridge.append(whole-nested)
        else:
            require("operation_timings" not in boundary,"Native operation timing lacks an explicit contract")
        source_id = digest_value(boundary["source_id"])
        require(source_id in initial and source_id not in used_sources and
                source_id == digest_value(receipt["capture"]["source_id"]),"Large admission has wrong/reused parent")
        used_sources.add(source_id)
        if previous is not None:
            require(motion(boundary["prior_motion"]) == motion(previous) and
                    owner_identity(boundary["prior_motion"]) == first_identity and boundary["prior_motion"]["tick"] == first_tick,
                    "Admission lost earlier live claims or changed native owner/frontier")
        reduced, added = check_transfer(receipt,boundary["prior_motion"],43,256)
        full_roster(row,receipt,16)
        require(len(motion(receipt)) == offset*256 and added.isdisjoint(admitted_ids),
                "Simultaneous claim cohort failed to accumulate exactly")
        admitted_ids.update(added)
        identity,tick = owner_identity(receipt),amount(receipt["tick"],"admission completed frontier")
        if previous is None:
            first_identity,first_tick = identity,tick
        require(identity == first_identity and tick == first_tick,"Simultaneous release changed ownership or advanced time")
        before_source = receipt["source_before"]
        require(atoms_payload(before_source) == snapshot_payload(initial[source_id]) and
                all(digest_value(before_source[key]) == digest_value(initial[source_id][key])
                    for key in ("id","generation","session","material_revision","geometry_revision","topology_revision","payload_digest")),
                "Large transfer did not use the actual post-cut source capture")
        expected_sources[source_id] = after_transfer(expected_sources[source_id],receipt["source_after"])
        require(inventory(boundary["inventory"],expected_sources) == expected and
                counts(boundary["inventory"]["native_material_counts"])[43] == offset*256,
                "Admission source debit/native credit fails complete global custody")
        previous = receipt
        admission_times.append(amount(boundary["admission_usec"],"complete synchronous admission duration"))
    require(consumed == set(published) and len(admitted_ids) == 4096,"Incomplete canonical transfer population")
    admitted = row["admitted"]
    previous_claims = motion(admitted["status"])
    require(previous_claims == motion(previous) and len(previous_claims) == 4096 and
            owner_identity(admitted["status"]) == first_identity and admitted["tick"] == first_tick and
            inventory(admitted["inventory"],expected_sources) == expected == counts(admitted["material_counts"]),
            "Actual peak population differs from completed admissions")
    require(digest_value(admitted["status"]["motion_capacity"]) == 4096 and
            digest_value(admitted["status"]["transfer_atom_limit"]) == 256,"Existing native bounds changed")
    initial_x = {serial:data[0][0] for serial,data in previous_claims.items()}
    values = row["samples"]
    require(isinstance(values,list) and 48 <= len(values) <= 400,"Sustained loaded native intervals required")
    retired, direct, previous_observation = set(),0,admitted
    elapsed,diagnostics,native_ns,motion_ns,publication_ns,workers,memory,active_before = [],[],[],[],[],[],[],[]
    observer_recorded = "compact_observer_contract" in row
    observer_times,observer_bytes,observer_populations = [],[],[]
    if observer_recorded:
        require(row["compact_observer_contract"] == OBSERVER_CONTRACT and row["compact_observer_intervals"] == 12,
                "Unknown bounded compact-observer cadence or evidence contract")
    previous_updates = digest_value(admitted["status"]["debris"]["updates"])
    for offset,value in enumerate(values,1):
        require(value.get("ok") is True and amount(value["full_body_count"],"full coherent population",1,16) == 16,
                "Missing actual large native/mechanical interval")
        closed_mechanical(value,previous_observation)
        status,claims = actual_claims(value)
        require(owner_identity(status) == first_identity and status["tick"] == value["tick"] and
                digest_value(status["debris"]["intervals"]) == offset,
                "Large activity changed World/owner/lane or lost a completed interval")
        require(set(claims) <= admitted_ids and not (set(claims)&retired),"Unknown or resurrected motion identity")
        for serial,(at,velocity,material) in claims.items():
            require(serial in previous_claims and at[0] == initial_x[serial] and velocity[0] == 0 and
                    0 <= at[1]-previous_claims[serial][0][1] <= 8,
                    "Actual lattice motion exceeded admitted translational envelope")
        newly_retired = set(previous_claims)-set(claims)
        retired.update(newly_retired)
        require(digest_value(status["debris"]["deposited"]) == len(retired) and
                digest_value(status["debris"]["admitted"]) == len(admitted_ids),
                "Natural retirement/lifetime accounting differs from observed serial cohort")
        updates = digest_value(status["debris"]["updates"])
        require(updates-previous_updates == len(previous_claims),"Motion update count differs from loaded population")
        previous_updates = updates
        require(inventory(value["inventory"],expected_sources) == expected == counts(value["material_counts"]) and
                counts(value["inventory"]["native_material_counts"])[43] == 4096,
                "Complete material custody changed during loaded activity")
        active_before.append(len(previous_claims))
        direct += len(claims)
        elapsed.append(amount(value["owner_interval_usec"],"actual loaded owner duration"))
        diagnostics.append(amount(value["diagnostic_usec"],"separate raw evidence duration"))
        workers.append(amount(value["workers_observed"],"actual participating native workers",0,6))
        memory.append(amount(value["engine_static_memory_bytes"],"Godot static allocator bytes"))
        if observer_recorded and (offset-1)%12 == 0:
            duration,size,population = compact_observer(value,claims,expected_sources,expected)
            observer_times.append(duration);observer_bytes.append(size);observer_populations.append(population)
        else:
            require("compact_observer" not in value,"Unregistered or off-cadence compact observer operation")
        for target,key in ((native_ns,"native_ns"),(motion_ns,"motion_ns"),(publication_ns,"publication_ns")):
            target.append(digest_value(status["debris"][key])/1000)
        previous_claims,previous_observation = claims,value
    final = row["final_status"]
    require(motion(final) == previous_claims and owner_identity(final) == first_identity and
            final["tick"] == values[-1]["tick"] and final["debris"] == values[-1]["status"]["debris"],
            "Final actual population differs from last completed interval")
    if previous_claims:
        require(len(values) == 400 and row["completion"] == "active_custody_retained",
                "Bounded retained activity mislabelled as complete natural deposition")
    else:
        require(row["completion"] == "all_deposited" and len(retired) == 4096,"Incomplete actual natural deposition")
    final_sources = source_cohort(row["final_sources"])
    require({identity:source_summary(source) for identity,source in final_sources.items()} == expected_sources and
            inventory(row["final_inventory"],expected_sources) == expected == counts(row["final_material_counts"]),
            "Complete final raw retained source/material partition differs")
    native = final_native(row["native_cells"])
    require({data[0] for data in previous_claims.values()} <= native,"Active final claims lack actual native material")
    columns = []
    for column in range(4):
        left = 37+column*100
        cells = {(x,y) for x,y in native if left <= x < left+16}
        require(len(cells) == 1024,"Native matter crossed independent zero-horizontal-motion columns")
        minimum,maximum = min(y for x,y in cells),max(y for x,y in cells)
        columns.append({"left":left,"native_cells":len(cells),"minimum_y":minimum,"maximum_y":maximum,
                        "unoccupied_cells_in_extent":16*(maximum-minimum+1)-len(cells)})
    require(digest_value(final["debris"]["peer_contacts"]) > 0 and digest_value(final["debris"]["relocations"]) > 4096,
            "Large specimen lacked actual competing debris contact or sustained relocation")
    bins = {}
    for name,minimum,maximum in (("4096",4096,4096),("1024_to_4095",1024,4095),
                                 ("256_to_1023",256,1023),("1_to_255",1,255)):
        durations = [duration for duration,active in zip(elapsed,active_before) if minimum <= active <= maximum]
        if durations:
            bins[name] = timing(durations,"owner interval grouped by actual active population before stepping")
    return {"version":"cybersand.m5.native-population-4096.v1","case_id":CASE,
            "actual_canonical_transfers":16,"atoms_per_transfer":256,"active_peak":4096,
            "native_material_cells":4096,"full_coherent_bodies":16,"retained_full_material_cells":4096,
            "natural_depositions":len(retired),"final_active_claims":len(previous_claims),"completion":row["completion"],
            "complete_material_custody":"PASS","actual_native_payload_readbacks":direct+4096,
            "loaded_intervals":len(values),"minimum_active_before_interval":min(active_before),
            "mean_active_before_interval":sum(active_before)/len(active_before),"loaded_cell_intervals":sum(active_before),
            "actual_peer_contacts":digest_value(final["debris"]["peer_contacts"]),
            "actual_relocations":digest_value(final["debris"]["relocations"]),
            "actual_participating_workers_min":min(workers),"actual_participating_workers_max":max(workers),
            "whole_admission":timing(admission_times,"whole synchronous actual transition; pump budget does not bound it"),
            "admission_native_bridge_operations":{name:timing(stage_times[name],
                "sequential native bridge call nested within whole admission") for name in operations}
                if stages_recorded else "NOT_RECORDED_IN_THIS_EXECUTED_SOURCE",
            "admission_outside_native_bridge":timing(outside_bridge,
                "whole admission minus sequential bridge calls; includes unseparated scene geometry and orchestration")
                if stages_recorded else "NOT_RECORDED_IN_THIS_EXECUTED_SOURCE",
            "loaded_owner_interval":timing(elapsed,"direct owner call; raw diagnostics excluded"),
            "loaded_owner_by_active_population":bins,
            "native_world_tick":timing(native_ns,"nested in owner duration; never add enclosing scopes"),
            "native_motion":timing(motion_ns,"nested claim motion"),
            "native_publication":timing(publication_ns,"nested claim publication"),
            "separate_raw_diagnostics":timing(diagnostics,"raw evidence readback; outside owner timing"),
            "bounded_compact_observer":{
                "contract":OBSERVER_CONTRACT,"cadence_loaded_intervals":12,"actual_queries":len(observer_times),
                "unchanged_time_material_claims_and_native_hash":"PASS","compact_slots_per_response":4,
                "active_compacts":0,"copied_native_or_material_populations":False,
                "active_native_claims_min":min(observer_populations),"active_native_claims_max":max(observer_populations),
                "operation":timing(observer_times,"read-only compact_frontier owner call; nested within separate raw diagnostics, outside owner interval timing"),
                "serialized_response_bytes":{"min":min(observer_bytes),"max":max(observer_bytes),"sum":sum(observer_bytes)},
                "scope":"Cold four-slot observer with sixteen full bodies and loaded native debris; active compact policy cost belongs to its separate specimen"}
                if observer_recorded else "NOT_RECORDED_IN_THIS_EXECUTED_SOURCE",
            "completed_ticks_per_measured_second":len(values)*1_000_000/sum(elapsed) if sum(elapsed) else None,
            "motion_storage_lower_bound_bytes":digest_value(final["motion_storage_lower_bound"]),
            "godot_static_allocator_bytes_min":min(memory),"godot_static_allocator_bytes_max":max(memory),
            "process_rss":"NOT_MEASURED_BY_GODOT_STATIC_ALLOCATOR","native_column_observations":columns,
            "payload_observation_contract":CONTRACT,"canonical_digest":"registry-fragment-atom-fnv64-v1",
            "persistent_native_lineage":"NOT_CLAIMED_AFTER_MOTION_RETIREMENT","common_405_matched_cases":"NOT_RUN",
            "source_runtime_custody":"REQUIRES_MATCHING_BUILD_AND_LAUNCH_RECEIPTS","disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse_controls(report):
    reduce_report(report)
    controls = {
        "native-payload-substitution":lambda d:d["records"][0]["samples"][0]["claims"][0].__setitem__(6,2),
        "duplicated-live-claim":lambda d:d["records"][0]["samples"][0]["claims"].append(copy.deepcopy(d["records"][0]["samples"][0]["claims"][0])),
        "hidden-retained-payload-change":lambda d:d["records"][0]["samples"][0]["inventory"]["coherent"][0].__setitem__("observation_payload_sha256","0"*64),
        "false-aggregate-native-census":lambda d:d["records"][0]["samples"][0]["inventory"]["native_material_counts"].__setitem__(43,4095),
        "unknown-motion-identity":lambda d:d["records"][0]["samples"][0]["claims"][0].__setitem__(0,999999),
        "duplicated-loaded-frontier":lambda d:d["records"][0]["samples"][1].__setitem__("tick",d["records"][0]["samples"][0]["tick"]),
        "missing-final-native-cell":lambda d:d["records"][0]["native_cells"].pop(),
        "changed-ordinary-roster-capacity":lambda d:d["records"][0].__setitem__("ordinary_full_body_limit",32),
        "false-source-cut":lambda d:d["records"][0]["bridge_cuts"][0].__setitem__("index",0),
        "fabricated-extra-motion-update":lambda d:d["records"][0]["samples"][0]["status"]["debris"].__setitem__("updates","0"),
    }
    result = []
    if "admission_stage_contract" in report["records"][0]:
        controls.update({
            "unregistered-admission-stage":lambda d:d["records"][0]["transitions"][0]["operation_timings"][0].__setitem__("operation","invented"),
            "stage-outside-containing-duration":lambda d:d["records"][0]["transitions"][0]["operation_timings"][0].__setitem__(
                "duration_usec",d["records"][0]["transitions"][0]["admission_usec"]+1),
            "stage-wrong-transaction":lambda d:d["records"][0]["transitions"][0]["operation_timings"][0].__setitem__("transaction","0"),
        })
    if "compact_observer_contract" in report["records"][0]:
        def observation(d):
            return d["records"][0]["samples"][0]["compact_observer"]
        def response_change(d,key,value):
            observed = observation(d);observed["response"][key] = value
            observed["serialized_response"] = json.dumps(observed["response"],separators=(",",":"),sort_keys=True)
            observed["serialized_bytes"] = len(observed["serialized_response"].encode("utf8"))
        controls.update({
            "observer-omitted":lambda d:d["records"][0]["samples"][0].pop("compact_observer"),
            "observer-off-cadence":lambda d:d["records"][0]["samples"][1].__setitem__("compact_observer",copy.deepcopy(observation(d))),
            "observer-changed-clock":lambda d:observation(d)["after"].__setitem__("physics_step",99999),
            "observer-changed-native-state":lambda d:observation(d)["after"].__setitem__("world_hash","0"*16),
            "observer-changed-claims":lambda d:observation(d)["after"].__setitem__("motion_sha256","0"*64),
            "observer-changed-census":lambda d:observation(d)["after"]["material_counts"].__setitem__(43,1),
            "observer-copied-native-population":lambda d:response_change(d,"motion",[1]),
            "observer-missing-slot":lambda d:response_change(d,"slots",[{"slot":i,"active":False} for i in range(3)]),
            "observer-wrong-world":lambda d:response_change(d,"world_identity","1"),
            "observer-false-byte-count":lambda d:observation(d).__setitem__("serialized_bytes",1),
            "observer-oversized-response":lambda d:response_change(d,"scope","x"*4097),
            "observer-duration-outside-scope":lambda d:observation(d).__setitem__("operation_usec",d["records"][0]["samples"][0]["diagnostic_usec"]+1),
        })
    for name,mutate in controls.items():
        changed = copy.deepcopy(report)
        mutate(changed)
        try:
            reduce_report(changed)
        except (ValueError,KeyError,TypeError,IndexError):
            result.append({"case":name,"refused":True})
        else:
            raise ValueError("Native 4,096 population adverse evidence accepted: "+name)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("--output",type=Path)
    args = parser.parse_args()
    raw = args.input.read_text(encoding="utf-8")
    if raw.lstrip().startswith("{"):
        report = json.loads(raw)
    else:
        candidates = [json.loads(line.split(MARKER,1)[1]) for line in raw.splitlines() if MARKER in line]
        require(len(candidates) == 1,"Exactly one actual large native report required")
        report = candidates[0]
    reduced = reduce_report(report)
    reduced["adverse_controls"] = adverse_controls(report)
    output = json.dumps(reduced,indent=2,sort_keys=True)+"\n"
    if args.output:
        args.output.write_text(output,encoding="utf-8")
    else:
        print(output,end="")


if __name__ == "__main__":
    main()
