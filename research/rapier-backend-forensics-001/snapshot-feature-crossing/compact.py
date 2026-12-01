#!/usr/bin/env python3
"""Verify retained capture files and summarize every feature-interchange replay."""
import argparse
import hashlib
import json
from pathlib import Path

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--receipt",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--artifact-receipt",type=Path)
    parser.add_argument("--provenance",type=Path)
    args=parser.parse_args()
    raw=json.loads(args.receipt.read_text())
    if raw["state"]!="complete":raise ValueError("Expected a completed runtime receipt")
    keys=["schema","mission","date_utc","platform","rustc","source_sha256","frozen_fixture",
          "generated_fixture_module_sha256","graph_audit","profile","scope","binaries",
          "all_processes_completed","all_specimens_completed","all_replays_exact"]
    result={key:raw[key] for key in keys}
    result.update(receipt_sha256=sha(args.receipt),compactor_sha256=sha(Path(__file__)),
        process_count=len(raw["processes"]),failed_processes={k:v for k,v in raw["processes"].items() if v["returncode"]!=0},
        build_processes={k:v for k,v in raw["processes"].items() if k.startswith("build-")})
    if args.artifact_receipt:result["artifact_custody"]=json.loads(args.artifact_receipt.read_text())
    if args.provenance:result["hosted_provenance"]=json.loads(args.provenance.read_text())
    result["activated_core_features"]={label:[node for node in nodes if node["name"] in
        {"rapier2d","parry2d","rayon","rayon-core"}] for label,nodes in raw["feature_graphs"].items()}
    captures=[]
    for capture in raw["captures"]:
        root=args.receipt.parent/f"captures/{capture['version']}-{capture['profile']}"
        for name,identity in capture["files"].items():
            if sha(root/name)!=identity["sha256"] or (root/name).stat().st_size!=identity["bytes"]:
                raise ValueError(f"Capture file identity mismatch: {root/name}")
        report=capture["report"]
        captures.append({"version":capture["version"],"profile":capture["profile"],
            "ownership":report["ownership"],"warmup_steps":report["warmup_steps"],
            "continuation_steps":report["continuation_steps"],"snapshot_bytes":report["snapshot_bytes"],
            "files":capture["files"],"all_capture_file_identities_verified":True})
    result["captures"]=captures
    result["producer_equivalence"]={}
    for version in ("035","036"):
        group=[c for c in captures if c["version"]==version]
        result["producer_equivalence"][version]={name:len(group)==3 and len({c["files"][name]["sha256"] for c in group})==1
            for name in ("world.bin","world-trace.bin","body-trace.json")}
    result["replay_columns"]=["version","producer","consumer","same_profile_control","decode_ok",
        "immediate_serialized_bytes_equal","initial_body_observations_equal","steps",
        "first_body_difference_step","first_serialized_difference_step","consumer_global_worker_capacity",
        "consumer_caller_rayon_worker_index","consumer_dedicated_pipeline_pool","report_sha256"]
    result["replay_rows"]=[];result["negative_details"]=[]
    for replay in raw["replays"]:
        path=args.receipt.parent/f"replay-{replay['version']}-{replay['producer']}-to-{replay['consumer']}.json"
        if sha(path)!=replay["report_sha256"] or json.loads(path.read_text())!=replay["report"]:
            raise ValueError(f"Replay report identity mismatch: {path}")
        report=replay["report"];owner=report.get("consumer_ownership",{})
        result["replay_rows"].append([replay["version"],replay["producer"],replay["consumer"],
            replay["producer"]==replay["consumer"],report.get("decode_ok"),
            report.get("immediate_serialized_bytes_equal"),report.get("initial_body_observations_equal"),
            report.get("steps"),report.get("first_body_difference_step"),report.get("first_serialized_difference_step"),
            owner.get("global_worker_capacity"),owner.get("caller_rayon_worker_index"),
            owner.get("dedicated_pipeline_pool"),replay["report_sha256"]])
        if (not report.get("decode_ok") or not report.get("immediate_serialized_bytes_equal")
            or not report.get("initial_body_observations_equal")
            or report.get("first_body_difference_step") is not None
            or report.get("first_serialized_difference_step") is not None):
            result["negative_details"].append(replay)
    result["counts"]={"captures":len(captures),"replays":len(raw["replays"]),
        "same_profile_controls":sum(r["producer"]==r["consumer"] for r in raw["replays"]),
        "cross_profile_replays":sum(r["producer"]!=r["consumer"] for r in raw["replays"])}
    result["all_replay_report_identities_verified"]=True
    independently_exact=(len(captures)==6 and len(raw["replays"])==18
        and not result["negative_details"]
        and all(r["report"].get("steps")==240 for r in raw["replays"]))
    if independently_exact!=result["all_replays_exact"]:
        raise ValueError("Recomputed replay outcome differs from runtime summary")
    result["interpretation"]=("These results compare the six captured worlds and all recorded 240-step reference frames. "
        "Worker counts identify configured global capacity, not utilized solver workers. No pending-edit, stale-cache, "
        "arbitrary-scene, cross-version opaque format, or actual native/WASM byte-interchange guarantee is inferred.")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({"counts":result["counts"],"all_replays_exact":result["all_replays_exact"],
                      "producer_equivalence":result["producer_equivalence"]}))

if __name__=="__main__":main()
