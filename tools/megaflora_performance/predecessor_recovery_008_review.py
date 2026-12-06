#!/usr/bin/env python3
"""Independently reduce frozen predecessor delayed-cut timing and literal evidence."""
from __future__ import annotations

import argparse
import csv
from decimal import Decimal
import gzip
import hashlib
import io
import json
from pathlib import Path
import statistics
import subprocess
import tarfile

import compare
import extended_window
import predecessor_recovery_008 as protocol
import timing

require = protocol.require


def committed_inputs(repository, source):
    raw = subprocess.check_output(["git", "archive", source, "native/include", "native/src"], cwd=repository)
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        return {entry.name: hashlib.sha256(archive.extractfile(entry).read()).hexdigest()
                for entry in archive.getmembers() if entry.isfile()
                and Path(entry.name).suffix in (".hpp", ".h", ".cpp", ".inc")}


def retained(directory, inventory_name):
    source = json.loads((directory / inventory_name).read_text())
    entries = source if isinstance(source, list) else [{"path": name, **item} for name, item in source.items()]
    raw = {}
    for item in entries:
        name = item["path"]
        require(Path(name).name == name and item["retained_as"] == name + ".gz" and name not in raw,
                "unsafe or duplicated raw evidence path")
        packed = directory / item["retained_as"]
        require(compare.digest(packed) == item["retained_sha256"], "compressed evidence digest differs")
        data = gzip.decompress(packed.read_bytes())
        require(len(data) == item["bytes"] and hashlib.sha256(data).hexdigest() == item["sha256"],
                "literal evidence differs from sealed raw bytes")
        raw[name] = data
    return raw


def interval(rows, first, last):
    selected = [row for row in rows if first <= int(row["tick"]) <= last]
    require([int(row["tick"]) for row in selected] == list(range(first, last + 1)),
            "incomplete or duplicated matched update interval")
    return timing.window(selected)


