#!/usr/bin/env python3
"""Recheck retained failed campaign custody without rewriting original evidence."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import zipfile
import compare
import timing

RUNS=((46806734938,"a7927aad",1),(46809919736,"edb56fd8",2),(46812216516,"e098bbf6",3))
def sha(data):return hashlib.sha256(data).hexdigest()

def inspect(root,metadata,archive_root=None):
 evidence=root/"docs/operations/megaflora/evidence"
 live={row["run_id"]:row["result"] for row in metadata}
 report={"schema":"cybersand.megaflora-performance.historical-recheck.v1",
  "scope":"Rehashed retained originals and fresh artifact metadata; ZIP bytes not redownloaded",
  "campaigns":[],"registered_platform_sensitivity":[]}
 for run,short,attempt in RUNS:
  path=evidence/f"botanical-costs/run{run}-{short}"
  identity=json.loads((path/"archive-identity.json").read_text())
  inventory=json.loads((path/"original-inventory.json").read_text())
  analysis=json.loads((path/"analysis.json").read_text());total=0;verified=0;archive_only=[]
  for row in inventory:
   if "retained_as" not in row:
    if not row.get("retained_in_authenticated_actions_zip_only"):raise ValueError("Unclassified omitted original")
    archive_only.append(row);continue
   packed=(path/row["retained_as"]).read_bytes()
   if sha(packed)!=row["retained_sha256"]:raise ValueError("Retained custody mismatch: "+row["retained_as"])
   raw=gzip.decompress(packed) if row["lossless_gzip"] else packed
   if len(raw)!=row["bytes"] or sha(raw)!=row["sha256"]:raise ValueError("Original bytes mismatch: "+row["path"])
   total+=len(raw);verified+=1
  artifact=next(row for row in live[run] if row["name"].startswith("megaflora-002-botanical-costs-"))
  if artifact["digest"]!="sha256:"+identity["sha256"] or artifact["size_in_bytes"]!=identity["bytes"]:
   raise ValueError("Hosted artifact identity differs from retained original")
  report["campaigns"].append({"run_id":run,"source_commit":analysis["source_commit"],
   "original_status":analysis["original_campaign_status"],"retained_files_verified":verified,
   "archive_only_not_redownloaded":archive_only,
   "original_bytes_verified":total,"original_inventory_sha256":compare.digest(path/"original-inventory.json"),
   "hosted_archive":artifact,"incomplete_windows":analysis["incomplete_windows"],"extent_coverage":analysis["extent_coverage"]})
  if archive_root is not None:
   archive=archive_root/f"run{run}-costs.zip"
   if compare.digest(archive)!=identity["sha256"] or archive.stat().st_size!=identity["bytes"]:
    raise ValueError("Independently downloaded historical ZIP identity differs")
   with zipfile.ZipFile(archive) as zipped:
    names=zipped.namelist()
    if len(names)!=len(set(names)) or set(names)!={row["path"] for row in inventory}:
     raise ValueError("Original archive member inventory differs")
    for row in inventory:
     if zipped.getinfo(row["path"]).file_size!=row["bytes"]:
      raise ValueError("Original archive member length differs")
     with zipped.open(row["path"]) as stream:
      if hashlib.file_digest(stream,"sha256").hexdigest()!=row["sha256"]:
       raise ValueError("Original archive member bytes differ: "+row["path"])
   report["campaigns"][-1].update(independently_downloaded_archive={
    "file":archive.name,"sha256":identity["sha256"],"bytes":identity["bytes"],
    "verified_original_members":len(inventory),"verified_uncompressed_bytes":sum(row["bytes"] for row in inventory),
    "original_native_binaries_executed":False},archive_only_not_redownloaded=[],archive_only_now_verified=archive_only)
  registered=evidence/f"registered-performance/attempt{attempt}"
  aggregate=json.loads((registered/"performance.json").read_text())
  with gzip.open(registered/"performance.runs.jsonl.gz","rt") as stream:rows=[json.loads(line) for line in stream]
  selected=[row for row in rows if row["scene"]=="active_liquids" and row["side"]==512 and row["workers"]==4]
  paired=[]
  for repeat in range(3):
   a=next(row for row in selected if row["repeat"]==repeat and row["role"]=="baseline")
   b=next(row for row in selected if row["repeat"]==repeat and row["role"]=="candidate")
   work=("visited_cells","moved_cells","scheduled_cores","setup_tuple_digest","final_tuple_digest")
   paired.append({"repeat":repeat,"equal_work_and_tuples":all(a[k]==b[k] for k in work),
    "candidate_over_baseline":b["ticks_per_second"]/a["ticks_per_second"],
    "baseline_median_ms":a["median_tick_ms"],"candidate_median_ms":b["median_tick_ms"],
    "baseline_p99_ms":a["p99_tick_ms"],"candidate_p99_ms":b["p99_tick_ms"],
    "baseline_quarter_means_ms":[sum(a["tick_ms"][i:i+32])/32 for i in range(0,128,32)],
    "candidate_quarter_means_ms":[sum(b["tick_ms"][i:i+32])/32 for i in range(0,128,32)]})
  group=next(row for row in aggregate["groups"] if row["scene"]=="active_liquids" and row["side"]==512 and row["workers"]==4)
  report["registered_platform_sensitivity"].append({"run_id":run,"hardware":aggregate["hardware"],
   "compiler":aggregate["compiler_description"],"executables":aggregate["executables"],
   "original_retention":group["throughput_retention"],"gate_pass":group["median_throughput_gate_pass"],
   "original_report_sha256":compare.digest(registered/"performance.json"),"paired_repeats":paired})
 current=evidence/"botanical-costs/run46812216516-e098bbf6/original/scale"
 tails=[]
 for workers,case in ((1,"botanical-fungal-8192x1024"),(4,"botanical-forest-8192x1024")):
  row=timing.analyze(current/f"w{workers}"/case)
  tails.append({"case":case,"workers":workers,"rest":row["rest"],"rest_epoch_wraps":row["rest_epoch_wraps"],
   "rest_nonwrap":row["rest_nonwrap"],"wrap_share_of_rest_native_time":row["rest_epoch_wraps"]["native_seconds"]/row["rest"]["native_seconds"]})
 report["current_source_rest_tails"]=tails
 report["interpretation"]={
  "registered_cpu_scope":"CPU identities belong to registered jobs; botanical jobs use separate hosts",
  "amd_failure":"All work/tuple identities agree; candidate central times and late-window tails both worsen",
  "epoch_exclusion":"Active-liquid window ends at tick160 before first 255-tick epoch wrap",
  "cause":"No frequency/steal/cache/branch counters retained; platform sensitivity unresolved, not dismissed as noise",
  "cut_refusal":"Fixed semantic tick8192 refusal cannot close by exact trajectory optimisation alone",
  "gates":"Original failed observations and unchanged thresholds remain in force"}
 if archive_root is not None:
  report["scope"]="Independently downloaded all three original authenticated ZIPs and verified every original member; original failures unchanged"
 return report

def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument("--artifact-metadata",type=Path,required=True);parser.add_argument("--output",type=Path,required=True)
 parser.add_argument("--archives-root",type=Path,help="Optional independently downloaded original run<RUN>-costs.zip files")
 args=parser.parse_args()
 if args.output.exists():parser.error("output must be new")
 report=inspect(compare.ROOT,json.loads(args.artifact_metadata.read_text()),args.archives_root)
 report["artifact_metadata_sha256"]=compare.digest(args.artifact_metadata);compare.write(args.output,report)
 print("Historical custody verified",[(row["run_id"],row["retained_files_verified"]) for row in report["campaigns"]])
if __name__=="__main__":main()
