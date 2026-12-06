#!/usr/bin/env python3
"""Independently reduce sealed recovery protocols without replacing admission.

Re-read actual work rows, stored tuples and the sparse erased-site transition
ledger. A supported parent-chain witness is a graph observation, not lineage,
organism identity, or proof of complete physiological recovery.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import struct

import compare
import delivery_contract as custody
import maturity_witness
import admission_007 as protocol
import review
import science_review

WIDTH, HEIGHT = 2048, 1024
HEADER = b"CYMF1\0" + struct.pack("<qqqq", 0, 0, WIDTH, HEIGHT)
CELL = struct.Struct("<BHBh")
DX, DY = (0, 1, 1, 1, 0, -1, -1, -1), (-1, -1, 0, 1, 1, 1, 0, -1)


def require(condition, message):
    if not condition:
        raise ValueError("recovery independent review: " + message)


def recorded_path(value):
    """Parse producer receipt paths without adopting the review host's flavour.

    These paths identify already retained files; they are never followed as
    filesystem destinations. Windows compiler receipts must remain replayable
    by a Linux reviewer, and POSIX receipts by a Windows reviewer.
    """
    require(isinstance(value, str) and value and "\0" not in value,
            "invalid recorded process path")
    windows = PureWindowsPath(value)
    path = windows if windows.drive or "\\" in value else PurePosixPath(value)
    require(path.name and path.name not in (".", "..") and ".." not in path.parts,
            "ambiguous recorded process path")
    return path


def is_flora(material):
    return 167 <= material <= 197


def sealed(directory, name, entry):
    require(entry["retained_as"] == name + ".gz", "noncanonical retained member")
    packed = (directory / entry["retained_as"]).read_bytes()
    require(hashlib.sha256(packed).hexdigest() == entry["retained_sha256"], "compressed member identity changed")
    raw = gzip.decompress(packed)
    require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"], "original member changed")
    return raw


def inventory(directory, name):
    value = json.loads((directory / name).read_text())
    if isinstance(value, list):
        require(len(value) == len({e["path"] for e in value}), "duplicate raw member")
        value = {e["path"]: e for e in value}
    for key, entry in value.items():
        sealed(directory, key, entry)
    return value


def csv_integers(raw, required):
    reader = csv.DictReader(raw.decode().splitlines())
    fields = reader.fieldnames
    require(fields and len(fields) == len(set(fields)) and set(required).issubset(fields), "CSV columns absent or duplicated")
    rows = []
    for row in reader:
        require(set(row) == set(fields) and all(isinstance(v, str) and v.isascii() and v.isdecimal() for v in row.values()),
                "CSV row is incomplete or nonnumeric")
        rows.append({key: int(value) for key, value in row.items()})
    return rows


def cells(raw):
    require(raw[:38] == HEADER and len(raw) == 38 + WIDTH * HEIGHT * CELL.size, "dense tuple envelope changed")
    return memoryview(raw)[38:]


def cell_at(payload, index):
    return CELL.unpack_from(payload, index * CELL.size)


def graph_outcomes(flora):
    """Classify exact encoded parent walks, including cycles and missing cells."""
    outcomes = {}
    for start in flora:
        if start in outcomes:
            continue
        path, seen, node = [], set(), start
        while node not in outcomes and node in flora and node not in seen:
            seen.add(node)
            path.append(node)
            state = flora[node][2]
            if state & 7 == 0:
                outcomes[node] = "anchor"
                break
            direction = state >> 3 & 7
            x, y = node % WIDTH + DX[direction], node // WIDTH + DY[direction]
            node = y * WIDTH + x if 0 <= x < WIDTH and 0 <= y < HEIGHT else -1
        outcome = outcomes.get(node, "cycle" if node in seen else "missing-parent")
        for visited in path:
            outcomes[visited] = outcome
    return outcomes


def resource_totals(raw):
    """Read the existing finite-credit carriers, independently of native census."""
    botanical = soil = donor = 0
    for material, state_a, _, _ in CELL.iter_unpack(cells(raw)):
        if is_flora(material):
            botanical += state_a & 255
        elif material == 56:  # PackedEarth: megaflora::soil_credit
            soil += 64
        elif material == 134:  # Ash
            soil += 16
        elif material == 140:  # NanoWaste
            soil += 8
        elif material == 139:  # NanoFeed: existing one-shot donor
            donor += 192
        elif material == 166:  # NutrientVein: complete stored state-a carrier
            donor += state_a
    return {"botanical_credit": botanical, "soil_credit_potential": soil,
            "donor_credit_potential": donor, "total_credited_potential": botanical + soil + donor}


def morphology(raw, removed, before_raw=None):
    payload = cells(raw)
    flora = {index: item for index, item in enumerate(CELL.iter_unpack(payload)) if is_flora(item[0])}
    outcomes = graph_outcomes(flora)
    removed_indices = {row["y"] * WIDTH + row["x"] for row in removed}
    result = {
        "flora_cells": len(flora), "stored_flora_resource": sum(item[1] & 255 for item in flora.values()),
        "parent_chain_to_anchor_cells": sum(v == "anchor" for v in outcomes.values()),
        "parent_chain_missing_cells": sum(v == "missing-parent" for v in outcomes.values()),
        "parent_chain_cycle_cells": sum(v == "cycle" for v in outcomes.values()),
        "erased_sites_with_parent_chain_to_anchor": sum(outcomes.get(i) == "anchor" for i in removed_indices),
        "structural_scope": "Encoded current parent chain to an Anchor; environmental anchor support and lineage unasserted",
    }
    if before_raw is not None:
        before = cells(before_raw)
        previous = {index: item for index, item in enumerate(CELL.iter_unpack(before)) if is_flora(item[0])}
        surviving_positions = set(previous) - removed_indices
        result.update(
            pre_cut_flora_cells=len(previous),
            uncut_preexisting_sites_with_flora=sum(index in flora for index in surviving_positions),
            uncut_preexisting_sites_with_same_material_and_role=sum(
                index in flora and flora[index][0] == previous[index][0] and
                flora[index][2] & 7 == previous[index][2] & 7 for index in surviving_positions),
            new_flora_positions_outside_pre_cut_geometry=sum(index not in previous for index in flora),
            original_flora_positions_unoccupied_at_endpoint=sum(index not in flora for index in previous),
            positional_persistence_is_not_continuous_survival=True,
        )
    return result


def site_features(material, state, original):
    occupied = int(is_flora(material))
    same_material = int(bool(occupied) and material == original["material"])
    same_role = int(bool(same_material) and state & 7 == original["state_b"] & 7)
    same_parent = int(bool(same_role) and (state & 7 == 0 or state >> 3 & 7 == original["state_b"] >> 3 & 7))
    return occupied, same_material, same_role, same_parent


def first_eligible_cut(rows):
    """Intervention precedes a native update; the prior 256 updates must be quiet."""
    streak = 0
    for row in rows:
        if streak >= protocol.QUIET_UPDATES:
            return row["tick"], streak
        quiet = row["visited_cells"] == 0 and row["active_blocks_after"] == 0
        streak = streak + 1 if quiet else 0
    return None, streak


def validate_cut_boundary(rows, event):
    cut, streak = first_eligible_cut(rows)
    require(cut is not None and event["before_tick"] == cut
            and event["consecutive_zero_work_rest"] == streak >= protocol.QUIET_UPDATES
            and event["qualifying_start_tick"] == cut - protocol.QUIET_UPDATES,
            "cut is not first eligible sustained quiet boundary")


def endpoint(mode, cut):
    require(mode in protocol.PROTOCOLS, "invalid intervention registration")
    require(cut == 8192 if mode == "fixed-time-disturbance" else 257 <= cut <= 16385, "invalid intervention boundary")
    return cut + protocol.POST_DAMAGE_UPDATES - 1


def linked_output(build):
    command = build["processes"][-1]["command"]
    msvc = [value[3:] for value in command if value.startswith("/Fe")]
    if msvc:
        require(len(msvc) == 1 and msvc[0], "ambiguous MSVC output identity")
        return msvc[0]
    require(len(command) >= 2 and command[-2] == "-o", "native linker output absent")
    return command[-1]


def reduce_site_ledger(removed, events, positions, cut, final, checkpoint_states=None):
    """Reconstruct each site from its recorded transitions, then all tick totals."""
    require([(r["y"], r["x"]) for r in removed] == sorted({(r["y"], r["x"]) for r in removed}), "erased coordinates repeated or unordered")
    require(all(256 <= r["x"] < 1792 and 789 <= r["y"] <= 791 and is_flora(r["material"])
                and 0 <= r["state_b"] <= 255 for r in removed), "erased-site population invalid")
    require([r["tick"] for r in positions] == list(range(cut, final + 1)), "post-damage site rows incomplete")
    require([(r["tick"], r["site"]) for r in events] == sorted({(r["tick"], r["site"]) for r in events}),
            "site transitions duplicated or unordered")
    require(all(cut <= r["tick"] <= final and r["site"] < len(removed) and
                all(0 <= r[key] <= 255 for key in ("before_material", "after_material", "before_state_b", "after_state_b"))
                for r in events), "site transition outside registered interval or domain")
    state = [(0, 0) for _ in removed]
    counts = [0, 0, 0, 0]
    ever = set()
    cursor = arrivals_total = departures_total = peak = 0
    for row in positions:
        tick = row["tick"]
        arrivals = departures = 0
        while cursor < len(events) and events[cursor]["tick"] == tick:
            event = events[cursor]
            index = event["site"]
            old, new = (event["before_material"], event["before_state_b"]), (event["after_material"], event["after_state_b"])
            require(state[index] == old and old != new, "site transition has stale before-state or no change")
            before, after = site_features(*old, removed[index]), site_features(*new, removed[index])
            counts = [value + b - a for value, a, b in zip(counts, before, after)]
            arrivals += bool(after[0]) and not before[0]
            departures += bool(before[0]) and not after[0]
            if after[0]:
                ever.add(index)
            state[index] = new
            cursor += 1
        expected = dict(zip(("occupied", "same_material", "same_material_role", "same_material_role_parent"), counts))
        expected.update(tick=tick, arrivals=arrivals, departures=departures, ever_occupied=len(ever))
        require(row == expected, "site totals do not reduce from actual transition ledger")
        if checkpoint_states and tick in checkpoint_states:
            require(state == checkpoint_states[tick], "transition ledger differs from independent dense checkpoint")
        arrivals_total += arrivals
        departures_total += departures
        peak = max(peak, counts[0])
    require(cursor == len(events) and arrivals_total - departures_total == counts[0], "site transition accounting does not close")
    return {"erased_sites_occupied_at_end": counts[0], "erased_sites_same_material_role_at_end": counts[2],
            "erased_sites_ever_occupied": len(ever), "erased_site_arrivals": arrivals_total,
            "erased_site_departures": departures_total, "maximum_erased_sites_occupied": peak,
            "site_transition_rows": len(events), "complete_site_ledger_rows": len(positions)}


def inspect_run(base, run, historical_rows):
    directory = base / run["directory"]
    raw_index = inventory(directory, "raw-inventory.json")
    require(set(raw_index) == {"ticks.csv", "snapshots.jsonl", "events.jsonl", "removed-sites.csv", "erased-sites.csv", "site-events.csv", "quiet-checks.csv"},
            "raw recovery population differs")
    raw = lambda name: sealed(directory, name, raw_index[name])
    rows = csv_integers(raw("ticks.csv"), ("tick", "native_ns", "visited_cells", "active_blocks_after", "observed_workers"))
    require([r["tick"] for r in rows] == list(range(1, len(rows) + 1)), "native update rows missing or duplicated")
    require(all(r["observed_workers"] <= run["workers"] for r in rows) and max(r["observed_workers"] for r in rows) == run["workers"], "observed worker count outside configuration or incomplete participation")
    semantic = lambda items: [{k: str(v) for k, v in r.items() if k not in ("native_ns", "observed_workers")} for r in items]
    require(semantic(rows[:8191]) == maturity_witness.semantic_rows(historical_rows), "historical prefix semantic work changed")
    events = [json.loads(line) for line in raw("events.jsonl").decode().splitlines()]
    require(len(events) == 2 and events[0] == {"before_tick": 8192, "kind": "historical-precondition-observation",
            "active_blocks": rows[8190]["active_blocks_after"], "previous_moved_cells": rows[8190]["moved_cells"],
            "historical_guard_passes": False, "historical_cut_executed": False}, "historical refused boundary changed")
    cut_event = events[1]
    cut, end = cut_event["before_tick"], len(rows)
    require(cut_event["kind"] == "prospective-cut" and cut_event["rect"] == [256, 789, 1536, 3]
            and cut_event["owner_adjudication_required"] is False, "damage intervention changed")
    quiet = lambda r: r["visited_cells"] == 0 and r["active_blocks_after"] == 0
    fixed = run["protocol"] == "fixed-time-disturbance"
    quiet_checks = csv_integers(raw("quiet-checks.csv"), ("tick", "tuples_compared", "stable"))
    if fixed:
        require(cut == 8192 and not quiet_checks and cut_event["qualifying_start_tick"] == 0
                and cut_event["consecutive_zero_work_rest"] == 0, "fixed-time disturbance changed")
    else:
        validate_cut_boundary(rows, cut_event)
        require(quiet_checks == [{"tick": t, "tuples_compared": WIDTH * HEIGHT, "stable": 1}
                               for t in range(cut - 256, cut)], "literal maturity witness incomplete")
    expected_end = endpoint(run["protocol"], cut)
    require(end == expected_end and cut_event["planned_final_tick"] == end
            and cut_event["planned_post_damage_updates"] == end - cut + 1, "registered recovery duration changed")
    literal = inventory(directory, "snapshot-inventory.json")
    stems = {"pre-cut", "immediately-after-cut", "quiet-start", *[f"tick-{t}" for t in {8191, 8192, 8293, 8294, 8549, 8550, 16384, cut - 1, cut, end}]}
    if fixed:
        stems.remove("quiet-start")
    require(set(literal) == {stem + suffix for stem in stems for suffix in (".cells", ".cyps")}, "literal checkpoint population differs")
    snapshot = lambda name: sealed(directory, name, literal[name])
    before = snapshot("pre-cut.cells")
    if not fixed:
        require(snapshot("quiet-start.cells") == before, "stored material, geometry, nutrient or support state changed during maturity witness")
    require(snapshot(f"tick-{cut-1}.cells") == before, "pre-cut checkpoint differs")
    pre, immediate = cells(before), cells(snapshot("immediately-after-cut.cells"))
    removed = csv_integers(raw("removed-sites.csv"), ("x", "y", "material", "state_b"))
    expected_removed = []
    for y in range(789, 792):
        for x in range(256, 1792):
            m, _, b, _ = cell_at(pre, y * WIDTH + x)
            if is_flora(m):
                expected_removed.append({"x": x, "y": y, "material": m, "state_b": b})
    require(removed == expected_removed and len(removed) == cut_event["changed_flora_cells"] > 0, "removed-site ledger differs from pre-cut tuples")
    expected_after = bytearray(pre)
    for row in removed:
        index = row["y"] * WIDTH + row["x"]
        current = cell_at(immediate, index)
        require(current[:3] == (0, 0, 0), "cut did not erase each declared site")
        # Native set owns the removed site's temperature initialization.
        expected_after[index * 6:index * 6 + 6] = immediate[index * 6:index * 6 + 6]
    require(expected_after == immediate, "cut changed tuples outside declared removed sites")
    checkpoints = {}
    for stem in stems:
        if stem.startswith("tick-") and int(stem[5:]) >= cut:
            tick = int(stem[5:])
            payload = cells(snapshot(stem + ".cells"))
            checkpoints[tick] = [(cell_at(payload, r["y"] * WIDTH + r["x"])[0],
                                 cell_at(payload, r["y"] * WIDTH + r["x"])[2]) for r in removed]
    positions = csv_integers(raw("erased-sites.csv"), ("tick", "occupied", "arrivals", "departures"))
    site_events = csv_integers(raw("site-events.csv"), ("tick", "site", "before_material", "before_state_b", "after_material", "after_state_b"))
    site_result = reduce_site_ledger(removed, site_events, positions, cut, end, checkpoints)
    tail = 0
    for row in reversed(rows):
        if not quiet(row):
            break
        tail += 1
    final_morphology = morphology(snapshot(f"tick-{end}.cells"), removed, before)
    before_resources = resource_totals(before)
    after_resources = resource_totals(snapshot("immediately-after-cut.cells"))
    final_resources = resource_totals(snapshot(f"tick-{end}.cells"))
    removed_credit = sum(cell_at(pre, r["y"] * WIDTH + r["x"])[1] & 255 for r in removed)
    require(before_resources["botanical_credit"] - after_resources["botanical_credit"] == removed_credit
            and before_resources["total_credited_potential"] - after_resources["total_credited_potential"] == removed_credit,
            "damage nutrient debit differs from exact erased tuples")
    result = {"completed_ticks": end, "first_inactive_boundary": next(r["tick"] for r in rows if r["active_blocks_after"] == 0),
              "first_zero_work_rest_tick": next(r["tick"] for r in rows if quiet(r)), "cut_before_tick": cut,
              "qualifying_start_tick": 0 if fixed else cut - 256, "post_damage_updates": end - cut + 1,
              "historical_post_damage_updates": protocol.POST_DAMAGE_UPDATES,
              "removed_flora_cells": len(removed), "final_consecutive_zero_work_rest_ticks": tail,
              "last_active_tick_after_cut": max((r["tick"] for r in rows if r["tick"] >= cut and not quiet(r)), default=0),
              "final_flora": final_morphology["flora_cells"], "final_stored_resource": final_morphology["stored_flora_resource"],
              "native_nanoseconds_with_observer_effects": sum(r["native_ns"] for r in rows), **site_result}
    original_result = json.loads((directory / "recovery.json").read_text())
    require(original_result == run["result"] and all(original_result[k] == value for k, value in result.items()
            if k not in ("site_transition_rows", "complete_site_ledger_rows")), "reported recovery observations differ from raw reduction")
    require(original_result["original_requirement_changed"] is False and original_result["owner_adjudication_required"] is False
            and original_result["organism_lineage_established"] is False, "observer changed acceptance or biological claim")
    census = [json.loads(line) for line in raw("snapshots.jsonl").decode().splitlines()]
    require(census[-1]["tick"] == end and len({r["water_quantity"] for r in census}) == 1, "census endpoint or exact Water changed")
    require(census[-1]["flora_cells"] == result["final_flora"] and census[-1]["stored_resource"] == result["final_stored_resource"],
            "census and independently read endpoint differ")
    require(census[-1]["soil_credit_potential"] == final_resources["soil_credit_potential"]
            and census[-1]["feed_credit_potential"] == final_resources["donor_credit_potential"],
            "finite resource census differs from dense tuple read")
    require(tail > 0 and final_resources["total_credited_potential"] <= after_resources["total_credited_potential"], "final rest or finite resource accounting failed")
    result.update(pre_cut_activity=rows[cut-2], maturity_stored_tuple_equality=None if fixed else True,
                  qualifying_literal_updates=len(quiet_checks), endpoint_morphology=final_morphology,
                  pre_cut_morphology=morphology(before, removed), original_requirement_changed=False,
                  original_requirement_outcome="FAIL", owner_adjudication_required=False,
                  resource_observations={"before_cut": before_resources, "immediately_after_cut": after_resources,
                     "endpoint": final_resources, "exact_cut_botanical_credit_removed": removed_credit,
                     "recovery_total_credited_potential_change": final_resources["total_credited_potential"] -
                         after_resources["total_credited_potential"],
                     "kernel_birth_debit_ledger_available": False})
    return {"result": result, "rows": semantic(rows), "directory": directory, "literal": literal,
            "removed": removed, "site_events": site_events}


def inspect(path, repository, apparatus_ref):
    report = json.loads(path.read_text())
    base = path.parent
    require(report["schema"] == "cybersand.megaflora-007.recovery-comparison.v1"
            and report["status"] == "executed-pending-independent-review"
            and report["control"] == protocol.CONTROL
            and report["registration"] == protocol.registration(report["workers"])
            and report["original_requirement_changed"] is False, "report registration or state differs")
    require(report["workers"] in ([1], [4], [1, 4]), "worker population invalid")
    controller = json.loads((base / "execution-inputs.json").read_text())
    require(controller["report_sha256"] == compare.digest(path) and controller["apparatus_ref"] == apparatus_ref,
            "controller/report identity differs")
    require(controller["candidate_source"] == report["candidate"] and controller["control_source"] == protocol.CONTROL,
            "controller source join differs")
    expected_controller_inputs = {protocol.APPARATUS.as_posix(), protocol.ORIGINAL.as_posix(),
            *["tools/megaflora_performance/" + name for name in
              ("admission_007.py", "admission_007_review.py", "compare.py", "timing.py", "maturity_witness.py")]}
    require(len(controller["execution_inputs"]) == len(expected_controller_inputs)
            and {entry["path"] for entry in controller["execution_inputs"]} == expected_controller_inputs,
            "controller input population differs")
    for entry in controller["execution_inputs"]:
        raw = (base / "execution-inputs" / entry["path"]).read_bytes()
        require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"]
                and raw == custody.git(repository, "show", apparatus_ref + ":" + entry["path"]), "committed controller input differs")
    sources = report["source_inputs"]
    apparatus = protocol.APPARATUS.as_posix()
    require(sources["apparatus_path"] == apparatus and sources["apparatus_sha256"] == hashlib.sha256(
            custody.git(repository, "show", apparatus_ref + ":" + apparatus)).hexdigest(), "observer apparatus differs")
    parent = custody.git(repository, "show", protocol.CONTROL + ":" + protocol.ORIGINAL.as_posix())
    dependency = {protocol.ORIGINAL.as_posix(): hashlib.sha256(parent).hexdigest()}
    require(report["additional_apparatus_inputs"] == dependency, "historical included apparatus identity differs")
    original_manifest = json.loads((base / "original-bundle-manifest.json").read_text())
    require(compare.digest(base / "original-bundle-manifest.json") == report["original_bundle_manifest_sha256"], "historical bundle differs")
    review.native_custody(original_manifest, repository, report["candidate"])
    _, retained_original = __import__("timing").load_bundle(base / "original-portable")
    require(retained_original == original_manifest, "retained original native bundle differs from executed bundle")
    for role, source in (("control", protocol.CONTROL), ("candidate", report["candidate"])):
        row, build = sources[role], report["builds"][role]
        expected = review.committed_inputs(repository, source)
        require(row["commit"] == source and row["dirty"] is False and row["inputs"] == expected
                and row["native_inputs_sha256"] == hashlib.sha256(json.dumps(expected, sort_keys=True).encode()).hexdigest(),
                "native source inventory differs")
        require(row == original_manifest["source_inputs"][role] and build["source"] == row
                and build["apparatus"] == apparatus and build["apparatus_sha256"] == sources["apparatus_sha256"]
                and build["additional_apparatus_inputs"] == dependency
                and len(build["processes"]) == len(compare.CORE) + 1 and all(custody.successful(p) for p in build["processes"]),
                "build/native source join differs")
        staged = base / "sources" / role
        require(compare.native_inputs(staged) == expected and (staged / protocol.ORIGINAL).read_bytes() == parent
                and compare.digest(staged / protocol.APPARATUS) == sources["apparatus_sha256"],
                "retained compiled source snapshot differs")
        for receipt, logs in ((build, base / "build" / role),
                              (original_manifest["builds"][role], base / "original-build-logs" / role)):
            for process in receipt["processes"]:
                require(compare.digest(logs / recorded_path(process["log"]).name) == process["log_sha256"], "compiler process log changed")
        binary = base / "build" / role / recorded_path(report["runs"][0]["process"]["command"][0]).name
        require(compare.digest(binary) == build["binary_sha256"], "executed observer binary changed")
    for key in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        require(report["builds"]["control"][key] == report["builds"]["candidate"][key], "paired compiler configuration differs")
    expected_originals = [(role, w) for w in report["workers"] for role in (("control", "candidate") if w == 1 else ("candidate", "control"))]
    require([(r["role"], r["workers"]) for r in report["original_observations"]] == expected_originals, "historical process order/population differs")
    originals = {}
    for run in report["original_observations"]:
        role, workers = run["role"], run["workers"]
        directory = base / "original" / f"{role}-w{workers}" / maturity_witness.CASE
        rows, _, events = science_review.ledger(directory, 8191, workers)
        process = run["process"]
        expected_binary = original_manifest["binaries"][role]["file"]
        require(recorded_path(process["command"][0]).name == expected_binary
                and recorded_path(process["command"][0]).parent.name == "original-portable", "historical process selects another bundle")
        log = base / f"original-{role}-w{workers}.log"
        require(process["returncode"] == 1 and not process.get("timed_out", False) and not events
                and not (directory / "summary.json").exists() and log.read_text().strip() ==
                "MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep"
                and compare.digest(log) == process["log_sha256"] and int(rows[-1]["active_blocks_after"]) > 0,
                "original refusal evidence missing or changed")
        require(process["command"][2:] == ["--case", maturity_witness.CASE, "--workers", str(workers), "--seconds", "600",
                "--source-label", sources[role]["commit"], "--no-captures"], "historical executable arguments changed")
        recipe = protocol.recipe_identity(directory / "seed-recipe.rects")
        require(run["recipe_identity"] == recipe and run["recipe_sha256"] == recipe["raw_sha256"], "historical recipe custody changed")
        originals[role, workers] = rows
    expected_runs = [(mode, role, workers) for mode in protocol.PROTOCOLS for role, workers in expected_originals]
    require([(r["protocol"], r["role"], r["workers"]) for r in report["runs"]] == expected_runs, "supplementary process population differs")
    runs = {}
    for run in report["runs"]:
        mode, role, workers = run["protocol"], run["role"], run["workers"]
        require(run["directory"] == f"runs/{mode}/{role}-w{workers}", "noncanonical run path")
        process = run["process"]
        require(custody.successful(process) and compare.digest(base / f"{mode}-{role}-w{workers}.log") == process["log_sha256"]
                and process["command"][2:] == [str(workers), sources[role]["commit"], mode]
                and process["command"][0] == linked_output(report["builds"][role]), "native process custody differs")
        require(run["result"]["source_label"] == sources[role]["commit"] and run["result"]["protocol"] == mode
                and run["result"]["configured_workers"] == workers, "native result identity differs")
        require(protocol.recipe_identity(base / run["directory"] / "seed-recipe.rects") == run["recipe_identity"], "supplementary recipe custody changed")
        runs[mode, role, workers] = inspect_run(base, run, originals[role, workers])
    comparisons = []
    for mode in protocol.PROTOCOLS:
        pairs = [("source", (mode, "control", w), (mode, "candidate", w)) for w in report["workers"]]
        if report["workers"] == [1, 4]:
            pairs += [("workers", (mode, role, 1), (mode, role, 4)) for role in ("control", "candidate")]
        for kind, left, right in pairs:
            a, b = runs[left], runs[right]
            require(a["rows"] == b["rows"] and a["site_events"] == b["site_events"] and a["removed"] == b["removed"],
                    "complete work or positional events differ across source/workers")
            require(set(a["literal"]) == set(b["literal"]), "paired literal population differs")
            exact = []
            for name in sorted(a["literal"]):
                raw = sealed(a["directory"], name, a["literal"][name])
                require(raw == sealed(b["directory"], name, b["literal"][name]), "literal source/worker mismatch")
                exact.append({"name": name, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()})
            comparisons.append({"kind": kind, "left": left, "right": right, "literal_pairs": exact,
                                "complete_work_rows": len(a["rows"]), "all_site_transitions_equal": True})
    # A and B intentionally diverge at the environmental intervention.
    # Each independently retains the historical prefix, and compares its own
    # one/four-worker and control/candidate trajectories; no equality across arms.
    return {"schema": "cybersand.megaflora-007.recovery-summary.v1", "status": "PASS-SUCCESSORS-HISTORICAL-FAILURE-RETAINED" if report["workers"] == [1, 4] else "INCOMPLETE-WORKER-POPULATION",
            "candidate_source": report["candidate"], "control_source": protocol.CONTROL, "apparatus_ref": apparatus_ref,
            "reviewer_source_sha256": compare.digest(Path(__file__)),
            "report_sha256": compare.digest(path), "hardware": report["hardware"], "workers": report["workers"],
            "required_worker_population_complete": report["workers"] == [1, 4],
            "historical_refusals": len(originals), "observer_processes": len(runs), "comparisons": comparisons,
            "literal_pairs": sum(len(row["literal_pairs"]) for row in comparisons),
            "results": [{"protocol": mode, "role": role, "workers": workers, **run["result"]}
                        for (mode, role, workers), run in runs.items()], "prospective_supersession_authorized": True,
            "successor_requirements": {mode: "PASS" if report["workers"] == [1, 4] else "INCOMPLETE" for mode in protocol.PROTOCOLS},
            "original_requirement_outcomes": {"botanical-original-costs": "FAIL", "original-early-cut-rest-precondition": "FAIL"},
            "original_requirement_changed": False, "owner_adjudication_required": False, "physical_owner_acceptance": False,
            "paid_repair_scope": "Native finite-resource laws unchanged; positional events are not reconciled kernel birth/debit events",
            "biological_lineage_established": False, "timing_is_primary_performance_evidence": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--repository", type=Path, default=compare.ROOT)
    parser.add_argument("--apparatus-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "review output must be new")
    value = inspect(args.report.resolve(strict=True), args.repository.resolve(strict=True), args.apparatus_ref)
    compare.write(args.output, value)
    print(json.dumps({k: value[k] for k in ("status", "observer_processes", "literal_pairs", "original_requirement_changed")}))


if __name__ == "__main__":
    main()
