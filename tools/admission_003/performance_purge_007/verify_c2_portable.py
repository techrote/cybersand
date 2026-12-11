#!/usr/bin/env python3
"""Apply the unchanged ordinary portable integrity/launch readers to exact C2."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sys
import shutil
SOURCE="95016ffcb4cb6315a30498928ff9cd7ee1645e35"
TREE="dbf8919aa82bb04ae9a0c5b7e99236acf5950f46"
RECOVERY_BLOB="5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
def require(value,message):
    if not value:raise ValueError(message)
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--construction",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args()
    construction=a.construction.resolve(strict=True)
    output=a.output.resolve();output.mkdir(parents=True,exist_ok=False)
    (output/"receipts").mkdir()
    report={"schema":"cybersand007.c2-portable-original-launch.v1","status":"FAIL",
            "source":SOURCE,"tree":TREE,"physical_acceptance":False,"merge_authorized":False}
    try:
        receipt=json.loads((construction/"receipts/C2-CONSTRUCTION.json").read_text())
        require(receipt["status"]=="PASS" and receipt["source"]==SOURCE and receipt["tree"]==TREE,
                "Exact C2 construction must pass first")
        helper=construction/"pinned-helpers/windows_recovery.py"
        data=helper.read_bytes()
        require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==RECOVERY_BLOB,
                "Original executed portable reader changed")
        spec=importlib.util.spec_from_file_location("c2_original_launch_reader",helper)
        require(spec is not None and spec.loader is not None,"Original reader unavailable")
        recovery=importlib.util.module_from_spec(spec);sys.modules[spec.name]=recovery;spec.loader.exec_module(recovery)
        arm=dict(receipt["archive"]);arm["launch_profiles"]=["candidate","literal"]
        config={"arms":{"c2-007":arm}}
        original=construction/"product"/arm["file"]
        recovery.check_file(original,arm)
        target=output/arm["file"]
        try:os.link(original,target)
        except OSError:shutil.copyfile(original,target)
        integrity=recovery.integrity(config,"c2-007",output)
        recovery.write_json(output/"receipts/B-integrity.json",integrity)
        report["integrity"]=integrity
        require(integrity["status"]=="PASS","Original complete integrity or 003VERIFY failed")
        launched=recovery.launch(config,"c2-007",output)
        report["ordinary_launch"]=launched
        require(launched["status"]=="PASS","Original ordinary launch/readiness failed")
        manifest_bytes=(output/"extracted/PACKAGE.json").read_bytes()
        manifest_sha=hashlib.sha256(manifest_bytes).hexdigest()
        require(manifest_sha==integrity["manifest_sha256"]
                and (output/"extracted/PACKAGE.sha256").read_text(encoding="ascii").strip()==manifest_sha,
                "Original sealed manifest identity changed during ordinary play")
        manifest=json.loads(manifest_bytes)
        require(manifest["source_commit"]==SOURCE and manifest["source_tree"]==TREE,
                "Ordinary package source changed")
        for name,digest in manifest["files_sha256"].items():
            require(recovery.sha(output/"extracted"/name)==digest,"Immutable launch input changed: "+name)
        recovery.check_file(original,arm)
        report.update(status="PASS",archive=arm,source_inputs_unchanged=True,
                      profile_scope="Both profiles retain C2 source; literal switches only existing rendering/seed/padded settings. Compare cb372 candidate for the usable-copy reference.")
    except Exception as error:
        report["error"]=type(error).__name__+": "+str(error)
    (output/"C2-PORTABLE-LAUNCH.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    print("C2_PORTABLE_LAUNCH "+json.dumps(report,sort_keys=True),flush=True)
    return int(report["status"]!="PASS")
if __name__=="__main__":raise SystemExit(main())
