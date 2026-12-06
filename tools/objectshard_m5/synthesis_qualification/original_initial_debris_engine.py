#!/usr/bin/env python3
"""Exact-source original tick-zero full lane, not a representation-equivalence claim."""
import argparse, hashlib, json, math, os, shutil, subprocess, sys
from collections import Counter
from pathlib import Path
from original_initial_precommit import fixtures, require, sha, canonical
from ballistic_science import OriginalBallisticError
import build_and_run as campaign
from original_motion_campaign import execute_stream
ROOT=campaign.ROOT
sys.path.insert(0,str(ROOT/"tools/preflight"))
from objectshard_original_population import reduce_direct
MARKER="M5_ORIGINAL_DEBRIS_RESULT "
SCRIPT="godot/tests/test_object_shard_original_exact_debris.gd"

def load(p):
    return json.loads(Path(p).read_text(encoding="utf-8"))
def write(p,obj):
    p=Path(p);p.parent.mkdir(parents=True,exist_ok=True)
    tmp=p.with_suffix(p.suffix+".tmp");tmp.write_text(json.dumps(obj,indent=2,sort_keys=True)+"\n",encoding="utf-8");tmp.replace(p)
def near(a,b):
    # Existing common-subset readback bound. No occupancy tolerance.
    return isinstance(a,(int,float)) and math.isfinite(a) and abs(a-b)<1e-5

def reduce_full(record,f,digest):
    result=reduce_direct(record,f,digest)
    checks=result["initial_field_checks"]
    checks["ordinary_zero_tick_refused"]=record.get("ordinary_zero_tick_attachment",{}).get("ok") is False
    checks["explicit_fixture_attach"]=record.get("original_fixture_attach",{}).get("ok") is True
    ph=record.get("physical",{});payload=record.get("payload",{});source=payload.get("source",{})
    checks["actual_rigid_resource"]=ph.get("mode")==2 and ph.get("layer")==ph.get("mask")==1 and ph.get("direct_state_available") is True and bool(int(ph.get("resource_id",0))) and bool(int(ph.get("space_id",0)))
    checks["observed_gravity"]=near(ph.get("gravity_scale",0)*record.get("project_default_gravity",0),f["gravity_cells_s2"][1])
    checks["native_full_custody"]=source.get("owns_inventory") is True and int(payload.get("completed_tick",-1))==0 and int(payload.get("physics_step",-1))==0 and int(payload.get("pose_serial",-1))==0 and int(payload.get("owner_generation",0))>0 and int(payload.get("world_incarnation",0))>0
    inventory=record.get("initial_inventory",{})
    expected=Counter()
    for t in f["terrain_regions"]:
        expected[int(t["material"])]+=t["rect"][2]*t["rect"][3]
    expected[f["material_id"]]+=f["occupied_cells"]
    counts=inventory.get("complete_material_counts",[])
    checks["initial_complete_census"]=bool(counts) and {i:int(v) for i,v in enumerate(counts) if i and v}==dict(expected)
    checks["no_extra_custodian"]=not inventory.get("held_atoms") and not inventory.get("micro_atoms") and len(inventory.get("coherent_atoms",[]))==f["occupied_cells"]
    # Actual installed hard terrain rectangles, not rendered/proposed terrain.
    hard=set()
    for t in f["terrain_regions"]:
        if t["material"]!=1:continue
        x,y,w,h=t["rect"]
        hard.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    cover=Counter()
    try:
        for tile in record["installed_terrain"]:
            require(tile["mode"]==0 and tile["layer"]==tile["mask"]==1 and tile["pose"]==[0,0,0],"Terrain resource")
            for shape in tile["shapes"]:
                hx,hy=shape["half_extents"];a,b,c,d,x,y=shape["transform"]
                require(shape["type"]==4 and [a,b,c,d]==[1,0,0,1],"Terrain rectangle")
                bounds=[x-hx,y-hy,2*hx,2*hy]
                require(all(float(v).is_integer() for v in bounds),"Nonlattice terrain")
                xx,yy,w,h=map(int,bounds)
                require(w>0 and h>0,"Empty terrain rectangle")
                for y in range(yy,yy+h):
                    for x in range(xx,xx+w):cover[x,y]+=1
        checks["actual_hard_terrain_cover"]=cover==Counter({p:1 for p in hard})
    except (KeyError,ValueError,TypeError):
        checks["actual_hard_terrain_cover"]=False
    checks["original_destination_definition"]=f["blocked_deposition_cell"] is None
    result["all_observed_initial_fields_match"]=all(checks.values())
    result["full_initial_state"]="PASS" if all(checks.values()) else "FAIL_OR_NOT_PREPARED"
    result["full_trajectory"]="COMPLETED" if record["execution"]=="COMPLETED" and result["clock_check"] and result["complete_census"] else record["execution"]
    result["full_lane_qualification"]="INITIAL_AND_COMPLETED_CUSTODY_CLOCKS_PASS" if all(checks.values()) and result["full_trajectory"]=="COMPLETED" else "NOT_QUALIFIED"
    result["gravity_observation"]={"mechanical":ph.get("gravity_scale",0)*record.get("project_default_gravity",0),"original":f["gravity_cells_s2"][1]}
    result["original_matched_execution"]="NOT_RUN"
    result["qualification"]="FULL LANE ONLY. No compact/native matched initialization, equivalence, or complete original-domain acceptance credit."
    return result

