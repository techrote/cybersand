#!/usr/bin/env python3
"""Exact-source original tick-zero full lane, not a representation-equivalence claim."""
import argparse, hashlib, json, math, os, shutil, subprocess, sys
from collections import Counter
from pathlib import Path
from original_initial_precommit import fixtures, require, sha, canonical, scientific_mass_properties, scientific_motion, scientific_mass_property_negative_controls
import build_and_run as campaign
from original_motion_campaign import execute_stream
ROOT=campaign.ROOT
sys.path.insert(0,str(ROOT/"tools/preflight"))
from objectshard_original_population import reduce_direct
MARKER="M5_ORIGINAL_COMPACT_RESULT "
SCRIPT="godot/tests/test_object_shard_original_exact_compact.gd"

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
    scientific=scientific_mass_properties(ph,[(a["x"],a["y"]) for a in f["cells"]],f["initial_com_world"])
    motion=scientific_motion(ph,f["velocity_cells_s"]+[f["omega_rad_s"]],f["angle_rad"])
    historical_all=all(checks.values())
    scientific_checks=dict(checks)
    scientific_checks["unit_square_inertia"]=scientific["inertia_exact_binary32"]
    scientific_checks["initial_world_com"]=scientific["world_com"]["pass"]
    scientific_checks["initial_motion"]=motion["pass"]
    scientific_checks["effective_inverse_mass"]=scientific["inverse_mass_exact_binary32"]
    scientific_checks["effective_inverse_inertia"]=scientific["inverse_inertia_exact_binary32"]
    scientific_checks["complete_mass_property_contract"]=scientific["pass"]
    scientific_all=all(scientific_checks.values())
    result["historical_initial_field_checks"]=dict(checks)
    result["historical_all_observed_initial_fields_match"]=historical_all
    result["scientific_mass_properties"]=scientific
    result["scientific_motion"]=motion
    result["scientific_initial_field_checks"]=scientific_checks
    result["all_observed_initial_fields_match"]=scientific_all
    result["full_initial_state"]="PASS" if scientific_all else "FAIL_OR_NOT_PREPARED"
    result["full_trajectory"]="COMPLETED" if record["execution"]=="COMPLETED" and result["clock_check"] and result["complete_census"] else record["execution"]
    result["full_lane_qualification"]="INITIAL_AND_COMPLETED_CUSTODY_CLOCKS_PASS" if scientific_all and result["full_trajectory"]=="COMPLETED" else "NOT_QUALIFIED"
    result["gravity_observation"]={"mechanical":ph.get("gravity_scale",0)*record.get("project_default_gravity",0),"original":f["gravity_cells_s2"][1]}
    result["original_matched_execution"]="NOT_RUN"
    result["qualification"]="FULL LANE ONLY. No compact/native matched initialization, equivalence, or complete original-domain acceptance credit."
    return result

