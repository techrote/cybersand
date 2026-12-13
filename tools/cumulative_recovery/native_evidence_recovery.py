#!/usr/bin/env python3
"""Reread original native archives and Acid captures; never claim new execution."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
SOURCE = "9c80df0d4db2a2ce9b74885b5ee097030e82531f"
RUN = 47327522963


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def require(value, message):
    if not value:
        raise ValueError(message)


def recover(previous, output):
    record_path = ROOT / "docs/audits/cumulative-production-admission-closure-001/native/final-native-qualification-003.json"
    record = json.loads(record_path.read_bytes())["final_native"]
    original = previous / "native-evidence/final-T2-readback"
    require(digest((original / record["original_independent_readback"]).read_bytes()) == record["original_independent_readback_sha256"],
            "predecessor independent readback changed")
    report = {"schema": "cybersand.cumulative-recovery.native-evidence.v1", "status": "running",
              "scope": "Independent raw archive/capture readback; no fresh native execution",
              "original_source": SOURCE, "original_run_id": RUN, "original_attempt": 1,
              "recovery_source": subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip(),
              "reader_sha256": digest(Path(__file__).read_bytes()),
              "recovered_register_sha256": digest(record_path.read_bytes()), "archives": [],
              "original_acid_literal_result": "FAIL", "physical_owner_acceptance": False, "draft_hold": True}
    family_receipts, aggregate = {}, {}
    for item in record["readback"]["archives"]:
        family = item["family"]
        archive = original / ("T2-native-" + family + ".zip")
        raw = archive.read_bytes()
        require(digest(raw) == item["sha256"] and len(raw) == item["bytes"], "artifact changed: " + family)
        row = {**item, "crc_valid": False, "command_output_files_verified": 0, "processes": []}
        with zipfile.ZipFile(archive) as bundle:
            require(bundle.testzip() is None, "artifact CRC failure: " + family)
            row["crc_valid"] = True
            if family == "aggregate":
                aggregate = json.loads(bundle.read("aggregate.json"))
                require(aggregate["errors"] == [] and aggregate["matrix_result"] == "success"
                        and aggregate["expected_native_case_count"] == 197, "aggregate result differs")
            else:
                prefix = "native-parallel/" + family + "/"
                receipt_raw = bundle.read(prefix + "receipt.json")
                receipt = json.loads(receipt_raw)
                require(receipt["source_sha"] == receipt["event_sha"] == SOURCE and receipt["run_id"] == RUN
                        and receipt["run_attempt"] == 1 and receipt["source_delta_paths"] == []
                        and receipt["errors"] == [] and receipt["exit_codes"] == {"family": 0, "log_capture": 0},
                        "family source or execution outcome differs: " + family)
                family_receipts[family] = {"receipt": receipt, "sha256": digest(receipt_raw)}
                row["receipt_sha256"] = digest(receipt_raw)
                for name, identity in receipt["command_outputs"].items():
                    content = bundle.read(prefix + name)
                    require(digest(content) == identity["sha256"] and len(content) == identity["bytes"],
                            "original command output changed: " + family + "/" + name)
                    row["command_output_files_verified"] += 1
                    if name.endswith("receipt.json"):
                        process = json.loads(content)
                        if process.get("schema") != "execution-command-v1":
                            continue
                        require(process["returncode"] == 0 and process["natural_completion"] is True
                                and process["complete"] is True and not process.get("timed_out", False),
                                "command failed/censored: " + family + "/" + name)
                        row["processes"].append({key: process[key] for key in
                            ("label", "returncode", "natural_completion", "elapsed_seconds", "log_sha256")})
                if family in ("native-normal", "asan-ubsan", "tsan"):
                    test_log = next(name for name in bundle.namelist()
                                    if "/commands/tests" in name and name.endswith("command.log"))
                    text = bundle.read(test_log).decode()
                    tests = re.findall(r"^\[pass\] (.+)$", text, re.M)
                    require(len(tests) == 197 and "197 tests passed" in text
                            and "43592 production hashes compared with the per-byte oracle in this run, 0 differences" in text,
                            "test/oracle population differs: " + family)
                    row.update(test_count=len(tests), oracle_comparisons=43592, oracle_differences=0,
                               test_names_sha256=digest(("\n".join(tests) + "\n").encode()))
        report["archives"].append(row)
    require(len(family_receipts) == 6 and {item["suite"] for item in aggregate["original_evidence"]} == set(family_receipts),
            "aggregate does not contain every original family")
    for item in aggregate["original_evidence"]:
        raw = family_receipts[item["suite"]]
        require(item["receipt_sha256"] == raw["sha256"] and
                all(item[key] == value for key, value in raw["receipt"].items() if key in item),
                "aggregate receipt hash or retained observations differ: " + item["suite"])
    require(len({row["test_names_sha256"] for row in report["archives"] if "test_names_sha256" in row}) == 1,
            "original configurations ran different test populations")
    probe = previous / "native-evidence/final-T-readback/acid-causal-probe-002"
    acid = {"scope": "Retained GCC14 diagnostic captures; no new execution or timing qualification",
            "snapshot_rows": [], "trace_hashes": {}, "production_changed": False}
    traces = {}
    for role in ("control", "current", "without_acid_deadline"):
        raw = (probe / role / "trace.txt").read_bytes()
        traces[role] = raw.decode().splitlines()
        acid["trace_hashes"][role] = digest(raw)
        require(len(traces[role]) == 256, "Acid trace incomplete")
    differences = [int(a.split()[0]) for a, b in zip(traces["control"], traces["current"]) if a != b]
    require(differences and differences[0] == 10 and traces["control"] == traces["without_acid_deadline"],
            "retained Acid causal witness changed")
    acid.update(first_trace_difference_tick=differences[0], diagnostic_ablation_matches_all_256_control_rows=True)
    for tick in (9, 10, 64, 256):
        cells, blocks, hashes = {}, {}, {}
        for role in traces:
            cells[role] = (probe / role / f"capture-tick{tick}.cells").read_bytes()
            require(len(cells[role]) == 512 * 512 * 10, "cell/temperature extent differs")
            raw = (probe / role / f"capture-tick{tick}.blocks").read_bytes()
            blocks[role] = {tuple(parts[:3]): tuple(parts[3:]) for parts in
                            (line.split() for line in raw.decode().splitlines())}
            hashes[role] = {"cells_sha256": digest(cells[role]), "blocks_sha256": digest(raw)}
        require(cells["control"] == cells["current"] == cells["without_acid_deadline"], "sampled material bytes differ")
        require(blocks["control"] == blocks["without_acid_deadline"], "diagnostic ablation activity differs")
        require(blocks["control"].keys() == blocks["current"].keys(), "activity inventory differs")
        counts = Counter()
        fields = ("active", "quiet_ticks", "changed_this_tick", "next_interaction_tick", "earliest_interaction_tick")
        for key, left in blocks["control"].items():
            for field, a, b in zip(fields, left, blocks["current"][key]):
                if a != b:
                    counts[field] += 1
        require(set(counts).issubset({"next_interaction_tick", "earliest_interaction_tick"}), "new Acid state difference")
        acid["snapshot_rows"].append({"tick": tick, "cells": 262144, "bytes_per_cell_with_temperature": 10,
            "all_stored_cell_and_temperature_bytes_equal": True, "changed_activity_fields": dict(counts), "raw_captures": hashes})
    report.update(status="passed", native_families_verified=6, aggregate_exact_receipt_join=True, acid=acid,
                  retained_obligations=["Acid literal scheduling comparison FAIL", "Original 8192 maturity/rest",
                    "Original AMD and botanical forest/rest/cut cost", "Owned/legacy throughput", "12 CCD predicates",
                    "Separate historical full-law diagnostic-spill TSan timeout"])
    require(not output.exists(), "preserve previous independent readbacks")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--previous-workspace", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = recover(args.previous_workspace.resolve(), args.output.resolve())
    print(json.dumps({"status": result["status"], "archives": len(result["archives"]),
                      "native_families": result["native_families_verified"], "acid_original_literal_result": "FAIL"}))
