#!/usr/bin/env python3
"""Independently authenticate the supplementary maturity experiment's raw bytes.

This reviewer cannot change the original failed requirement. It recomputes the
scientific boundaries and literal comparisons from sealed evidence, including
the unchanged executable's original refusal, instead of trusting success labels.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
from pathlib import Path
import struct

import compare
import delivery_contract as custody
import maturity_witness as witness
import review


def require(condition, message):
    if not condition:
        raise ValueError("science review: " + message)


def sealed_bytes(directory, name, entry):
    require(entry["retained_as"] == name + ".gz", "noncanonical retained name")
    path = directory / entry["retained_as"]
    packed = path.read_bytes()
    require(hashlib.sha256(packed).hexdigest() == entry["retained_sha256"], "changed compressed bytes")
    raw = gzip.decompress(packed)
    require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"],
            "changed original bytes")
    return raw


def ledger(directory, count, workers):
    entries = json.loads((directory / "raw-inventory.json").read_text())
    require(len(entries) == 3 and {e["path"] for e in entries} == {"ticks.csv", "snapshots.jsonl", "events.jsonl"},
            "incomplete or duplicated raw inventory")
    raw = {entry["path"]: sealed_bytes(directory, entry["path"], entry) for entry in entries}
    reader = csv.DictReader(raw["ticks.csv"].decode().splitlines())
    fields = reader.fieldnames
    require(fields and len(fields) == len(set(fields)), "duplicate or absent work columns")
    require({"tick", "native_ns", "observed_workers", "active_blocks_after", "visited_cells", "moved_cells"}
            .issubset(fields), "missing work columns")
    rows = list(reader)
    require(len(rows) == count, "incomplete work window")
    for tick, row in enumerate(rows, 1):
        require(set(row) == set(fields) and all(isinstance(v, str) and v.isascii() and v.isdecimal()
                                              for v in row.values()), "malformed work row")
        require(int(row["tick"]) == tick and int(row["observed_workers"]) <= workers,
                "tick order or worker observation differs")
    census = [json.loads(line) for line in raw["snapshots.jsonl"].decode().splitlines()]
    events = [json.loads(line) for line in raw["events.jsonl"].decode().splitlines()]
    return rows, census, events


def literal_inventory(directory):
    inventory = json.loads((directory / "snapshot-inventory.json").read_text())
    expected = {f"tick-{tick}.{suffix}" for tick in witness.POINTS for suffix in ("cells", "cyps")}
    require(set(inventory) == expected, "missing or unexpected literal checkpoint")
    observed = {path.name for suffix in ("cells", "cyps") for path in directory.glob(f"*.{suffix}*")}
    require(observed == {name + ".gz" for name in expected}, "unsealed or undeclared literal checkpoint")
    for name, entry in inventory.items():
        sealed_bytes(directory, name, entry)
    return inventory


def literal_pair(left, right):
    a, b = literal_inventory(left), literal_inventory(right)
    records = []
    for name in sorted(a):
        raw = sealed_bytes(left, name, a[name])
        require(raw == sealed_bytes(right, name, b[name]), "literal state differs: " + name)
        records.append({"name": name, "bytes": len(raw), "sha256": hashlib.sha256(raw).hexdigest()})
    return records


def native_custody(report, repository, apparatus_ref):
    sources = report["source_inputs"]
    apparatus = witness.APPARATUS.as_posix()
    original = witness.ORIGINAL.as_posix()
    expected_apparatus = custody.git(repository, "show", apparatus_ref + ":" + apparatus)
    app_sha = hashlib.sha256(expected_apparatus).hexdigest()
    require(sources["apparatus_path"] == apparatus and sources["apparatus_sha256"] == app_sha,
            "observer differs from committed apparatus")
    parent = custody.git(repository, "show", witness.CONTROL + ":" + original)
    dependency = {original: hashlib.sha256(parent).hexdigest()}
    require(report["additional_apparatus_inputs"] == dependency, "included original scale input differs")
    for role, source in (("control", witness.CONTROL), ("candidate", report["candidate"])):
        row, build = sources[role], report["builds"][role]
        expected = review.committed_inputs(repository, source)
        require(row["commit"] == source and row["dirty"] is False and row["inputs"] == expected
                and row["native_inputs_sha256"] == hashlib.sha256(json.dumps(expected, sort_keys=True).encode()).hexdigest()
                and row["tree"] == custody.git(repository, "rev-parse", source + "^{tree}").decode().strip(),
                "native source custody differs: " + role)
        require(custody.git(repository, "show", source + ":" + original) == parent,
                "source changes the included original apparatus")
        require(build["source"] == row and build["apparatus"] == apparatus and build["apparatus_sha256"] == app_sha
                and build["additional_apparatus_inputs"] == dependency and build["sanitizers"] is False
                and len(build["processes"]) == len(compare.CORE) + 1
                and all(custody.successful(p) for p in build["processes"]), "observer build custody differs")
    for key in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        require(report["builds"]["control"][key] == report["builds"]["candidate"][key], "build configuration differs")


def reduced_result(rows, census, events, mode):
    require(len(census) == 12 and [r["tick"] for r in census] ==
            [0, 64, 256, 1024, 4096, *witness.POINTS], "scientific census population differs")
    quiet = lambda row: int(row["active_blocks_after"]) == 0 and int(row["visited_cells"]) == 0
    first_inactive = next(int(row["tick"]) for row in rows if int(row["active_blocks_after"]) == 0)
    first_quiet = next(int(row["tick"]) for row in rows if quiet(row))
    require(events and events[0] == {"before_tick": 8192, "kind": "original-precondition-observation",
                                    "active_blocks": int(rows[8190]["active_blocks_after"]),
                                    "previous_moved_cells": int(rows[8190]["moved_cells"]),
                                    "original_guard_passes": False, "original_cut_executed": False},
            "original precondition observation differs")
    cut = 0
    if mode == "rested-successor":
        require(len(events) == 2, "supplementary cut event absent or duplicated")
        event = events[1]
        cut = event["before_tick"]
        require(event["kind"] == "supplementary-rested-cut" and event["rect"] == [256, 789, 1536, 3]
                and event["owner_adjudication_required"] is True and event["changed_flora_cells"] > 0,
                "supplementary cut operation differs")
        streak = 0
        first_eligible = None
        for row in rows:
            tick = int(row["tick"])
            if tick > 8192 and streak >= 256:
                first_eligible = tick
                break
            streak = streak + 1 if quiet(row) else 0
        require(cut == first_eligible and event["consecutive_zero_work_rest"] == streak,
                "cut does not follow first declared sustained-rest interval")
    else:
        require(mode == "observe" and len(events) == 1, "uncut arm contains a cut")
    tail = 0
    for row in reversed(rows):
        if not quiet(row):
            break
        tail += 1
    last_active = max((int(row["tick"]) for row in rows if cut and int(row["tick"]) >= cut and not quiet(row)), default=0)
    final = census[-1]
    require(len({r["water_quantity"] for r in census}) == 1, "exact Water quantity changed")
    return {"completed_ticks": len(rows), "first_inactive_boundary": first_inactive,
            "first_zero_work_rest_tick": first_quiet, "supplementary_cut_before_tick": cut,
            "removed_flora_cells": events[1]["changed_flora_cells"] if cut else 0,
            "final_consecutive_zero_work_rest_ticks": tail, "last_active_tick_after_cut": last_active,
            "final_flora": final["flora_cells"], "final_stored_resource": final["stored_resource"],
            "final_funded_candidate_frontier_cells": final["funded_candidate_frontier_cells"],
            "content_hash": final["content_hash"]}


def erased_site_endpoint(directory, cut):
    require(cut == 8550, "this endpoint observer requires retained immediate pre-cut checkpoint")
    inventory = literal_inventory(directory)
    before = sealed_bytes(directory, f"tick-{cut - 1}.cells", inventory[f"tick-{cut - 1}.cells"])
    immediate = sealed_bytes(directory, f"tick-{cut}.cells", inventory[f"tick-{cut}.cells"])
    after = sealed_bytes(directory, "tick-16384.cells", inventory["tick-16384.cells"])
    header = b"CYMF1\0" + struct.pack("<qqqq", 0, 0, 2048, 1024)
    require(all(raw.startswith(header) and len(raw) == 38 + 2048 * 1024 * 6 for raw in (before, immediate, after)),
            "dense tuple envelope differs")
    offsets = [38 + (y * 2048 + x) * 6 for y in range(789, 792) for x in range(256, 1792)]
    removed = [offset for offset in offsets if 167 <= before[offset] <= 197]
    return {"removed_flora_cells": len(removed),
            "erased_sites_with_flora_after_first_post_cut_tick": sum(167 <= immediate[offset] <= 197 for offset in removed),
            "erased_sites_with_flora_at_end": sum(167 <= after[offset] <= 197 for offset in removed),
            "endpoint_verified_from_dense_bytes": True,
            "peak_over_intermediate_ticks_independently_reduced": False}


def inspect(path, repository, apparatus_ref):
    report = json.loads(path.read_text())
    require(report["status"] == "supplement-passed-original-failure-retained"
            and report["workers"] == [1, 4] and report["original_requirement_disposition"] == "failed"
            and report["original_requirement_changed"] is False and report["owner_adjudication_required"] is True,
            "completed declared supplementary population or original refusal absent")
    native_custody(report, repository, apparatus_ref)
    base = path.parent
    manifest_path = base / "original-bundle-manifest.json"
    require(compare.digest(manifest_path) == report["original_bundle_manifest_sha256"], "original bundle identity differs")
    manifest = json.loads(manifest_path.read_text())
    review.native_custody(manifest, repository, report["candidate"])
    for role in ("control", "candidate"):
        for builds, directory in ((report["builds"], base / "build" / role),
                                  (manifest["builds"], base / "original-build-logs" / role)):
            for process in builds[role]["processes"]:
                require(compare.digest(directory / Path(process["log"]).name) == process["log_sha256"],
                        "actual original or observer build log differs")
    controller = json.loads((base / "execution-inputs.json").read_text())
    require(controller["report_sha256"] == compare.digest(path), "controller report identity differs")
    expected_inputs = {witness.APPARATUS.as_posix(), witness.ORIGINAL.as_posix(),
                       "tools/megaflora_performance/maturity_witness.py", "tools/megaflora_performance/compare.py",
                       "tools/megaflora_performance/timing.py"}
    require(len(controller["execution_inputs"]) == len(expected_inputs) and
            {entry["path"] for entry in controller["execution_inputs"]} == expected_inputs,
            "controller input population differs")
    for entry in controller["execution_inputs"]:
        raw = (base / "execution-inputs" / entry["path"]).read_bytes()
        require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"] and
                raw == custody.git(repository, "show", apparatus_ref + ":" + entry["path"]),
                "controller or observer input differs from committed source")
    originals = {}
    expected_originals = [("control", 1), ("candidate", 1), ("candidate", 4), ("control", 4)]
    require([(r["role"], r["workers"]) for r in report["original_observations"]] == expected_originals,
            "original failure population or order differs")
    for observation in report["original_observations"]:
        role, workers = observation["role"], observation["workers"]
        directory = base / "original" / f"{role}-w{workers}" / witness.CASE
        rows, _, events = ledger(directory, 8191, workers)
        process = observation["process"]
        log = base / f"original-{role}-w{workers}.log"
        require(process["returncode"] == 1 and compare.digest(log) == process["log_sha256"]
                and log.read_text().strip() == "MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep"
                and not events and not (directory / "summary.json").exists(), "original refusal evidence differs")
        require(process["command"][2:] == ["--case", witness.CASE, "--workers", str(workers), "--seconds", "600",
                                           "--source-label", manifest["source_inputs"][role]["commit"], "--no-captures"],
                "original executable arguments changed")
        require(rows[-1] == observation["last_work_row"] and int(rows[-1]["active_blocks_after"]) > 0,
                "original refused boundary differs")
        originals[role, workers] = (rows, compare.digest(directory / "seed-recipe.rects"))
    runs = {}
    expected_runs = [(mode, role, workers) for mode in ("observe", "rested-successor")
                     for role, workers in expected_originals]
    require([(r["mode"], r["role"], r["workers"]) for r in report["runs"]] == expected_runs,
            "observer population or order differs")
    results = []
    for run in report["runs"]:
        mode, role, workers = run["mode"], run["role"], run["workers"]
        directory = base / "runs" / mode / f"{role}-w{workers}"
        rows, census, events = ledger(directory, 16384, workers)
        result = reduced_result(rows, census, events, mode)
        require(all(run["result"][key] == value for key, value in result.items()), "reported scientific result differs")
        require(json.loads((directory / "maturity.json").read_text()) == run["result"], "original result file differs")
        require(witness.semantic_rows(rows[:8191]) == witness.semantic_rows(originals[role, workers][0])
                and compare.digest(directory / "seed-recipe.rects") == originals[role, workers][1],
                "observer changed original recipe or prefix work")
        process = run["process"]
        require(custody.successful(process) and compare.digest(base / f"{mode}-{role}-w{workers}.log") == process["log_sha256"]
                and process["command"][2:] == [str(workers), report["source_inputs"][role]["commit"], mode],
                "observer process or arguments differ")
        literal_inventory(directory)
        if mode == "rested-successor":
            endpoint = erased_site_endpoint(directory, result["supplementary_cut_before_tick"])
            require(endpoint["removed_flora_cells"] == result["removed_flora_cells"] and
                    endpoint["erased_sites_with_flora_at_end"] == run["result"]["erased_sites_with_flora_at_end"],
                    "reported damage endpoint differs from complete tuples")
            result["independent_damage_endpoint"] = endpoint
        runs[mode, role, workers] = directory, witness.semantic_rows(rows)
        results.append({"mode": mode, "role": role, "workers": workers, "reduced": result})
    pairs = []
    for mode in ("observe", "rested-successor"):
        selections = [("source", (mode, "control", w), (mode, "candidate", w)) for w in (1, 4)]
        selections += [("worker", (mode, role, 1), (mode, role, 4)) for role in ("control", "candidate")]
        for kind, left, right in selections:
            a, b = runs[left], runs[right]
            require(a[1] == b[1], "complete scientific work differs")
            pairs.append({"kind": kind, "left": left, "right": right,
                          "literal_pairs": literal_pair(a[0], b[0]), "complete_work_equal": True})
    return {"schema": "cybersand.material-closure-003.independent-maturity-review.v1",
            "status": "reviewed-supplement-original-failure-retained", "report_sha256": compare.digest(path),
            "apparatus_ref": apparatus_ref, "control": witness.CONTROL, "candidate": report["candidate"],
            "original_failure_processes_verified": 4, "observer_processes_verified": len(results),
            "results": results, "comparisons": pairs, "literal_pairs": sum(len(p["literal_pairs"]) for p in pairs),
            "original_requirement_disposition": "failed", "admission_changed": False,
            "owner_adjudication_required": True, "execution_repeated": False, "physical_owner_acceptance": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--repository", type=Path, default=compare.ROOT)
    parser.add_argument("--apparatus-ref", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    require(not args.output.exists(), "review output must be new")
    result = inspect(args.report.resolve(strict=True), args.repository.resolve(strict=True), args.apparatus_ref)
    compare.write(args.output, result)
    print(json.dumps({key: result[key] for key in ("status", "observer_processes_verified", "literal_pairs", "admission_changed")}))


if __name__ == "__main__":
    main()
