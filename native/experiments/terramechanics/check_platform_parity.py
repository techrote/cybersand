#!/usr/bin/env python3
"""Verify source custody and exact deterministic Linux/Windows terrain outputs."""
from pathlib import Path
import argparse
import hashlib
import json

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def load(directory, source):
    manifest = json.loads((directory / "source_manifest.json").read_text())
    if (manifest.get("status") != "pass" or manifest.get("git_head") != source
            or manifest.get("quick") or manifest.get("single_case")
            or manifest.get("tests_only") or manifest.get("sanitize")):
        raise ValueError("Wrong-source, incomplete or non-optimized platform campaign")
    if manifest.get("optimization") != "O2":
        raise ValueError("Platform timing campaign must use its declared optimized build")
    artifacts = json.loads((directory / "artifact_sha256.json").read_text())
    for name, record in artifacts.items():
        path = (directory / name).resolve()
        if not path.is_relative_to(directory.resolve()) or not path.is_file():
            raise ValueError("Missing or invalid evidence path: " + name)
        if path.stat().st_size != record["bytes"] or digest(path) != record["sha256"]:
            raise ValueError("Evidence bytes differ: " + name)
    for required in ("report.json", "source_manifest.json", "index.html", "full-scale.json"):
        if required not in artifacts:
            raise ValueError("Incomplete artifact inventory: " + required)
    report = json.loads((directory / "report.json").read_text())
    rows = report["specimens"]
    if len(rows) < 33 or len({r["name"] for r in rows}) != len(rows):
        raise ValueError("Incomplete or duplicate specimen roster")
    for row in rows:
        if not all(row[k] for k in ("deterministic_replay", "exact_checkpoint_continuation",
                                   "material_payload_temperature_conserved")):
            raise ValueError("Failed native invariant: " + row["name"])
        if row["lost_cells"] != 0 or row["removed_cells"] != row["deposited_cells"]:
            raise ValueError("Unbalanced matter ledger")
        for stage in ("before", "after"):
            if "specimens/" + row["name"] + "/" + stage + ".mat8" not in artifacts:
                raise ValueError("Raw authoritative grid missing from inventory")
    scale = json.loads((directory / "full-scale.json").read_text())
    if scale.get("schema") != "terramechanics-full-residency-v1" or scale.get("status") != "pass":
        raise ValueError("Full residency probe did not pass")
    for key in ("deterministic_equal", "work_equal", "material_grid_equal", "payload_equal",
                "accounting_equal", "chunks_unchanged"):
        if scale.get(key) is not True:
            raise ValueError("Failed full residency invariant: " + key)
    if scale["operation_count"] != 256 or scale["native_cellular_ticks"] != 0:
        raise ValueError("Unexpected full residency scope")
    if scale["full"]["logical_positions"] != 8388608 or scale["full"]["resident_positions"] < 8388608:
        raise ValueError("The intended world is not actually resident")
    return manifest, rows, scale

def deterministic(row):
    return {key: value for key, value in row.items()
            if not key.startswith("runtime_us_") and key != "history_bytes"}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--linux", type=Path, required=True)
    p.add_argument("--windows", type=Path, required=True)
    p.add_argument("--source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    result = {"schema":"terramechanics-platform-parity-v1","source":args.source,"status":"fail"}
    try:
        lm, lr, ls = load(args.linux, args.source)
        wm, wr, ws = load(args.windows, args.source)
        if lm["source_files"] != wm["source_files"] or lm["source_tree_sha256"] != wm["source_tree_sha256"]:
            raise ValueError("Linux and Windows did not compile the same complete source inventory")
        left = {r["name"]:deterministic(r) for r in lr}
        right = {r["name"]:deterministic(r) for r in wr}
        if left.keys() != right.keys():
            raise ValueError("Platform specimen rosters differ")
        differences = {name:[k for k in set(left[name]) | set(right[name])
                             if left[name].get(k) != right[name].get(k)]
                       for name in left if left[name] != right[name]}
        if differences:
            result["differences"] = differences
            raise ValueError("Deterministic platform outputs differ")
        for key in ("full", "control"):
            if ls[key]["deterministic"] != ws[key]["deterministic"]:
                raise ValueError("Full residency platform outputs differ: " + key)
        result.update(status="pass", specimen_count=len(left), full_residency_equal=True,
                      source_tree_sha256=lm["source_tree_sha256"],
                      linux_report_sha256=digest(args.linux/"report.json"),
                      windows_report_sha256=digest(args.windows/"report.json"),
                      note="Exact deterministic state/work/accounting comparison; timing and allocated-byte estimates are platform-specific.")
    except Exception as error:
        result["error"] = str(error)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps(result, indent=2, sort_keys=True))
    return int(result["status"] != "pass")

if __name__ == "__main__":
    raise SystemExit(main())
