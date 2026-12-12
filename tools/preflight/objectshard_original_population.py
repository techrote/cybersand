#!/usr/bin/env python3
"""Original authored-state probes; exact matched status stays NOT_RUN.

Uses #959's immutable R5 source, native and selected engine verification.
Direct World authoring is not a substitute for a proved compact/debris transfer.
"""
import argparse
import hashlib
import importlib.util
import json
import math
import shutil
import sys
from pathlib import Path
from objectshard_science import R5, TREE, require, sha, load, write, canonical, plan

HERE = Path(__file__).resolve().parent
MARKER = "M5_ORIGINAL_POPULATION_RESULT "
TRACE_MARKER = "M5_0291_BOUNDARY "
ORIGINAL = "M5-v1-0291-32-compact-43-rest"
HISTORY = HERE.parent.parent / "docs/audits/objectshard-scientific-performance-preflight-001/original405-register.json"

def authored(root):
    from common_register import FIXTURE, register
    # register() verifies exact committed Git blob and immutable denominator.
    reg = register()
    spec = importlib.util.spec_from_file_location("original_fixture_preflight002", FIXTURE)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    fixtures = list(module.cases())
    expected = {r["case_id"]: r["fixture_sha256"] for r in reg["cases"]}
    old = load(HISTORY)
    require(len(old["case_rows"]) == len(expected) == len(fixtures) == 405, "Historical denominator differs")
    hist = {r["case_id"]: r for r in old["case_rows"]}
    require(len(hist) == 405 and set(hist) == set(expected), "Historical identities differ")
    rows = []
    for f in fixtures:
        cid = f["case_id"]
        digest = hashlib.sha256(canonical(f)).hexdigest()
        require(digest == expected[cid] == hist[cid]["fixture_sha256"], "Original fixture differs: "+cid)
        # Keep the original bytes unchanged; derived preparation metadata outside.
        rows.append({"fixture": f, "fixture_sha256": digest, "historical": hist[cid],
                     "original_matched_execution": "NOT_RUN",
                     "direct_preparation": "NOT_RUN"})
    return rows

def near(a, b):
    # Frozen common_subset uses 1e-5 for mechanical floating-point readback.
    # Never used for occupancy, state, schedule, mass custody or claim predicates.
    return isinstance(a, (int,float)) and math.isfinite(a) and abs(a-b)<1e-5

