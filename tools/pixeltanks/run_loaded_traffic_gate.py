#!/usr/bin/env python3
"""Execute the recovered original vehicle gates without changing their predicates."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

PROFILES = {
    "legacy": (0, 0, 0, 0, 0),
    "shear": (1, 0, 0, 0, 0),
    "berm": (0, 0, 1, 0, 0),
    "pressure_berm": (0, 1, 1, 0, 0),
    "bearing": (0, 1, 1, 0, 1),
    "bearing_berm": (0, 0, 1, 0, 1),
    "bearing_all": (1, 1, 1, 1, 1),
}
CASES = ("packed_earth", "dry_sand", "wet_sand", "loaded_grade")
FLAGS = ("CONSOLIDATED", "PRESSURE", "BERMS", "DISTRIBUTED", "BEARING")
PRIMARY = "bearing_all"

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--godot", required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--source", required=True)
    args = p.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    rows = []
    errors = []
    for profile, flags in PROFILES.items():
        for case in CASES:
            env = os.environ.copy()
            env.update({"GODOT_SILENCE_ROOT_WARNING": "1",
                        "MECHANOGENESIS_SOURCE_SHA": args.source,
                        "CYBERSAND_TRAFFIC_CASE": case,
                        "CYBERSAND_TRAFFIC_PROFILE": profile})
            env.update({"CYBERSAND_TRAFFIC_" + key: str(v)
                        for key, v in zip(FLAGS, flags)})
            path = args.output / (profile + "-" + case + ".log")
            try:
                with path.open("w", encoding="utf-8") as out:
                    proc = subprocess.run(
                        [args.godot, "--headless", "--path", "godot", "--script",
                         "res://tests/pixeltanks/test_loaded_traffic_bearing.gd"],
                        stdout=out, stderr=subprocess.STDOUT, env=env, timeout=240)
                lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
                receipts = [json.loads(line[len("LOADED_TRAFFIC "):])
                            for line in lines if line.startswith("LOADED_TRAFFIC {")]
                if proc.returncode != 0 or len(receipts) != 1 or any(
                    line.startswith(("SCRIPT ERROR:", "ERROR:")) for line in lines):
                    raise ValueError("process or receipt failure")
                receipt = receipts[0]
                if (receipt["source"] != args.source or receipt["profile"] != profile
                        or receipt["failures"] or len(receipt["cases"]) != 1):
                    raise ValueError("invalid source, profile or harness receipt")
                row = receipt["cases"][0]
                if (row["case"] != case or row["profile"] != profile or not row["valid"]
                        or row["turns"] != (2580 if case == "loaded_grade" else 3600)
                        or row["initial_material"] != row["final_material"]
                        or row["water_integer"] != row["final_water_integer"]):
                    raise ValueError("invalid original population or conservation")
                # A successful process only proves the diagnostic completed.
                # Re-evaluate the immutable pass thresholds on the actual phases.
                passes = sum((phase["phase"].startswith("forward_") and phase["distance"] >= 40)
                             or (phase["phase"].startswith("reverse_") and phase["distance"] <= -40)
                             for phase in row["phases"])
                if passes != row["completed_40_cell_passes"]:
                    raise ValueError("signed pass predicate mismatch")
                final = row["phases"][-1]
                final_x = float(final["final"].lstrip("(").split(",")[0])
                crest = case == "loaded_grade" and final_x >= 480 and len(row["phases"]) == 2 and final["rise"] >= 28
                if crest != row["full_crest_reached"]:
                    raise ValueError("crest predicate mismatch")
                row["mobility_gate"] = bool(crest if case == "loaded_grade" else passes == 6)
                rows.append(row)
                print("ORIGINAL_TRAFFIC_GATE", profile, case, "PASS" if row["mobility_gate"] else "FAIL",
                      "passes", passes, "crest", crest, "redistributed", row["redistributed"], flush=True)
            except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired) as exc:
                errors.append({"profile": profile, "case": case, "error": str(exc)})
                print("ORIGINAL_TRAFFIC_ERROR", profile, case, str(exc), flush=True)
    selected = [r for r in rows if r["profile"] == PRIMARY]
    primary_pass = (len(selected) == len(CASES) and all(r["mobility_gate"] for r in selected)
                    and any(r["case"] == "packed_earth" and r["redistributed"] > 0 for r in selected))
    summary = {"source": args.source, "primary": PRIMARY, "primary_pass": primary_pass,
               "complete": len(rows) == len(PROFILES) * len(CASES), "errors": errors,
               "cases": rows, "owner_physically_qualified": False}
    (args.output / "original-traffic-summary.json").write_text(json.dumps(summary, indent=2) + "\n")
    print("ORIGINAL_TRAFFIC_SUMMARY", json.dumps({k:v for k,v in summary.items() if k != "cases"}), flush=True)
    return 0 if primary_pass and summary["complete"] and not errors else 1

if __name__ == "__main__":
    sys.exit(main())
