#!/usr/bin/env python3
"""Isolated selected-source CCD experiment. Never select or publish a runtime."""
import argparse
import collections
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools/rapier_ccd_forensics"))
from replay import (RUNTIMES, BACKEND_BUILD, ORIGINAL, TRACE, AUDIT, compare,
                    digest, git, require, write, index, prepare_engine, execute,
                    terminal_report, inspect_engine)

PARENT = "20e3e73aa62dea1a72c2e8ddaaf8c772b09be93f"
TREE = "1d4bfcd6591cc3f4d2b58cf6c3f450fb2f9f3ec2"
DONOR = ROOT / "research/rapier-ccd-causal-correction-003"
TRACE_PATCH = DONOR / "rapier-0.35.1-ccd-causal-trace.patch"
FIX_PATCH = ROOT / "research/rapier-ccd-executable-correction-004/fixed-ball-cuboid.patch"
DYNAMIC_PATCH = HERE / "relative-translated-pair.patch"
WITNESS = HERE / "physical_witness.gd"
MARKED = DONOR / "marked_segment_trace.gd"
SWEEPS = "src/dynamics/ccd/sweeps.rs"
SOLVER = "src/dynamics/ccd/ccd_solver.rs"

def run(args, cwd=ROOT, env=None, timeout=2700):
    print("+", subprocess.list2cmdline([str(x) for x in args]), flush=True)
    subprocess.run([str(x) for x in args], cwd=cwd, env=env, check=True, timeout=timeout)

def source_blob(path):
    return subprocess.check_output(["git", "hash-object", str(path)], text=True).strip()

def trace_summary(text):
    """Fail closed on attribution anomalies; raw logs are authoritative."""
    case = None
    segment = None
    last = -1
    seen = set()
    rows = {}
    issues = []
    events = 0
    outside = 0
    limited = False
    out_of_order = 0
    for line in text.splitlines():
        line = line.strip()
        m = re.fullmatch(r"CCD_CASE_(BEGIN|END) (\d+) (\d+) (\d+)", line)
        if m:
            k = tuple(map(int, m.groups()[1:]))
            if m[1] == "BEGIN":
                if case is not None or k in seen: issues.append("case begin overlap")
                case, segment = k, None
                seen.add(k)
                rows[k] = {"case": list(k), "segments": {}, "events": 0}
            else:
                if case != k or segment is not None: issues.append("case end mismatch")
                case, segment = None, None
            continue
        m = re.fullmatch(r"CCD_SEGMENT_(BEGIN|END) (\d+)", line)
        if m:
            s = int(m[2])
            if m[1] == "BEGIN":
                if case is None or segment is not None: issues.append("segment begin overlap")
                if case is not None:
                    table = rows[case]["segments"]
                    if s != len(table)+1: issues.append("segment sequence mismatch")
                    table[str(s)] = collections.Counter()
                segment = s
            else:
                if case is None or segment != s: issues.append("segment end mismatch")
                segment = None
            continue
        if "CYBERSAND_CCD_TRACE_LIMIT_REACHED" in line:
            limited = True
        m = re.fullmatch(r"CYBERSAND_CCD_TRACE (\d+) ([A-Z_]+)(?: .*)?", line)
        if not m: continue
        seq, kind = int(m[1]), m[2]
        events += 1
        if seq <= last: out_of_order += 1
        last = max(last, seq)
        if case is None or segment is None:
            outside += 1
            continue
        rows[case]["events"] += 1
        rows[case]["segments"][str(segment)][kind] += 1
    expected = {(m,s,w) for m in range(5) for s in (1,2,4,8,16) for w in (1,6)}
    if seen != expected or case is not None or segment is not None:
        issues.append("marker census incomplete")
    if any(len(row["segments"]) != 8*k[1] for k,row in rows.items()):
        issues.append("segment census incomplete")
    if not events: issues.append("no compiled core trace events")
    return {"events":events, "outside_segment":outside, "parallel_sequence_reorders":out_of_order,
            "truncated":limited, "issues":issues,
            "marker_attribution_complete":not issues and not limited and not outside,
            "rows":list(rows.values())}

