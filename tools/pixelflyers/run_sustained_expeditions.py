#!/usr/bin/env python3
"""Run all six distinct real-owner sustained routes and retain every outcome."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import time

from compare_coupled_mixed import hash_file, snapshot
from gate_records import reject_errors

ROUTES = ("alpine_soaring", "canyon_descent", "thermal_archipelago", "storm_corridor",
          "industrial_airlift", "mountain_wave")
CASES = ("boundary_witness",) + ROUTES
PREFIX = "PIXELFLYERS_SUSTAINED_RESULT "

def main(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    engine = args.godot.resolve()
    project = args.project.resolve()
    native = "cybersand_native.windows.x86_64.dll" if os.name == "nt" else "libcybersand_native.linux.x86_64.so"
    runtime = hash_file(project/"addons/cybersand_native/bin"/native)
    source = os.environ["CYBERSAND_SOURCE_REVISION"]
    report = {"source_commit": source, "native_sha256": runtime, "engine_sha256": hash_file(engine),
              "suite_sha256": hash_file(project/"tests/pixelflyers/test_sustained_expedition.gd"),
              "resources_intake": snapshot(output), "cases": []}
    # Fresh extracted Windows packages have no local global-class cache. The
    # historical 9d65055 campaign spent seven 420 s deadlines on the same Main
    # dependency parse failure. Import once and retain a startup refusal before
    # dispatching any physical route; a failed startup is not a flight outcome.
    import_log = output / "import.log"
    import_started = time.monotonic()
    imported = {"passed": False, "scope": "Exact extracted application import; no flight steps"}
    try:
        with import_log.open("w", encoding="utf-8") as stream:
            process = subprocess.run([str(engine), "--headless", "--path", str(project),
                                      "--editor", "--quit"], stdout=stream,
                                     stderr=subprocess.STDOUT, timeout=120)
        imported["exit_code"] = process.returncode
        reject_errors(import_log.read_text(encoding="utf-8", errors="replace"))
        if process.returncode != 0:
            raise ValueError("Application import exited unsuccessfully")
        imported["passed"] = True
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        imported["reason"] = str(error)
    imported["wall_seconds"] = time.monotonic() - import_started
    if import_log.is_file(): imported["log_sha256"] = hash_file(import_log)
    report["application_import"] = imported
    if not imported["passed"]:
        report["cases"] = [{"route": route, "status": "NOT_RUN",
                            "reason": "Application startup/import failed; see retained import.log"}
                           for route in CASES]
        report["passed"] = False
        (output/"sustained.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
        print(json.dumps(report), flush=True)
        return 1
    for route in CASES:
        path = output/(route+".json")
        log = output/(route+".log")
        env = os.environ | {"PIXELFLYERS_SUSTAINED_EVIDENCE": str(path),
                            "PIXELFLYERS_WORKBENCH_EVIDENCE": str(output/(route+"-partial.json"))}
        row = {"route": route, "status": "FAIL", "resources_before": snapshot(output)}
        start = time.monotonic()
        try:
            with log.open("w", encoding="utf-8") as stream:
                process = subprocess.run([str(engine), "--headless", "--path", str(project), "--script",
                    "res://tests/pixelflyers/test_sustained_expedition.gd", "--", "--pixelflyers",
                    "--pixelflyers-route="+route] + (["--pixelflyers-stock-route"] if args.stock else []),
                    stdout=stream, stderr=subprocess.STDOUT, env=env, timeout=420)
            row["exit_code"] = process.returncode
            text = log.read_text(encoding="utf-8", errors="replace")
            records = [json.loads(line[len(PREFIX):]) for line in text.splitlines() if line.startswith(PREFIX)]
            receipt = json.loads(path.read_text(encoding="utf-8"))
            if records != [receipt] or receipt["route"] != route or receipt["source_commit"] != source \
                    or receipt["native_sha256"] != runtime or receipt["native_sha256_start"] != runtime:
                raise ValueError("Source or receipt mismatch")
            row["receipt_sha256"] = hash_file(path)
            if receipt["status"] in ("PASS", "INCONCLUSIVE"):
                reject_errors(text)
                if receipt["failures"] or receipt["checks"] <= 0 or process.returncode != (0 if receipt["status"] == "PASS" else 2):
                    raise ValueError("Completion status mismatch")
                row["status"] = receipt["status"]
            else:
                row["reason"] = "Actual owner or continuity failure; retained original receipt"
            row["result"] = receipt["result"]
        except (ValueError, KeyError, OSError, subprocess.TimeoutExpired) as error:
            row["reason"] = str(error)
        row["wall_seconds"] = time.monotonic()-start
        if log.is_file(): row["log_sha256"] = hash_file(log)
        row["resources_after"] = snapshot(output)
        report["cases"].append(row)
        (output/"sustained.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
        print(json.dumps({k:v for k,v in row.items() if k!="result"}))
    report["passed"] = len(report["cases"]) == len(CASES) and all(row["status"]=="PASS" for row in report["cases"])
    report["resources_final"] = snapshot(output)
    (output/"sustained.json").write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
    return 0 if report["passed"] else 1

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ("godot", "project", "output"):
        parser.add_argument("--"+key, type=Path, required=True)
    parser.add_argument("--stock", action="store_true", help="Retain the original full-W/neutral-glide input sequence; original and strengthened predicates still apply")
    raise SystemExit(main(parser.parse_args()))
