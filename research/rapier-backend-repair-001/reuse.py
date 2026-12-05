#!/usr/bin/env python3
"""Choose or verify the immutable source-bound runtime reuse reference.

Reuse is an optimization only: changed build inputs, missing/expired artifacts,
or an explicit fresh dispatch require normal compilation. The reference's
failed fixture results are never promoted; execute the current fixtures anew.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
VARIANTS = ("selected-control", "shape-repair", "ownership-repair", "boundary-repair")
REFERENCE = json.loads((HERE / "reference-builds.json").read_text())


def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()


def git_blob(path):
    return subprocess.check_output(["git","rev-parse","HEAD:"+path],cwd=ROOT,text=True).strip()


def matches_inputs():
    return all(git_blob(path)==expected for path,expected in REFERENCE["input_blobs"].items())


def plan():
    head=subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    reuse=False
    available=set()
    if os.environ.get("GITHUB_EVENT_NAME")!="workflow_dispatch" and matches_inputs():
        try:
            page=json.loads(subprocess.check_output(["gh","api",f"repos/{os.environ['GITHUB_REPOSITORY']}/actions/runs/{REFERENCE['run_id']}/artifacts?per_page=100"],text=True,timeout=45))
            available={a["name"] for a in page["artifacts"] if not a["expired"]}
            reuse=True
        except (subprocess.SubprocessError,KeyError,ValueError,OSError) as error:
            print("Reference unavailable; fresh compile:",type(error).__name__,flush=True)
    with open(os.environ["GITHUB_OUTPUT"],"a",encoding="utf-8") as out:
        for platform in ("linux","windows"):
            names={f"rapier-repair-{platform}-{v}-{REFERENCE['run_id']}-a{REFERENCE['run_attempt']}" for v in VARIANTS}
            use=reuse and names<=available
            print(f"{platform}_reuse={'true' if use else 'false'}",file=out)
            print(f"{platform}_source={REFERENCE['source_sha'] if use else head}",file=out)
        print(f"reference_run={REFERENCE['run_id']}",file=out)
        print(f"reference_attempt={REFERENCE['run_attempt']}",file=out)


def verify(args):
    if not matches_inputs():
        raise ValueError("Runtime reuse input blobs changed")
    source = args.input.resolve() / "rapier-repair"
    m = json.loads((source/"rapier-build.json").read_text())
    if (m["source_sha"],m["variant"],m["platform"]) != (REFERENCE["source_sha"],args.variant,args.platform):
        raise ValueError("Wrong reference source/variant/platform")
    if m["build_lock_sha256"]!=sha(ROOT/"third_party/rapier-bvh-build.lock.json"):
        raise ValueError("Build lock mismatch")
    lock=json.loads((ROOT/"third_party/rapier-bvh-build.lock.json").read_text())
    if m["build_inputs"]!=lock or m["join_source_sha256"]!=lock["patched_join_source_sha256"] or m["join_regression_exit"]!=0:
        raise ValueError("Reference does not retain the selected join")
    if m["resolved_cargo_lock_sha256"]!=sha(source/"Cargo.lock"):
        raise ValueError("Resolved lock mismatch")
    for filename,h in m["boundary_patch_sha256"].items():
        if sha(HERE/"patches"/filename)!=h or sha(source/filename)!=h:
            raise ValueError("Boundary patch mismatch: "+filename)
    for filename,key in (("addon-0.35.2-shape-replacement-ownership.patch","addon_patch_sha256"),("addon-0.35.2-retired-object-shape-owners.patch","retirement_patch_sha256")):
        if sha(HERE/"patches"/filename)!=m[key] or sha(source/filename)!=m[key]:
            raise ValueError("Ownership patch mismatch: "+filename)
    for k,expected in (("addon_patch_applied",args.variant!="selected-control"),
                       ("retirement_patch_applied",args.variant in ("ownership-repair","boundary-repair")),
                       ("boundary_patches_applied",args.variant=="boundary-repair")):
        if m[k] is not expected:
            raise ValueError("Incorrect patch attribution: "+k)
    if m["godot_sha256"]!=sha(args.godot):
        raise ValueError("Godot executable differs from reference build")
    for filename,h in m["artifacts"].items():
        path=source/filename
        if not path.is_file() or sha(path)!=h:
            raise ValueError("Artifact checksum mismatch: "+filename)
    core_checked=None
    if args.variant in ("selected-control","boundary-repair"):
        raw=json.loads((source/"core-boundary.json").read_text())
        rows=raw["rows"]
        if len(rows)!=9 or raw["variant"]!=args.variant:
            raise ValueError("Incomplete raw-core reference")
        for mode in ("unchanged","disabled_gap","constant_setting_gap"):
            cases=[r for r in rows if r["mode"]==mode]
            expected=args.variant=="boundary-repair" or mode=="unchanged"
            if len(cases)!=3 or not all(r["live_blocked"] is expected and r["restored_blocked"] is True and r["snapshot_continuation_equal"] is expected for r in cases):
                raise ValueError("Raw core exact continuation gate failed: "+mode)
        core_checked=True
    shutil.copytree(source,args.output)
    (args.output/"reference-recheck.json").write_text(json.dumps({"schema":1,"build_source":m["source_sha"],"run_id":REFERENCE["run_id"],
        "current_apparatus":subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
        "input_blobs":REFERENCE["input_blobs"],"original_build_receipt_sha256":sha(source/"rapier-build.json"),
        "verified_original_artifacts":m["artifacts"],"raw_core_exact_continuation_recheck":core_checked,
        "fresh_fixture_results_required":True},indent=2)+"\n")
    print("Verified immutable reference bytes:",args.variant,args.platform,flush=True)


def main():
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest="cmd",required=True)
    sub.add_parser("plan")
    v=sub.add_parser("verify")
    v.add_argument("--input",type=Path,required=True)
    v.add_argument("--output",type=Path,required=True)
    v.add_argument("--godot",type=Path,required=True)
    v.add_argument("--platform",choices=("linux","windows"),required=True)
    v.add_argument("--variant",choices=VARIANTS,required=True)
    a=p.parse_args()
    if a.cmd=="plan":plan()
    else:verify(a)


if __name__=="__main__":
    main()
