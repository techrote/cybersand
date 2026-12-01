#!/usr/bin/env python3
"""Run fresh equal-work native/Node campaigns in recorded ABBA/BAAB order.

Every case uses the established strict runner and retains its original files.
This coordinator changes experiment order, never the executable or its work.
Failed cases remain represented and prevent a successful aggregate comparison.
"""
from __future__ import annotations

import argparse
import copy
import json
import os
from pathlib import Path
import subprocess
import sys
import time

from build_performance_native import stop_process
from compare_performance_native import compare
from run_performance_native import (CORPUS, ROOT, RUNTIME_PROFILES, digest, host,
                                    parse_json, parity_key, source_identity,
                                    validate_row)

DEFAULT_FIXTURES = "near-empty512,dense2048,wave512,current-mixed1024"
ARMS = {"A": "control", "B": "candidate"}


def schedule(fixtures: list[dict], workers: list[int], blocks: int) -> list[dict]:
    cases = []
    for fixture in fixtures:
        for worker in workers:
            for block in range(blocks):
                for position, arm in enumerate("ABBA" if block % 2 == 0 else "BAAB", 1):
                    sequence = len(cases) + 1
                    cases.append({"id": f"case-{sequence:04d}-{fixture['id']}-w{worker}-b{block + 1}-{position}-{arm}",
                                  "sequence": sequence, "arm": arm, "fixture": fixture["id"],
                                  "workers": worker, "warmup": fixture["warmup"],
                                  "ticks": fixture["ticks"], "block": block + 1,
                                  "position": position})
    return cases


def validate_case(campaign: dict | None, case: dict, arm: dict, source: dict,
                  corpus_sha256: str, runtime: str, fixtures: dict) -> list[str]:
    if not isinstance(campaign, dict):
        return ["original child campaign is absent or malformed"]
    errors = []
    if campaign.get("schema") != "cybersand-web-performance-campaign-v1" or campaign.get("status") != "complete":
        errors.append("original child campaign did not complete successfully")
    child_source = campaign.get("source")
    if (campaign.get("source_unchanged") is not True or not isinstance(child_source, dict)
            or child_source.get("inputs_sha256") != source["inputs_sha256"]):
        errors.append("child source identity differs or changed during execution")
    if campaign.get("corpus_sha256") != corpus_sha256 or campaign.get("runtime") != runtime:
        errors.append("child corpus or runtime differs")
    if (campaign.get("build_receipt_sha256") != arm["build_receipt_sha256"]
            or campaign.get("build_receipt") != arm["build_receipt"]
            or campaign.get("binaries") != arm["binaries"]):
        errors.append("child build/source/executable join differs from the selected arm")
    if campaign.get("parity_failures"):
        errors.append("child reported terminal parity failures")
    rows = campaign.get("rows")
    if not isinstance(rows, list):
        return errors + ["child rows are not an array"]
    if len(rows) != 1:
        errors.append("one scheduled case must retain exactly one original row")
    for row in rows:
        if not isinstance(row, dict):
            errors.append("child row is not an object")
            continue
        if row.get("ok") is not True or row.get("errors") or row.get("exit_code") != 0:
            errors.append("child row failed")
        expected = {"fixture": case["fixture"], "requested_workers": case["workers"],
                    "warmup": case["warmup"], "ticks": case["ticks"], "repeat": 1}
        if any(type(row.get(key)) is not type(value) or row[key] != value for key, value in expected.items()):
            errors.append("child row differs from the scheduled fixture/worker/horizon")
        errors.extend(validate_row(row.get("native"), fixtures[case["fixture"]],
                                   case["workers"], case["warmup"], case["ticks"],
                                   arm["build_receipt"]))
    return errors


