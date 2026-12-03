#!/usr/bin/env python3
"""Reconstruct separate late-cut site evidence; launch no simulation.

Counts come from retained dense tuples and every recorded material transition.
No positive or zero recolonisation outcome is assumed. Tick-boundary observation
is not promoted to an internal, reconciled biological birth/debit ledger.
"""
import argparse
from collections import defaultdict
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import struct
import subprocess
import zipfile

SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
OBSERVER = "38289a6dd5bddd971526e8b1118c642f97b0b4ee"
HOSTED_OBSERVER = "edab20ee2be63fd824251c189bdde858443fc2b2"
OBSERVER_TREE = "09d1664f6770bef54ba05f8cd254d89d6985da4a"
ORIGINAL_SHA = "ab920b5833189596cd376e486a8f96b013db84509e6c3ed1e3b354d9939e71d8"
CASE = "botanical-rested-cut-recovery-2048x1024"
POINTS = (0, 8191, 8293, 32767, 32768, 32769, 33458, 33459, 49152)
ORDER = (("control", 1), ("candidate", 1), ("candidate", 4), ("control", 4))
PLAN = "docs/audits/material-renaissance-admission-closure-003/science/late-cut-observer/registration.json"
TUPLE = struct.Struct("<BHBh")
ROOT = Path(__file__).resolve().parents[5]


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError("independent late-cut reader: " + message)


def raw(path):
    require(not path.is_symlink(), "symlink raw input")
    return path.read_bytes() if path.is_file() else gzip.decompress(path.with_suffix(path.suffix + ".gz").read_bytes())


def records(data):
    reader = csv.DictReader(io.StringIO(data.decode()))
    require(reader.fieldnames and len(reader.fieldnames) == len(set(reader.fieldnames)), "missing or duplicate CSV header")
    rows = list(reader)
    require(all(set(r) == set(reader.fieldnames) and all(v is not None for v in r.values()) for r in rows), "malformed CSV row")
    return [{k: int(v) for k, v in r.items()} for r in rows]


def flora(material):
    return 167 <= material <= 197


def credit(cell):
    return cell[1] & 255 if flora(cell[0]) else 0


def dense(data):
    require(data[:6] == b"CYMF1\0" and struct.unpack_from("<qqqq", data, 6) == (0, 0, 2048, 1024), "dense tuple header")
    require(len(data) == 38 + 2048 * 1024 * TUPLE.size, "dense tuple length")
    return data


def at(data, x, y):
    require(0 <= x < 2048 and 0 <= y < 1024, "dense coordinate")
    return TUPLE.unpack_from(data, 38 + (y * 2048 + x) * TUPLE.size)


def semantic(rows):
    return [{k: v for k, v in r.items() if k not in ("native_ns", "observed_workers")} for r in rows]


def biological(row):
    return {k: v for k, v in row.items() if k not in ("owned_storage_estimate_bytes", "reservation_estimate_bytes")}


def verify_seal(directory):
    rows = json.loads((directory / "raw-inventory.json").read_text())
    snapshots = json.loads((directory / "snapshot-inventory.json").read_text())
    require(set(snapshots) == {f"tick-{t}.{s}" for t in POINTS for s in ("cells", "cyps")}, "literal checkpoint population")
    require({r["path"] for r in rows} == {"ticks.csv", "snapshots.jsonl", "events.jsonl", "erased-sites.csv", "occupancy.csv", "site-transitions.jsonl", "site-final.csv"} and len(rows) == 7, "complete raw ledger population")
    checked = []
    for name, row in [(r["path"], r) for r in rows] + list(snapshots.items()):
        require(Path(name).name == name and Path(row["retained_as"]).name == row["retained_as"], "inventory escape")
        path = directory / row["retained_as"]
        require(path.is_file() and not path.is_symlink(), "missing retained member")
        packed = path.read_bytes(); data = gzip.decompress(packed)
        require(sha(packed) == row["retained_sha256"] and sha(data) == row["sha256"] and len(data) == row["bytes"], "raw or retained identity")
        checked.append({"path": name, "bytes": len(data), "sha256": sha(data), "retained_sha256": sha(packed)})
    return checked


