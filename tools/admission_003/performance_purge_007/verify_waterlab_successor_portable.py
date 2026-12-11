#!/usr/bin/env python3
"""Apply the unchanged ordinary portable integrity/launch readers to exact fresh constructor candidate."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sys
import shutil
SOURCE="311da0ce40a1f18a0913cead9e554f1f259e0502"
TREE="40a3a1639493967862c950aaf5d8a23217368def"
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
    report={"schema":"cybersand007.waterlab-successor-portable-original-launch.v1","status":"FAIL",
            "source":SOURCE,"tree":TREE,"physical_acceptance":False,"merge_authorized":False}
    try:
        receipt=json.loads((construction/"receipts/SUCCESSOR-CONSTRUCTION.json").read_text())
        require(receipt["status"]=="PASS" and receipt["source"]==SOURCE and receipt["tree"]==TREE,
                "Exact successor construction must pass first")
        helper=construction/"pinned-helpers/windows_recovery.py"
        data=helper.read_bytes()
        require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==RECOVERY_BLOB,
                "Original executed portable reader changed")
        spec=importlib.util.spec_from_file_location("constructor007_original_launch_reader",helper)
        require(spec is not None and spec.loader is not None,"Original reader unavailable")
        recovery=importlib.util.module_from_spec(spec);sys.modules[spec.name]=recovery;spec.loader.exec_module(recovery)
        arm=dict(receipt["archive"]);arm["launch_profiles"]=["candidate","literal"]
        config={"arms":{"waterlab-candidate-002":arm}}
        original=construction/"product"/arm["file"]
        recovery.check_file(original,arm)
        target=output/arm["file"]
        try:os.link(original,target)
        except OSError:shutil.copyfile(original,target)
        integrity=recovery.integrity(config,"waterlab-candidate-002",output)
        recovery.write_json(output/"receipts/B-integrity.json",integrity)
        report["integrity"]=integrity
        require(integrity["status"]=="PASS","Original complete integrity or 003VERIFY failed")
        launched=recovery.launch(config,"waterlab-candidate-002",output)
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
        require(manifest["runtime"]["native"]["original_compiled_source"]=="7e7eb82e0294cef0bb77d38a621ee171d1de5427"
                and manifest["runtime"]["native"]["sha256"]=="275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
                and manifest["runtime"]["native"]["explicit_producer_overlay"]["complete_scope_input_count"]==163,
                "Ordinary portable fresh runtime identity differs")
        for name,digest in manifest["files_sha256"].items():
            require(recovery.sha(output/"extracted"/name)==digest,"Immutable launch input changed: "+name)
        recovery.check_file(original,arm)
        report.update(status="PASS",archive=arm,source_inputs_unchanged=True,
                      profile_scope="Both profiles retain the exact successor constructor/owner/C2/pause-acknowledgement source. Literal changes only existing007 options; compare separately sealed8eed/C2/Kit004 for source reversion. Public Water Lab and original lifecycle qualification have separate receipts.")
    except Exception as error:
        report["error"]=type(error).__name__+": "+str(error)
    (output/"SUCCESSOR-PORTABLE-LAUNCH.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    print("SUCCESSOR_PORTABLE_LAUNCH "+json.dumps(report,sort_keys=True),flush=True)
    return int(report["status"]!="PASS")
if __name__=="__main__":raise SystemExit(main())
