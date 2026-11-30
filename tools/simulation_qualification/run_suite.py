#!/usr/bin/env python3
"""Run the complete focused suite and preserve every failure and original log."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess

BASE = ["test_wave_flow", "test_wave_spill", "test_wave_body_boundary",
        "test_persistent_area_continuation", "test_persistent_area_residency_lifetime",
        "test_stage3b_sparse_activity_deadline"]

def commands(directory):
    rows = [(name, [str(directory / name)]) for name in BASE]
    for workers in (1, 4, 12):
        rows.append((f"empty-{workers}", [str(directory / "test_wave_empty_derived"), str(workers)]))
        rows.append((f"limits-{workers}", [str(directory / "test_wave_mask_extremes"), "120", str(workers)]))
        for mode in ("dense", "sparse", "small", "none"):
            rows.append((f"epoch-{mode}-{workers}", [str(directory / "test_epoch_wrap"), "800", str(workers), mode]))
    return rows

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--out", type=Path, required=True)
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    records=[]
    for label, command in commands(args.directory.resolve()):
        log=args.out / (label + ".log")
        row={"label":label,"command":command,"returncode":None,"error":None}
        try:
            with log.open("w",encoding="utf-8") as stream:
                result=subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,timeout=600)
            row["returncode"]=result.returncode
        except (OSError,subprocess.TimeoutExpired) as error:
            row["error"]=str(error)
        row["passed"]=row["returncode"]==0 and row["error"] is None
        row["log_sha256"]=hashlib.sha256(log.read_bytes()).hexdigest() if log.exists() else None
        records.append(row)
        (args.out / "summary.json").write_text(json.dumps({"complete":False,"results":records},indent=2)+'\n')
        print(json.dumps(row),flush=True)
    passed=all(row["passed"] for row in records)
    (args.out / "summary.json").write_text(json.dumps({"complete":True,"passed":passed,"results":records},indent=2)+'\n')
    return int(not passed)

if __name__ == '__main__':
    raise SystemExit(main())
