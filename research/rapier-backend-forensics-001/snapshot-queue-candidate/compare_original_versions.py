#!/usr/bin/env python3
"""Compare uninterrupted original-world endpoints from the completed hosted matrix."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import struct


def read(path):
    return json.loads(path.read_text())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def readable_bodies(value):
    return [{"id":body["id"], "sleeping":body["sleeping"],
             "pose_velocity": [struct.unpack("<f",struct.pack("<I",bits))[0]
                               for bits in body["pose_velocity_bits"]]}
            for body in value["bodies"]]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifacts",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args = parser.parse_args()
    directories = {host:args.artifacts/host/"pending-state/raw" for host in ("linux","windows")}
    provenance = {host:read(args.artifacts/host/"provenance.json") for host in directories}
    assert provenance["linux"]["source_commit"] == provenance["windows"]["source_commit"]
    rows, differences = [], []
    for old_path in sorted(directories["linux"].glob("035-*.json")):
        old = read(old_path)
        if "final_original" not in old:
            continue
        new_path = old_path.with_name("036-"+old_path.name[4:])
        new = read(new_path)
        old_windows, new_windows = [directories["windows"]/p.name for p in (old_path,new_path)]
        matches_windows = old == read(old_windows) and new == read(new_windows)
        before_equal = old["before_edit"] == new["before_edit"]
        changed = [key for key in old["final_original"]
                   if old["final_original"][key] != new["final_original"][key]]
        rows.append([old["case"],old["capture_boundary"],before_equal,not changed,matches_windows,
                     changed,sha(old_path),sha(new_path),sha(old_windows),sha(new_windows)])
        if changed:
            differences.append({"case":old["case"],"capture_boundary":old["capture_boundary"],
                "delayed_stimulus":old["delayed_stimulus"],"changed_observation_keys":changed,
                "old_original":old["final_original"],"new_original":new["final_original"],
                "readable_old_bodies":readable_bodies(old["final_original"]),
                "readable_new_bodies":readable_bodies(new["final_original"])})
    assert len(rows) == 54, f"Expected 27 edits at two capture timings; found {len(rows)}"
    result = {"schema":1,"mission":"RAPIER-BACKEND-FORENSICS-001",
        "date_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "analysis_source_sha256":sha(Path(__file__)),
        "source_commit":provenance["linux"]["source_commit"],
        "artifact_custody":read(args.artifacts/"download-receipts.json"),
        "scope":"Post hoc comparison of uninterrupted ORIGINAL worlds from the completed sequential Opt2 hosted matrix. No new execution and no restored-world value is substituted for an original-world endpoint. Full exported checkpoints match between Linux and Windows; this comparison does not export every intermediate cross-version frame or isolate one upstream commit by itself.",
        "pose_velocity_columns":["x","y","rotation_re","rotation_im","vx","vy","angular_velocity"],
        "columns":["case","capture_boundary","before_edit_observations_equal","final_original_observations_equal",
            "full_reports_match_windows","changed_keys","old_linux_sha256","new_linux_sha256",
            "old_windows_sha256","new_windows_sha256"],
        "rows":rows,"pairs_compared":len(rows),"different_original_endpoints":len(differences),
        "all_before_edit_observations_equal":all(row[2] for row in rows),
        "all_full_reports_match_windows":all(row[4] for row in rows),
        "differences":differences}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({key:result[key] for key in ("pairs_compared","different_original_endpoints",
                     "all_before_edit_observations_equal","all_full_reports_match_windows")}))


if __name__ == "__main__":
    main()
