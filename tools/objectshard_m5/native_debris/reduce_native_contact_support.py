#!/usr/bin/env python3
"""Independent actual-engine native contact, support, custody and motion oracle.

This successor tests explicit ambient translating releases and completed native
hard support. It does not claim rigid-body CCD or automatic waking of retired
material. The historical immediate-contact controls remain in the native probe.
"""
from __future__ import annotations
import argparse
from collections import Counter
import copy
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "synthesis_qualification"))
from canonical import digest_value, integer, require
from metrics import timing
from reduce_engine import close, grid_integer, reduce_source_partition, reduce_transfer, vector
from reduce_lifecycle import counts
from reduce_renaissance_native import direct_claims, motion, owner_identity, snapshot_payload

MARKER = "M5_RENAISSANCE_NATIVE_CONTACT "
MATERIALS = (7,43,62)
FIELDS = ("material","state_a","state_b","temperature","role","incarnation")


def physical(row, source, expected_resource=None, expected_space=None):
    resource, space = digest_value(row["resource"]), digest_value(row["space"])
    require(min(resource,space)>0 and row["mode"]==2, "Missing actual selected full resource")
    if expected_resource is not None:
        require(resource==expected_resource and space==expected_space, "Full source resource/space changed")
    payload=snapshot_payload(source); width=integer(source["width"],"source width",1,16384)
    cells={(index%width,index//width) for index,value in payload.items() if value[4]==1}
    close(row["mass"],len(cells),"actual unit-square source mass")
    expected_pose=[source[k] for k in ("position_x","position_y","rotation","vx","vy","angular_velocity")]
    for got,wanted in zip(vector(row["pose"],6,"actual full pose"),expected_pose):
        close(got,wanted,"actual full pose")
    covered=Counter()
    require(isinstance(row["geometry"],list) and 0<len(row["geometry"])<=512, "Actual full geometry absent")
    for shape in row["geometry"]:
        require(digest_value(shape["shape"])>0 and shape["type"]==4 and
                vector(shape["basis"],4,"shape basis")==[1,0,0,1], "Rotated/scaled or invalid installed rectangle")
        x,y,w,h=[grid_integer(v,"actual rectangle") for v in vector(shape["rectangle"],4,"actual rectangle")]
        require(w>0 and h>0 and w*h<=16384,"Actual source rectangle invalid")
        covered.update((xx,yy) for yy in range(y,y+h) for xx in range(x,x+w))
    require(set(covered)==cells and all(v==1 for v in covered.values()), "Actual full shape differs from complete payload")
    return resource,space


def complete(row, expected_source, expected_census):
    source=row["source"]
    require(digest_value(source["id"])==digest_value(expected_source["id"]) and
            digest_value(source["generation"])==digest_value(expected_source["generation"]) and
            snapshot_payload(source)==snapshot_payload(expected_source), "Retained complete source payload/identity changed")
    require(source.get("geometry_pending") is False and
            digest_value(source["geometry_revision"])==digest_value(source["applied_physics_revision"]),
            "Retained geometry is not acknowledged")
    readback=row["material_readback"]; coherent=readback["coherent"]
    require(len(coherent)==1 and coherent[0]["owns_inventory"] is True and
            digest_value(coherent[0]["id"])==digest_value(source["id"]) and
            digest_value(coherent[0]["generation"])==digest_value(source["generation"]) and
            not readback["held_inventory"], "Complete one-body/holder custody differs")
    values=coherent[0]["materials"]
    if isinstance(values,str): values=json.loads(values)
    actual=source["materials"]
    if isinstance(actual,str): actual=json.loads(actual)
    require(values==actual,"Independent coherent material arrays disagree")
    census=counts(readback["native_material_counts"])
    for material in values:
        integer(material,"coherent material",0,255)
        if material: census[material]+=1
    require(census==counts(row["material_counts"])==expected_census,"Complete per-material census does not close")
    return counts(readback["native_material_counts"])


def command(row, source_id, expected_impulse):
    require(row["kind"]=="impulse" and digest_value(row["body_id"])==source_id and row["torque"]==0,
            "Unexpected owner command/target")
    for got,wanted in zip(vector(row["impulse"],2,"one-shot impulse"),expected_impulse):
        close(got,wanted,"actual requested impulse")


def reduce_case(row):
    material=integer(row["material"],"structural material",1,255)
    require(material in MATERIALS and row["geometry"] in ("wall","ceiling"),"Unregistered actual contact input")
    ceiling=row["geometry"]=="ceiling"
    require(row["case_id"]=="M5-R3-native-supported-contact-%d-%s"%(material,row["geometry"]) and
            row["mechanical_segments"]==4,"Changed actual contact specimen identity")
    # These exact roots keep the thin obstacle in actual native terrain.
    barrier={(x,36) for x in range(0,101)} if ceiling else {(60,y) for y in range(10,220)}
    got_barrier=set()
    for cell in row["barrier"]:
        at=(grid_integer(cell["x"],"barrier x"),grid_integer(cell["y"],"barrier y")); actual=cell["actual"]
        require(at in barrier and at not in got_barrier and actual.get("ok") is True and actual.get("owner")=="World" and
                cell["stored_material"]==actual["material"]==1 and actual["state_a"]==actual["state_b"]==0 and
                actual["temperature"]==200,"Actual thin barrier tuple differs")
        got_barrier.add(at)
    require(got_barrier==barrier,"Incomplete actual thin barrier")
    initial=row["initial_source"]; initial_payload=snapshot_payload(initial)
    require(len(initial_payload)==19 and all(p[:5]==(material,0,0,200,1) for p in initial_payload.values()),
            "Initial actual source material domain differs")
    source_id=digest_value(initial["id"]); resource,space=physical(row["initial_physical"],initial)
    moving=row["before_cut"]; moving_payload=snapshot_payload(moving)
    require(moving_payload==initial_payload and digest_value(moving["id"])==source_id,
            "Owner launch changed source material")
    physical(row["moving_physical"],moving,resource,space)
    velocity=[0.0,-420.0] if ceiling else [420.0,0.0]
    command(row["launch_command"],source_id,[19*v for v in velocity])
    require(row["launch_receipt"].get("accepted") is True,"Actual owner impulse interval failed")
    for axis,(position,key) in enumerate((("position_x","vx"),("position_y","vy"))):
        close(moving[position],initial[position]+velocity[axis]/60,"completed translated parent position")
        close(moving[key],velocity[axis],"completed translating parent velocity")
    require(moving["rotation"]==moving["angular_velocity"]==0,"Unsupported parent spin/rotation")
    cut=integer(row["cut_index"],"actual cut index",0,16383)
    after_cut=row["after_cut"]; after_cut_payload=snapshot_payload(after_cut)
    require(row["cut_receipt"].get("ok") is True and cut in moving_payload and
            after_cut_payload=={k:v for k,v in moving_payload.items() if k!=cut},
            "Actual authored cut is not exactly one source payload sink")
    for key in ("material_revision","geometry_revision","topology_revision"):
        require(digest_value(after_cut[key])>digest_value(moving[key]),"Actual cut revision did not advance")
    transfer=row["transfer"]
    source=reduce_source_partition(transfer,"translating_native",MATERIALS)
    reduced=reduce_transfer(transfer,"translating_native",MATERIALS)
    require(source["count"]==9 and source["resource"]==resource and source["space"]==space and
            source["tick"]==row["launch_tick"]+1 and transfer["dynamic"] is True and
            all(atom["material"]==material for atom in source["capture"]["atoms"]),
            "Actual transfer differs from this translated source/frontier")
    captured_before={atom["source_index"]:tuple(atom[k] for k in FIELDS) for atom in source["source_before"]}
    captured_after={atom["source_index"]:tuple(atom[k] for k in FIELDS) for atom in source["source_after"]}
    require(captured_before==after_cut_payload,"Canonical transfer captured a different post-cut source")
    before=row["before"]; retained=before["source"]
    require(snapshot_payload(retained)==captured_after and len(captured_after)==9,"Retained actual source differs from canonical debit")
    expected=[0]*256; expected[1]=2048+len(barrier); expected[material]=18
    native_expected=list(expected); native_expected[material]=9
    require(complete(before,retained,expected)==native_expected,"Native credit census differs")
    physical(before["physical"],retained,resource,space)
    identity=owner_identity(transfer)
    claims=motion(transfer); observed=direct_claims(before)
    require(claims==observed and owner_identity(before["status"])==identity and len(claims)==9,
            "Actual initial motion cohort differs from native transfer")
    credits={(c["x"],c["y"]):c["material"] for c in transfer["native_credit"]}
    require({item[0]:item[2] for item in claims.values()}==credits,"Fresh claims do not describe actual native credit")
    expected_q=(0,-1792) if ceiling else (1792,0)
    require(all(item[1]==expected_q and item[2]==material for item in claims.values()),
            "Inherited native q256 velocity differs from actual source motion")
    require(before["tick"]==source["tick"] and before["physics_step"]==4 and
            digest_value(before["status"]["debris"]["intervals"])==0,"Admission advanced shared time")
    command(row["stop_command"],source_id,[-9*before["physical"]["pose"][3],-9*before["physical"]["pose"][4]])
    samples=row["samples"]; require(isinstance(samples,list) and 1<=len(samples)<=240,"Missing bounded actual contact intervals")
    admitted=set(claims); previous=claims; retired=set(); contacts=0; updates=0; unsupported=0; payload_reads=0
    barrier_contacts=0; unsupported_barrier_contacts=0
    owner_us=[]; native_us=[]; motion_us=[]; publication_us=[]; max_dx=0; max_dy=0

    for offset,sample in enumerate(samples,1):
        require(sample["tick"]==source["tick"]+offset and sample["physics_step"]==before["physics_step"]+offset*4 and
                sample["status"]["tick"]==sample["tick"] and digest_value(sample["status"]["debris"]["intervals"])==offset and
                owner_identity(sample["status"])==identity, "Missing/duplicated shared native/mechanical interval")
        require(complete(sample,retained,expected)==native_expected, "Native material changed during inert contact")
        physical(sample["physical"],sample["source"],resource,space)
        require(abs(sample["physical"]["pose"][3])<0.001 and abs(sample["physical"]["pose"][4])<0.001 and
                abs(sample["physical"]["pose"][5])<0.001, "One-shot brake did not retain a stationary source")
        observed=direct_claims(sample)
        require(set(observed)<=set(previous) and not set(observed).intersection(retired) and
                all(value[2]==material for value in observed.values()),"Unknown, resurrected or changed native claim")
        retired.update(set(previous)-set(observed))
        lane=sample["status"]["debris"]
        require(digest_value(lane["deposited"])==len(retired) and digest_value(lane["admitted"])==len(admitted) and
                digest_value(lane["updates"])-updates==len(previous),
                "Motion/deposition/loaded-update counts do not close")
        delta=digest_value(lane["contacts"])-contacts
        require(0<=delta<=len(previous) and sample["contacts_delta"]==delta,"Actual contact counter differs")
        contacts+=delta; updates=digest_value(lane["updates"])
        active_points={value[0] for value in observed.values()}
        for cell in sample["native_readback"]:
            serial=digest_value(cell["serial"]); point,velocity_q,_=observed[serial]
            require(cell["owner"]=="World" and cell["stored_material"]==material,"Claim lacks actual native ownership")
            prior=previous[serial][0]
            max_dx=max(max_dx,abs(point[0]-prior[0])); max_dy=max(max_dy,abs(point[1]-prior[1]))
            require(abs(point[0]-prior[0])<=8 and abs(point[1]-prior[1])<=9,"Observed finite-cell motion exceeds declared bound")
            if ceiling:
                require(point[1]>=37 and point[0] in (24,25,26),"Native matter crosses the actual thin ceiling")
            else:
                require(point[0]<=59,"Native matter crosses the actual thin side wall")
            below=cell["below"]
            require(below.get("ok") is True and below.get("owner")=="World" and
                    below["material"]==cell["below_stored"] and cell["below_mask"]==0,
                    "Completed lower-support native observation differs")
            if delta>0 and velocity_q==(0,0) and cell["below_stored"]==0:
                unsupported+=1
            probe=tuple(grid_integer(v,"barrier probe coordinate") for v in vector(cell["barrier_point"],2,"barrier probe"))
            require(probe==(point[0],point[1]-1) if ceiling else probe==(point[0]+1,point[1]),
                    "Actual barrier probe is not immediately ahead")
            barrier_actual=cell["barrier_actual"]
            require(barrier_actual.get("ok") is True and barrier_actual.get("owner")=="World" and
                    barrier_actual["material"]==cell["barrier_stored"] and cell["barrier_mask"]==0,
                    "Actual immediate barrier-neighbor storage differs")
            adjacent=(point[1]==37 and 4<=point[0]<=100) if ceiling else (point[0]==59 and 10<=point[1]<=190)
            toward=previous[serial][1][1]<0 if ceiling else previous[serial][1][0]>0
            if delta>0 and velocity_q==(0,0) and adjacent and toward:
                require(cell["barrier_stored"]==1 and probe in barrier,
                        "Claim stops at intended barrier without actual adjacent Wall")
                barrier_contacts+=1
                if cell["below_stored"]==0 or (point[0],point[1]+1) in active_points:
                    unsupported_barrier_contacts+=1
        previous=observed; payload_reads+=len(observed)
        owner_us.append(integer(sample["interval_usec"],"loaded owner microseconds",0,(1<<63)-1))
        native_us.append(digest_value(lane["native_ns"])/1000)
        motion_us.append(digest_value(lane["motion_ns"])/1000)
        publication_us.append(digest_value(lane["publication_ns"])/1000)
    final=row["final"]
    require(final["status"]==samples[-1]["status"] and final["tick"]==samples[-1]["tick"] and
            final["physics_step"]==samples[-1]["physics_step"] and not motion(final["status"]) and
            retired==admitted,"Final actual native lifecycle incomplete")
    require(complete(final,retained,expected)==native_expected,"Final complete material census differs")
    physical(final["physical"],final["source"],resource,space)
    require(unsupported==row["unsupported_retained_observations"] and unsupported>0,
            "No independently observed unsupported zero-velocity claim was retained")
    require(barrier_contacts==row["barrier_contact_observations"] and barrier_contacts>0 and
            unsupported_barrier_contacts==row["unsupported_barrier_retention_observations"] and
            unsupported_barrier_contacts>0,
            "Dense native peer contacts do not establish the intended actual Wall contact/support witness")
    lane=final["status"]["debris"]
    require(digest_value(lane["unsupported_contacts"])>0 and
            digest_value(lane["qualified_support_contacts"])>=9 and
            digest_value(lane["withdrawn_support_contacts"])==0,
            "Completed support-law counters differ from this inert actual contact domain")
    deposited={}
    for cell in row["deposited"]:
        point=(grid_integer(cell["x"],"deposit x"),grid_integer(cell["y"],"deposit y"))
        require(point not in deposited and cell["owner"]=="World" and
                (cell["material"],cell["state_a"],cell["state_b"],cell["temperature"],cell["mask"],cell["below_mask"])==
                (material,0,0,200,0,0) and 217<=point[1]<=219,
                "Missing/substituted/protected or still suspended final native payload")
        require(point[0] in (24,25,26) if ceiling else point[0]<=59,
                "Retired native matter crossed the actual thin barrier")
        deposited[point]=cell
    require(len(deposited)==9,"Complete actual final native partition is not nine cells")
    for (x,y),cell in deposited.items():
        require((y==219 and cell["below_material"]==1) or
                ((x,y+1) in deposited and cell["below_material"]==material),
                "Final native retirement lacks actual hard support")
    require(contacts>0 and max(max_dx,max_dy)>=6,"Contact fixture lacks actual high-speed motion")
    inherited_residual=[source["pose"][3+i]*256/60-expected_q[i] for i in range(2)]
    return {"case_id":row["case_id"],"material":material,"geometry":row["geometry"],
            "actual_canonical_transfer":reduced,"source_launch":"actual same-space one-shot impulse",
            "source_brake":"actual same-space one-shot impulse after release",
            "native_velocity_q256":list(expected_q),"inherited_velocity_residual_q256":inherited_residual,
            "native_cells":9,"ordinary_full_bodies":1,"complete_material_custody":"PASS",
            "actual_thin_barrier_crossings":0,"retained_unsupported_observations":unsupported,
            "actual_adjacent_wall_contact_observations":barrier_contacts,
            "unsupported_after_actual_wall_contact":unsupported_barrier_contacts,
            "completed_hard_support_deposition":"PASS","completed_intervals":len(samples),
            "independent_active_payload_readbacks":payload_reads,
            "maximum_observed_cell_displacement":[max_dx,max_dy],
            "admission_usec":integer(row["admission_usec"],"actual admission microseconds",0,(1<<63)-1),
            "owner_interval":timing(owner_us,"loaded direct owner call; diagnostics excluded"),
            "native_world_tick":timing(native_us,"nested owner scope; do not add to owner interval"),
            "native_motion":timing(motion_us,"nested owner scope"),
            "native_publication":timing(publication_us,"nested owner scope"),
            "source_runtime_custody":"MATCHED_EXTERNAL_BUILD_REQUIRED",
            "general_rigid_body_ccd":"NOT_CLAIMED","automatic_retired_material_wake":"NOT_SUPPORTED"}


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures")==[] and
            report.get("canonical_405_matched_cases")=="NOT_RUN","Actual supplementary contact process failed or is misclassified")
    records=report["records"]
    require(isinstance(records,list) and len(records)==6,"Six actual material/contact cases required")
    cases=[reduce_case(row) for row in records]
    require({(r["material"],r["geometry"]) for r in cases}==
            {(material,geometry) for material in MATERIALS for geometry in ("wall","ceiling")},
            "Missing/duplicate material/contact input")
    return {"schema":"cybersand.m5.native-completed-support-reduction.v1","ok":True,"cases":cases,
            "physical_scope":"finite-cell native approximation with completed local hard support",
            "historical_control":"separate native probe retains point and immediate-contact failures",
            "disposition":"EXPERIMENTAL_DRAFT_HOLD"}


def adverse_controls(report):
    reduce_report(report)
    def retired_barrier_crossing(value):
        # Move the entire final rightmost supported column across the wall,
        # preserving its census and internal stack so support alone cannot catch it.
        cells=value["records"][0]["deposited"]
        rightmost=max(cell["x"] for cell in cells)
        for cell in cells:
            if cell["x"]==rightmost: cell["x"]=61
    mutations={
        "wrong_source_translation":lambda r:r["records"][0]["moving_physical"]["pose"].__setitem__(3,0),
        "rotated_installed_rectangle":lambda r:r["records"][0]["initial_physical"]["geometry"][0].update(basis=[0,1,-1,0]),
        "invented_source_material":lambda r:r["records"][0]["transfer"]["native_credit"][0].update(material=7),
        "missing_actual_barrier":lambda r:r["records"][0]["barrier"].pop(),
        "false_actual_barrier_payload":lambda r:r["records"][0]["barrier"][0]["actual"].update(material=0),
        "changed_actual_native_payload":lambda r:r["records"][0]["samples"][0]["native_readback"][0].update(temperature=201),
        "changed_motion_identity":lambda r:r["records"][0]["samples"][0]["status"]["motion"][0].update(serial="999999"),
        "false_completed_below_support":lambda r:r["records"][0]["samples"][0]["native_readback"][0].update(below_stored=1),
        "duplicated_native_interval":lambda r:r["records"][0]["samples"][0].update(tick=0),
        "duplicated_mechanical_interval":lambda r:r["records"][0]["samples"][0].update(physics_step=0),
        "unacknowledged_retained_geometry":lambda r:r["records"][0]["samples"][0]["source"].update(geometry_pending=True),
        "omitted_loaded_update":lambda r:r["records"][0]["samples"][0]["status"]["debris"].update(updates="0"),
        "changed_source_brake":lambda r:r["records"][0]["stop_command"].update(impulse=[0,0]),
        "unsupported_final_deposit":lambda r:r["records"][0]["deposited"][0].update(y=100),
        "lost_final_native_material":lambda r:r["records"][0]["deposited"].pop(),
        "hidden_claim_revocation":lambda r:r["records"][0]["final"]["status"]["debris"].update(revoked="1"),
        "false_completed_support_counter":lambda r:r["records"][0]["final"]["status"]["debris"].update(unsupported_contacts="0"),
        "peer_contacts_substituted_for_wall":lambda r:r["records"][0].update(barrier_contact_observations=0),
        "unsupported_wall_retention_removed":lambda r:r["records"][0].update(unsupported_barrier_retention_observations=0),
        "false_barrier_probe_material":lambda r:r["records"][0]["samples"][0]["native_readback"][0]["barrier_actual"].update(material=255),
        "retired_material_crossed_barrier":retired_barrier_crossing,
    }
    result=[]
    for name,mutate in mutations.items():
        changed=copy.deepcopy(report); mutate(changed)
        try: reduce_report(changed)
        except (ValueError,KeyError,TypeError,IndexError):
            result.append({"case":name,"refused":True})
        else: raise ValueError("Adverse contact evidence accepted: "+name)
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path); parser.add_argument("--output",type=Path)
    args=parser.parse_args(); text=args.input.read_text(encoding="utf-8")
    if text.lstrip().startswith("{"): report=json.loads(text)
    else:
        rows=[json.loads(line.split(MARKER,1)[1]) for line in text.splitlines() if MARKER in line]
        require(len(rows)==1,"Exactly one actual contact report required"); report=rows[0]
    result=reduce_report(report); result["adverse_controls"]=adverse_controls(report)
    encoded=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if args.output: args.output.write_text(encoded,encoding="utf-8")
    else: print(encoded,end="")


if __name__=="__main__":
    main()
