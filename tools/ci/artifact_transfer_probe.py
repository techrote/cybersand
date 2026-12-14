#!/usr/bin/env python3
"""Measure serial/parallel acquisition of the same immutable provider artifacts.

This measures transport and verified extraction, not application qualification.
No downloaded test result is admitted as a current-source result by this tool.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import time

from download_godot_custody import download_artifacts
from performance_history import GitHub, strict_json
from run_godot_regressions import execution_telemetry, write_json

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    destination = args.output.resolve()
    if destination.exists():
        raise ValueError("Preserve the previous transfer experiment")
    destination.mkdir(parents=True)
    raw = (ROOT / "tools/ci/artifact_transfer_probe_inputs.json").read_bytes()
    selection = strict_json(raw)
    report = {"schema": "cybersand-artifact-transfer-probe-v1", "status": "failed",
              "full_regression_qualification": False,
              "source": execution_telemetry.source_identity(ROOT),
              "selection_sha256": hashlib.sha256(raw).hexdigest(), "selection": selection,
              "order": [1, 4, 4, 1], "rounds": [], "errors": []}
    write_json(destination / "transfer-probe.json", report)
    try:
        if report["source"]["tracked_delta_sha256"] is not None:
            raise ValueError("Transfer benchmark source must be committed and clean")
        if os.environ.get("GITHUB_ACTIONS") == "true" and report["source"]["commit"] != os.environ.get("GITHUB_SHA"):
            raise ValueError("Transfer benchmark checkout differs from the hosted tested SHA")
        if raw != subprocess.check_output(["git", "show", "HEAD:tools/ci/artifact_transfer_probe_inputs.json"],
                                          cwd=ROOT, timeout=30):
            raise ValueError("Transfer selection differs from the committed experiment")
        reference = None
        # ABBA order reduces a simple first-download warmup bias. Every round
        # independently checks the live provider metadata and exact archive hash.
        # One absolute 20-minute collection budget covers all four rounds.
        client = GitHub(os.environ["GITHUB_TOKEN"], timeout=1200)
        for index, workers in enumerate(report["order"]):
            stage = destination / ("round-" + str(index))
            started = time.monotonic()
            receipts = download_artifacts(client.fork(), selection["repository"], selection["artifacts"],
                stage, run_id=selection["run_id"], separate_directories=True, workers=workers)
            elapsed = time.monotonic() - started
            if reference is not None and receipts != reference:
                raise ValueError("Matched transfer rounds received different immutable payloads")
            reference = receipts
            if index == 0:
                row = next(row for row in selection["artifacts"]
                           if row["artifact_id"] == selection["plan_artifact_id"])
                plan = stage / row["name"] / "execution-plan.json"
                # This plan remains historical evidence, with its original actual
                # PR merge checkout distinct from the API head recorded above.
                data = strict_json(plan.read_bytes())
                if any(data[platform]["source"]["commit"] != selection["tested_plan_source"]
                       for platform in ("linux", "windows")):
                    raise ValueError("Reference plan does not belong to its actual tested source")
                shutil.copyfile(plan, destination / "reference-plan.json")
            expanded = sum(path.stat().st_size for path in stage.rglob("*") if path.is_file())
            report["rounds"].append({"workers": workers, "elapsed_seconds": round(elapsed, 6),
                "archive_bytes": sum(row["bytes"] for row in receipts),
                "expanded_bytes": expanded, "receipts": receipts})
            write_json(destination / "transfer-probe.json", report)
            shutil.rmtree(stage)
        serial = statistics.mean(row["elapsed_seconds"] for row in report["rounds"] if row["workers"] == 1)
        parallel = statistics.mean(row["elapsed_seconds"] for row in report["rounds"] if row["workers"] == 4)
        report.update(status="passed", serial_mean_seconds=serial, parallel_mean_seconds=parallel,
                      serial_over_parallel_ratio=serial / parallel,
                      total_archive_bytes=sum(row["archive_bytes"] for row in report["rounds"]),
                      limitation="Four matched transport observations; not a full coverage campaign or guarantee under different network conditions")
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    write_json(destination / "transfer-probe.json", report)
    print(json.dumps({key: report.get(key) for key in ("status", "serial_mean_seconds",
                     "parallel_mean_seconds", "serial_over_parallel_ratio", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
