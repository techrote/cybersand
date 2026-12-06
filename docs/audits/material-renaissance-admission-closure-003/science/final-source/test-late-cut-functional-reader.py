#!/usr/bin/env python3
"""Six negative controls on private copies; no native simulation is launched."""
import argparse
import gzip
import json
from pathlib import Path
import runpy
import shutil
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--completed-process", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists(): raise ValueError("choose a new control output")
    reader = runpy.run_path(str(Path(__file__).with_name("review-late-cut-functional.py")))
    checks = []
    with tempfile.TemporaryDirectory(prefix="late-cut-reader-controls-") as temporary:
        for kind in ("missing-post-cut-row", "false-positive-occupancy", "missing-material-transition", "duplicate-endpoint", "foreign-erased-coordinate", "missing-checkpoint"):
            destination = Path(temporary) / kind
            shutil.copytree(args.completed_process, destination)
            if kind == "missing-checkpoint":
                path = destination / "snapshot-inventory.json"
                inventory = json.loads(path.read_text());inventory.pop("tick-32767.cells")
                path.write_text(json.dumps(inventory));action = reader["verify_seal"]
            else:
                name = {"missing-post-cut-row": "occupancy.csv", "false-positive-occupancy": "occupancy.csv", "missing-material-transition": "site-transitions.jsonl", "duplicate-endpoint": "site-final.csv", "foreign-erased-coordinate": "erased-sites.csv"}[kind]
                packed = destination / (name + ".gz")
                lines = gzip.decompress(packed.read_bytes()).decode().splitlines()
                if kind == "missing-post-cut-row": lines.pop()
                elif kind == "false-positive-occupancy":
                    row = lines[1].split(",");row[2] = str(int(row[2]) + 1);lines[1] = ",".join(row)
                elif kind == "missing-material-transition": lines.pop(0)
                elif kind == "duplicate-endpoint": lines[-1] = lines[1]
                elif kind == "foreign-erased-coordinate":
                    row = lines[1].split(",");row[0] = "0";lines[1] = ",".join(row)
                data = ("\n".join(lines) + "\n").encode();packed.write_bytes(gzip.compress(data, compresslevel=6, mtime=0))
                # Re-seal deliberately false content: these are scientific
                # refusal controls, beyond a stale raw hash check.
                path = destination / "raw-inventory.json";inventory = json.loads(path.read_text())
                item = next(r for r in inventory if r["path"] == name)
                item.update(bytes=len(data), sha256=reader["sha"](data), retained_sha256=reader["sha"](packed.read_bytes()))
                path.write_text(json.dumps(inventory));reader["verify_seal"](destination)
                action = reader["review_sites"]
            try:
                action(destination)
            except ValueError as error:
                checks.append({"control": kind, "refused": True, "reason": str(error)})
            else:
                raise AssertionError("false scientific evidence accepted: " + kind)
            shutil.rmtree(destination)
    result = {"schema": "cybersand.material-closure-003.late-cut-reader-negative-controls.v1", "status": "passed", "native_processes_launched": 0, "original_raw_evidence_modified": False, "controls": checks}
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "negative_controls": len(checks)}))


if __name__ == "__main__":
    main()
