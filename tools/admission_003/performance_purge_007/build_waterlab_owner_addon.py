#!/usr/bin/env python3
"""Seal a separate Water Feel launcher; never rewrite or rebuild its evaluator."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

HERE=Path(__file__).resolve().parent
PREFIX="tools/admission_003/performance_purge_007/render/waterlab_owner/"
NAME="CYBERSAND-007-WaterFeel-Transition-Addon-001"
FILES=("000WATERLAB.bat","001CHOOSE-WATERLAB.bat","002VERIFY-WATERLAB.bat",
       "WaterLab-Compare.ps1","README-WATERLAB.md","SOURCE.json","gameplay_waterlab_probe.gd")
HELPER_BLOB="349dac2059400c519b05592c852ad199e5d929bb"
HELPER_SHA="ae08951a910ca0f0316b710e25f272fc4f33b49edf78ffdd7c7302592f693f2b"

def require(value,message):
    if not value:raise ValueError(message)

def sha(path):
    with Path(path).open("rb") as stream:return hashlib.file_digest(stream,"sha256").hexdigest()

def git(*args):
    return subprocess.check_output(["git","-C",str(HERE),*args],timeout=120)

def build(output):
    output=Path(output).resolve()
    require(not output.exists(),"Preserve prior product outputs")
    output.mkdir(parents=True)
    source=git("rev-parse","HEAD").decode().strip()
    members={name:git("show",source+":"+PREFIX+name) for name in FILES}
    identity=json.loads(members["SOURCE.json"])
    require(identity["target_package"]["source_commit"]=="311da0ce40a1f18a0913cead9e554f1f259e0502"
        and identity["target_package"]["manifest_sha256"]=="367f7393c195198e844890ee3df15c22468a6668f64aacc0f8dd203ba7f15340"
        and identity["target_package"]["immutable_files"]==1962,"Wrong sealed evaluator binding")
    helper=members["gameplay_waterlab_probe.gd"]
    require(hashlib.sha1(b"blob "+str(len(helper)).encode()+b"\0"+helper).hexdigest()==HELPER_BLOB
        and hashlib.sha256(helper).hexdigest()==HELPER_SHA,"Original Water Feel helper bytes differ")
    for name in FILES:
        if name.endswith(".bat"):
            require(b'setlocal\r\nset "PSModulePath="\r\n' in members[name],"Missing process-local PS5 module boundary")
    index={"schema":"cybersand007.waterlab-owner-addon.v1","source_commit":source,
        "package":identity["target_package"],"helper":identity["helper"],
        "files_sha256":{name:hashlib.sha256(data).hexdigest() for name,data in sorted(members.items())},
        "original_public_helper_unchanged":True,"owner_python_required":False,
        "sealed_evaluator_modified":False,"native_build":False,"physical_acceptance":False,
        "merge_authorized":False,"validation":"Separate executed route and retained-original/successor-affected receipts required"}
    members["SUPPLEMENT.json"]=(json.dumps(index,indent=2,sort_keys=True,allow_nan=False)+"\n").encode()
    manifest_sha=hashlib.sha256(members["SUPPLEMENT.json"]).hexdigest()
    members["SUPPLEMENT.sha256"]=(manifest_sha+"\n").encode("ascii")
    archive=output/(NAME+".zip")
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as target:
        for name,data in sorted(members.items()):
            info=zipfile.ZipInfo(NAME+"/"+name,date_time=(1980,1,1,0,0,0))
            info.create_system=3;info.external_attr=0o100644<<16;info.compress_type=zipfile.ZIP_DEFLATED
            target.writestr(info,data,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    with zipfile.ZipFile(archive) as opened:
        require(opened.testzip() is None,"Add-on ZIP CRC failed")
        require(set(opened.namelist())=={NAME+"/"+name for name in members},"Unexpected ZIP members")
        for name,data in members.items():require(opened.read(NAME+"/"+name)==data,"ZIP bytes differ: "+name)
    report={"schema":"cybersand007.waterlab-owner-addon-product.v1","source":source,
        "file":archive.name,"bytes":archive.stat().st_size,"sha256":sha(archive),
        "manifest_sha256":manifest_sha,"members":len(members),"package":identity["target_package"],
        "helper":identity["helper"],"owner_entrypoints":["000WATERLAB.bat","001CHOOSE-WATERLAB.bat","002VERIFY-WATERLAB.bat"],
        "default_cases":4,"sealed_evaluator_modified":False,"native_build":False,
        "application_executed_by_builder":False,"physical_acceptance":False,"merge_authorized":False,
        "release":"Requires the explicit retained8eed and successor311 affected-control chain plus this wrapper validation; construction alone is not release"}
    (output/"ADDON-PRODUCT.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print("WATERLAB_OWNER_ADDON_PRODUCT",json.dumps(report),flush=True)
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args();build(args.output)
if __name__=="__main__":main()