def review_sites(directory):
    before_cut = dense(raw(directory / "tick-32767.cells"))
    expected = {(x, y): at(before_cut, x, y) for y in range(789, 792) for x in range(256, 1792) if flora(at(before_cut, x, y)[0])}
    erased = records(raw(directory / "erased-sites.csv")); original = {}
    require(len(erased) == len(expected) > 0, "erased population differs from complete pre-cut state")
    for row in erased:
        pos = (row["x"], row["y"]); cell = tuple(row[k] for k in ("material", "state_a", "state_b", "temperature"))
        require(pos not in original and pos in expected and cell == expected[pos] and row["stored_credit"] == credit(cell), "erased site identity, tuple or credit")
        original[pos] = cell
    events = [json.loads(s) for s in raw(directory / "events.jsonl").decode().splitlines()]
    require(events == [{"before_tick": 32768, "kind": "cut", "changed_flora_cells": len(original), "active_blocks_before_cut": 0, "direct_edit_block_wakes": None, "rect": [256, 789, 1536, 3]}], "actual original cut event")
    occupancy = records(raw(directory / "occupancy.csv"))
    require([r["tick"] for r in occupancy] == list(range(32768, 49153)), "complete post-cut row population")
    transitions = [json.loads(s) for s in raw(directory / "site-transitions.jsonl").decode().splitlines()]
    by_tick = defaultdict(list); seen = set()
    for row in transitions:
        key = (row["tick"], row["x"], row["y"])
        require(key not in seen and key[1:] in original and 32768 <= key[0] <= 49152, "duplicate or foreign transition")
        require(row["tick_boundary_observation_only"] is True and row["before"][0] != row["after"][0], "material transition semantics")
        for which in ("before", "after"):
            cell, neighbours = row[which], row[which + "_neighbourhood"]
            require(len(cell) == 4 and len(neighbours) == 9 and all(len(n) == 4 for n in neighbours) and neighbours[4] == cell, "complete transition neighbourhood")
            require(all(0 <= n[0] <= 255 and 0 <= n[1] <= 65535 and 0 <= n[2] <= 255 and -32768 <= n[3] <= 32767 for n in [cell, *neighbours]), "stored tuple bounds")
        seen.add(key);by_tick[key[0]].append(row)
    require([r["tick"] for r in transitions] == sorted(r["tick"] for r in transitions), "transition temporal ordering")
    materials = {pos: 0 for pos in original}; first_return = {}; peak = 0
    current = different = 0
    births = deaths = replacements = others = 0; checkpoints = []
    for row in occupancy:
        tick = row["tick"]; b = d = t = o = 0
        for transition in by_tick[tick]:
            pos = (transition["x"], transition["y"]); old, new = transition["before"][0], transition["after"][0]
            require(materials[pos] == old, "transition does not continue previous site material")
            is_birth, is_death, is_replacement = old == 0 and flora(new), flora(old) and new == 0, flora(old) and flora(new)
            b += is_birth;d += is_death;t += is_replacement;o += not (is_birth or is_death or is_replacement)
            current += int(flora(new)) - int(flora(old))
            different += int(flora(new) and new != original[pos][0]) - int(flora(old) and old != original[pos][0])
            if flora(new): first_return.setdefault(pos, tick)
            materials[pos] = new
        fields = ("erased_sites", "occupied_flora", "different_original_species", "empty_to_flora", "flora_to_empty", "flora_to_flora", "other_material_changes")
        require(tuple(row[k] for k in fields) == (len(original), current, different, b, d, t, o), "site ledger differs from complete transition reconstruction")
        require(0 <= row["stored_credit"] <= 255 * current, "aggregate site credit bounds")
        births += b;deaths += d;replacements += t;others += o;peak = max(peak, current)
        if tick in POINTS:
            data = dense(raw(directory / f"tick-{tick}.cells"))
            require(all(materials[pos] == at(data, *pos)[0] for pos in original), "dense checkpoint differs from reconstructed materials")
            require(sum(flora(at(data, *pos)[0]) for pos in original) == current, "dense checkpoint occupancy aggregate")
            require(sum(credit(at(data, *pos)) for pos in original) == row["stored_credit"], "dense checkpoint aggregate credit")
            for tr in by_tick[tick]:
                require(tuple(tr["after"]) == at(data, tr["x"], tr["y"]), "transition after tuple differs from dense checkpoint")
                require(tr["after_neighbourhood"] == [list(at(data, tr["x"] + dx, tr["y"] + dy)) for dy in (-1, 0, 1) for dx in (-1, 0, 1)], "after neighbourhood differs from dense checkpoint")
            checkpoints.append({"tick": tick, "occupied_flora": current, "stored_credit": row["stored_credit"], "different_original_species": different})
    final_rows = records(raw(directory / "site-final.csv")); endpoint = dense(raw(directory / "tick-49152.cells"))
    require(len(final_rows) == len(original) and len({(r["x"], r["y"]) for r in final_rows}) == len(original), "complete unique endpoint population")
    for row in final_rows:
        pos = (row["x"], row["y"]);require(pos in original, "foreign endpoint coordinate")
        cell = tuple(row[k] for k in ("material", "state_a", "state_b", "temperature"))
        require(row["original_material"] == original[pos][0] and row["first_return_tick"] == first_return.get(pos, 0), "endpoint original species or first return")
        require(cell == at(endpoint, *pos) and cell[0] == materials[pos] and row["stored_credit"] == credit(cell), "endpoint dense tuple or credit")
    return {"erased_flora_sites": len(original), "erased_stored_credit": sum(credit(v) for v in original.values()),
            "post_mutation_update_rows": len(occupancy), "tick_label_span_after_cut": 16384,
            "first_post_cut_occupied_sites": occupancy[0]["occupied_flora"], "final_occupied_sites": occupancy[-1]["occupied_flora"],
            "peak_occupied_sites": peak, "unique_sites_observed_occupied": len(first_return),
            "final_different_original_species": occupancy[-1]["different_original_species"],
            "empty_to_flora_boundary_transitions": births, "flora_to_empty_boundary_transitions": deaths,
            "flora_species_replacement_boundary_transitions": replacements, "other_material_boundary_transitions": others,
            "total_material_transition_rows": len(transitions), "final_site_stored_credit": occupancy[-1]["stored_credit"],
            "checkpoint_observations": checkpoints,
            "erased_sites_sha256": sha(raw(directory / "erased-sites.csv")), "occupancy_sha256": sha(raw(directory / "occupancy.csv")),
            "material_transitions_sha256": sha(raw(directory / "site-transitions.jsonl")), "endpoint_sha256": sha(raw(directory / "site-final.csv"))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--original-native-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args();require(not args.output.exists(), "choose a new immutable output")
    base = args.evidence.resolve(); report = json.loads((base / "report.json").read_text())
    require(report["status"] == "supplementary-functional-population-passed", "producer population did not pass")
    require((report["candidate"], report["control"], report["observer_source"], report["observer_tree"]) == (SOURCE, CONTROL, OBSERVER, OBSERVER_TREE), "source identity")
    require(report["native_tick_timing_measured"] is False and not report["original_admission_changed"] and not report["physical_owner_acceptance"], "scope was promoted")
    observer_inputs = {"native/bench/megaflora_late_cut_witness.cpp", "native/bench/megaflora_scale.cpp", "tools/megaflora_performance/late_cut_witness.py", "tools/megaflora_performance/compare.py", "tools/megaflora_performance/timing.py", PLAN}
    require(set(report["execution_inputs"]) == observer_inputs, "complete observer input population")
    for name, item in report["execution_inputs"].items():
        data = (base / "execution-inputs" / name).read_bytes()
        require(len(data) == item["bytes"] and sha(data) == item["sha256"], "retained observer input identity")
        require(data == subprocess.check_output(["git", "show", OBSERVER + ":" + name], cwd=ROOT), "observer input differs from frozen commit")
    plan = json.loads((base / "execution-inputs" / PLAN).read_text())
    require(plan["functional_process_watchdog_seconds"] == 900 and plan["original_performance_budget_seconds"] == 600 and plan["expected_literal_pairs"] == 72, "registered budgets or population")
    require(sha((base / "execution-inputs" / PLAN).read_bytes()) == report["registration_sha256"], "registration digest")
    require(args.original_native_archive.stat().st_size == 11982818 and sha(args.original_native_archive.read_bytes()) == ORIGINAL_SHA, "original AMD archive identity")
    inputs = json.loads((base / "source-inputs.json").read_text()); require(inputs == report["source_inputs"], "source inventory differs from report")
    processes = report["runs"]
    require([(r["role"], r["workers"]) for r in processes] == list(ORDER) and [r["sequence"] for r in processes] == list(range(4)), "bounded process order/population")
    reviews = []; pairs = []; execution_roots = set()
    with zipfile.ZipFile(args.original_native_archive) as z:
        original_report = json.loads(z.read("matched/report.json"));require(original_report["status"] == "passed", "original AMD native population failed")
        for role, commit in (("control", CONTROL), ("candidate", SOURCE)):
            source = inputs[role];require(source["commit"] == commit and not source["dirty"], "native source identity")
            require(source["inputs"] == original_report["source_inputs"][role]["inputs"], "native input inventory differs from original AMD population")
            stage = base / source["snapshot_path"]
            actual = {p.relative_to(stage).as_posix(): sha(p.read_bytes()) for part in ("native/include", "native/src") for p in (stage / part).rglob("*") if p.is_file() and p.suffix in (".hpp", ".h", ".cpp", ".inc")}
            require(actual == source["inputs"], "actual staged native bytes")
            build = json.loads((base / "build" / role / "build.json").read_text())
            require(build == report["builds"][role] and build["source"] == source and all(p["returncode"] == 0 for p in build["processes"]), "actual native build receipt")
            require(build["flags"] == ["-std=c++20", "-O2", "-g0", "-pthread", "-Inative/include", "-Wall", "-Wextra"] and not build["sanitizers"] and not build["static_msvc_runtime"], "registered normal native build flags")
            for name, key in (("native/bench/megaflora_late_cut_witness.cpp", "apparatus_sha256"), ("native/bench/megaflora_scale.cpp", "included_original_apparatus_sha256")):
                payload = (stage / name).read_bytes()
                require(payload == (base / "execution-inputs" / name).read_bytes() and sha(payload) == build[key], "actual observer apparatus bytes")
            for process in build["processes"]:
                log = base / "build" / role / Path(process["log"]).name
                require(sha(log.read_bytes()) == process["log_sha256"], "actual native compile/link log")
            require(sha((base / "build" / role / "late-cut-witness").read_bytes()) == build["binary_sha256"], "actual native executable")
        for index, row in enumerate(processes):
            role, workers = row["role"], row["workers"]
            require(row["process"]["returncode"] == 0 and row["process"]["wall_seconds"] <= 901, "execution or functional watchdog")
            require(row["process"]["timeout_seconds"] == 900 and not row["process"].get("timed_out", False), "registered functional watchdog")
            require(sha((base / f"{index}-{role}-w{workers}.log").read_bytes()) == row["process"]["log_sha256"], "actual native execution log")
            command = row["process"]["command"]
            require(len(command) == 4 and Path(command[0]).is_absolute(), "recorded native invocation structure")
            recorded_root = Path(command[0]).parents[2]
            execution_roots.add(str(recorded_root))
            require(len(execution_roots) == 1, "inconsistent recorded execution roots")
            require(command == [str(recorded_root / "build" / role / "late-cut-witness"), str(recorded_root / "runs" / f"{role}-w{workers}"), str(workers), inputs[role]["commit"]], "recorded native invocation relative structure")
            directory = base / "runs" / f"{role}-w{workers}"
            inventory = verify_seal(directory); sites = review_sites(directory)
            ticks = records(raw(directory / "ticks.csv"));require([r["tick"] for r in ticks] == list(range(1, 49153)) and all(r["native_ns"] == 0 for r in ticks), "complete untimed work")
            group = next(g for g in original_report["groups"] if g["workers"] == workers); reference = next(r for r in group["runs"] if r["role"] == role)
            prefix = f"matched/runs/{CASE}-w{workers}/{reference['sequence']}-{role}/{CASE}/"
            require(semantic(ticks) == semantic(records(gzip.decompress(z.read(prefix + "ticks.csv.gz")))), "actual original non-time work differs")
            require((directory / "seed-recipe.rects").read_bytes() == z.read(prefix + "seed-recipe.rects") and sha((directory / "seed-recipe.rects").read_bytes()) == plan["recipe_sha256"], "original authored recipe")
            snapshots = {r["tick"]: r for r in (json.loads(s) for s in raw(directory / "snapshots.jsonl").decode().splitlines())}
            originals = [json.loads(s) for s in gzip.decompress(z.read(prefix + "snapshots.jsonl.gz")).decode().splitlines()]
            require(all(biological(r) == biological(snapshots[r["tick"]]) for r in originals), "original biological census differs")
            result = json.loads((directory / "late-cut.json").read_text())
            require(row["result"] == result and result["source_label"] == inputs[role]["commit"] and result["configured_workers"] == workers, "native result custody")
            mapping = {"removed_flora_cells": "erased_flora_sites", "erased_stored_credit": "erased_stored_credit", "erased_sites_with_flora_at_end": "final_occupied_sites", "maximum_erased_sites_with_flora": "peak_occupied_sites", "unique_erased_sites_observed_with_flora": "unique_sites_observed_occupied", "empty_to_flora_tick_boundary_transitions": "empty_to_flora_boundary_transitions", "flora_to_empty_tick_boundary_transitions": "flora_to_empty_boundary_transitions", "erased_sites_final_stored_credit": "final_site_stored_credit"}
            require(all(result[k] == sites[v] for k, v in mapping.items()), "native summary differs from independent site reconstruction")
            def active(t):
                return t["visited_cells"] != 0 or t["active_blocks_after"] != 0
            before = [t for t in ticks if t["tick"] < 32768];quiet = 0
            for t in reversed(before):
                if active(t): break
                quiet += 1
            response = [t for t in ticks if t["tick"] >= 32768 and active(t)]
            require(result["original_guard_passes"] and not active(before[-1]) and quiet == result["consecutive_pre_cut_quiet_ticks"], "original rest precondition")
            require(result["last_active_tick_after_cut"] == max((t["tick"] for t in response), default=0), "last active response")
            final = snapshots[49152]
            require((result["final_flora"], result["final_stored_resource"], result["final_funded_candidate_frontier_cells"], result["content_hash"]) == (final["flora_cells"], final["stored_resource"], final["funded_candidate_frontier_cells"], final["content_hash"]), "final census/result")
            replay = json.loads((directory / "replay.json").read_text())
            require(replay["continuation_ticks"] == 64 and replay["initial_physical_equal"] and replay["continued_physical_equal"], "supported Restore")
            reviews.append({"role": role, "workers": workers, "process_sequence": index, "native_executable_sha256": report["builds"][role]["binary_sha256"], "functional_wall_seconds": row["process"]["wall_seconds"], "raw_inventory": inventory, "site_observation": sites, "original_non_time_work_rows_equal": len(ticks), "original_common_censuses_equal": len(originals), "consecutive_pre_cut_quiet_ticks": quiet, "active_response_rows": len(response), "final_census": final, "restore_continuation_ticks": 64, "restore_initial_and_continued_physical_equal": True})
    comparisons = [("source-w1", "control-w1", "candidate-w1"), ("source-w4", "control-w4", "candidate-w4"), ("worker-control", "control-w1", "control-w4"), ("worker-candidate", "candidate-w1", "candidate-w4")]
    for kind, left, right in comparisons:
        a, b = base / "runs" / left, base / "runs" / right
        for tick in POINTS:
            for suffix in ("cells", "cyps"):
                name = f"tick-{tick}.{suffix}";x, y = raw(a / name), raw(b / name)
                require(x == y, "literal source/worker difference")
                pairs.append({"comparison": kind, "name": name, "bytes": len(x), "sha256": sha(x)})
        require(semantic(records(raw(a / "ticks.csv"))) == semantic(records(raw(b / "ticks.csv"))), "source/worker work difference")
        for name in ("erased-sites.csv", "occupancy.csv", "site-transitions.jsonl", "site-final.csv"):
            require(raw(a / name) == raw(b / name), "source/worker site ledger difference")
    require(len(pairs) == 72 and all(r["site_observation"] == reviews[0]["site_observation"] for r in reviews), "complete literal or independent site parity")
    result = {"schema": "cybersand.material-closure-003.independent-late-cut-functional-review.v1", "status": "supplementary-functional-population-independently-verified", "source_commit": SOURCE, "control_commit": CONTROL, "observer_local_commit": OBSERVER, "observer_published_commit": HOSTED_OBSERVER, "observer_tree": OBSERVER_TREE, "producer_report_sha256": sha((base / "report.json").read_bytes()), "original_native_archive_sha256": ORIGINAL_SHA, "hardware": report["hardware"], "native_processes": 4, "original_non_time_work_rows_rechecked": 196608, "site_tick_rows_reconstructed": 65540, "literal_pairs": pairs, "runs": reviews, "scientific_limits": {"native_tick_timing_measured": False, "performance_admission_established": False, "complete_internal_birth_event_ledger": False, "individual_site_credit_only_changes_logged": False, "aggregate_erased_site_credit_every_tick": True, "tick_boundary_material_transitions_and_neighbourhoods_logged": True, "sub_tick_transitions_may_cancel_unobserved": True, "whole_forest_regeneration_established": False, "historical_zero_regrowth_record_replaced": False, "early_cut_record_replaced": False, "principal_source_changed": False, "admission_changed": False, "physical_owner_acceptance": False}}
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "native_processes": 4, "literal_pairs": len(pairs), "site_observation": reviews[0]["site_observation"]}))


if __name__ == "__main__":
    main()
