#!/usr/bin/env python3
"""Independent actual Lab natural recut, deposition, reuse and authoring oracle.

The fixture is separate from the unchanged ten-scene and original405 populations.
No candidate physics or material implementation is imported. Existing independent
geometry, unit-cell mass, source partition and near-grid retirement readers apply.
"""
from __future__ import annotations
import argparse
import copy
import json
from collections import Counter
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import atoms, capture, close
from reduce_compact_recut import geometry, plan
from reduce_compact_envelope_reuse import direct_native
from reduce_dynamic_destruction import compact_transfer, full_resource_key, physical, selected_transfer
from reduce_micro_retirement import reduce_retirement
from reduce_micro_roster import roster_inventory

MARKER = "M5_RENAISSANCE_GRAPHICAL_LIFECYCLE_RESULT "
CAPTURES = ["authored-lifecycle", "compact-selected", "recut-children", "natural-fall",
            "settled-children", "retirement-pending", "native-deposition",
            "reused-compact-children", "continued-authoring"]


def read_log(path):
    report = None
    with Path(path).open(encoding="utf-8") as stream:
        for line in stream:
            require(not line.lstrip().startswith(("SCRIPT ERROR:", "ERROR:", "FATAL:")), "Actual engine diagnostic")
            if line.startswith(MARKER):
                require(report is None, "Duplicate terminal")
                report = json.loads(line[len(MARKER):])
    require(report is not None, "Missing actual Lab terminal")
    return report


def grid_point(value):
    if isinstance(value, str):
        value = [float(v.strip()) for v in value.strip("()").split(",")]
    require(len(value) == 2 and all(float(v).is_integer() for v in value), "Nonintegral authored coordinate")
    return tuple(int(v) for v in value)


def clocks(row):
    return row["tick"], row["physics_step"]


def same_time(before, after):
    require(clocks(before) == clocks(after), "Transaction changed native or mechanical time")


def pump_frames(rows, before, after, kind):
    require(0 < len(rows) <= (16 if kind in ("recut", "retirement") else 64), "Missing or unbounded control pump")
    frames = [row["process_frame"] for row in rows]
    require(all(a < b for a, b in zip(frames, frames[1:])), "More than one UI pump recorded in one process frame")
    for row in rows:
        same_time(before, row["before"]); same_time(before, row["after"])
        require(row["before"]["paused"] is row["after"]["paused"] is True and
                row["before"]["stopped"] is row["after"]["stopped"] is False,
                "UI transaction ran physical time or stopped silently")
    same_time(before, after)
    require(rows[-1]["after"]["owner_pending"] is False and rows[-1]["after"]["queued_cells"] == 0,
            "UI pump did not complete authoritative work")
    if kind == "recut":
        phases = [row["after"]["m5"]["compact_split"]["phase"] for row in rows]
        require(phases == ["Prepared", "Reserved", "Frozen", "Frozen", "Frozen", "Installed", "Credited",
                           "ResourceRetired", "Complete", "Complete"], "Bounded one-operation recut frontier changed")