def aggregate_arm(name: str, arm: dict, cases: list[dict], source: dict,
                  corpus_sha256: str, runtime: str, unchanged: bool) -> dict:
    result = {"schema": "cybersand-web-performance-campaign-v1", "status": "complete",
              "label": "interleaved-" + ARMS[name], "runtime": runtime,
              "scope": "Recorded interleaved fresh-process cases; all original campaigns remain retained.",
              "source": source, "corpus_sha256": corpus_sha256,
              "build_receipt": arm["build_receipt"],
              "build_receipt_sha256": arm["build_receipt_sha256"],
              "binaries": arm["binaries"], "rows": [], "parity_failures": [],
              "source_unchanged": unchanged, "case_failures": [], "original_campaigns": []}
    expected_hashes, repeats = {}, {}
    for item in cases:
        if item["arm"] != name:
            continue
        result["original_campaigns"].append({key: item.get(key) for key in
            ("id", "sequence", "block", "position", "campaign_path", "campaign_sha256", "errors")})
        if item.get("errors"):
            result["case_failures"].append(item["id"])
        campaign = item.get("campaign")
        originals = campaign.get("rows", []) if isinstance(campaign, dict) else []
        if not isinstance(originals, list) or not originals:
            # No failed attempt disappears simply because it emitted no JSON.
            originals = [{"id": "missing", "fixture": item["fixture"],
                          "requested_workers": item["workers"], "warmup": item["warmup"],
                          "ticks": item["ticks"], "ok": False,
                          "errors": ["scheduled case emitted no usable original row"], "native": None}]
        for number, original in enumerate(originals):
            if not isinstance(original, dict):
                original = {"ok": False, "errors": ["original row is not an object"],
                            "original_value": original, "native": None}
            row = copy.deepcopy(original)
            row["origin"] = {"case_id": item["id"], "campaign_path": item.get("campaign_path"),
                             "campaign_sha256": item.get("campaign_sha256"),
                             "row_id": original.get("id"), "row_index": number}
            row["id"] = item["id"] + "/" + str(original.get("id", number))
            key = (row.get("fixture"), row.get("requested_workers"), row.get("warmup"), row.get("ticks"))
            repeats[key] = repeats.get(key, 0) + 1
            row["repeat"] = repeats[key]
            if item.get("errors"):
                row["ok"] = False
                row["errors"] = list(row.get("errors") or []) + list(item["errors"])
            if row.get("ok") is True and isinstance(row.get("native"), dict):
                semantic_key = (row.get("fixture"), row.get("warmup"), row.get("ticks"))
                hashes = parity_key(row["native"])
                if semantic_key in expected_hashes and expected_hashes[semantic_key] != hashes:
                    result["parity_failures"].append(row["id"])
                    row["ok"] = False
                    row["errors"] = list(row.get("errors") or []) + ["cross-worker/repetition terminal hashes differ"]
                expected_hashes.setdefault(semantic_key, hashes)
            if row.get("ok") is not True:
                result["status"] = "failed"
            result["rows"].append(row)
    if not result["rows"] or result["case_failures"] or result["parity_failures"] or not unchanged:
        result["status"] = "failed"
    return result


