#!/usr/bin/env python3
"""Bounded readback of an original failed native-wake artifact; never relabels it."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("log",type=Path)
args = parser.parse_args()
marker = "M5_RENAISSANCE_NATIVE_WAKE "
reports = [json.loads(line.split(marker,1)[1]) for line in args.log.read_text(encoding="utf-8").splitlines() if marker in line]
if len(reports) != 1:
    raise SystemExit("Expected one original native-wake report")
report = reports[0]
rows = report.get("records",[])
if len(rows) != 1:
    raise SystemExit("Missing original native-wake record")
result = []
for refusal in rows[0]["refusals"]:
    before,after = refusal["before"],refusal["after"]
    changed = [key for key in ("tick","physics_step","world_hash","material_counts","material_readback")
               if before[key] != after[key]]
    differences = {str(material):[left,right] for material,(left,right) in
                   enumerate(zip(before["material_counts"],after["material_counts"])) if left != right}
    result.append({"case_id":refusal["case_id"],"expected_refusal_observed":refusal["receipt"],
                   "changed_keys":changed,"before_tick":before["tick"],"after_tick":after["tick"],
                   "before_mechanical_step":before["physics_step"],"after_mechanical_step":after["physics_step"],
                   "before_physical_hash":before["world_hash"],"after_physical_hash":after["world_hash"],
                   "material_count_changes":differences,
                   "complete_native_coherent_inventory_unchanged":before["material_readback"] == after["material_readback"],
                   "earlier_motion_unchanged":before["status"].get("motion",[]) == after["status"].get("motion",[])})
print("M5_NATIVE_WAKE_FAILURE_READBACK "+json.dumps({"readback_only":True,"original_engine_ok":report.get("ok"),
      "original_checks":report.get("checks"),"original_failures":report.get("failures"),"refusals":result},sort_keys=True))