def reduce_compact(terminal,f,digest):
    r=terminal["record"]
    require(r["case_id"]==f["case_id"] and r["fixture_sha256"]==digest and r["representation"]=="compact","Compact case identity")
    initial=r.get("compact_initial")
    out={"case_id":f["case_id"],"execution":r["execution"],"initial":"NOT_QUALIFIED","intervals":len(r["rows"]),"exact_original_matched_execution":"NOT_RUN"}
    if initial is None:
        pre=r.get("compact_preparation",{})
        out["refusal"]=pre.get("outcome",pre.get("reason"))
        out["source_preserved_on_refusal"]=(r.get("refusal_inventory")==r.get("initial_inventory") and r.get("refusal_physical")==r.get("physical") and r.get("refusal_tick")==0 and r.get("refusal_step")==0)
        return out
    require(initial["tick"]==initial["step"]==initial["full_count"]==0 and r["source_retirement"].get("accepted") is True,"Original compact source not retired at zero")
    status=initial["status"];micro=status["microfragment"]
    require(status["microfragment_count"]==1 and micro["active"] and not status["held_inventory"] and not status["pending"],"Compact custody not exclusive")
    expected={(a["x"],a["y"]):[a["material"],a["state_a"],a["state_b"],a["temperature"],1,a["incarnation"],a["birth"],a["due"]] for a in f["cells"]}
    def atoms(observation):
        m=observation["microfragment"];bx,by,w,h=map(int,m["bounds"]);ox,oy=f["storage_origin"]
        got={}
        for atom in m["inventory"]:
            i=int(atom["local_index"]);point=(bx+i%w-ox,by+i//w-oy)
            require(point not in got,"Duplicate compact atom")
            got[point]=[int(atom[k]) for k in ("material","state_a","state_b","temperature","role","incarnation","birth_tick","next_due_tick")]
        return got
    require(atoms(status)==expected,"Exact original compact inventory mismatch")
    require(initial["inventory"]["complete_material_counts"]==r["initial_inventory"]["complete_material_counts"] and not initial["inventory"]["coherent_atoms"] and not initial["inventory"]["held_atoms"],"Full-to-compact custody mismatch")
    ph=initial["physical"];source=r["physical"]
    scientific=scientific_mass_properties(ph,list(expected),f["initial_com_world"])
    motion=scientific_motion(ph,f["velocity_cells_s"]+[f["omega_rad_s"]],f["angle_rad"])
    contract=r.get("compact_preparation",{})
    contract_ok=(contract.get("material_domain")=="inert_redbrick_structural_only" and
                 contract.get("schedule_policy")=="captured_lineage_frozen_no_semantic_processor" and
                 contract.get("semantic_material_processor") is False and
                 contract.get("schedule_equivalence")=="not_required_while_compact")
    checks={"native_schedule":True,"zero_frontier":True,"exclusive_custody":True,"geometry":micro["physical"].get("verified") is True,
            "actual_source_retired":True,"actual_rigid_resource":ph["mode"]==2 and ph["layer"]==ph["mask"]==1,
            "mass":ph["mass"]==f["occupied_cells"],"inertia":near(ph["inertia"],source["inertia"]) and near(ph["inertia"],sum((x+.5-sum(p[0]+.5 for p in expected)/len(expected))**2+(y+.5-sum(p[1]+.5 for p in expected)/len(expected))**2+1/6 for x,y in expected)),
            "com":all(near(x,y) for x,y in zip(ph["world_com"],f["initial_com_world"])),
            "motion":all(near(x,y) for x,y in zip(ph["velocity"],f["velocity_cells_s"]+[f["omega_rad_s"]])) and near(ph["pose"][2],f["angle_rad"]),
            "gravity":near(ph["gravity_scale"]*r["project_default_gravity"],f["gravity_cells_s2"][1]),
            "destination_definition":f["blocked_deposition_cell"] is None}
    historical_all=all(checks.values())
    scientific_checks=dict(checks)
    scientific_checks["inertia"]=scientific["inertia_exact_binary32"] and ph["inertia"]==source["inertia"]
    scientific_checks["com"]=scientific["world_com"]["pass"]
    scientific_checks["motion"]=motion["pass"]
    scientific_checks["effective_inverse_mass"]=scientific["inverse_mass_exact_binary32"]
    scientific_checks["effective_inverse_inertia"]=scientific["inverse_inertia_exact_binary32"]
    scientific_checks["complete_mass_property_contract"]=scientific["pass"]
    scientific_checks["representation_contract"]=contract_ok
    scientific_all=all(scientific_checks.values())
    clock=all(s["tick"]==i and s["step"]==i*f["segments_per_interval"] and s["interval"]==i and s["full_count"]==0 for i,s in enumerate(r["rows"],1))
    custody=all(s["inventory"]["complete_material_counts"]==initial["inventory"]["complete_material_counts"] and atoms(s["status"])==expected for s in r["rows"])
    out.update(initial="PASS" if scientific_all else "FAIL",checks=checks,historical_checks=dict(checks),
               historical_all_checks=historical_all,scientific_mass_properties=scientific,scientific_motion=motion,
               scientific_checks=scientific_checks,clock_check=clock,custody_check=custody,
               representation_contract={"material_domain":contract.get("material_domain"),
                   "schedule_policy":contract.get("schedule_policy"),
                   "semantic_material_processor":contract.get("semantic_material_processor"),
                   "schedule_equivalence":contract.get("schedule_equivalence"),
                   "adjudication":"Frozen due values are lineage while compact; semantic material processing is excluded by admission. Wood, SteelPlate, granular and reactive domains retain a non-compact representation."})
    if r["execution"]=="COMPLETED":require(len(r["rows"])==f["native_intervals"],"Truncated compact trajectory")
    if terminal["full"]:
        full=terminal["full"];reduced=reduce_full(full,f,digest)
        equality=sum(all(a["physical"][key]==b["physical"][key] for key in ("pose","velocity","world_com")) for a,b in zip(r["rows"],full["rows"]) if "physical" in a and "physical" in b)
        out["same_runtime_full"]=reduced
        out["equal_exported_motion_samples"]=equality
        out["full_compact_pair"] = ("COMPLETE_INITIAL_CLOCK_CUSTODY_PASS" if scientific_all and clock and custody and r["execution"]=="COMPLETED" and reduced["full_lane_qualification"]=="INITIAL_AND_COMPLETED_CUSTODY_CLOCKS_PASS" else "NOT_QUALIFIED")
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--native-manifest",type=Path,required=True);p.add_argument("--godot-archive",type=Path,required=True)
    p.add_argument("--platform",choices=("linux","windows"),default="linux")
    p.add_argument("--output",type=Path,required=True);p.add_argument("--shard-count",type=int,default=16);p.add_argument("--shard-index",type=int,default=0)
    p.add_argument("--case-id",action="append",default=[]);p.add_argument("--resume",action="store_true")
    p.add_argument("--segment-probe",action="store_true",help="Read-only selected-step/contact and native-commit observations")
    p.add_argument("--segment-count",type=int,choices=(1,2,4,8,16),help="Separately versioned supplementary schedule; never original-population credit")
    a=p.parse_args();out=a.output.resolve()
    require(a.segment_count is None or a.case_id,"Supplementary schedules require explicit original case IDs")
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
    rapier_manifest=ROOT/("godot/addons/godot-rapier2d/runtime-provenance."+a.platform+".json")
    rapier=load(rapier_manifest);library=ROOT/rapier["artifact"]
    require(sha(library)==rapier["sha256"] and library.stat().st_size==rapier["size"] and sha(godot)==rapier["godot_sha256"] and subprocess.check_output([str(godot),"--version"],text=True).strip()==rapier["godot_version"],"Pinned engine/backend identity")
    require("oid sha256:"+rapier["sha256"] in campaign.git("show","HEAD:"+rapier["artifact"]),"Pinned Rapier pointer")
    target=ROOT/"godot"/native["runtime_path"];shutil.copy2(native["library"],target)
    require(sha(target)==native["runtime_sha256"],"Native overlay mismatch")
    runtime={"platform":a.platform,"source":identity["commit"],"tree":identity["tree"],"native_sha256":native["runtime_sha256"],"native_manifest_sha256":sha(manifest),"engine":engine,"rapier_sha256":rapier["sha256"],"selected_rapier":campaign.qualify.selected_rapier(),"script_sha256":sha(ROOT/SCRIPT),"runner_sha256":sha(Path(__file__)),"historical_reducer_sha256":sha(ROOT/"tools/preflight/objectshard_original_population.py")}
    write(out/"runtime.json",runtime);write(out/"source.json",identity)
    controls=scientific_mass_property_negative_controls()
    write(out/"scientific-mass-property-controls.json",controls)
    cohort=fixtures()
    selected=[(f,d) for i,(f,d) in enumerate(cohort) if (f["case_id"] in a.case_id if a.case_id else i%a.shard_count==a.shard_index)]
    require(not a.case_id or len(selected)==len(set(a.case_id)),"Unknown/duplicate requested case")
    originals=[{"case_id":f["case_id"],"fixture_sha256":d} for f,d in selected]
    population_scope="IMMUTABLE_ORIGINAL_405" if a.segment_count is None else "COHERENT_SEGMENT_CONTROLS_V1"
    if a.segment_count is not None:
        supplementary=[]
        for f,d in selected:
            derived={**f,"case_id":f["case_id"]+"-segment-control-v1-"+str(a.segment_count),
                     "segments_per_interval":a.segment_count,"original_case_id":f["case_id"],
                     "original_fixture_sha256":d,"experiment_version":"coherent-segment-controls-v1"}
            supplementary.append((derived,hashlib.sha256(canonical(derived)).hexdigest()))
        selected=supplementary
    write(out/"selection.json",{"denominator":405,"population_scope":population_scope,
        "original_cases":originals,"case_ids":[f["case_id"] for f,d in selected],
        "segment_probe":a.segment_probe,"original_matched_executions":0})
    prefix=[str(godot),"--headless","--audio-driver","Dummy","--path",str(ROOT/"godot")]
    imp=out/"import";imp.mkdir(exist_ok=True)
    campaign.execute("cold-import",prefix+["--editor","--quit"],imp,600)
    results=[];input_path=ROOT/"godot/m5_original_population_input.json"
    require(not input_path.exists(),"Input overlay already occupied")
    for f,d in selected:
        cid=f["case_id"];folder=out/cid;folder.mkdir(exist_ok=True)
        execution_input={**f,"fixture_sha256":d}
        if a.segment_probe:execution_input["segment_probe"]=True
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
        saved={"case_id":cid,"population_scope":population_scope,"original_case_id":f.get("original_case_id",cid),"original_fixture_sha256":f.get("original_fixture_sha256",d),"fixture_sha256":d,"execution_input_sha256":input_digest,"runtime":runtime,"original_matched_execution":"NOT_RUN","reduction":None}
        try:
            receipt,log=execute_stream(prefix+["--script","res://tests/test_object_shard_original_exact_compact.gd","--","--rapier-production-owned"],folder,240,"case",MARKER)
            saved.update(process=receipt,log_sha256=sha(log))
            require(receipt["joined"] and not receipt.get("timed_out") and not receipt["diagnostics"] and receipt["returncode"] in (0,1) and receipt["terminal_count"]==1,"Engine process not independently admissible")
            with log.open(encoding="utf-8") as stream: terminal=next(json.loads(l[len(MARKER):]) for l in stream if l.startswith(MARKER))
            require(receipt["returncode"]==int(bool(terminal["failures"])),"Engine terminal mismatch")
            saved["engine_failures"]=terminal["failures"]
            saved["reduction"]=reduce_compact(terminal,f,d)
            require(sha(target)==native["runtime_sha256"] and sha(library)==rapier["sha256"] and sha(godot)==rapier["godot_sha256"],"Runtime moved")
        except (ValueError,KeyError,TypeError,IndexError,StopIteration,RuntimeError) as exc:
            saved["apparatus_failure"]=str(exc);saved["reduction"]=None
        finally:
            input_path.unlink(missing_ok=True)
        write(finished,saved);results.append(saved)
        write(out/"progress.json",{"results":results,"exact_original_matched_executions":0})
        r=saved.get("reduction") or {}
        print("ORIGINAL_COMPACT_CASE "+json.dumps({"case_id":cid,"initial":r.get("initial"),"execution":r.get("execution"),"intervals":r.get("intervals",0),"refusal":r.get("refusal"),"pair":r.get("full_compact_pair"),"equal":r.get("equal_exported_motion_samples"),"error":saved.get("apparatus_failure")}),flush=True)
    require(campaign.source()==identity,"Actual source moved")
    summary={"runtime":runtime,"population_scope":population_scope,"segment_probe":a.segment_probe,"selected":len(selected),"receipts":len(results),"actual_reduced":sum(r["reduction"] is not None for r in results),"compact_initial_pass":sum((r["reduction"] or {}).get("initial")=="PASS" for r in results),"full_compact_pair_pass":sum((r["reduction"] or {}).get("full_compact_pair")=="COMPLETE_INITIAL_CLOCK_CUSTODY_PASS" for r in results),"exact_original_matched_executions":0,"results":results}
    write(out/"summary.json",summary)
    print("ORIGINAL_COMPACT_SHARD "+json.dumps({k:v for k,v in summary.items() if k not in ("results","runtime")}),flush=True)
    require(summary["actual_reduced"]==len(selected),"Some actual engine apparatus failed; retained all receipts")
if __name__=="__main__":main()