def load_arm(executable: Path, source: dict, runtime: str, workers: list[int]) -> dict:
    path = Path(str(executable) + ".build.json")
    receipt = parse_json(path.read_bytes())
    if not isinstance(receipt, dict) or not isinstance(receipt.get("source"), dict):
        raise ValueError("selected arm build receipt must contain a source object")
    if (receipt.get("schema") != "cybersand-web-performance-build-v1"
            or receipt.get("status") != "complete" or receipt.get("source_unchanged") is not True
            or receipt.get("source", {}).get("inputs_sha256") != source["inputs_sha256"]):
        raise ValueError("selected arm lacks a successful current-source build receipt")
    profile = receipt.get("profile")
    if profile not in RUNTIME_PROFILES or type(receipt.get("instrumented")) is not bool:
        raise ValueError("selected arm lacks explicit runtime/instrumentation identity")
    if (runtime == "native") != (profile == "native") or (profile == "compat" and workers != [1]):
        raise ValueError("requested runtime/workers do not match the selected build profile")
    binaries = {executable.name: digest(executable)}
    if runtime == "node-wasm":
        for companion in sorted(executable.parent.glob(executable.stem + ".*")):
            if companion.suffix in {".wasm", ".js", ".mjs"}:
                binaries[companion.name] = digest(companion)
    if receipt.get("binaries") != binaries:
        raise ValueError("selected executable/companion bytes differ from their build receipt")
    return {"executable": str(executable), "build_receipt_path": str(path),
            "build_receipt_sha256": digest(path), "build_receipt": receipt, "binaries": binaries}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--runtime", choices=("native", "node-wasm"), default="native")
    parser.add_argument("--node", default="node")
    parser.add_argument("--fixtures", default=DEFAULT_FIXTURES)
    parser.add_argument("--workers", default="1,4")
    parser.add_argument("--blocks", type=int, default=2)
    parser.add_argument("--row-timeout", type=int, default=300)
    args = parser.parse_args()
    if not 1 <= args.blocks <= 4 or not 1 <= args.row_timeout <= 1200:
        parser.error("blocks must be 1..4 and row-timeout 1..1200 seconds")
    try:
        workers = [int(value) for value in args.workers.split(",")]
    except ValueError:
        parser.error("workers must be comma-separated integers")
    if not workers or len(set(workers)) != len(workers) or any(worker < 1 or worker > 8 for worker in workers):
        parser.error("unique worker requests must be 1..8")
    fixtures = {row["id"]: row for row in parse_json(CORPUS.read_bytes())["fixtures"]}
    selected = args.fixtures.split(",")
    if not selected or len(set(selected)) != len(selected) or any(name not in fixtures for name in selected):
        parser.error("unknown or duplicate fixture")
    output = args.output.resolve()
    if output.exists():
        parser.error("use a fresh output directory; original evidence is never overwritten")
    output.mkdir(parents=True)
    source, corpus_sha = source_identity(), digest(CORPUS)
    plan = schedule([fixtures[name] for name in selected], workers, args.blocks)
    report = {"schema": "cybersand-interleaved-performance-lab-v1", "status": "running",
              "source": source, "corpus_sha256": corpus_sha, "runtime": args.runtime,
              "coordinator_sha256": digest(Path(__file__).resolve()),
              "planned_cases": plan, "cases": [], "arms": {}, "errors": [],
              "orders": ["ABBA" if index % 2 == 0 else "BAAB" for index in range(args.blocks)],
              "host_start": host(), "scope": "Source-bound native or Node core experiments. No browser/Godot/Rapier or owner-hardware claim. Interleaving balances order; hosted timing remains descriptive."}
    report_path = output / "interleaved.json"
    def save() -> None:
        # Original child campaigns remain in cases/. Avoid duplicating their
        # complete payloads in the coordinator journal on every progress write.
        saved = dict(report)
        saved["cases"] = [{key: value for key, value in item.items() if key != "campaign"}
                          for item in report["cases"]]
        report_path.write_text(json.dumps(saved, indent=2, allow_nan=False) + "\n")
    save()
    try:
        arms = {"A": load_arm(args.control.resolve(), source, args.runtime, workers),
                "B": load_arm(args.candidate.resolve(), source, args.runtime, workers)}
        if (arms["A"]["build_receipt"]["profile"] != arms["B"]["build_receipt"]["profile"]
                or arms["A"]["build_receipt"]["instrumented"] != arms["B"]["build_receipt"]["instrumented"]):
            raise ValueError("interleaved arms must use the same runtime profile and instrumentation mode")
        report["arms"] = arms
        save()
        for planned in plan:
            item = {**planned, "errors": [], "host_before": host()}
            report["cases"].append(item)
            case_output = output / "cases" / item["id"]
            arm = arms[item["arm"]]
            command = [sys.executable, str(ROOT / "tools/web/run_performance_native.py"),
                       "--executable", arm["executable"], "--build-receipt", arm["build_receipt_path"],
                       "--runtime", args.runtime, "--node", args.node, "--output", str(case_output),
                       "--fixtures", item["fixture"], "--workers", str(item["workers"]),
                       "--repeats", "1", "--row-timeout", str(args.row_timeout),
                       "--label", item["id"]]
            item["command"] = command
            log_root = output / "coordinator-logs"
            log_root.mkdir(exist_ok=True)
            stdout, stderr = log_root / (item["id"] + ".stdout.txt"), log_root / (item["id"] + ".stderr.txt")
            item["stdout_path"], item["stderr_path"] = str(stdout.relative_to(output)), str(stderr.relative_to(output))
            save()
            started = time.monotonic()
            try:
                with stdout.open("xb") as out, stderr.open("xb") as err:
                    process = subprocess.Popen(command, cwd=ROOT, stdout=out, stderr=err,
                                               start_new_session=os.name == "posix")
                    try:
                        item["exit_code"] = process.wait(timeout=args.row_timeout + 90)
                    except subprocess.TimeoutExpired:
                        stop_process(process)
                        item["exit_code"] = process.returncode
                        item["errors"].append("strict child runner exceeded its bounded deadline")
                if item.get("exit_code") != 0:
                    item["errors"].append("strict child runner failed")
                original = case_output / "campaign.json"
                if original.is_file():
                    item["campaign_path"] = str(original.relative_to(output))
                    item["campaign_sha256"] = digest(original)
                    item["campaign"] = parse_json(original.read_bytes())
                item["errors"].extend(validate_case(item.get("campaign"), item, arm, source,
                                                     corpus_sha, args.runtime, fixtures))
            except (OSError, ValueError, TypeError, subprocess.SubprocessError) as error:
                item["errors"].append(type(error).__name__ + ": " + str(error))
            item["elapsed_ms"] = (time.monotonic() - started) * 1000
            item["host_after"] = host()
            for path in (stdout, stderr):
                if path.is_file(): item[path.suffixes[-2][1:] + "_sha256"] = digest(path)
            item["ok"] = not item["errors"]
            save()
            print(item["id"] + (" PASS" if item["ok"] else " FAIL " + "; ".join(item["errors"])), flush=True)
        report["source_after"] = source_identity()
        unchanged = report["source_after"]["inputs_sha256"] == source["inputs_sha256"]
        report["source_unchanged"] = unchanged
        aggregates = {}
        for name, arm in arms.items():
            value = aggregate_arm(name, arm, report["cases"], source, corpus_sha, args.runtime, unchanged)
            path = output / (ARMS[name] + "-aggregate") / "campaign.json"
            path.parent.mkdir()
            path.write_text(json.dumps(value, indent=2, allow_nan=False) + "\n")
            aggregates[name] = value
        compared = compare(aggregates["A"], aggregates["B"])
        compared["receipt_inputs"] = {str(path.relative_to(output)): digest(path)
            for path in (output / "control-aggregate/campaign.json", output / "candidate-aggregate/campaign.json")}
        (output / "comparison.json").write_text(json.dumps(compared, indent=2, allow_nan=False) + "\n")
        report["comparison"] = {"path": "comparison.json", "sha256": digest(output / "comparison.json"),
                                "ok": compared["ok"], "errors": compared["errors"]}
        report["errors"].extend(compared["errors"])
        if any(item["errors"] for item in report["cases"]):
            report["errors"].append("one or more original scheduled cases failed")
        if len(report["cases"]) != len(plan): report["errors"].append("scheduled cases are incomplete")
        if not unchanged: report["errors"].append("source inputs changed during the experiment")
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        if "comparison" not in report:
            report["errors"].append("experiment did not reach a complete aggregate comparison")
        report["host_end"] = host()
        report["status"] = "failed" if report["errors"] else "complete"
        save()
    print(json.dumps({"status": report["status"], "cases": len(report["cases"]),
                      "planned_cases": len(plan), "report": str(report_path), "errors": report["errors"]}), flush=True)
    return int(report["status"] != "complete")


if __name__ == "__main__":
    raise SystemExit(main())
