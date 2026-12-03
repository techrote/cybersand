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
SOURCE="2d5dc13c718af2070e71b2d0f45b6048cc5414fe"
PARENT="801d84528a5ceebe5b03b32d87ccc618feec6034"
PUBLICATION="a21e66ddc63c26546677da8a2476bd41674adccd"
APPLICATION="20f7486413eae49c62dc81b59a6f006b1daac6d9"
BASE=SOURCE
BRANCH="qualification/mainline-convergence-002-host-view-b"
REQUEST=".github/mainline-host-view-b-request.json"
WORKFLOW=".github/workflows/mainline-host-view-b.yml"
HELPER="tools/mainline_convergence/run_host_manifest_view_b.py"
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
    return {"schema":"mainline-host-manifest-view-comparison-v1","expected_parent":parent,"probe_source":SOURCE,
      "application_source":APPLICATION,"publication":PUBLICATION,"samples":3,"phases":list(PHASES),"process_order":["full","native_only","native_only","full"],
      "scope":"Same-host ABBA actual-collector comparison; same a21 native bytes; full custody preserved; no gameplay performance acceptance."}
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
      and set(git(a.root,"diff","--name-only",PARENT,SOURCE).splitlines())=={PROBE,"tools/ci/mainline_native_publication_view.py","tools/mainline_convergence/compare_host_manifest_views.py"},"Probe changes production source")
    require(set(git(a.root,"diff","--name-only",PUBLICATION,PARENT).splitlines())==
      {"godot/tests/test_liquid_host_evidence.gd","godot/tests/fixtures/wb800_native_only_runtime_provenance.json",PROBE},"Parent changes production")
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
    for relative_path in (PROBE,"tools/ci/mainline_native_publication_view.py","tools/mainline_convergence/compare_host_manifest_views.py"):
        actual=(a.root/relative_path).read_bytes().replace(b"\r\n",b"\n")
        committed=subprocess.check_output(["git","-C",str(a.root),"show",SOURCE+":"+relative_path])
        require(actual==committed,"Comparison input changed: "+relative_path)
    original_manifest_bytes=manifest_path.read_bytes()
    os.environ["CYBERSAND_SOURCE_REVISION"]=SOURCE
    row,failed=runner.run_case(str(godot),runner.Case("import",("--editor","--quit"),
      runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0),a.output,"preflight")
    write(a.output/"import-process.json",row)
    require(not failed and row["status"]=="passed","Comparison import did not finish")
    sys.path.insert(0,str(a.root/"tools/mainline_convergence"))
    compare=importlib.import_module("compare_host_manifest_views")
    view_helper=importlib.import_module("mainline_native_publication_view")
    result=compare.compare_manifest_views(root=a.root,godot=godot,output=a.output/"paired",
      runner=runner,view_helper=view_helper,execution_source=SOURCE,
      full_manifest_bytes=original_manifest_bytes,native_path=NATIVE[a.platform][0],
      expected_native_sha256=expected,expected_probe_sha256=sha(a.root/PROBE),
      expected_collector_sha256=sha(a.root/"godot/scripts/liquid_host_evidence.gd"),platform=a.platform)
    require(profile.input_ledgers(SOURCE)==before,"Source inputs drifted during comparison")
    require(manifest_path.read_bytes()==original_manifest_bytes and sha(a.root/NATIVE[a.platform][0])==expected,
      "Original native and manifest bytes were not retained")
    result.update({"platform":a.platform,"application_source":APPLICATION,"publication":PUBLICATION,
      "workflow_source":a.workflow_sha,"run":os.environ["GITHUB_RUN_ID"],
      "attempt":os.environ["GITHUB_RUN_ATTEMPT"],"engine":engine,"physical_owner_acceptance":False})
    write(a.output/"qualified-comparison.json",result)
    summary={k:result[k] for k in ("schema","completed","scope","platform","execution_source","application_source",
      "publication","native_sha256","original_full_manifest_sha256","native_view_sha256",
      "physical_state_hash","native_receipt_canonical_sha256","original_manifest_restored",
      "phase_median_usec","workflow_source","run","attempt","physical_owner_acceptance")}
    summary["report_sha256"]=sha(a.output/"qualified-comparison.json")
    summary["processes"]=len(result["reports"])
    summary["checks"]=sum(r["report"]["checks"] for r in result["reports"])
    print("HOST_MANIFEST_VIEW_ABBA_PASSED "+json.dumps(summary,sort_keys=True),flush=True)
if __name__=="__main__": main()