def reduce_debris(terminal,f,digest,ballistic=False):
    r=terminal["record"]
    require(r["case_id"]==f["case_id"] and r["fixture_sha256"]==digest and r["representation"]=="native_debris","Debris identity")
    out={"case_id":f["case_id"],"execution":r["execution"],"intervals":len(r["rows"]),"original_matched_execution":"NOT_RUN"}
    init=r["initial"];expected={(f["storage_origin"][0]+a["x"],f["storage_origin"][1]+a["y"]):[a["material"],a["state_a"],a["state_b"],a["temperature"]] for a in f["cells"]}
    def cellmap(s):
        got={}
        for a in s["cells"]:
            p=(a["x"],a["y"]);require(p not in got,"Duplicate native cell")
            got[p]=[a["material"],a["state_a"],a["state_b"],a["temperature"]]
        return got
    require(init["tick"]==init["step"]==init["full_count"]==0 and cellmap(init)==expected and r["authored"]["differences"]==[],"Actual original native authored World differs")
    total=init["inventory"]["complete_material_counts"]
    require(not init["inventory"]["coherent_atoms"] and not init["inventory"]["micro_atoms"] and not init["inventory"]["held_atoms"],"Unexpected material owner")
    receipt=r["debris_admission"]
    if not receipt.get("accepted",False):
        out["refusal"]=receipt.get("reason",receipt.get("outcome"))
        out["source_preserved"]=r["final"]==init
        return out
    require(f["angle_rad"]==f["omega_rad_s"]==0,"Angular rigid state silently discarded")
    law="original_60_ballistic" if ballistic else "original_60_residual"
    require(receipt.get("gravity_law")==law and int(receipt["gravity_q_numerator"])==64 and int(receipt["gravity_q_denominator"])==15 and receipt["q_scale"]==256 and receipt["owns_material"] is False,"Corrected native motion law identity")
    status=init["status"];claims=status["motion"]
    q=receipt["initial_velocity_q"]
    original_error=OriginalBallisticError(f["velocity_cells_s"],q) if ballistic else None
    require(len(claims)==len(expected) and {tuple(a["position"]) for a in claims}==set(expected) and all(a["velocity_q"]==q and a["material"]==f["material_id"] for a in claims),"Actual initial native motion claims differ")
    represented=[v*60/256 for v in q];gravity=(int(receipt["gravity_q_numerator"])/int(receipt["gravity_q_denominator"]))*60*60/256
    out.update(initial_native_world="PASS",represented_velocity_cells_s=represented,original_velocity_cells_s=f["velocity_cells_s"],
               exact_linear_motion=represented==f["velocity_cells_s"],represented_gravity_cells_s2=gravity,original_gravity_cells_s2=f["gravity_cells_s2"][1],same_applied_gravity=gravity==f["gravity_cells_s2"][1],rigid_atom_schedule="NOT_REPRESENTED")
    protected=[];clock=True;census=True;claim_ledger=True;gravity_residual=True;prev_serials={int(a["serial"]) for a in claims}
    initial_by_id={int(a["serial"]):a for a in claims}
    free_flight_checks=0;momentum_checks=0
    for i,s in enumerate(r["rows"],1):
        clock=clock and s["tick"]==i and s["step"]==i*f["segments_per_interval"] and s["interval"]==i
        census=census and s["inventory"]["complete_material_counts"]==total
        observed=cellmap(s);status=s["status"];stats=status["debris"];active=status.get("motion",[])
        ids={int(a["serial"]) for a in active}
        claim_ledger=claim_ledger and len(ids)==len(active)==int(stats["active"]) and ids<=prev_serials and int(stats["admitted"])==int(stats["deposited"])+int(stats["revoked"])+len(ids)
        gravity_residual=gravity_residual and stats.get("gravity_law")==law and int(stats.get("gravity_numerator",-1))==64 and int(stats.get("gravity_denominator",-1))==15
        if not ballistic:
            gravity_residual=gravity_residual and int(stats.get("gravity_residual",-1))==(64*i)%15
        if ballistic:
            require(sum(int(a["velocity_q"][0]) for a in active)==sum(int(stats[k]) for k in ("launch_x","contact_x","revoked_x")),"Selected-engine x momentum closure")
            require(sum(int(a["velocity_q"][1]) for a in active)==sum(int(stats[k]) for k in ("launch_y","gravity_y","clamp_y","contact_y","revoked_y")),"Selected-engine y momentum closure")
            momentum_checks+=1
        for claim in active:
            point=tuple(claim["position"]);require(point in observed and observed[point][0]==claim["material"],"Native claim missing actual material")
            if ballistic:
                qx,qy=map(int,claim["subcell_position_q"]);vx,vy=map(int,claim["velocity_q"])
                vr,pr=int(claim["velocity_residual"]),int(claim["position_residual"])
                require((qx//256,qy//256)==point and abs(vr)<=7 and abs(pr)<=960,"Selected-engine residual custody")
                b=initial_by_id[int(claim["serial"])];x0,y0=map(int,b["subcell_position_q"]);u0,v0=map(int,b["velocity_q"])
                if int(stats["contacts"])==0 and v0*15+64*i<=2048*15:
                    require(vy*15+vr==v0*15+64*i,"Selected-engine exact ballistic velocity")
                    require(qy*1920+pr==y0*1920+1920*v0*i+4096*i*i and qx==x0+u0*i,"Selected-engine exact ballistic displacement")
                    original_error.observe(i,[x0,y0],[qx,qy],pr,point)
                    free_flight_checks+=1
        for cell in s["cells"]:
            if cell["mask"]:protected.append([i,cell["x"],cell["y"],cell["mask"]])
        prev_serials=ids
    if r["execution"]=="COMPLETED_CORRECTED_NATIVE_LAW":require(len(r["rows"])==f["native_intervals"],"Truncated native trajectory")
    out.update(clock_check=clock,complete_census=census,claim_ledger=claim_ledger,gravity_residual_check=gravity_residual,protected_observations=protected,
               free_flight_checks=free_flight_checks,momentum_checks=momentum_checks,motion_law=law,
               original_state_error=original_error.result() if original_error else None,
               qualification="CORRECTED NATIVE TRANSLATIONAL LAW; EXACT 60 CELLS/S2 MEAN ACCELERATION; NO RIGID ANGULAR EQUIVALENCE")
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--native-manifest",type=Path,required=True);p.add_argument("--godot-archive",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True);p.add_argument("--shard-count",type=int,default=16);p.add_argument("--shard-index",type=int,default=0)
    p.add_argument("--case-id",action="append",default=[]);p.add_argument("--resume",action="store_true")
    p.add_argument("--ballistic",action="store_true")
    p.add_argument("--platform",choices=["linux","windows"],default="linux")
    a=p.parse_args();out=a.output.resolve()
    require(0<=a.shard_index<a.shard_count<=405,"Invalid shard")
    require(not out.exists() or a.resume,"Existing output requires --resume")
    out.mkdir(parents=True,exist_ok=True)
    identity=campaign.source()
    require(campaign.ROOT==ROOT,"Wrong actual source")
    manifest=a.native_manifest.resolve()
    native=campaign.native_runtime.verify(ROOT,manifest,a.platform)
    campaign.verify_include_manifest(identity,native["manifest"])
    require(load(manifest.parent/"m5-source-inputs.json")==identity,"Complete source supplement differs")
    build=load(manifest.parent/"build-custody.json")
    require(build.get("ok") is True and build["source"]==identity["commit"] and build["tree"]==identity["tree"] and build["native_manifest_sha256"]==sha(manifest) and build["m5_source_inputs_sha256"]==sha(manifest.parent/"m5-source-inputs.json") and build["native_runtime_sha256"]==native["runtime_sha256"],"Native build custody")
    godot,engine=campaign.qualify.prepare_engine(a.godot_archive.resolve());godot=Path(godot).resolve()
    rapier_manifest=ROOT/"godot/addons/godot-rapier2d"/("runtime-provenance."+a.platform+".json")
    rapier=load(rapier_manifest);library=ROOT/rapier["artifact"]
    require(sha(library)==rapier["sha256"] and library.stat().st_size==rapier["size"] and sha(godot)==rapier["godot_sha256"] and subprocess.check_output([str(godot),"--version"],text=True).strip()==rapier["godot_version"],"Pinned engine/backend identity")
    require("oid sha256:"+rapier["sha256"] in campaign.git("show","HEAD:"+rapier["artifact"]),"Pinned Rapier pointer")
    target=ROOT/"godot"/native["runtime_path"];shutil.copy2(native["library"],target)
    require(sha(target)==native["runtime_sha256"],"Native overlay mismatch")
    runtime={"source":identity["commit"],"tree":identity["tree"],"native_sha256":native["runtime_sha256"],"native_manifest_sha256":sha(manifest),"engine":engine,"rapier_sha256":rapier["sha256"],"selected_rapier":campaign.qualify.selected_rapier(),"script_sha256":sha(ROOT/SCRIPT),"runner_sha256":sha(Path(__file__)),"historical_reducer_sha256":sha(ROOT/"tools/preflight/objectshard_original_population.py")}
    runtime["diagnostic_motion_law"]="original_60_ballistic" if a.ballistic else "original_60_residual"
    runtime["platform"]=a.platform
    write(out/"runtime.json",runtime);write(out/"source.json",identity)
    cohort=fixtures()
    selected=[(f,d) for i,(f,d) in enumerate(cohort) if (f["case_id"] in a.case_id if a.case_id else i%a.shard_count==a.shard_index)]
    require(not a.case_id or len(selected)==len(set(a.case_id)),"Unknown/duplicate requested case")
    write(out/"selection.json",{"denominator":405,"case_ids":[f["case_id"] for f,d in selected],"original_matched_executions":0})
    prefix=[str(godot),"--headless","--audio-driver","Dummy","--path",str(ROOT/"godot")]
    imp=out/"import";imp.mkdir(exist_ok=True)
    campaign.execute("cold-import",prefix+["--editor","--quit"],imp,600)
    results=[];input_path=ROOT/"godot/m5_original_population_input.json"
    require(not input_path.exists(),"Input overlay already occupied")
    for f,d in selected:
        cid=f["case_id"];folder=out/cid;folder.mkdir(exist_ok=True)
        execution_input={**f,"fixture_sha256":d}
        if a.ballistic:execution_input["diagnostic_motion_law"]="original_60_ballistic"
        actual_input=canonical(execution_input);input_digest=hashlib.sha256(actual_input).hexdigest()
        finished=folder/"reduction.json";logfile=folder/"actual-case.log"
        if a.resume and finished.exists():
            old=load(finished)
            require(old["runtime"]==runtime and old["fixture_sha256"]==d and old["execution_input_sha256"]==input_digest and old["log_sha256"]==sha(logfile),"Resume custody")
            if old.get("reduction") is not None:
                results.append(old);continue
        if logfile.exists():
            n=1
            while (folder/("previous-attempt-%03d"%n)).exists():n+=1
            archive=folder/("previous-attempt-%03d"%n);archive.mkdir()
            for item in list(folder.iterdir()):
                if item.is_file():item.rename(archive/item.name)
        input_path.write_bytes(actual_input)
        saved={"case_id":cid,"fixture_sha256":d,"execution_input_sha256":input_digest,"runtime":runtime,"original_matched_execution":"NOT_RUN","reduction":None}
        try:
            receipt,log=execute_stream(prefix+["--script","res://tests/test_object_shard_original_exact_debris.gd","--","--rapier-production-owned"],folder,240,"case",MARKER)
            saved.update(process=receipt,log_sha256=sha(log))
            require(receipt["joined"] and not receipt.get("timed_out") and not receipt["diagnostics"] and receipt["returncode"] in (0,1) and receipt["terminal_count"]==1,"Engine process not independently admissible")
            with log.open(encoding="utf-8") as stream: terminal=next(json.loads(l[len(MARKER):]) for l in stream if l.startswith(MARKER))
            require(receipt["returncode"]==int(bool(terminal["failures"])),"Engine terminal mismatch")
            saved["engine_failures"]=terminal["failures"]
            saved["reduction"]=reduce_debris(terminal,f,d,a.ballistic)
            require(sha(target)==native["runtime_sha256"] and sha(library)==rapier["sha256"] and sha(godot)==rapier["godot_sha256"],"Runtime moved")
        except (ValueError,KeyError,TypeError,IndexError,StopIteration,RuntimeError) as exc:
            saved["apparatus_failure"]=str(exc);saved["reduction"]=None
        finally:
            input_path.unlink(missing_ok=True)
        write(finished,saved);results.append(saved)
        write(out/"progress.json",{"results":results,"exact_original_matched_executions":0})
        r=saved.get("reduction") or {}
        print("ORIGINAL_DEBRIS_CASE "+json.dumps({"case_id":cid,"initial":r.get("initial_native_world"),"execution":r.get("execution"),"intervals":r.get("intervals",0),"refusal":r.get("refusal"),"clock":r.get("clock_check"),"census":r.get("complete_census"),"error":saved.get("apparatus_failure")}),flush=True)
    require(campaign.source()==identity,"Actual source moved")
    corrected_completed=sum((r["reduction"] or {}).get("execution")=="COMPLETED_CORRECTED_NATIVE_LAW" for r in results)
    summary={"runtime":runtime,"selected":len(selected),"receipts":len(results),"actual_reduced":sum(r["reduction"] is not None for r in results),"native_initial_pass":sum((r["reduction"] or {}).get("initial_native_world")=="PASS" for r in results),"corrected_law_completed":corrected_completed,"distinct_law_completed":corrected_completed,"free_flight_checks":sum((r["reduction"] or {}).get("free_flight_checks",0) for r in results),"momentum_checks":sum((r["reduction"] or {}).get("momentum_checks",0) for r in results),"census_failures":sum((r["reduction"] or {}).get("complete_census") is False for r in results),"claim_failures":sum((r["reduction"] or {}).get("claim_ledger") is False for r in results),"protected_failures":sum(bool((r["reduction"] or {}).get("protected_observations")) for r in results),"exact_original_matched_executions":0,"results":results}
    write(out/"summary.json",summary)
    print("ORIGINAL_DEBRIS_SHARD "+json.dumps({k:v for k,v in summary.items() if k not in ("results","runtime")}),flush=True)
    require(summary["actual_reduced"]==len(selected),"Some actual engine apparatus failed; retained all receipts")
if __name__=="__main__":main()
