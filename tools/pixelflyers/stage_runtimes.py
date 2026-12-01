#!/usr/bin/env python3
"""Stage four runtime paths after independently checking same-run execution.

The workflow supplies same-run artifact custody and target-OS job success.
This reader binds required tests, original logs, native inputs and output bytes.
It grants no physical acceptance and never merges the integration branch.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import zlib
import gate_records
import native_manifest as native
import run_native_qualification as native_gates
import run_qualification as gates

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "integration/pixelflyers-aerogenesis-001"
MANIFESTS = native.MANIFESTS
PATHS = set(native.PUBLICATION_PATHS)

def need(condition, message):
    if not condition: raise ValueError(message)

def git(*arguments):
    return subprocess.check_output(["git",*arguments],cwd=ROOT,text=True,timeout=120).strip()

def check_source(source):
    need(isinstance(source,str) and re.fullmatch(r"[0-9a-f]{40}",source), "Invalid source commit")
    need(os.environ.get("GITHUB_REPOSITORY")=="techrote/cybersand", "Wrong repository")
    need(os.environ.get("GITHUB_REF")=="refs/heads/"+BRANCH, "Wrong integration branch")
    need(source==os.environ.get("GITHUB_SHA")==git("rev-parse","HEAD"), "Source head changed")
    remote = git("ls-remote","origin","refs/heads/"+BRANCH).split()
    need(len(remote)==2 and remote[0]==source, "Branch lease changed; rerun on the new source")

def verify_native_execution(directory, manifest, source):
    path = directory/"native-qualification.json"
    receipt = json.loads(path.read_text(encoding="utf-8"))
    need(receipt.get("schema")=="pixelflyers-native-executed-gates-v1" and receipt.get("passed") is True,
         "Native qualification did not pass")
    need(receipt.get("source_commit")==source and receipt.get("platform")=="posix", "Native execution source/platform differs")
    need(receipt.get("native_inputs_sha256")==native_gates.input_digest(manifest["source_inputs"]), "Native test build inputs differ")
    compiler = directory/"native-compiler.txt"
    need(compiler.is_file() and receipt.get("compiler_sha256")==gates.sha(compiler), "Native compiler record differs")
    compiler_record = compiler.read_text(encoding="utf-8")
    need(bool(compiler_record.strip()), "Native compiler observation is empty")
    need(manifest.get("toolchain","").startswith(compiler_record),
         "Native units used a different compiler from the source-built runtime")
    required = {(suite,mode) for suite in native_gates.SUITES for mode in native_gates.FLAGS}
    rows = receipt.get("cases",[])
    need(len(rows)==len(required) and {(row.get("suite"),row.get("mode")) for row in rows}==required,
         "Native normal/sanitizer gate missing, repeated or substituted")
    for row in rows:
        suite,mode = row["suite"],row["mode"]
        identity = suite+"-"+mode
        need(row.get("passed") is True and row.get("compile_exit_code")==0 and row.get("exit_code")==0,
             "Native gate failed: "+identity)
        need(row.get("flags")==native_gates.FLAGS[mode], "Native sanitizer/optimization flags differ: "+identity)
        need(row.get("source_files")=={name:gates.sha(ROOT/name) for name in native_gates.source_files(suite)},
             "Native test source differs: "+identity)
        command = row.get("compile_command",[])
        required_arguments = native_gates.compiler_arguments(suite,mode)
        need(row.get("execution_environment")==native_gates.execution_environment(suite),
             "Native sanitizer environment differs: "+identity)
        need(isinstance(command,list) and len(command)==len(required_arguments)+2 and
             command[1:-1]==required_arguments and isinstance(command[-1],str) and
             Path(command[-1]).name=="pxf-"+identity,"Native recorded compiler invocation differs: "+identity)
        for suffix,key in [(".log","log_sha256"),("-compile.log","compile_log_sha256")]:
            log = directory/("native-"+identity+suffix)
            need(log.is_file() and row.get(key)==gates.sha(log), "Native build/execution log differs: "+identity)
        log = directory/("native-"+identity+".log")
        completion = gate_records.native_result(suite,log.read_text(encoding="utf-8",errors="replace"))
        need(completion==row.get("completion"), "Native completion receipt differs from original log")
        need(re.fullmatch(r"[0-9a-f]{64}",row.get("executable_sha256","")) is not None, "Native executable identity missing")
    return {"receipt_sha256":gates.sha(path),"case_count":len(rows),"source_commit":source,
            "native_inputs_sha256":receipt["native_inputs_sha256"]}

def verify_png(path, width, height):
    need(path.is_file() and 0<path.stat().st_size<=64*1024*1024,"Rendered PNG missing or exceeds bounded size")
    data = path.read_bytes()
    need(data[:8]==b"\x89PNG\r\n\x1a\n","Rendered frame is not a PNG")
    offset = 8
    seen_header = seen_data = seen_end = False
    while offset<len(data):
        need(offset+12<=len(data),"Truncated PNG chunk")
        length = struct.unpack_from(">I",data,offset)[0]
        kind = data[offset+4:offset+8]
        end = offset+12+length
        need(end<=len(data),"Truncated PNG payload")
        payload = data[offset+8:offset+8+length]
        expected = struct.unpack_from(">I",data,end-4)[0]
        need(zlib.crc32(kind+payload)&0xffffffff==expected,"Corrupt rendered PNG chunk")
        if kind==b"IHDR":
            need(not seen_header and offset==8 and length==13,"Invalid PNG header")
            need(struct.unpack_from(">II",payload)==(width,height),"Rendered image dimensions differ from receipt")
            seen_header = True
        elif kind==b"IDAT":
            need(seen_header and not seen_end and length>0,"Invalid PNG image payload")
            seen_data = True
        elif kind==b"IEND":
            need(seen_header and seen_data and length==0 and end==len(data),"Invalid PNG terminal chunk")
            seen_end = True
        offset = end
    need(seen_header and seen_data and seen_end,"Incomplete rendered PNG")

def verify_rendered(directory, manifest, source):
    directory = directory/"rendered"
    verified_path,receipt_path,log = directory/"verified.json",directory/"receipt.json",directory/"rendered.log"
    verified = json.loads(verified_path.read_text(encoding="utf-8"))
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    need(receipt.get("schema")==gate_records.RENDERED_RECORD[2] and receipt.get("passed") is True and
         verified.get("passed") is True and receipt.get("failures")==[],"Rendered Windows application did not pass")
    for record in (receipt,verified):
        need(record.get("source_commit")==source and record.get("native_sha256")==manifest["sha256"],
             "Rendered source or native runtime differs")
    need(verified.get("test_sha256")==gates.sha(ROOT/"godot/tests/pixelflyers/test_flight_rendered.gd"),
         "Rendered test source differs")
    need(verified.get("receipt_sha256")==gates.sha(receipt_path) and verified.get("log_sha256")==gates.sha(log),
         "Rendered completion receipt or original log differs")
    text = log.read_text(encoding="utf-8",errors="replace")
    gate_records.reject_errors(text)
    need(gate_records.rendered_result(text)==receipt,
         "Rendered terminal result differs from receipt")
    context = receipt.get("context",{})
    need(context==verified.get("context") and str(context.get("display","")).lower()=="windows" and
         str(context.get("engine","")).startswith("4.7-stable") and bool(context.get("adapter")),
         "Rendered witness lacks an actual Windows display/engine context")
    captures = receipt.get("captures",[])
    required = {"flight-depot","skyline-principal","stratos-principal"} | {"lab-"+str(index) for index in range(5)}
    need(len(captures)==len(required) and {row.get("name") for row in captures}==required,
         "Rendered depot or laboratory tab is missing, repeated or substituted")
    for row in captures:
        need(all(type(row.get(key)) is int and 400<=row[key]<=4096 for key in ("width","height")) and
             type(row.get("sampled_colors")) is int and row["sampled_colors"]>=16,"Invalid rendered image measurements")
        path = directory/(row["name"]+".png")
        need(path.is_file() and row.get("sha256")==gates.sha(path),"Rendered frame bytes differ")
        verify_png(path,row["width"],row["height"])
    return {"verified_sha256":gates.sha(verified_path),"receipt_sha256":gates.sha(receipt_path),
            "log_sha256":gates.sha(log),"capture_count":len(captures),"context":context,
            "schema":gate_records.RENDERED_RECORD[2],"principal_runs":receipt["principal_runs"],
            "principal_material_probe_count":sum(len(row["material_probe"]["samples"]) for row in captures
                                                  if row["name"].endswith("-principal"))}

def verify_live_rendered(directory, manifest, source):
    directory = directory/"live-rendered"
    verified_path,receipt_path,log = directory/"verified.json",directory/"receipt.json",directory/"live-rendered.log"
    need(all(path.is_file() for path in (verified_path,receipt_path,log)),
         "Live Flight Lab evidence is missing")
    verified = json.loads(verified_path.read_text(encoding="utf-8"))
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    need(receipt.get("schema")==gate_records.LIVE_RENDERED_RECORD[2] and receipt.get("passed") is True and
         verified.get("passed") is True and receipt.get("failures")==[],"Live Flight Lab application did not pass")
    for record in (receipt,verified):
        need(record.get("source_commit")==source and record.get("native_sha256")==manifest["sha256"],
             "Live Flight Lab source or native runtime differs")
    need(receipt.get("native_sha256_start")==manifest["sha256"],"Live Flight Lab native runtime changed during execution")
    need(verified.get("test_sha256")==gates.sha(ROOT/"godot/tests/pixelflyers/test_flight_lab_live_rendered.gd"),
         "Live Flight Lab test source differs")
    need(verified.get("base_test_sha256")==gates.sha(ROOT/"godot/tests/pixelflyers/test_flight_rendered.gd"),
         "Live Flight Lab inherited rendering source differs")
    need(verified.get("schema")=="pixelflyers-live-lab-verification-v1" and
         verified.get("source_sha256")=={name:gates.sha(ROOT/"godot"/name) for name in gate_records.LIVE_RENDERED_SOURCES},
         "Live Flight Lab executed source roster differs")
    need(verified.get("receipt_sha256")==gates.sha(receipt_path) and verified.get("log_sha256")==gates.sha(log),
         "Live Flight Lab completion receipt or original log differs")
    text = log.read_text(encoding="utf-8",errors="replace")
    need(gate_records.live_rendered_result(text)==receipt,
         "Live Flight Lab terminal result differs from receipt")
    context = receipt.get("context",{})
    need(context==verified.get("context") and str(context.get("display","")).lower()=="windows" and
         str(context.get("engine","")).startswith("4.7-stable") and bool(context.get("adapter")),
         "Live Flight Lab witness lacks an actual Windows display/engine context")
    captures = receipt["captures"]
    for row in captures:
        need(all(type(row.get(key)) is int and 400<=row[key]<=4096 for key in ("width","height")) and
             type(row.get("sampled_colors")) is int and row["sampled_colors"]>=16,"Invalid live Flight Lab image measurements")
        path = directory/(row["name"]+".png")
        need(path.is_file() and row.get("sha256")==gates.sha(path),"Live Flight Lab frame bytes differ")
        verify_png(path,row["width"],row["height"])
    return {"verified_sha256":gates.sha(verified_path),"receipt_sha256":gates.sha(receipt_path),
            "log_sha256":gates.sha(log),"capture_count":len(captures),"context":context,
            "schema":gate_records.LIVE_RENDERED_RECORD[2]}

def verify_execution(directory, platform, manifest, source):
    receipt = json.loads((directory/"qualification.json").read_text(encoding="utf-8"))
    need(receipt.get("schema")=="pixelflyers-executed-gates-v1" and receipt.get("passed") is True, "Application qualification did not pass")
    need(receipt.get("source_commit")==source and receipt.get("native_sha256")==manifest["sha256"], "Qualification source or binary differs")
    need(receipt.get("platform")==("nt" if platform=="windows" else "posix") and receipt.get("godot_version")==native.GODOT, "Wrong execution platform or engine")
    required = {name for name,_ in gates.SUITES} | {"pixelflyers/test_flight_workbench.gd"}
    rows = receipt.get("cases",[])
    need(len(rows)==len(required) and {row.get("suite") for row in rows}==required, "Required suite missing, repeated or substituted")
    for row in rows:
        name = row["suite"]
        log = directory/(name.replace("/","-").removesuffix(".gd")+".log")
        need(row.get("passed") is True and row.get("exit_code")==0, "Required gate failed: "+name)
        need(row.get("test_sha256")==gates.sha(ROOT/"godot/tests"/name), "Executed source differs: "+name)
        need(log.is_file() and row.get("log_sha256")==gates.sha(log), "Original log differs: "+name)
        result = gate_records.application_result(name,log.read_text(encoding="utf-8",errors="replace"))
        if "native_sha256" in result:
            need(result["native_sha256"]==manifest["sha256"],"Test-reported native runtime differs: "+name)
        if name=="pixelflyers/test_world_persistence.gd":
            need(result.get("source_commit")==source and result.get("native_sha256")==manifest["sha256"],
                 "Principal binary persistence source/native identity is missing or differs")
    return {"receipt_sha256":gates.sha(directory/"qualification.json"), "suite_count":len(rows), "platform":platform,"source_commit":source,"native_sha256":manifest["sha256"]}

def stage(args):
    check_source(args.source)
    prepared = []
    for platform,bundle,evidence in [("linux",args.linux,args.linux/"evidence"),("windows",args.windows,args.windows_evidence)]:
        binary = bundle/Path(native.ARTIFACTS[platform]).name
        manifest = native.verify(ROOT,platform,binary,json.loads((bundle/"runtime-provenance.json").read_text()))
        observed = manifest.get("workflow_observation",{})
        for key in ("GITHUB_REPOSITORY","GITHUB_RUN_ID","GITHUB_RUN_ATTEMPT","GITHUB_SHA"):
            need(bool(os.environ.get(key)) and observed.get(key)==os.environ.get(key), "Runtime came from a different workflow attempt")
        for name,key in [("native-build.log","build_log_sha256"),("toolchain.txt","toolchain_record_sha256")]:
            need((bundle/name).is_file() and gates.sha(bundle/name)==manifest.get(key), "Actual build record differs: "+name)
        execution = verify_execution(evidence,platform,manifest,args.source)
        execution["native_units"] = verify_native_execution(evidence,manifest,args.source) if platform=="linux" else None
        execution["rendered_application"] = verify_rendered(evidence,manifest,args.source) if platform=="windows" else None
        execution["live_rendered_lab"] = verify_live_rendered(evidence,manifest,args.source) if platform=="windows" else None
        manifest["validated_platform"] = platform
        manifest["status"] = "validated-development-runtime"
        manifest["qualification"] = {"claimed_by_this_manifest":True,"scope":"Recorded application and native gates; no owner physical qualification", "execution":execution,"workflow_run":os.environ["GITHUB_RUN_ID"],"workflow_attempt":os.environ["GITHUB_RUN_ATTEMPT"]}
        prepared.append((platform,binary,manifest))
    for platform,binary,manifest in prepared:
        shutil.copyfile(binary,ROOT/native.ARTIFACTS[platform])
        (ROOT/MANIFESTS[platform]).write_text(json.dumps(manifest,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print(json.dumps({"staged_paths":sorted(PATHS),"source_commit":args.source,"physical_acceptance":"HOLD"}))

def check_index(source):
    check_source(source)
    need(native.publication_changes_valid(git("diff","--cached","--name-only").splitlines()),
         "Publication index must update both manifests and only the four runtime paths")
    need(not git("diff","--name-only"), "Unstaged tracked changes remain")
    for platform,path in native.ARTIFACTS.items():
        manifest = json.loads((ROOT/MANIFESTS[platform]).read_text())
        native.verify(ROOT,platform,ROOT/path,manifest)
        need(manifest.get("qualification",{}).get("execution",{}).get("source_commit")==source, "Unqualified staged runtime")
        pointer = git("show",":"+path)
        expected = "version https://git-lfs.github.com/spec/v1\noid sha256:"+manifest["sha256"]+"\nsize "+str(manifest["size"])
        need(pointer==expected,"Runtime is not an exact committed LFS pointer")


def check_publication(source):
    """Check the finished bot commit before push; preserve the original source lease."""
    need(isinstance(source,str) and re.fullmatch(r"[0-9a-f]{40}",source), "Invalid source commit")
    need(os.environ.get("GITHUB_REPOSITORY")=="techrote/cybersand", "Wrong repository")
    need(os.environ.get("GITHUB_REF")=="refs/heads/"+BRANCH, "Wrong integration branch")
    need(source==os.environ.get("GITHUB_SHA"), "Publication source differs from this workflow")
    remote = git("ls-remote","origin","refs/heads/"+BRANCH).split()
    need(len(remote)==2 and remote[0]==source, "Branch lease changed before publication")
    need(not git("diff","--cached","--name-only"), "Publication leaves staged changes")
    for platform,path in native.ARTIFACTS.items():
        manifest = json.loads((ROOT/MANIFESTS[platform]).read_text(encoding="utf-8"))
        need(manifest.get("source_commit")==source, "Published runtime belongs to another source")
        native.verify_published(ROOT,platform,ROOT/path,manifest)
    print(json.dumps({"source_commit":source,"publication_commit":git("rev-parse","HEAD"),
                      "published_paths":sorted(PATHS),"physical_acceptance":"HOLD"}))

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command",choices=("stage","check-source","check-index","check-publication"))
    parser.add_argument("--source",required=True)
    parser.add_argument("--linux",type=Path)
    parser.add_argument("--windows",type=Path)
    parser.add_argument("--windows-evidence",type=Path)
    args=parser.parse_args()
    if args.command=="stage": stage(args)
    elif args.command=="check-index": check_index(args.source)
    elif args.command=="check-publication": check_publication(args.source)
    else: check_source(args.source)
