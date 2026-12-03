#!/usr/bin/env python3
"""Bounded headless attribution; production collector and native bytes unchanged."""
import argparse
from collections import Counter
import hashlib
import importlib
import json
import math
import os
from pathlib import Path
from statistics import median
import subprocess
import sys
SOURCE="801d84528a5ceebe5b03b32d87ccc618feec6034"
PARENT="ca88fd10af322a8e5ea2b65d8a059841c8025c63"
PUBLICATION="a21e66ddc63c26546677da8a2476bd41674adccd"
APPLICATION="20f7486413eae49c62dc81b59a6f006b1daac6d9"
BASE="7e95c888a487a9237ea98cb10c81ac2d6a0b22d2"
BRANCH="qualification/mainline-convergence-002-evidence-001"
REQUEST=".github/mainline-host-probe-request.json"
WORKFLOW=".github/workflows/mainline-host-probe.yml"
HELPER="tools/mainline_convergence/run_host_observation_probe.py"
PROBE="godot/tests/bench_mainline_host_observation.gd"
PHASES=("fresh_native_path_file","extension_config_and_hash","manifest_read_parse_and_hash",
 "actual_resource_script_observations","historical_native_only_script_scope","actual_full_collect",
 "actual_record_snapshot_copy","canonical_json_and_utf8","canonical_record_sha256","recursive_freeze")
NATIVE={"linux":("godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
 "99c36b1a5f4a0d0d665e336034562e61c4ea763ca806435bc53b23bdb6985c4f"),
 "windows":("godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
 "9a7601ce1ef38c0a1236fada9bf3c5cd92b52778abf24c4af0e6b568b172e2cf")}
def require(value,message):
    if not value: raise ValueError(message)
def git(root,*args):
    return subprocess.check_output(["git","-C",str(root),*args],text=True,timeout=60).strip()