def reduce_report(report):
    require(report.get("schema") == "cybersand.m5.graphical-lifecycle.actual-engine.v1" and report.get("ok") is True and
            report.get("failures") == [] and report.get("retired") is True, "Actual Lab lifecycle failed")
    case = report["record"]
    require(case["case_id"] == "M5-R3-actual-lab-natural-recut-reuse-001" and case["extent"] == [512, 256] and
            case["floor"] == [0, 224, 512, 4] and case["origins"] == [[30, 208], [140, 208]] and
            case["segments"] == 4 and case["workers_configured"] == 2 and case["rest_interval_limit"] == 60,
            "Predeclared Lab fixture changed")
    require(len(case["cuts"]) == len(case["transfers"]) == len(case["recuts"]) == len(case["retirements"]) == 2 and
            len(case["separation"]) == 2 and all(len(rows) == 13 for rows in case["separation"]) and
            len(case["continuing"]) == 24 and len(case["continued_painting"]) == 3 and
            1 <= len(case["natural_intervals"]) <= 60, "Required control or interval population changed")
    rectangles = [[30, 208, 10, 8], [40, 208, 30, 1], [140, 208, 10, 8], [150, 208, 30, 1]]
    rectangles += [[100 + 24 * i, 180, 3, 3] for i in range(14)]
    require([row["rectangle"] for row in case["authoring"]] == rectangles, "Actual authoring rectangle population changed")
    points = set()
    for row, rectangle in zip(case["authoring"], rectangles):
        x, y, width, height = rectangle
        expected = {(xx, yy) for xx in range(x, x + width) for yy in range(y, y + height)}
        actual = [grid_point(cell["position"]) for cell in row["queued"]]
        require(len(actual) == len(expected) and set(actual) == expected and not points.intersection(expected) and
                all(cell["material"] == 43 for cell in row["queued"]), "Rectangle callback lost or altered material")
        points.update(expected)
        pump_frames(row["frames"], case["initial"], case["authored"], "authoring")
    require(len(points) == 346, "Authored cell count changed")
    first = case["authored"]; first_inventory = roster_inventory(first["inventory"])
    full = dict(first_inventory["full"]); native = [0] * 256; native[1] = 2048
    total = native.copy(); total[43] = 346
    require(len(full) == 346 and first_inventory["complete"] == total and first_inventory["native"] == native and
            clocks(first) == (1, 0), "Initial actual full/native population changed")
    initial = roster_inventory(case["initial"]["inventory"])
    require(initial["native"] == native and initial["complete"] == native and not initial["full"] and
            not initial["compact"] and case["initial"]["full_count"] == 0, "Blank Lab was not the actual authoring source")
    active = {}; resources = set(); generations = set(); freed = set(); slot_history = {}; contacts = {}
    sinks = 0; created = 346; intervals = 0; observed = 0; world_identity = None
    deposited = {}; retired_children = {}; reuses = []; recuts = []; retirements = []

    def observe(row):
        nonlocal observed, world_identity
        inv = roster_inventory(row["inventory"])
        require(inv["full"] == full and inv["native"] == native and inv["complete"] == total and not inv["held"] and
                set(inv["compact"]) == set(active), "Complete material custody differs")
        require(row["full_count"] == len(row["full_resources"]) == len(row["full_physical"]) == len(row["native_shards"]) == 16 and
                full_resource_key(row) == full_resource_key(first), "Unaffected sixteen-full-body resources changed")
        require(row["tick"] == row["inventory"]["tick"] == int(row["m5"]["tick"]), "Mixed native frontier")
        for body in row["full_physical"]:
            identity = digest_value(body["id"])
            shard = next(s for s in row["native_shards"] if digest_value(s["id"]) == identity)
            payload = {cell[0]: tuple(cell[1:]) for cell in shard["occupied"]}
            require(len(payload) == len(shard["occupied"]) and shard["owns_inventory"] is True and
                    shard["has_body"] is True and shard["geometry_pending"] is False and
                    payload == {index: value for (owner, index), value in full.items() if owner == identity},
                    "Sparse full source inventory or geometry is stale")
            geometry(body["physical"], [(index % shard["width"], index // shard["width"]) for index in payload])
        actual = {digest_value(p["resource_id"]): p for p in row["actual"]}
        require(len(actual) == len(row["actual"]) == len(active) and
                set(actual) == {item["resource"] for item in active.values()} and not freed.intersection(actual),
                "Compact backend resources missing, duplicated or already freed")
        shapes = {}
        for tx, item in active.items():
            slot, payload = inv["compact"][tx]; observation = slot["observation"]
            require(payload == item["capture"]["atoms"] and slot["slot"] == item["slot"] and
                    digest_value(observation["resource_id"]) == item["resource"] and
                    digest_value(observation["destination_generation"]) == item["generation"], "Compact generation or material changed")
            require(int(slot["completed_native_tick"]) == row["tick"] and
                    int(observation["physics_step"]) == row["physics_step"] and row["tick"] - int(observation["completed_tick"]) in (0, 1),
                    "Stale compact material/physical observation")
            dimensions = physical(actual[item["resource"]], payload, item["capture"]["bounds"][2],
                                  item["resource"], item["space"], observation["pose"], shapes)
            require(dimensions["rectangles"] <= 16 and len(payload) <= 64 and
                    actual[item["resource"]]["sleeping"] is observation["sleeping"], "Compact bounds or actual sleeping state changed")
            if actual[item["resource"]]["contacts"]:
                contacts.setdefault(item["resource"], set()).add(row["physics_step"])
        status = row["m5"]
        require(status.get("microfragments", []) == row["inventory"]["micro_slots"],
                "Displayed native compact status differs from authoritative inventory")
        require(status.get("pending", False) is False and status.get("motion_held", False) is False and
                status.get("motion", []) == [], "Completed observation hides pending or unrelated native claim work")
        if status.get("enabled"):
            require((status["ordinary_full_body_limit"], status["microfragment_capacity_slots"],
                     status["microfragment_capacity_atoms"], status["microfragment_capacity_shapes"], status["microfragment_count"]) ==
                    (16, 4, 256, 64, len(active)), "Existing resource envelope changed")
            identity = tuple(digest_value(status[k]) for k in ("world_identity", "world_incarnation", "owner_generation", "native_instance_id"))
            if world_identity is None:
                world_identity = identity
            require(identity == world_identity, "Native World or selected owner was replaced")
        refs = sum(len(p["shapes"]) for p in row["actual"])
        dimensions = {tuple(s["half_extents"]) for p in row["actual"] for s in p["shapes"]}
        require(row["helper"].get("pooled_shape_references", 0) == refs and
                row["helper"].get("pooled_shapes", 0) == len(dimensions) and
                row["helper"].get("authoritative_material_cells", 0) == 0, "Physical shape custody changed")
        accounting = row["accounting"]
        require(accounting["authored_created"][43] == created and accounting["authored_destroyed"][43] == sinks,
                "Authored source or sink changed")
        for material in range(1, 256):
            amount = sum(accounting[k][material] for k in ("setup_created", "authored_created", "world_tick_delta", "created"))
            amount -= sum(accounting[k][material] for k in ("authored_destroyed", "destroyed", "expired", "reset_disposed"))
            require(amount == total[material], "Lifetime material accounting fails")
        observed += 1

    def advance(before, row, parent=None, index=None):
        nonlocal intervals
        same_time(before, row["before"]); observe(row["before"])
        commands = row["commands"]
        if parent is not None and index in (0, 12):
            mass = sum(key[0] == parent for key in full)
            require(row["control"] == "Impulse selected" and len(commands) == 1 and commands[0]["kind"] == "impulse" and
                    digest_value(commands[0]["body_id"]) == parent and commands[0]["torque"] == 0 and
                    grid_point(commands[0]["impulse"]) == ((-60 if index == 0 else 60) * mass, 0),
                    "Unregistered or unbounded selected-parent impulse")
        else:
            require(row["control"] == "Single interval" and commands == [], "Unexpected physical command")
        after = row["after"]; observe(after)
        require(clocks(after) == (before["tick"] + 1, before["physics_step"] + 4), "Missing or duplicated actual interval")
        intervals += 1
        return after

    def add_compact(item, tx):
        require(tx not in active and item["resource"] not in resources and item["generation"] not in generations,
                "Transaction, resource or destination generation reused")
        old = slot_history.get(item["slot"])
        if old:
            require(old[1] in freed and item["generation"] > old[0], "Compact slot reused before retirement or without new generation")
            reuses.append({"slot": item["slot"], "old_generation": old[0], "new_generation": item["generation"],
                           "old_resource": old[1], "new_resource": item["resource"]})
        slot_history[item["slot"]] = item["generation"], item["resource"]
        active[tx] = item; resources.add(item["resource"]); generations.add(item["generation"])

    observe(first); previous = first
    for number, cut in enumerate(case["cuts"]):
        same_time(previous, cut["before"]); observe(cut["before"])
        event = cut["event"]; receipt = event["receipt"]
        require(receipt.get("ok") is True and receipt["operation"] == "erase" and
                digest_value(receipt["owner"]) == digest_value(cut["source_id"]) == digest_value(event["id"]) and
                receipt["cell"] == event["cell"] and cut["origin"] == case["origins"][number] and
                grid_point(receipt["position"]) == (cut["origin"][0] + 24, cut["origin"][1]), "Actual coherent cut receipt differs")
        removed = full.pop((digest_value(receipt["owner"]), receipt["cell"]), None)
        require(removed is not None and removed[:5] == (43, 0, 0, 200, 1), "Authored bridge did not remove one exact cell")
        sinks += 1; total[43] -= 1
        observe(cut["after"]); same_time(previous, cut["after"]); previous = cut["after"]

    for number, transfer in enumerate(case["transfers"]):
        same_time(previous, transfer["before"]); observe(transfer["before"])
        require(transfer["queued"].get("accepted") is True and len(transfer["results"]) == 1 and
                transfer["results"][0].get("accepted") is True, "Actual Release compact queue refused")
        receipt = selected_transfer(transfer["results"][0]["receipt"])
        resource = digest_value(receipt["microfragment"]["observation"]["resource_id"])
        actual = next(p for p in transfer["after"]["actual"] if digest_value(p["resource_id"]) == resource)
        item = compact_transfer(receipt, actual); parent = digest_value(item["capture"]["source_id"])
        require(parent == digest_value(transfer["id"]) and len(item["capture"]["atoms"]) == 15 and not active,
                "Release selected wrong source or population")
        for atom in item["capture"]["atoms"]:
            require(full.pop((parent, atom["source_index"]), None) ==
                    tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation")),
                    "Native full debit differs from exact compact credit")
        add_compact(item, digest_value(receipt["transaction"]))
        observe(transfer["after"]); pump_frames(transfer["frames"], transfer["before"], transfer["after"], "transfer")
        previous = transfer["after"]
        for index, row in enumerate(case["separation"][number]):
            previous = advance(previous, row, parent, index)
        recut = case["recuts"][number]; same_time(previous, recut["before"]); observe(recut["before"])
        split = recut["receipt"]
        require(split["phase"] == "Complete" and split["pending"] is False and split["material_committed"] is True,
                "Actual compact recut did not finish")
        prepared = copy.deepcopy(split); prepared.update(phase="Prepared", pending=True)
        reduced = plan(prepared, recut["before"])
        selected = recut["selected"]
        require(reduced["source_atoms"] == 15 and reduced["child_atoms"] == [7, 7] and
                selected["observation"] == split["source"] and selected["atom"] == split["removed"] and
                abs(split["source"]["pose"][4]) > 1 and abs(split["source"]["pose"][5]) < 1e-5,
                "Actual occupied selection or moving recut fixture changed")
        old = active.pop(digest_value(split["source"]["transaction"]))
        require(old["capture"]["atoms"] == atoms(split["source_atoms"]), "Recut source material changed")
        retired = split["source_retirement"]
        require(all(retired.get(k) is True for k in ("body_freed", "slot_released", "derived_shape_references_released", "native_material_partition_committed")) and
                retired["natural_material_retirement"] is False and digest_value(retired["resource_id"]) == old["resource"],
                "Compact recut resource retirement missing")
        freed.add(old["resource"]); sinks += 1; total[43] -= 1
        for child in split["children"]:
            captured = capture(child); slot = recut["after"]["m5"]["microfragments"][child["slot"]]; observation = slot["observation"]
            for got, wanted in zip(observation["pose"], captured["proposed_pose"]):
                close(got, wanted, "Actual inherited child motion")
            add_compact({"capture": captured, "slot": child["slot"], "resource": digest_value(observation["resource_id"]),
                         "space": old["space"], "generation": digest_value(captured["destination_generation"]), "observation": observation},
                        digest_value(captured["transaction"]))
        observe(recut["after"]); pump_frames(recut["frames"], recut["before"], recut["after"], "recut")
        recuts.append(reduced); previous = recut["after"]
        if number == 1:
            require(set(retired_children) == {item["slot"] for item in active.values()} and all(
                    item["generation"] > retired_children[item["slot"]][0] and retired_children[item["slot"]][1] in freed
                    for item in active.values()), "New children did not reuse both naturally retired child slots")
            observe(case["reused"]); same_time(previous, case["reused"])
            break
        attempts = case["rest_attempts"]; completed = 0
        for waited in range(len(case["natural_intervals"]) + 1):
            expected_slots = sorted(item["slot"] for item in active.values())
            group = [row for row in attempts if row["waited_intervals"] == waited]
            require(sorted(row["slot"] for row in group) == expected_slots, "Natural refusal or admitted attempt omitted")
            for attempt in group:
                same_time(previous, attempt["before"]); observe(attempt["before"])
                accepted = attempt["receipt"].get("accepted") is True
                require(attempt["after"]["owner_pending"] is accepted and attempt["after"]["m5"]["pending"] is accepted,
                        "Retirement Prepared/refused pending state hidden")
                same_time(previous, attempt["after"])
                if not accepted:
                    require(attempt["receipt"].get("reason") == "Unsupported", "Unregistered retirement refusal")
                    continue
                retirement = case["retirements"][completed]; completed += 1
                require(retirement["prepared"] == attempt["receipt"] and retirement["slot"] == attempt["slot"] and
                        retirement["waited_intervals"] == waited and retirement["complete"].get("accepted") is True and
                        retirement["prepared"]["retirement"]["phase"] == "Prepared", "Retirement control receipt mismatch")
                tx, natural = next((tx, item) for tx, item in active.items() if item["slot"] == retirement["slot"])
                complete = retirement["complete"]["retirement"]
                reduced_retirement = reduce_retirement(complete, natural["capture"], natural["observation"])
                require(contacts.get(natural["resource"]) and complete["physical_before"]["pose"][1] > natural["capture"]["proposed_pose"][1] + 1,
                        "Natural deposition lacks actual falling and support contact")
                credits = {(cell["x"], cell["y"]): cell for cell in complete["native_credit"]}
                require(len(credits) == reduced_retirement["atoms"] == 7 and not set(credits).intersection(deposited),
                        "Natural child native credit changed or overlaps earlier deposits")
                direct_native(retirement["native_cells"], credits); deposited.update(credits)
                retired_children[natural["slot"]] = natural["generation"], natural["resource"]
                del active[tx]; freed.add(natural["resource"]); native[43] += 7
                observe(retirement["after"]); pump_frames(retirement["frames"], retirement["before"], retirement["after"], "retirement")
                retirements.append(reduced_retirement); previous = retirement["after"]
            if waited < len(case["natural_intervals"]):
                previous = advance(previous, case["natural_intervals"][waited])
        require(completed == 2 and not active and len(deposited) == 14, "Natural lifecycle did not finish both children")
        observe(case["deposited"]); same_time(previous, case["deposited"])
    for row in case["continuing"]:
        previous = advance(previous, row)
    for index, row in enumerate(case["continued_painting"]):
        same_time(previous, row["before"]); observe(row["before"])
        require(row["point"] == [430 + index, 40] and len(row["queued"]) == 1 and
                grid_point(row["queued"][0]["position"]) == (430 + index, 40) and row["queued"][0]["material"] == 43 and
                row["native_receipt"].get("accepted") is True, "Continued native painting lacks actual acknowledged control input")
        created += 1; native[43] += 1; total[43] += 1
        observe(row["after"]); pump_frames(row["frames"], row["before"], row["after"], "painting")
        previous = row["after"]
    observe(case["final"]); same_time(previous, case["final"])
    direct_native(case["final_prior_deposits"], deposited)
    paint = {(430 + i, 40): dict(material=43, state_a=0, state_b=0, temperature=200) for i in range(3)}
    direct_native(case["painted_native"], paint)
    require((len(full), native[43], len(active), total[43], created, sinks) == (314, 17, 2, 345, 349, 4) and
            len(resources) == 6 and len(freed) == 4 and len(reuses) == 3 and case["helper_empty"] is True and
            case["whole_owner_retirement"].get("accepted") is True, "Final exact material/resource closure differs")
    cleanup = case["whole_owner_retirement"]["m5_micro_resource_retirement"]
    disposal = [row for row in cleanup["resources"] if row["scope"] == "explicit_whole_owner_disposal"]
    require(cleanup.get("all_bodies_freed") is True and len(disposal) == 2 and
            {digest_value(row["resource_id"]) for row in disposal} == {item["resource"] for item in active.values()},
            "Final active children lack actual whole-owner resource disposal")
    for row in disposal:
        item = next(item for item in active.values() if item["resource"] == digest_value(row["resource_id"]))
        require(row.get("body_freed") is True and row.get("material_slot_active_at_disposal") is True and
                row.get("natural_material_retirement") is False and row["slot"] == item["slot"] and
                digest_value(row["destination_generation"]) == item["generation"] and
                digest_value(row["space_id"]) == item["space"] and
                digest_value(row["owner_generation"]) == digest_value(item["observation"]["owner_generation"]) and
                digest_value(row["transaction"]) == digest_value(item["observation"]["transaction"]) and
                digest_value(row["completed_tick"]) == case["final"]["tick"], "Final child disposal identity or acknowledgement differs")
    inputs = report["inputs"]
    require(inputs and {row["kind"] for row in inputs} == {"button", "mouse"}, "Actual control inputs missing")
    buttons = Counter(row["label"] for row in inputs if row["kind"] == "button")
    require(buttons == Counter({"Reset selected scenario": 1, "Promote painted structures": 1,
            "Release compact": 2, "Impulse selected": 4, "Single interval": intervals - 4,
            "Cut compact cell": 2, "Retire if eligible": len(case["rest_attempts"])}),
            "Actual declared button population changed")
    mouse = [row for row in inputs if row["kind"] == "mouse"]
    tools = [6] * 18 + [1, 1, 0, 0, 0, 0, 0, 3, 3, 3, 0]
    require(len(mouse) == 2 * len(tools) and all(
            mouse[2 * index]["tool"] == mouse[2 * index + 1]["tool"] == tool and
            mouse[2 * index]["pressed"] is True and mouse[2 * index + 1]["pressed"] is False
            for index, tool in enumerate(tools)), "Actual rectangle/cut/selection/paint input population changed")
    captures = report["captures"]
    if report["rendering_requested"]:
        require(report["display"] != "headless" and report["renderer"] == "gl_compatibility" and
                [row["case"] for row in captures] == CAPTURES, "Required actual lifecycle captures changed")
        for row in captures:
            require(row["saved"] is True and row["frame_post_draw_received"] is True and row["before"] == row["after"] and
                    row["before"]["paused"] is True and row["drawn_frames_after"] > row["drawn_frames_before"] and
                    row["display"]["rendered_viewport_pixels"] == [row["width"], row["height"]], "Capture missing actual held render boundary")
            require((row["width"], row["height"]) == (1920, 1080) if report["platform"] == "Linux" else
                    0 < row["width"] <= 1920 and 0 < row["height"] <= 1080, "Actual pixel domain changed")
            require(row["controls"] and all(0 <= c["rectangle"][0] and 0 <= c["rectangle"][1] and
                    c["rectangle"][2] > 0 and c["rectangle"][3] > 0 and c["rectangle"][0] + c["rectangle"][2] <= 1920 and
                    c["rectangle"][1] + c["rectangle"][3] <= 1080 for c in row["controls"]), "Control outside logical owner viewport")
        capture_map = {row["case"]: row for row in captures}
        settled = case["retirements"][0]["before"]
        require(len([row for row in settled["m5"]["microfragments"] if row["active"]]) == 2 and
                all(row["observation"]["sleeping"] is True for row in settled["m5"]["microfragments"] if row["active"]),
                "Settled-children capture lacks two actually sleeping observations")
        stage_states = {"authored-lifecycle": case["authored"], "compact-selected": case["recuts"][0]["before"],
                        "recut-children": case["recuts"][0]["after"], "natural-fall": case["natural_intervals"][5]["after"],
                        "settled-children": settled, "retirement-pending": next(row["after"] for row in case["rest_attempts"] if row["receipt"].get("accepted")),
                        "native-deposition": case["deposited"], "reused-compact-children": case["reused"], "continued-authoring": case["final"]}
        for label, expected in stage_states.items():
            frontier = capture_map[label]["before"]
            require(clocks(frontier) == clocks(expected) and all(frontier["m5"].get(key) == value for key, value in expected["m5"].items()),
                    "Rendered stage does not match its actual lifecycle authority: " + label)
        for label, expected_points in (("native-deposition", set(deposited)), ("continued-authoring", set(paint))):
            inspected = capture_map[label]["inspection"]
            require(inspected["representation"] == "native" and inspected["owner_label"] == "Native World" and
                    tuple(inspected["world_cell"]) in expected_points and inspected["tick"] == capture_map[label]["before"]["tick"] and
                    all(inspected["payload"][key] == value for key, value in dict(material=43, state_a=0, state_b=0, temperature=200).items()),
                    "Rendered native material inspection is stale or identifies the wrong deposited/authored cell")
        require(capture_map["retirement-pending"]["before"]["owner_pending"] is True and
                capture_map["retirement-pending"]["before"]["retirement_pumping"] is True and
                capture_map["native-deposition"]["before"]["m5"]["microfragment_count"] == 0 and
                capture_map["reused-compact-children"]["before"]["m5"]["microfragment_count"] == 2,
                "Visible stages do not match actual retirement and reused capacity")
    else:
        require(captures == [], "Unrequested render evidence")
    pump_groups = ("authoring", "transfers", "recuts", "retirements", "continued_painting")
    pump_calls = sum(len(case[group]) for group in pump_groups)
    pump_operations = sum(len(row["frames"]) for group in pump_groups for row in case[group])
    refused = sum(row["receipt"].get("accepted") is not True for row in case["rest_attempts"])
    # Seventeen fixed checks: blank/promotion/cuts/final-paint (4), two full
    # selections + transfers + compact selections + completed recuts (8), two
    # admitted retirements (2), bounded natural closure (1), final owner/lease
    # cleanup (2). Every variable control/frame/interval/refusal is counted
    # from the independently validated population, not an observed rest time.
    assertion_population = {"fixed": 17, "input_events": len(inputs), "pump_calls": pump_calls,
                            "pump_operations": pump_operations, "render_boundaries": 2 * len(captures),
                            "completed_intervals": intervals, "natural_refusals": refused}
    expected_checks = sum(assertion_population.values())
    require(report["checks"] == expected_checks, "Actual assertion population differs from declared controls and frontiers")
    return {"schema": "cybersand.m5.graphical-lifecycle-reduction.v1", "ok": True, "evidence_reduction": "PASS",
            "functional_checks": report["checks"], "actual_native_intervals": intervals, "independent_snapshots": observed,
            "assertion_population": assertion_population,
            "recuts": recuts, "natural_retirements": retirements, "slot_reuses": reuses,
            "natural_refusals": sum(row["receipt"].get("accepted") is not True for row in case["rest_attempts"]),
            "natural_wait_intervals": len(case["natural_intervals"]), "captures": len(captures),
            "actual_rendering": "PASS" if report["rendering_requested"] else "NOT_RUN",
            "final_material_partition": {"authored": 349, "authored_sinks": 4, "coherent": 314, "compact": 14, "native": 17},
            "original405_new_comparison_identities": 0, "physical_scope": "Bounded dry ambient RedBrick natural rest; existing projection <=0.05 cell",
            "representation_equivalence": "INCONCLUSIVE", "disposition": "EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance": False}


def adverse(report):
    mutations = [
        ("missing_original_rectangle", lambda r: r["record"]["authoring"].pop()),
        ("weakened_natural_wait_limit", lambda r: r["record"].update(rest_interval_limit=61)),
        ("missing_parent_separation_interval", lambda r: r["record"]["separation"][0].pop()),
        ("unregistered_compact_command", lambda r: r["record"]["natural_intervals"][0].update(commands=[{"kind": "sleep"}])),
        ("omitted_retirement_refusal", lambda r: r["record"]["rest_attempts"].pop(0)),
        ("hidden_retirement_pending", lambda r: next(a for a in r["record"]["rest_attempts"] if a["receipt"].get("accepted"))["after"].update(owner_pending=False)),
        ("sleep_not_observed", lambda r: r["record"]["retirements"][0]["complete"]["retirement"]["physical_before"].update(sleeping=False)),
        ("weakened_projection_limit", lambda r: r["record"]["retirements"][0]["complete"]["retirement"].update(projection_residual_limit=.1)),
        ("lost_native_credit", lambda r: r["record"]["retirements"][0]["complete"]["retirement"]["native_credit"].pop()),
        ("native_resource_not_freed", lambda r: r["record"]["retirements"][0]["complete"]["retirement"]["receipt"].update(body_freed=False)),
        ("recut_resource_not_freed", lambda r: r["record"]["recuts"][0]["receipt"]["source_retirement"].update(body_freed=False)),
        ("reused_generation_changed", lambda r: r["record"]["recuts"][1]["after"]["m5"]["microfragments"][1]["observation"].update(destination_generation="1")),
        ("retained_native_cell_missing", lambda r: r["record"]["final_prior_deposits"].pop()),
        ("retained_native_temperature_changed", lambda r: r["record"]["final_prior_deposits"][0]["actual"].update(temperature=201)),
        ("post_m5_paint_unacknowledged", lambda r: r["record"]["continued_painting"][0]["native_receipt"].update(accepted=False)),
        ("post_m5_native_cell_missing", lambda r: r["record"]["painted_native"].pop()),
        ("two_recut_operations_one_frame", lambda r: r["record"]["recuts"][0]["frames"][1].update(process_frame=r["record"]["recuts"][0]["frames"][0]["process_frame"])),
        ("owner_resource_cleanup_missing", lambda r: r["record"].update(helper_empty=False)),
        ("final_child_disposal_missing", lambda r: r["record"]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop()),
        ("final_child_not_freed", lambda r: r["record"]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"][-1].update(body_freed=False)),
        ("missing_actual_input", lambda r: r["inputs"].pop()),
        ("reduced_assertion_population", lambda r: r.update(checks=r["checks"] - 1)),
    ]
    if report["rendering_requested"]:
        mutations += [
            ("missing_rendered_lifecycle_stage", lambda r: r["captures"].pop()),
            ("invented_post_draw_boundary", lambda r: r["captures"][3].update(frame_post_draw_received=False)),
            ("rendered_pending_state_hidden", lambda r: r["captures"][5]["before"].update(owner_pending=False)),
            ("changed_actual_pixel_domain", lambda r: r["captures"][6].update(width=1)),
            ("substituted_capture_authority", lambda r: (r["captures"][3]["before"].update(tick=1), r["captures"][3]["after"].update(tick=1))),
            ("stale_rendered_native_inspection", lambda r: r["captures"][6]["inspection"].update(tick=1)),
        ]
    rejected = []
    for name, mutate in mutations:
        altered = copy.deepcopy(report); mutate(altered)
        try:
            reduce_report(altered)
        except (AssertionError, ValueError, KeyError, TypeError, StopIteration):
            rejected.append(name)
        else:
            raise AssertionError("Adverse evidence accepted: " + name)
    return {"ok": True, "rejected": len(rejected), "cases": rejected}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine-log", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--adverse", action="store_true")
    args = parser.parse_args()
    report = read_log(args.engine_log); result = reduce_report(report)
    if args.adverse:
        result["adverse_controls"] = adverse(report)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("ok", "functional_checks", "actual_native_intervals", "captures", "actual_rendering")}))


if __name__ == "__main__":
    main()