def reduce_direct(record, f, digest):
    require(record["case_id"] == f["case_id"] and record["fixture_sha256"] == digest, "Terminal identity mismatch")
    require(record["representation"] == "full", "Unexpected representation")
    expected_points = {(a["x"],a["y"]):a for a in f["cells"]}
    checks = {"reset":record.get("reset") is True}
    for key in ("terrain_before","authored","terrain_after"):
        report=record.get(key,{})
        checks[key] = report.get("cells_checked")==f["world_region"][2]*f["world_region"][3] and report.get("differences")==[]
    edits=record.get("edits",[])
    checks["authored_edit_receipts"] = len(edits)==len(expected_points) and all(e["receipt"].get("ok") is True for e in edits)
    checks["zero_temporal_frontier"] = record.get("initial_tick")==0 and record.get("initial_frontier",{}).get("tick")==0 and record.get("initial_frontier",{}).get("step")==0
    checks["one_full_owner"] = record.get("body_count")==1 and record.get("admission",{}).get("accepted") is True
    payload=record.get("payload",{})
    physical=record.get("physical",{})
    snapshot=record.get("snapshot",{})
    actual={}
    if payload.get("accepted") and payload.get("source") and payload.get("bounds"):
        x,y,w,h=payload["bounds"]
        x,y,w,h=map(int,(x,y,w,h))
        for atom in payload["source"]["atoms"]:
            idx=int(atom["source_index"])
            point=(x+idx%w-f["storage_origin"][0],y+idx//w-f["storage_origin"][1])
            require(point not in actual,"Duplicate full atom")
            actual[point]=atom
    checks["exact_atom_coordinates"] = set(actual)==set(expected_points)
    checks["exact_atom_material_state"] = checks["exact_atom_coordinates"] and all(
        all(int(actual[p][k])==int(a[k]) for k in ("material","state_a","state_b","temperature")) and int(actual[p]["role"])==1
        for p,a in expected_points.items())
    checks["exact_atom_schedule"] = checks["exact_atom_coordinates"] and all(
        all(int(actual[p][k])==int(a[v]) for k,v in (("incarnation","incarnation"),("birth_tick","birth"),("next_due_tick","due")))
        for p,a in expected_points.items())
    n=len(expected_points)
    cx=sum(x+.5 for x,y in expected_points)/n; cy=sum(y+.5 for x,y in expected_points)/n
    inertia=sum((x+.5-cx)**2+(y+.5-cy)**2+1/6 for x,y in expected_points)
    checks["unit_square_mass"] = physical.get("mass")==n
    checks["unit_square_inertia"] = near(physical.get("inertia"),inertia)
    checks["initial_world_com"] = len(physical.get("world_com",[]))==2 and all(near(a,b) for a,b in zip(physical["world_com"],f["initial_com_world"]))
    checks["initial_motion"] = len(physical.get("velocity",[]))==3 and all(near(a,b) for a,b in zip(physical["velocity"],f["velocity_cells_s"]+[f["omega_rad_s"]])) and near(physical.get("pose",[None,None,None])[2],f["angle_rad"])
    checks["destination_preparation"] = f["blocked_deposition_cell"] is None
    checks["full_payload_non_authority"] = payload.get("owns_material") is False and payload.get("schema")=="cybersand.m5.full-payload-observation.v1"
    # Rectangle cover in body-local coordinates must equal exact occupied unit cells.
    # Shape transforms and extents are integral/half-integral; no occupancy epsilon.
    covered={}
    try:
        for shape in physical["shapes"]:
            hx,hy=shape["half_extents"]; a,b,c,d,x,y=shape["transform"]
            require(shape["type"]==4 and [a,b,c,d]==[1,0,0,1],"Nonrectangular direct shape")
            bounds=[x-hx,y-hy,2*hx,2*hy]
            require(all(float(v).is_integer() for v in bounds),"Nonlattice shape")
            sx,sy,sw,sh=map(int,bounds)
            require(sw>0 and sh>0,"Empty shape")
            for yy in range(sy,sy+sh):
                for xx in range(sx,sx+sw):
                    p=(xx+int(snapshot["origin_x"])-f["storage_origin"][0],yy+int(snapshot["origin_y"])-f["storage_origin"][1])
                    covered[p]=covered.get(p,0)+1
        checks["exact_structural_shape"] = set(covered)==set(expected_points) and all(v==1 for v in covered.values())
    except (KeyError,TypeError,ValueError):
        checks["exact_structural_shape"]=False
    rows=record.get("rows",[])
    require(len(rows)<=f["native_intervals"],"Excess trajectory")
    frontier=record.get("initial_frontier",{})
    clocks=all(r["interval"]==i and r["tick"]==frontier["tick"]+i and r["step"]==frontier["step"]+i*f["segments_per_interval"] for i,r in enumerate(rows,1))
    initial=record.get("initial_inventory",{}).get("complete_material_counts")
    custody=initial is not None and all(r["inventory"].get("complete_material_counts")==initial for r in rows)
    if record["execution"]=="COMPLETED":
        require(len(rows)==f["native_intervals"],"Truncated completed case")
    return {"initial_field_checks":checks,"all_observed_initial_fields_match":all(checks.values()),
            "expected_mass":n,"expected_inertia":inertia,"completed_intervals":len(rows),
            "clock_check":clocks if rows else None,"complete_census":custody if rows else None,
            "execution":record["execution"],"derived_warm_empty":record.get("derived_warm_empty",False),"original_matched_execution":"NOT_RUN",
            "qualification":"DIRECT_FULL_LANE_ONLY; compact/debris paired initial state, effective laws and original ownership lineage not established"}

def reduce_trace(log, terminal, entry):
    from reduce_original_native import reduce_pair
    pair, executions=reduce_pair(terminal["records"],entry)
    phases=[]
    with log.open(encoding="utf-8") as stream:
        for line in stream:
            if line.startswith(TRACE_MARKER):
                phases.append(json.loads(line[len(TRACE_MARKER):]))
    require(phases,"No actual boundary observations")
    # Both controls must run through the actual frozen protocol. Keep raw records.
    native_phases=[p for p in phases if p["representation"]=="native"]
    full_phases=[p for p in phases if p["representation"]=="full"]
    require(native_phases and full_phases,"Missing separate actual representation controls")
    hits=[p for p in native_phases if p["mask"]!=0 and int(p["cell"].get("material",-1))==43]
    revoked=[p for p in native_phases if int(p.get("debris",{}).get("revoked",0))>0]
    compact=lambda p: {k:p[k] for k in ("representation","phase","tick","step","mask","cell","debris","solver")}
    return {"pair":pair,"executions":executions,"boundary_count":len(phases),"native_boundaries":len(native_phases),"full_boundaries":len(full_phases),
            "first_mask":compact(hits[0]) if hits else None,
            "first_revoked":compact(revoked[0]) if revoked else None,
            "original_matched_execution":"NOT_RUN","physical_correction":"NONE",
            "scope":"Unmodified original partial lane, added boundary observation only. No occupancy epsilon."}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--archive",type=Path,required=True)
    p.add_argument("--godot-archive",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--platform",choices=("linux","windows"),default="linux")
    p.add_argument("--shard-index",type=int,default=0)
    p.add_argument("--shard-count",type=int,default=48)
    p.add_argument("--trace0291",action="store_true")
    p.add_argument("--warm-empty",action="store_true",help="Separate derived tick-one parent-free authoring; no exact credit")
    p.add_argument("--resume",action="store_true")
    a=p.parse_args()
    root,out=a.root.resolve(),a.output.resolve()
    require(not (a.trace0291 and a.warm_empty),"Derived warm-up cannot alter original 0291 trace")
    require(0<=a.shard_index<a.shard_count<=405,"Invalid shard")
    require(not out.exists() or a.resume,"Existing output requires --resume")
    out.mkdir(parents=True,exist_ok=True)
    sys.path.insert(0,str(root/"tools/objectshard_m5/synthesis_qualification"))
    import build_and_run as campaign
    from original_motion_campaign import execute_stream
    identity=campaign.source()
    require(campaign.ROOT.resolve()==root and identity["commit"]==R5 and identity["tree"]==TREE,"Frozen R5 source required")
    rows=authored(root)
    historical,entries,_=plan(root)
    selection=[r for i,r in enumerate(rows) if (r["fixture"]["case_id"]==ORIGINAL if a.trace0291 else i%a.shard_count==a.shard_index)]
    write(out/"register.json",{"source":R5,"tree":TREE,"denominator":405,"exact_original_matched_executions":0,"rows":rows})
    write(out/"selection.json",{"ids":[r["fixture"]["case_id"] for r in selection],"trace0291":a.trace0291,"derived_warm_empty":a.warm_empty})
    require(a.archive is not None and a.godot_archive is not None, "Pinned runtime inputs required")
    arch = a.archive.resolve()
    q = arch / (a.platform + "-engine")
    manifest = arch / (a.platform + "-native") / "native-candidate.json"
    native = campaign.native_runtime.verify(root, manifest, a.platform)
    require(load(q/"source.json") == identity == load(manifest.parent/"m5-source-inputs.json"), "Complete source/supplement mismatch")
    qualified = load(q/"engine-campaign.json")
    previous = load(q/"runtime-identity.json")
    require(qualified["ok"] is True and qualified["source"] == R5 and qualified["tree"] == TREE and
            qualified["native_runtime_sha256"] == native["runtime_sha256"] == previous["native"]["runtime_sha256"], "Qualification/runtime mismatch")
    godot, engine = campaign.qualify.prepare_engine(a.godot_archive.resolve())
    require(engine == previous["engine"] and campaign.qualify.selected_rapier() == previous["selected_rapier"], "Engine/selected backend changed")
    prov = root / "godot/addons/godot-rapier2d" / ("runtime-provenance."+a.platform+".json")
    rapier = load(prov); library = root / rapier["artifact"]
    require(sha(prov) == previous["rapier_manifest_sha256"] and
            sha(library) == rapier["sha256"] == qualified["rapier_runtime_sha256"] and
            library.stat().st_size == rapier["size"] and sha(godot) == rapier["godot_sha256"], "Rapier byte identity mismatch")
    target = root / "godot" / native["runtime_path"]
    shutil.copy2(native["library"], target)
    require(sha(target) == native["runtime_sha256"], "Native overlay mismatch")
    runtime = {"native":native["runtime_sha256"],"rapier":rapier["sha256"],"engine":engine,
               "source":R5,"tree":TREE,"qualification_sha256":sha(q/"engine-campaign.json")}
    write(out/"runtime.json",runtime)
    prefix = [str(godot),"--headless","--audio-driver","Dummy","--path",str(root/"godot")]
    imp = out / "import"
    imp.mkdir(exist_ok=True)
    result = campaign.qualify.execute("cold-import",prefix+["--editor","--quit"],imp,600)
    require(result["status"]=="pass", "Cold import failed")

    saved_results=[]
    script_names=["m5_original_population_trace_driver.gd","m5_original_population_trace_owner.gd"] if a.trace0291 else ["m5_original_population_direct.gd"]
    apparatus={name:(HERE/name).read_bytes() for name in script_names}
    apparatus_hashes={name:hashlib.sha256(data).hexdigest() for name,data in apparatus.items()}
    runner_hash=sha(Path(__file__))
    for row in selection:
        f=row["fixture"]; cid=f["case_id"]; digest=row["fixture_sha256"]
        folder=out/cid; folder.mkdir(exist_ok=True)
        actual_input=canonical({**f,"fixture_sha256":digest,"derived_warm_empty":a.warm_empty})
        input_sha=hashlib.sha256(actual_input).hexdigest()
        done=folder/"reduction.json"; logfile=folder/"actual-case.log"
        if a.resume and done.exists():
            saved=load(done)
            require(saved["runtime"]==runtime and saved["fixture_sha256"]==digest and saved["case_id"]==cid and
                    saved["apparatus"]==apparatus_hashes and saved["runner_sha256"]==runner_hash and saved["execution_input_sha256"]==input_sha and
                    saved["log_sha256"]==sha(logfile),"Resume custody mismatch")
            saved_results.append(saved)
            continue
        if logfile.exists():
            i=1
            while (folder/("previous-attempt-%03d"%i)).exists(): i+=1
            previous=folder/("previous-attempt-%03d"%i); previous.mkdir()
            for file in list(folder.iterdir()):
                if file.is_file(): file.rename(previous/file.name)
        paths={root/"godot"/name:data for name,data in apparatus.items()}
        if not a.trace0291:
            paths[root/"godot/m5_original_population_input.json"]=actual_input
        require(not any(path.exists() for path in paths),"Supplemental apparatus path occupied")
        try:
            for path,data in paths.items(): path.write_bytes(data)
            command=prefix+["--script","res://"+script_names[0],"--","--rapier-production-owned"]
            receipt,log=execute_stream(command,folder,2400,"case",MARKER)
            require(log==logfile or log.resolve()==logfile.resolve(),"Unexpected raw log location")
            require(receipt["joined"] and not receipt.get("timed_out") and not receipt["diagnostics"] and
                    receipt["returncode"] in (0,1) and receipt["terminal_count"]==1,"Actual engine process incomplete")
            with log.open(encoding="utf-8") as stream:
                terminal=next(json.loads(line[len(MARKER):]) for line in stream if line.startswith(MARKER))
            require(receipt["returncode"]==int(bool(terminal["failures"])),"Terminal/process mismatch")
            reduced=reduce_trace(log,terminal,entries["native"][cid]) if a.trace0291 else reduce_direct(terminal["record"],f,digest)
            require(campaign.source()==identity and sha(target)==native["runtime_sha256"] and sha(library)==rapier["sha256"] and sha(godot)==engine["binary_sha256"],"Runtime/source moved")
            saved={"case_id":cid,"fixture_sha256":digest,"runtime":runtime,"apparatus":apparatus_hashes,
                   "runner_sha256":runner_hash,"execution_input_sha256":input_sha,"log_sha256":sha(log),"process":receipt,"engine_failures":terminal["failures"],
                   "reduction":reduced,"original_matched_execution":"NOT_RUN"}
            write(done,saved); saved_results.append(saved)
        finally:
            for path in paths: path.unlink(missing_ok=True)
        write(out/"progress.json",{"results":saved_results,"exact_original_matched_executions":0})
    observed={r["case_id"]:r["reduction"] for r in saved_results}
    for row in rows:
        if row["fixture"]["case_id"] in observed: row["direct_preparation"]=observed[row["fixture"]["case_id"]]
    write(out/"register.json",{"source":R5,"tree":TREE,"denominator":405,"exact_original_matched_executions":0,"rows":rows})
    write(out/"summary.json",{"selected":len(selection),"observed":len(saved_results),"results":saved_results,
          "exact_original_matched_executions":0,"original_denominator":405,"owner_acceptance":False})
if __name__=="__main__":
    main()