def sha(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream,"sha256").hexdigest()
def read(path): return json.loads(Path(path).read_text(encoding="utf-8-sig"))
def write(path,value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")
def request(parent):
    return {"schema":"mainline-host-observation-probe-v1","expected_parent":parent,"probe_source":SOURCE,
      "application_source":APPLICATION,"publication":PUBLICATION,"samples":3,"phases":list(PHASES),
      "scope":"Headless installed-owner component attribution; no gameplay performance acceptance."}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root",type=Path,required=True);p.add_argument("--platform",choices=tuple(NATIVE),required=True)
    p.add_argument("--workflow-sha",required=True);p.add_argument("--godot",type=Path)
    p.add_argument("--godot-archive",type=Path);p.add_argument("--output",type=Path,required=True)
    a=p.parse_args();a.root=a.root.resolve();a.output=a.output.resolve();a.output.mkdir(parents=True,exist_ok=True)
    require(os.environ["GITHUB_REF"]=="refs/heads/"+BRANCH and git(Path("."),"rev-parse","HEAD")==a.workflow_sha,"Unexpected orchestration")
    parent=git(Path("."),"show","-s","--format=%P",a.workflow_sha).split()
    require(len(parent)==1 and read(REQUEST)==request(parent[0])
      and git(Path("."),"diff","--name-only",parent[0],a.workflow_sha).splitlines()==[REQUEST],"Request differs")
    require(git(Path("."),"merge-base",BASE,a.workflow_sha)==BASE
      and set(git(Path("."),"diff","--name-only",BASE,a.workflow_sha).splitlines())=={REQUEST,WORKFLOW,HELPER},"Unrelated orchestration change")
    require(git(a.root,"rev-parse","HEAD")==SOURCE and git(a.root,"show","-s","--format=%P",SOURCE)==PARENT
      and git(a.root,"diff","--name-only",PARENT,SOURCE).splitlines()==[PROBE],"Probe changes production source")
    require(set(git(a.root,"diff","--name-only",PUBLICATION,PARENT).splitlines())==
      {"godot/tests/test_liquid_host_evidence.gd","godot/tests/fixtures/wb800_native_only_runtime_provenance.json"},"Parent changes production")
    sys.path.insert(0,str(a.root/"tools/ci"))
    profile=importlib.import_module("mainline_runtime_publication")
    before=profile.input_ledgers(SOURCE)
    suffix=".linux" if a.platform=="linux" else ""
    manifest_path=a.root/("godot/addons/cybersand_native/runtime-provenance"+suffix+".json")
    manifest=read(manifest_path);relative,expected=NATIVE[a.platform]
    require(manifest["source_commit"]==APPLICATION and manifest["source_inputs"]==before["source_inputs"]
      and manifest["sha256"]==expected and sha(a.root/relative)==expected,"Published native provenance or bytes differ")
    require(manifest_path.read_bytes()==subprocess.check_output(["git","-C",str(a.root),"show",
      PUBLICATION+":"+manifest_path.relative_to(a.root).as_posix()]),"Published manifest changed")
    runner=importlib.import_module("run_godot_regressions")
    if a.platform=="windows":
        windows=importlib.import_module("run_windows_godot_regressions")
        runtime=windows.verify_retained_runtime(a.root)
        godot,engine=windows.prepare_godot(a.godot_archive.resolve())
    else:
        from check_repository import verify_rapier_overrides
        require(not verify_rapier_overrides(a.root,read(a.root/"godot/third_party/rapier2d.lock.json")),"Rapier provenance differs")
        native,rapier=runner.runtime_paths("linux")
        require(sha(rapier)=="566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a","Rapier bytes differ")
        godot=a.godot.resolve()
        engine={"version":subprocess.check_output([str(godot),"--version"],text=True,timeout=60).strip(),"sha256":sha(godot)}
        require(engine["version"]=="4.7.stable.official.5b4e0cb0f"
          and engine["sha256"]=="f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75","Pinned Linux engine differs")
        runtime={"native_sha256":expected,"rapier_sha256":sha(rapier)}
    os.environ["CYBERSAND_SOURCE_REVISION"]=SOURCE
    os.environ["MAINLINE_HOST_PHASE_OUTPUT"]=str(a.output/"phases.json")
    records=[]
    for case,role in ((runner.Case("import",("--editor","--quit"),runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0),"preflight"),
      (runner.Case("bench_mainline_host_observation",("--script","res://tests/bench_mainline_host_observation.gd"),600,1.0),"diagnostic")):
        row,failed=runner.run_case(str(godot),case,a.output,role);records.append(row)
        write(a.output/"processes.json",records)
        require(not failed and row["status"]=="passed","Bounded probe process failed: "+case.name)
    result=read(a.output/"phases.json")
    require(result.get("schema")=="mainline-host-observation-phases/v1" and result.get("completed") is True
      and result.get("failures")==0 and result.get("checks",0)>0 and result.get("source_revision")==SOURCE,
      "Probe did not complete")
    require(result["probe_sha256"]==sha(a.root/PROBE) and result["production_collector_sha256"]==sha(a.root/"godot/scripts/liquid_host_evidence.gd")
      and result["runtime_file"]["current_file_sha256"]==expected and result["manifest"]["source_commit"]==APPLICATION
      and result["manifest"]["sha256"]==sha(manifest_path),"Observed probe/runtime source differs")
    require(result["manifest"]["declared_script_count"]==1102 and result["manifest"]["observed_script_count"]==1024
      and result["manifest"]["script_status"]=="capacity_refused","Actual bounded manifest observation differs")
    rows=result["phases"]
    require(len(rows)==30 and Counter((r["phase"],r["sample"]) for r in rows)==Counter((phase,sample) for phase in PHASES for sample in range(3))
      and all(type(r["duration_usec"]) in (int,float) and math.isfinite(r["duration_usec"]) and r["duration_usec"]>=0 for r in rows),
      "Phase population incomplete or invalid")
    require(before==profile.input_ledgers(SOURCE) and sha(a.root/relative)==expected,"Source/runtime changed during probe")
    summary={phase:{"samples_usec":[r["duration_usec"] for r in rows if r["phase"]==phase],
      "median_usec":median(r["duration_usec"] for r in rows if r["phase"]==phase)} for phase in PHASES}
    report={"schema":"mainline-host-observation-probe-execution-v1","status":"passed","test_source":SOURCE,
      "application_source":APPLICATION,"publication":PUBLICATION,"workflow_source":a.workflow_sha,
      "run":os.environ["GITHUB_RUN_ID"],"attempt":os.environ["GITHUB_RUN_ATTEMPT"],"platform":a.platform,
      "native_sha256":expected,"engine":engine,"runtime":runtime,"input_ledgers":before,
      "observed_manifest":result["manifest"],"checks":result["checks"],"canonical_record_bytes":result["canonical_record_bytes"],
      "canonical_record_sha256":result["canonical_record_sha256"],"phases":summary,
      "phase_report_sha256":sha(a.output/"phases.json"),"log_sha256":{r["log"]:sha(a.output/r["log"]) for r in records},
      "scope":"Three sequential headless component samples after owner construction. Fresh observations and byte-exact recollection checked; warm filesystem, no matched performance/owner acceptance. Components overlap with full collection and must not be summed."}
    write(a.output/"verified.json",report)
    print("HOST_OBSERVATION_PROBE_PASSED "+json.dumps({k:v for k,v in report.items() if k not in ("runtime","input_ledgers","log_sha256")},sort_keys=True),flush=True)
if __name__=="__main__": main()
