#!/usr/bin/env python3
"""Append lossless raw experiment records without rewriting existing archives."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path

def sha(value):return hashlib.sha256(value).hexdigest()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("inputs",nargs="+",type=Path);p.add_argument("--directory",type=Path,required=True)
    args=p.parse_args();args.directory.mkdir(parents=True,exist_ok=True)
    manifest_path=args.directory/"manifest.json"
    manifest=json.loads(manifest_path.read_text()) if manifest_path.exists() else {"schema":"rr002-evidence-manifest-v1","records":[]}
    records={r["file"]:r for r in manifest["records"]}
    for source in args.inputs:
        raw=source.read_bytes();data=json.loads(raw)
        if "experiment" not in data.get("schema","") or "runs" not in data:raise ValueError("Not a raw experiment: "+str(source))
        name=source.name+".gz";dest=args.directory/name
        if dest.exists():
            compressed=dest.read_bytes()
            if gzip.decompress(compressed)!=raw:raise ValueError("Existing archive differs: "+name)
        else:
            compressed=gzip.compress(raw,compresslevel=6,mtime=0)
            if gzip.decompress(compressed)!=raw:raise ValueError("Lossless check failed")
            dest.write_bytes(compressed)
        valid=0
        for run in data["runs"]:
            m=run.get("measurement",{})
            valid+=int(bool(m.get("pass",m.get("correct",False))) and run.get("returncode")==0 and "ERROR:" not in run.get("stderr",""))
        records[name]={**records.get(name,{}),"file":name,"raw_sha256":sha(raw),"gzip_sha256":sha(compressed),
            "raw_bytes":len(raw),"gzip_bytes":len(compressed),"schema":data["schema"],"pass":data.get("pass"),
            "runs":len(data["runs"]),"valid_runs":valid,"started_utc":data.get("started_utc"),"finished_utc":data.get("finished_utc"),
            "source_commit":data.get("source_commit",data.get("checkout_commit")),"profile":data.get("profile")}
    manifest["records"]=[records[name] for name in sorted(records)]
    manifest["totals"]={"records":len(records),"runs":sum(r["runs"] for r in records.values()),
        "valid_runs":sum(r.get("valid_runs",0) for r in records.values()),"raw_bytes":sum(r["raw_bytes"] for r in records.values()),
        "gzip_bytes":sum(r["gzip_bytes"] for r in records.values())}
    manifest_path.write_text(json.dumps(manifest,indent=2)+"\n")
    print(json.dumps(manifest["totals"]))
    return 0

if __name__=="__main__":raise SystemExit(main())