def campaign(args, report):
    out = args.output.resolve()
    workspace = args.workspace.resolve()
    require(not workspace.exists(), "workspace must be new")
    workspace.mkdir(parents=True)
    require(git("rev-parse", PARENT+"^{tree}") == TREE, "frozen predecessor tree")
    require(git("merge-base", PARENT, "HEAD") == PARENT, "predecessor ancestry")
    changed = git("diff", "--name-only", PARENT, "HEAD").splitlines()
    require(all(p.startswith("research/rapier-ccd-physical-closure-005/") or
                p == ".github/workflows/rapier-ccd-physical-closure-005.yml" for p in changed),
            "unexpected source change")
    report.update(source=git("rev-parse","HEAD"), tree=git("rev-parse","HEAD^{tree}"),
                  predecessor=PARENT, predecessor_tree=TREE)
    platform = "windows" if os.name == "nt" else "linux"
    bn, nn, expected_b, expected_n, expected_e, helper = RUNTIMES[platform]
    backend = json.loads((ROOT/"godot/addons/godot-rapier2d"/bn).read_text())
    native = json.loads((ROOT/"godot/addons/cybersand_native"/nn).read_text())
    require(backend["build_commit"] == BACKEND_BUILD and backend["sha256"] == expected_b,
            "selected backend identity")
    require(native["sha256"] == expected_n and backend["godot_sha256"] == expected_e,
            "native/engine identity")
    for path, sha in backend["source_inputs"].items():
        require(digest(ROOT/path)==sha, "selected production input drift: "+path)
    run([sys.executable, ROOT/"tools/ci/materialize_lfs.py",
         "--expected-source", report["source"], "--output", out/"lfs",
         "--include", backend["artifact"], "--include", native["artifact"],
         "--include", helper], timeout=600)
    if platform=="linux": (ROOT/helper).chmod(0o755)
    require(digest(ROOT/backend["artifact"])==expected_b and digest(ROOT/native["artifact"])==expected_n,
            "retained runtime hash mismatch")
    engine, identity = prepare_engine(args.godot_archive.resolve())
    custody = inspect_engine(engine, identity, platform, expected_e)
    write(out/"engine-custody.json",custody)
    require(custody["accepted"],"engine identity mismatch")
    fixture_hashes = {p:digest(ROOT/p) for p in (ORIGINAL,TRACE)}
    report.update(platform=platform, engine=identity, retained_backend=expected_b,
                  native=expected_n, fixture_hashes=fixture_hashes,
                  patches={p.name:digest(p) for p in (TRACE_PATCH,FIX_PATCH,DYNAMIC_PATCH)})
    stage=workspace/"project"
    shutil.copytree(ROOT/"godot",stage,ignore=shutil.ignore_patterns(".godot"))
    library=stage/Path(backend["artifact"]).relative_to("godot")
    native_library=stage/Path(native["artifact"]).relative_to("godot")
    marked=stage/"tests/ccd004_marked.gd"
    shutil.copy2(MARKED,marked)
    shutil.copy2(WITNESS,stage/"tests/ccd005_witness.gd")
    report["witness_sha256"]=digest(WITNESS)
    report["marked_fixture_sha256"]=digest(marked)
    common=[str(engine),"--headless","--audio-driver","Dummy","--path",str(stage)]
    register=json.loads((AUDIT/"original-register.json").read_text())
    current=out/"campaign.json"
    write(current,report)
    def install(binary, expected):
        require(digest(binary)==expected,"input library digest")
        shutil.copy2(binary,library)
        require(digest(library)==expected and digest(native_library)==expected_n,"staged runtime digest")
    def fixture(label, path, marker, tracing=False):
        prior=os.environ.pop("CYBERSAND_CCD_TRACE",None)
        if tracing: os.environ["CYBERSAND_CCD_TRACE"]="1"
        try:
            receipt=execute(label,common+["--script",path],out,600,marker)
        finally:
            os.environ.pop("CYBERSAND_CCD_TRACE",None)
            if prior is not None: os.environ["CYBERSAND_CCD_TRACE"]=prior
        report["processes"].append(receipt)
        write(current,report)
        require(receipt["status"]=="pass",label+" failed")
        raw=(out/(label+".log")).read_text(errors="replace")
        return terminal_report(raw,marker),raw
    def arm(name,binary,expected,tracing=False):
        install(binary,expected)
        first,_=fixture(name+"-original-a","res://"+ORIGINAL.removeprefix("godot/"),
                        "MECHANICAL_SEGMENT_COLLISION")
        second,_=fixture(name+"-original-b","res://"+ORIGINAL.removeprefix("godot/"),
                         "MECHANICAL_SEGMENT_COLLISION")
        require(first==second,name+" repeated original mismatch")
        observed,raw=fixture(name+"-marked","res://tests/ccd004_marked.gd",
                             "CCD_FORENSICS_SEGMENT_TRACE",tracing)
        result=compare(first,observed,register)
        report["arms"][name]={"sha256":expected,"comparison":result,"repeat_equal":True,
                              "original":first,"completed_segment_trace":observed}
        if tracing: report["causal_trace"]=trace_summary(raw)
        require(digest(library)==expected and digest(native_library)==expected_n,"arm runtime drift")
        write(current,report)
        return first, observed, result

    imported=execute("import",common+["--editor","--quit"],out,600)
    report["processes"].append(imported)
    write(current,report)
    require(imported["status"]=="pass","isolated project import failed")
    def witness(name):
        prior = os.environ.get("CYBERSAND_CCD005_PAIRS")
        os.environ["CYBERSAND_CCD005_PAIRS"] = "1"
        try:
            result,raw=fixture(name+"-witness","res://tests/ccd005_witness.gd","CCD005_WITNESS")
        finally:
            os.environ.pop("CYBERSAND_CCD005_PAIRS",None)
            if prior is not None: os.environ["CYBERSAND_CCD005_PAIRS"]=prior
        require(result["ok"],"extended witness apparatus")
        report.setdefault("witnesses",{})[name]=result
        write(current,report)

    retained=arm("retained",ROOT/backend["artifact"],expected_b)
    require(retained[2]["physical_passes"]==38 and not retained[2]["historical_changes"],
            "retained replay does not reproduce historical outcomes")
    build_workspace=workspace/"selected"
    baseline_dir=out/"baseline-build"
    run([sys.executable,ROOT/"research/rapier-backend-repair-001/build.py",
         "--variant","production-repair","--workspace",build_workspace,
         "--output",baseline_dir,"--godot",engine])
    record=json.loads((baseline_dir/"rapier-build.json").read_text())
    require(record["source_sha"]==report["source"] and record["source_tree"]==report["tree"]
            and record["production_patches_applied"] is True
            and record["core_probe_exit"]==0 and record["join_regression_exit"]==0,
            "fresh selected builder admission")
    require(record["godot_sha256"]==expected_e,"fresh builder engine identity")
    filename=Path(backend["artifact"]).name
    baseline=arm("fresh",baseline_dir/filename,record["artifacts"][filename])
    witness("fresh")
    require(baseline[2]["physical_passes"]==38 and not baseline[2]["historical_changes"],
            "fresh build does not reproduce historical physical register")
    crate=build_workspace/"rapier2d"
    addon=build_workspace/"addon"
    lock=record["build_inputs"]
    require(lock["crate_version"]=="0.35.1" and lock["addon_tag"]=="v0.35.2",
            "selected crate/addon version")
    require(source_blob(crate/SWEEPS)=="c4d301b8d72ee7c3c93cd843d00ee224357392d6",
            "selected sweeps source identity")
    core_before={p:digest(crate/p) for p in (SWEEPS,SOLVER)}
    lock_before=digest(addon/"Cargo.lock")
    require(lock_before==record["resolved_cargo_lock_sha256"],"Cargo.lock identity")
    env=os.environ.copy()
    env.update(lock["release_overrides"])
    env.update(GDRUST_GODOT_BIN=str(engine.resolve()),CARGO_BUILD_JOBS="2",
               CARGO_TARGET_DIR=str(addon/"target"))
    env.pop("CYBERSAND_CCD_TRACE",None)
    def build_variant(name,patch):
        run(["git","apply","--check",patch],crate)
        run(["git","apply",patch],crate)
        changed_core={p:digest(crate/p) for p in core_before}
        dest=out/(name+"-build")
        dest.mkdir()
        receipt={"baseline_manifest_sha256":digest(baseline_dir/"rapier-build.json"),
                 "patch_sha256":digest(patch),"before":core_before,"after":changed_core,
                 "lock_sha256":lock_before,"source":report["source"],"built":False}
        write(dest/"variant.json",receipt)
        run(["cargo","+"+lock["rust_toolchain"],"build","--locked","--release",
             "--features",",".join(lock["features"])],addon,env)
        require(digest(addon/"Cargo.lock")==lock_before,"dependency graph drift")
        output=addon/"target/release"/("godot_rapier.dll" if platform=="windows" else "libgodot_rapier.so")
        binary=dest/filename
        shutil.copy2(output,binary)
        receipt.update(built=True,sha256=digest(binary))
        require(receipt["sha256"]!=record["artifacts"][filename],"variant binary unexpectedly identical to baseline")
        write(dest/"variant.json",receipt)
        return binary,receipt["sha256"]
    traced_binary,traced_sha=build_variant("diagnostic",TRACE_PATCH)
    diagnostic=arm("diagnostic",traced_binary,traced_sha,True)
    report["trace_noninterference"]=diagnostic[:2]==baseline[:2]
    write(current,report)
    require(report["trace_noninterference"],"diagnostic instrumentation changes physical projections")
    require(not report["causal_trace"]["issues"],"trace capture incomplete or invalid")
    run(["git","apply","--check","--reverse",TRACE_PATCH],crate)
    run(["git","apply","--reverse",TRACE_PATCH],crate)
    require({p:digest(crate/p) for p in core_before}==core_before,"diagnostic source restoration")
    candidate_binary,candidate_sha=build_variant("fixed-ball-cuboid",FIX_PATCH)
    candidate=arm("fixed-ball-cuboid",candidate_binary,candidate_sha)
    witness("fixed-ball-cuboid")
    b=index(baseline[2]["rows"]); c=index(candidate[2]["rows"])
    regression=[list(k) for k in b if b[k]["actual_pass"] and not c[k]["actual_pass"]]
    improved=[list(k) for k in b if not b[k]["actual_pass"] and c[k]["actual_pass"]]
    # Outside the circle/fixed-wall domain, require unchanged entire projections.
    unchanged=[list(k) for k in index(baseline[0]["rows"])
               if k[0]!=0 and index(baseline[0]["rows"])[k]!=index(candidate[0]["rows"])[k]]
    report["differential"]={"improved":improved,"regressions":regression,
                            "outside_target_projection_changes":unchanged,
                            "candidate_passes":candidate[2]["physical_passes"]}
    report["candidate_qualified_for_this_corpus"]=bool(improved) and not regression and not unchanged
    write(current,report)
    require(not regression and not unchanged,"candidate regression")
    require(bool(improved),"candidate corrected no original failing case")
    require(candidate[2]["physical_passes"]==48,"frozen CCD004 result not reproduced")
    # Layer the new research patch on the independently qualified fixed-wall arm.
    core_before={p:digest(crate/p) for p in (SWEEPS,SOLVER)}
    dynamic_binary,dynamic_sha=build_variant("relative-translated-pair",DYNAMIC_PATCH)
    prior=os.environ.get("CYBERSAND_CCD005_PAIRS")
    os.environ["CYBERSAND_CCD005_PAIRS"]="1"
    try:
        dynamic=arm("relative-translated-pair",dynamic_binary,dynamic_sha)
    finally:
        os.environ.pop("CYBERSAND_CCD005_PAIRS",None)
        if prior is not None: os.environ["CYBERSAND_CCD005_PAIRS"]=prior
    witness("relative-translated-pair")
    d=index(dynamic[2]["rows"])
    fixed_original=index(candidate[0]["rows"])
    dynamic_original=index(dynamic[0]["rows"])
    report["dynamic_differential"]={
        "improved":[list(k) for k in c if not c[k]["actual_pass"] and d[k]["actual_pass"]],
        "regressions":[list(k) for k in c if c[k]["actual_pass"] and not d[k]["actual_pass"]],
        "outside_dynamic_family_changes":[list(k) for k in c if k[0] not in (2,3) and fixed_original[k]!=dynamic_original[k]],
        "physical_passes":dynamic[2]["physical_passes"]}
    report["dynamic_original_corpus_closed"]=(
        dynamic[2]["physical_passes"]==50 and
        not report["dynamic_differential"]["regressions"] and
        not report["dynamic_differential"]["outside_dynamic_family_changes"])
    write(current,report)
    require(not report["dynamic_differential"]["regressions"] and
            not report["dynamic_differential"]["outside_dynamic_family_changes"],"dynamic regression")
    require(digest(ROOT/backend["artifact"])==expected_b and digest(ROOT/native["artifact"])==expected_n,
            "tracked runtime drift")
    require(all(digest(ROOT/p)==h for p,h in fixture_hashes.items()),"fixture drift")
    require(inspect_engine(engine,identity,platform,expected_e)==custody,"engine drift")
    report["complete"]=True

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot-archive",type=Path,required=True)
    p.add_argument("--workspace",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args()
    a.output.mkdir(parents=True,exist_ok=True)
    report={"schema":"cybersand.ccd005.experiment.v1","arms":{},"processes":[],
            "complete":False,"owner_physical_acceptance":False,"production_selected":False}
    try: campaign(a,report)
    except Exception as e:
        report["error"]=repr(e)
        raise
    finally: write(a.output/"campaign.json",report)

if __name__=="__main__": main()