def ledger_sha256(rows):
    semantic = [{key: value for key, value in row.items() if key not in ("native_ns", "observed_workers")}
                for row in rows]
    return hashlib.sha256(json.dumps(semantic, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def census(raw):
    return [{key: value for key, value in json.loads(line).items() if key not in timing.NONSEMANTIC_CENSUS}
            for line in raw.decode().splitlines()]


def inspect_run(base, run, report):
    workers, mode, role, sequence = (run[key] for key in ("workers", "mode", "role", "sequence"))
    relative = f"runs/w{workers}/{mode}/{sequence}-{role}/{protocol.CASE}"
    require(run["directory"] == relative, "native evidence directory differs")
    directory = base / relative
    process, build = run["process"], report["builds"][role]
    require(process["returncode"] == 0 and not process.get("timed_out") and process["timeout_seconds"] == 2400,
            "predecessor native process failed or was censored")
    command = process["command"]
    require(len(command) == 5 and command[2:] == [report["source_inputs"][role]["commit"], str(workers), mode],
            "predecessor native arguments differ")
    link_command = build["processes"][-1]["command"]
    linked = next((value[3:] for value in link_command if value.startswith("/Fe")), link_command[-1])
    require(command[0] == linked and Path(linked).parent.name == role
            and Path(linked).parent.parent.name == "build"
            and Path(command[1]) == Path(linked).parent.parent.parent / Path(relative).parent,
            "native binary or output directory differs from frozen build and runner")
    require(compare.digest(base / f"w{workers}-{mode}-{sequence}-{role}.log") == process["log_sha256"],
            "native process log changed")
    executable = base / "build" / role / Path(command[0]).name
    require(compare.digest(executable) == build["binary_sha256"], "native executable differs")
    require(json.loads((directory.parent / "supplementary-contract.json").read_text()) == protocol.native_registration(mode, workers),
            "native registration changed")
    require(compare.digest(directory / "seed-recipe.rects") == protocol.RECIPE_SHA256, "authored predecessor recipe changed")
    raw = retained(directory, "raw-inventory.json")
    expected = {"ticks.csv", "snapshots.jsonl", "events.jsonl"} | ({"quiet-checks.csv"} if mode == "witness" else set())
    require(set(raw) == expected, "raw output population differs")
    rows = list(csv.DictReader(raw["ticks.csv"].decode().splitlines()))
    require([int(row["tick"]) for row in rows] == list(range(1, 49153)), "complete 49,152-update interval missing")
    require(all(int(row["native_ns"]) >= 0 for row in rows), "negative native duration")
    total_ns = sum(int(row["native_ns"]) for row in rows)
    require(0 < total_ns <= 600_000_000_000, "original native 600-second deadline exceeded")
    quiet_rows = rows[32511:32767]
    require(len(quiet_rows) == 256 and all(int(row["visited_cells"]) == 0 and int(row["active_blocks_after"]) == 0
                                         for row in quiet_rows), "delayed cut lacks the registered quiet interval")
    events = [json.loads(line) for line in raw["events.jsonl"].decode().splitlines()]
    require(len(events) == 1 and events[0]["before_tick"] == 32768 and events[0]["kind"] == "cut"
            and events[0]["rect"] == [256, 789, 1536, 3] and events[0]["changed_flora_cells"] > 0
            and events[0]["active_blocks_before_cut"] == 0, "actual cut geometry or precondition differs")
    observed = census(raw["snapshots.jsonl"])
    require([item["tick"] for item in observed] == ([0, 64, 256, 1024, 4096, 40960, 49152] if mode == "witness"
                                                  else [0, 64, 256, 1024, 4096, 49152]), "snapshot tick population differs")
    common_census = [item for item in observed if item["tick"] != 40960]
    literal = retained(directory, "snapshot-inventory.json")
    witness_hash = None
    if mode == "witness":
        require(set(literal) == {"quiet-start.cells", "pre-cut.cells"}
                and literal["quiet-start.cells"] == literal["pre-cut.cells"]
                and len(literal["quiet-start.cells"]) == 2048 * 1024 * 8, "literal quiet boundaries differ")
        checks = list(csv.DictReader(raw["quiet-checks.csv"].decode().splitlines()))
        require([int(row["tick"]) for row in checks] == list(range(32512, 32768))
                and all(row["stable"] == "1" and int(row["tuples_compared"]) == 2048 * 1024 for row in checks),
                "256 complete literal quiet checks are missing")
        result = json.loads((directory / "witness.json").read_text())
        require(result["schema"] == "cybersand.megaflora-008.predecessor-recovery-witness.v1"
                and result["source_label"] == report["source_inputs"][role]["commit"]
                and result["configured_workers"] == workers and result["completed_ticks"] == 49152
                and result["completed_window"] is True and result["verified_quiet_updates"] == 256
                and result["quiet_first_tick"] == 32512 and result["quiet_last_tick"] == 32767
                and result["cut_before_tick"] == 32768 and result["cut_cells"] == events[0]["changed_flora_cells"]
                and result["native_nanoseconds_with_observer_effects"] == total_ns
                and result["content_hash"] == observed[-1]["content_hash"]
                and result["final_flora"] == observed[-1]["flora_cells"]
                and result["final_stored_resource"] == observed[-1]["stored_resource"]
                and result["timing_is_primary_performance_evidence"] is False
                and result["original_requirement_changed"] is False, "literal witness summary differs")
        witness_hash = hashlib.sha256(literal["quiet-start.cells"]).hexdigest()
    else:
        require(not literal, "timing arm acquired extra literal observers")
        original = (directory / "summary.json").read_text()
        result = json.loads(original)
        precise = json.loads(original, parse_float=Decimal)
        extended_window.validate_extended_total(total_ns, Decimal(precise["native_seconds"]))
        require(result["case"] == protocol.CASE and result["source_label"] == report["source_inputs"][role]["commit"]
                and result["configured_workers"] == workers and result["completed_window"] is True
                and result["planned_ticks"] == result["completed_ticks"] == 49152
                and result["width"] == 2048 and result["height"] == 1024 and result["native_budget_seconds"] == 600
                and result["cut_cells"] == events[0]["changed_flora_cells"]
                and result["content_hash"] == observed[-1]["content_hash"]
                and result["final_flora"] == observed[-1]["flora_cells"] and result["exact_water_conserved"] is True,
                "original timing summary differs")
        replay = json.loads((directory / "replay.json").read_text())
        require(replay["continuation_ticks"] == 64 and replay["initial_physical_equal"] is True
                and replay["continued_physical_equal"] is True, "original save/reload continuation failed")
    return {"workers": workers, "mode": mode, "role": role, "sequence": sequence,
            "semantic_ledger_sha256": ledger_sha256(rows), "common_census": common_census, "events": events,
            "quiet_literal_sha256": witness_hash, "cut_cells": events[0]["changed_flora_cells"],
            "final_flora": observed[-1]["flora_cells"], "final_stored_resource": observed[-1]["stored_resource"],
            "content_hash": observed[-1]["content_hash"], "full": interval(rows, 1, 49152),
            "matched_post_damage": interval(rows, 32768, 40960),
            "full_post_damage": interval(rows, 32768, 49152),
            "active_ticks": sum(int(row["visited_cells"]) != 0 or int(row["active_blocks_after"]) != 0 for row in rows),
            "peak_process_rss_bytes": process.get("peak_process_rss_bytes"), "process_wall_seconds": process["wall_seconds"]}


def inspect(path, repository, apparatus_ref):
    base, report = path.parent, json.loads(path.read_text())
    reg = report["registration"]
    require(report["schema"] == "cybersand.megaflora-008.predecessor-recovery-comparison.v1"
            and report["status"] == "executed-pending-independent-review" and report["control"] == protocol.CONTROL
            and report["apparatus_ref"] == apparatus_ref and reg == protocol.registration(reg["workers"]),
            "frozen predecessor registration differs")
    controller = json.loads((base / "execution-inputs.json").read_text())
    require(controller["report_sha256"] == compare.digest(path) and controller["apparatus_ref"] == apparatus_ref
            and controller["candidate_source"] == report["candidate"] and controller["control_source"] == protocol.CONTROL,
            "controller source identity differs")
    require([entry["path"] for entry in controller["execution_inputs"]] == [str(item) for item in protocol.CONTROLLERS],
            "controller input population differs")
    for entry in controller["execution_inputs"]:
        raw = (base / "execution-inputs" / entry["path"]).read_bytes()
        require(len(raw) == entry["bytes"] and hashlib.sha256(raw).hexdigest() == entry["sha256"]
                and raw == protocol.committed_bytes(apparatus_ref, entry["path"], repository), "controller bytes changed")
    sources = report["source_inputs"]
    app_sha = hashlib.sha256(protocol.committed_bytes(apparatus_ref, protocol.APPARATUS, repository)).hexdigest()
    require(sources["apparatus_path"] == str(protocol.APPARATUS) and sources["apparatus_sha256"] == app_sha,
            "common adapter identity differs")
    for role, ref in (("control", protocol.CONTROL), ("candidate", report["candidate"])):
        source, build = sources[role], report["builds"][role]
        inputs = committed_inputs(repository, ref)
        original = protocol.committed_bytes(ref, protocol.ORIGINAL, repository)
        dependency = {str(protocol.ORIGINAL): hashlib.sha256(original).hexdigest()}
        require(source["commit"] == ref and source["dirty"] is False and source["inputs"] == inputs
                and source["tree"] == compare.git("rev-parse", ref + "^{tree}", root=repository)
                and source["native_inputs_sha256"] == hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest(),
                "frozen native source inventory differs")
        require(report["additional_apparatus_inputs"][role] == dependency and build["additional_apparatus_inputs"] == dependency
                and build["source"] == source and build["apparatus"] == str(protocol.APPARATUS)
                and build["apparatus_sha256"] == app_sha and len(build["processes"]) == len(compare.CORE) + 1
                and all(item["returncode"] == 0 and not item.get("timed_out") for item in build["processes"]),
                "source-dependent build receipt differs")
        for process in build["processes"]:
            require(compare.digest(base / "build" / role / Path(process["log"]).name) == process["log_sha256"],
                    "build process log changed")
        stage = base / "sources" / role
        require(compare.native_inputs(stage) == inputs and (stage / protocol.ORIGINAL).read_bytes() == original
                and compare.digest(stage / protocol.APPARATUS) == app_sha, "retained compiled source differs")
    for key in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        require(report["builds"]["control"][key] == report["builds"]["candidate"][key], "matched build configuration differs")
    expected = [(workers, mode, sequence, role) for workers in reg["workers"] for mode in ("timing", "witness")
                for sequence, role in enumerate(reg[mode + "_order"])]
    require([(row["workers"], row["mode"], row["sequence"], row["role"]) for row in report["runs"]] == expected,
            "registered ABBA and witness execution population differs")
    reduced = [inspect_run(base, row, report) for row in report["runs"]]
    for role in ("control", "candidate"):
        rows = [row for row in reduced if row["role"] == role]
        for row in rows[1:]:
            for key in ("semantic_ledger_sha256", "common_census", "events", "content_hash", "final_flora", "cut_cells"):
                require(row[key] == rows[0][key], "same-source worker/witness semantic mismatch: " + role + " " + key)
        witnesses = [row["quiet_literal_sha256"] for row in rows if row["mode"] == "witness"]
        require(all(value == witnesses[0] for value in witnesses), "same-source worker literal witness differs")
    groups = []
    for workers in reg["workers"]:
        roles = {role: [row for row in reduced if row["workers"] == workers and row["role"] == role and row["mode"] == "timing"]
                 for role in ("control", "candidate")}
        costs = {}
        for phase in ("full", "matched_post_damage", "full_post_damage"):
            seconds = {role: [row[phase]["native_seconds"] for row in rows] for role, rows in roles.items()}
            p99 = {role: [row[phase]["p99_ms"] for row in rows] for role, rows in roles.items()}
            costs[phase] = {"predecessor_native_seconds": seconds["control"], "candidate_native_seconds": seconds["candidate"],
                            "candidate_over_predecessor_elapsed": statistics.median(seconds["candidate"]) / statistics.median(seconds["control"]),
                            "candidate_over_predecessor_p99": statistics.median(p99["candidate"]) / statistics.median(p99["control"])}
        groups.append({"workers": workers, "costs": costs,
                       "biological_counts": {role: {key: rows[0][key] for key in ("cut_cells", "final_flora", "final_stored_resource", "active_ticks")}
                                             for role, rows in roles.items()}})
    return {"schema": "cybersand.megaflora-008.predecessor-recovery-summary.v1",
            "status": "PASS-SUPPLEMENT-HISTORICAL-FAILURE-RETAINED", "candidate_source": report["candidate"],
            "control_source": protocol.CONTROL, "apparatus_ref": apparatus_ref, "report_sha256": compare.digest(path),
            "reviewer_sha256": compare.digest(Path(__file__)), "hardware": report["hardware"], "registration": reg,
            "complete_processes": len(reduced), "complete_timing_processes": sum(row["mode"] == "timing" for row in reduced),
            "required_worker_population_complete": reg["workers"] == [1, 4], "groups": groups,
            "runs": [{key: value for key, value in row.items() if key not in ("common_census", "events")} for row in reduced],
            "timing_literal_witness_semantics_exact_within_source": True,
            "worker_equivalence_evaluated": reg["workers"] == [1, 4],
            "worker_semantics_exact_within_source": reg["workers"] == [1, 4],
            "cross_lineage_state_equality_claimed": False, "original_requirement_changed": False,
            "historical_tick_8192_candidate_outcome": "FAIL", "owner_adjudication_required": True,
            "physical_owner_acceptance": False, "performance_gate_threshold_invented": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--repository", type=Path, default=compare.ROOT)
    parser.add_argument("--apparatus-ref", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "independent output must be new")
    result = inspect(args.report.resolve(strict=True), args.repository.resolve(strict=True), args.apparatus_ref)
    compare.write(args.output, result)
    print(json.dumps({key: result[key] for key in ("status", "complete_processes", "original_requirement_changed")}))


if __name__ == "__main__":
    main()
