#!/usr/bin/env python3
"""Early parser and bare Rapier witnesses; not source-matched native qualification."""
from __future__ import annotations
import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    args = parser.parse_args()
    evidence = ROOT / "evidence" / "development"
    evidence.mkdir(parents=True, exist_ok=True)
    cases = [
        ("import", ["--headless", "--path", "godot", "--editor", "--quit"], "", 180),
        ("workshop-parser", ["--headless", "--path", "godot", "--script", "res://scripts/pixeltanks/pixeltanks_workshop.gd", "--check-only"], "", 120),
        ("workshop-test-parser", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/test_workshop.gd", "--check-only"], "", 120),
        ("presentation-parser", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/test_presentation.gd", "--check-only"], "", 120),
        ("workers-parser", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/test_workers.gd", "--check-only"], "", 120),
        ("longrun-parser", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/test_longrun.gd", "--check-only"], "", 120),
        ("tracks", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/test_tracks.gd"], "PIXELTANKS_TRACK_REPORT", 900),
        ("equipment", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/equipment_mechanics.gd"], "PIXELTANKS_EQUIPMENT_RESULT", 900),
        ("equipment-loaded", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/equipment_loaded.gd"], "PIXELTANKS_EQUIPMENT_LOADED_RESULT", 900),
        ("equipment-recovery", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/equipment_recovery.gd"], "PIXELTANKS_EQUIPMENT_RECOVERY_RESULT", 900),
        ("equipment-outriggers", ["--headless", "--path", "godot", "--script", "res://tests/pixeltanks/equipment_outriggers.gd"], "PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT", 900),
    ]
    report = {"qualification": "parser and bare Rapier only", "source": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(), "cases": []}
    for name, command, marker, timeout in cases:
        start = time.monotonic()
        try:
            proc = subprocess.run([args.godot, *command], cwd=ROOT, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
            output, returncode = proc.stdout, proc.returncode
        except subprocess.TimeoutExpired as error:
            output = (error.stdout or b"").decode(errors="replace") if isinstance(error.stdout, bytes) else (error.stdout or "")
            output += "\nWATCHDOG EXPIRED\n"
            returncode = -1
        (evidence / (name + ".log")).write_text(output, encoding="utf-8")
        passed = returncode == 0 and "SCRIPT ERROR:" not in output and "Parse Error:" not in output and (not marker or marker in output)
        report["cases"].append({"name": name, "pass": passed, "exit": returncode, "seconds": round(time.monotonic() - start, 3)})
        print(json.dumps(report["cases"][-1]), flush=True)
        print(output[-18000:], flush=True)
        if marker:
            for line in output.splitlines():
                if line.startswith(marker + " "):
                    try:
                        data = json.loads(line[len(marker) + 1:])
                        if name == "equipment-outriggers":
                            print("PIXELTANKS_OUTRIGGER_DETAIL " + json.dumps(data), flush=True)
                        print("PIXELTANKS_DEVELOPMENT_SUMMARY " + json.dumps({
                            "name": name, "checks": data.get("checks"),
                            "failures": data.get("failures"), "semantic_ticks": data.get("semantic_ticks"),
                            "wall_ms": data.get("wall_ms"), "source": report["source"]}), flush=True)
                    except (ValueError, TypeError):
                        pass
    report["pass"] = all(case["pass"] for case in report["cases"])
    (evidence / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if report["pass"] else 1

if __name__ == "__main__":
    sys.exit(main())
