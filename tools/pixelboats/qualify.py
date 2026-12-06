#!/usr/bin/env python3
"""Run source-bound Pixelboats witnesses through the existing Godot watchdogs.

Candidate manifests do not replace published runtime provenance. A development
run is explicitly non-qualifying and cannot authorize the Windows package.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import execution_policy
import run_godot_regressions as runner
import run_workbench_actor_qualification as custody
from sustained_science import verify_sustained_loading

FOCUSED = ("test_pixelboats_worker", "test_pixelboats_water_driver", "test_pixelboats_lab_campaign", "test_pixelboats_harbour_rescue", "test_pixelboats_reef_recovery",
           "test_pixelboats_hydromechanics", "test_pixelboats_maritime_hydrodynamics", "test_pixelboats_maritime_science", "test_pixelboats_pose_publication", "test_pixelboats_towing", "test_pixelboats_workbench",
           "test_pixelboats_canvas_contract", "test_pixelboats_checkpoint", "test_pixelboats_pressure_checkpoint", "test_pixelboats_pressure_voyage",
           "test_pixelboats_renaissance_contracts", "test_pixelboats_flooding", "test_pixelboats_marine_flooding", "test_pixelboats_breach_aperture", "test_pixelboats_breach_head", "test_pixelboats_pressure_bulk_flooding", "test_pixelboats_pressure_bulk_mechanics", "test_pixelboats_pressure_workbench", "test_pixelboats_marine_operations", "test_pixelboats_trench_navigation", "test_pixelboats_submerged_navigation", "test_pixelboats_trench_workbench", "test_pixelboats_voyage_dialog", "test_pixelboats_voyage_migration", "test_pixelboats_marine_voyage", "test_pixelboats_maritime_workbench", "test_pixelboats_maritime_equipment",
           "test_pixelboats_renaissance_mechanics", "test_pixelboats_legacy_import", "test_pixelboats_cruise", "test_pixelboats_rectangle_sweep",
           "test_pixelboats_hydro_geometry", "test_pixelboats_hydro_cavities", "test_pixelboats_actor_canvas",
           "test_pixelboats_large_world_native", "test_pixelboats_flooding_workbench",
           "test_pixelboats_voyage", "test_pixelboats_voyage_principal", "test_pixelboats_render_pending",
           "test_pixelboats_large_world_display", "test_pixelboats_large_world_display_compact", "test_pixelboats_large_world")
REGRESSIONS = ("test_workbench_actor_catalog", "test_workbench_input",
               "test_workbench_physics_play", "test_workbench_wave",
               "test_workbench_wave_spill", "test_workbench_water_composition_native",
               "test_workbench_actor_composition_native")


# The sealed package is built only after the complete Windows source matrix.
# Re-extraction reruns every inherited application regression and all boating
# witnesses except the two long native/physical campaigns on identical bytes.
# Principal graphical operation and separate-process principal persistence remain
# mandatory here; the full source matrix still requires the complete journey.
PACKAGED_FOCUSED = tuple(name for name in FOCUSED if name not in
                        ("test_pixelboats_large_world_native", "test_pixelboats_large_world"))

VOYAGE_CASES = ("test_pixelboats_voyage", "test_pixelboats_voyage_principal")
DISPLAY_CASES = ("test_pixelboats_large_world_display", "test_pixelboats_large_world_display_compact")
MARITIME_HULLS = tuple("pixelboat_" + name for name in
    ("motor", "skiff", "barge", "hydrocraft", "flood_test", "rescue", "tug", "survey", "platform"))
LAB_SCHEDULES = tuple(zip(("static_equilibrium","pump_oscillation","unweight_reentry","anchored_thrust",
    "constraint_overload","ballast_redistribution","payload_release","drogue_stability","progressive_flooding",
    "flooding_recovery","compound_excitation"),(900,1200,720,720,480,1020,600,900,1800,1560,1080)))

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def driver_identity() -> dict[str, str]:
    paths = subprocess.check_output(["git", "ls-files", "-z", "--", "tools/pixelboats"], cwd=ROOT).decode().split("\0")
    return {name: sha(ROOT / name) for name in sorted(filter(None, paths))}


def completion(name: str, output: str) -> dict:
    if name == "test_pixelboats_reef_recovery":
        prefix="PIXELBOATS_REEF_RECOVERY_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        footers=re.findall(r"^PIXELBOATS_REEF_RECOVERY: (\d+) checks, 0 failures$",output,re.M)
        if len(rows)!=1 or len(footers)!=1:
            raise ValueError("Unique complete actual Reef grounding and refloating receipts are required")
        row=rows[0];operation=row.get("operation",{})
        # 21 direct recovery assertions, four fixed phase-closure checks and one finish check.
        # Snapshot custody checks and inherited host assertions add a variable population.
        if row.get("suite")!="pixelboats_reef_recovery" or row.get("passed") is not True or row.get("failures")!=[] \
                or type(row.get("checks")) is not int or row["checks"]<26 or row["checks"]!=int(footers[0]) \
                or row.get("headless") is not True or row.get("rendered_fps") is not None \
                or not re.fullmatch(r"[0-9a-f]{40}",str(row.get("source_revision",""))) \
                or not re.fullmatch(r"[0-9a-f]{64}",str(row.get("native_sha256",""))) \
                or operation.get("scene")!="reef_passage" or operation.get("extent")!=[1024,512] or operation.get("sea")!=297 \
                or any(operation.get(key) is not True for key in ("completed","exact_water","original_roster","ordinary_f9_controls")) \
                or operation.get("water_quantity")!=15035310 or operation.get("final_water_quantity")!=15035310:
            raise ValueError("Original authored Reef, ordinary engineering and exact whole-World custody must complete")
        ids=operation.get("original_body_ids",[])
        if not isinstance(ids,list) or len(ids)!=11 or any(type(n) is not int or n<=0 for n in ids) \
                or len(set(ids))!=11 or operation.get("final_body_ids")!=ids:
            raise ValueError("All eleven original physical body identities must survive recovery")
        def finite(value):return type(value) in (int,float) and math.isfinite(value)
        def point(value):return isinstance(value,list) and len(value)==2 and all(finite(n) for n in value)
        initial=operation.get("initial_casualty",{});settings=initial.get("flood_settings",{})
        if initial.get("body_count")!=5 or initial.get("water_mass")!=0 or initial.get("gravity_multiplier")!=1 \
                or initial.get("parameters",{}).get("ballast")!=3 or initial.get("parameters",{}).get("thrust_multiplier")!=0 \
                or settings.get("breach_a")!=0 or settings.get("breach_b")!=.45 \
                or settings.get("breach_b_x")!=23 or settings.get("breach_b_y")!=-4.5 \
                or operation.get("aperture_local")!=[23,-4.5] or not finite(operation.get("aperture_geometry_clearance")) \
                or operation["aperture_geometry_clearance"]<=1:
            raise ValueError("The original passive dry casualty must flood through its real exposed authored aperture")
        for cargo in (operation.get("initial_cargo",{}),operation.get("final_cargo",{})):
            if cargo.get("instance_id")!=3 or cargo.get("model")!="reference_barrel" or not finite(cargo.get("mass")) \
                    or abs(cargo["mass"]-2.6)>1e-5 or not point(cargo.get("position")) or cargo["position"][1]<=317:
                raise ValueError("The same dense original salvage body must remain physical and submerged")
        phases=operation.get("phases",[])
        if not isinstance(phases,list) or len(phases)!=2:
            raise ValueError("Both complete grounding and ordinary repair/refloating phases are required")
        for phase,label in zip(phases,("damaged flooding and grounding","repair, bilge and physical refloating")):
            if phase.get("label")!=label or phase.get("requested_ticks")!=1200 \
                    or any(type(phase.get(key)) is not int or phase[key]<minimum for key,minimum in
                        (("physical_ticks",1200),("native_ticks",1199),("settled_observations",300),("observed_native_completions",1))) \
                    or phase.get("exact_water") is not True or phase.get("water_quantity")!=15035310 \
                    or type(phase.get("terrain_contact_frames")) is not int or not 0<=phase["terrain_contact_frames"]<=phase["settled_observations"] \
                    or any(not finite(phase.get(key)) for key in ("settled_mean_y","settled_mean_speed","peak_terrain_contact_impulse","maximum_water_mass")):
                raise ValueError("Every original1200-tick phase and late300 physical observations must retain exact Water")
            body=phase.get("body",{});machinery=phase.get("machinery",{});parameters=machinery.get("parameters",{})
            if body.get("instance_id")!=2 or body.get("model")!="pixelboat_skiff" or body.get("controller")!={} \
                    or body.get("force_limit")!=0 or not point(body.get("position")) or not point(body.get("linear_velocity")) \
                    or machinery.get("body_count")!=5 or machinery.get("gravity_multiplier")!=1 \
                    or parameters.get("ballast")!=3 or parameters.get("thrust_multiplier")!=0 \
                    or not finite(machinery.get("water_mass")) or machinery["water_mass"]<0 \
                    or not finite(machinery.get("attached_mass")):
                raise ValueError("The same passive Skiff must retain its real ballast and ordinary gravity through both phases")
        grounded,recovered=phases;repaired=recovered["machinery"].get("flood_settings",{})
        if grounded["machinery"]["water_mass"]<=.9 or grounded["machinery"]["attached_mass"]<=7.932 \
                or grounded["settled_mean_y"]<=313 or grounded["terrain_contact_frames"]<=30 \
                or recovered["machinery"]["water_mass"]>=.01 or recovered["settled_mean_y"]>=grounded["settled_mean_y"]-10 \
                or recovered["settled_mean_y"]>=309 or recovered["terrain_contact_frames"]>=10 \
                or repaired.get("bilge") is not True or repaired.get("breach_a")!=0 or repaired.get("breach_b")!=0:
            raise ValueError("Actual flooding must ground the vessel; ordinary repair and bilge must remove its owned Water and physically refloat it")
        return row
    if name == "test_pixelboats_breach_head":
        prefix="PIXELBOATS_BREACH_HEAD_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        footers=re.findall(r"^PIXELBOATS_BREACH_HEAD: (\d+) checks, 0 failures$",output,re.M)
        if len(rows)!=1 or len(footers)!=1:
            raise ValueError("Unique complete observed breach-head receipts are required")
        row=rows[0]
        if row.get("suite")!="pixelboats_breach_head" or any(row.get(key) is not True for key in ("passed","completed")) \
                or type(row.get("failures")) is not int or row["failures"]!=0 \
                or type(row.get("checks")) is not int or row["checks"]<23054 or row["checks"]!=int(footers[0]) \
                or not re.fullmatch(r"[0-9a-f]{40}",str(row.get("source_revision",""))) \
                or not re.fullmatch(r"[0-9a-f]{64}",str(row.get("native_sha256",""))):
            raise ValueError("All 23054 bounded-head assertions must complete on the measured source and native runtime")
        kinds=("opening_partial","interior_partial","partial_column","air_gap","isolated_partial","empty_opening","full_capped")
        expected=[(solver,kind) for solver in ("wave_flow_v1","pressure_flow_v1","pressure_bulk_b2_maritime_v1") for kind in kinds]
        records=row.get("records",[])
        if not isinstance(records,list) or len(records)!=len(expected):
            raise ValueError("All seven observed Water-column cases for all three solvers are required")
        def finite(value):return type(value) in (int,float) and math.isfinite(value)
        for record,(solver,kind) in zip(records,expected):
            if record.get("solver")!=solver or record.get("observed_solver")!=solver or record.get("case")!=kind \
                    or record.get("exact_water") is not True or type(record.get("ticks")) is not int or record["ticks"]!=121 \
                    or type(record.get("quantity_per_cell")) is not int or record["quantity_per_cell"]!=255:
                raise ValueError("A head fixture changed its actual solver, original quantum or complete physical schedule")
            quantum=record["quantity_per_cell"];column=record.get("column",[]);cells=record.get("internal_cells",[])
            if not isinstance(column,list) or len(column)!=21 or not isinstance(cells,list) or len(cells)!=168 \
                    or any(type(n) is not int or not 0<=n<=quantum for n in cells) or sum(cells)!=42*quantum:
                raise ValueError("Actual complete exterior column and all internal half-tank cells are required")
            head=0.;stopped=False
            for depth,cell in enumerate(column):
                amount=quantum
                if (kind=="opening_partial" and depth==0) or (kind=="interior_partial" and depth==7) \
                        or (kind=="partial_column" and depth<16) or (kind in ("air_gap","isolated_partial") and depth==0):amount=128
                if (kind=="air_gap" and depth==1) or (kind=="isolated_partial" and depth>0) \
                        or (kind=="empty_opening" and depth==0):amount=0
                if cell.get("depth")!=depth or type(cell.get("quantity")) is not int or cell["quantity"]!=amount \
                        or cell.get("material")!=(3 if amount else 0) or cell.get("mask")!=0 \
                        or not finite(cell.get("wet")) or abs(cell["wet"]-amount/quantum)>1e-12:
                    raise ValueError("A prescribed real partial Water column, genuine Empty boundary or cap control changed")
                if depth>=16 or cell["material"]!=3 or cell["mask"]!=0 or cell["wet"]<=0:stopped=True
                if not stopped:head+=cell["wet"]
            surfaces=[(index//14-2.5)+.5-amount/quantum for index,amount in enumerate(cells[:84]) if amount>0]
            internal=min(32.,max(0.,3.-min(surfaces))) if surfaces else 0.
            difference=head-internal
            expected_budget=math.copysign(32.*math.sqrt(min(16.,abs(difference))/16.)*quantum/60.,difference) if difference else 0.
            for key,value in (("external_head",head),("internal_head",internal),("expected_budget",expected_budget)):
                if not finite(record.get(key)) or abs(record[key]-value)>1e-6:
                    raise ValueError("Breach head and signed orifice budget must derive only from the actual retained Water cells")
            for key in ("entered","discharged","quantity_before","quantity_after","external_after","total"):
                if type(record.get(key)) is not int or record[key]<0:
                    raise ValueError("Breach transfers and custody quantities must be exact nonnegative integers")
            if record["quantity_before"]!=sum(cells) or record["quantity_after"]!=record["quantity_before"]+record["entered"]-record["discharged"] \
                    or record["external_after"]+record["quantity_after"]!=record["total"]:
                raise ValueError("The observed head step changed or duplicated conservative Water custody")
            before=record.get("breach_credit_before");after=record.get("breach_credit_after")
            accounted=record["entered"]-record["discharged"]+after-before if finite(before) and finite(after) else float("nan")
            if before!=0 or not finite(after) or abs(after)>=1 or not finite(record.get("accounted_budget")) \
                    or not finite(accounted) or abs(accounted-record["accounted_budget"])>1e-6 or abs(accounted-expected_budget)>1e-6:
                raise ValueError("Every fractional breach budget must be retained and agree with the real integer transfer")
            if (kind in kinds[:3]+("full_capped",) and not (record["entered"]>0 and record["discharged"]==0)) \
                    or (kind in ("air_gap","isolated_partial","empty_opening") and not (record["discharged"]>0 and record["entered"]==0)):
                raise ValueError("Connected Water ingress and genuine air discharge must retain their opposite physical signs")
        return row
    if name == "test_pixelboats_breach_aperture":
        prefix="PIXELBOATS_BREACH_APERTURE_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        footers=re.findall(r"^PIXELBOATS_BREACH_APERTURE: (\d+) checks, 0 failures$",output,re.M)
        if len(rows)!=1 or len(footers)!=1:
            raise ValueError("Unique complete passive-aperture receipts are required")
        row=rows[0]
        if row.get("suite")!="pixelboats_breach_aperture" or any(row.get(k) is not True for k in ("passed","completed")) \
                or type(row.get("failures")) is not int or row["failures"]!=0 \
                or type(row.get("checks")) is not int or row["checks"]<18057 or row["checks"]!=int(footers[0]) \
                or not re.fullmatch(r"[0-9a-f]{40}",str(row.get("source_revision",""))) \
                or not re.fullmatch(r"[0-9a-f]{64}",str(row.get("native_sha256",""))):
            raise ValueError("All 18057 source-bound aperture assertions must complete on the measured native runtime")
        records=row.get("records",[])
        expected=[(solver,obstruction) for solver in ("wave_flow_v1","pressure_flow_v1","pressure_bulk_b2_maritime_v1")
                  for obstruction in ("mask","solid","outside")]
        if not isinstance(records,list) or len(records)!=len(expected):
            raise ValueError("All nine Wave, PF and PF bulk blocked-opening populations are required")
        incoming=("legacy_ingress","valve_ingress","ballast_ingress","breach_ingress")
        outgoing=("legacy_discharge","ballast_discharge","bilge_discharge","emergency_discharge","breach_discharge")
        ledger_keys=set(incoming+outgoing+("manifold_transfer","trim_transfer"))
        for record,(solver,obstruction) in zip(records,expected):
            if record.get("solver")!=solver or record.get("observed_solver")!=solver or record.get("obstruction")!=obstruction \
                    or record.get("exact_water") is not True or type(record.get("ticks")) is not int or record["ticks"]!=222:
                raise ValueError("An aperture fixture omitted its actual solver, obstruction or complete physical schedule")
            values=("quantity_per_cell","owned_before","blocked_quantity","air_quantity","water_quantity", "external_before","blocked_external","external","total")
            if any(type(record.get(key)) is not int or record[key]<0 for key in values) \
                    or record["quantity_per_cell"]<=0 or record["owned_before"]!=84*record["quantity_per_cell"] \
                    or record["blocked_quantity"]!=record["owned_before"] \
                    or record["blocked_external"]!=record["external_before"] \
                    or record["external_before"]+record["owned_before"]!=record["total"] \
                    or record["external"]+record["water_quantity"]!=record["total"] \
                    or not record["air_quantity"]<record["owned_before"] or not record["water_quantity"]>record["air_quantity"]:
                raise ValueError("A blocked breach exchanged Water, or genuine air discharge and submerged ingress did not occur")
            ledgers=[record.get(key,{}) for key in ("before_ledger","blocked_ledger","air_ledger","water_ledger")]
            for ledger,quantity in zip(ledgers,(record["owned_before"],record["blocked_quantity"],record["air_quantity"],record["water_quantity"])):
                if not isinstance(ledger,dict) or set(ledger)!=ledger_keys|{"version"} or ledger.get("version")!=1 \
                        or any(type(ledger.get(key)) is not int or ledger[key]<0 for key in ledger_keys) \
                        or sum(ledger[key] for key in incoming)-sum(ledger[key] for key in outgoing)!=quantity:
                    raise ValueError("Every aperture mechanism ledger must account for the exact owned quantity")
            before,blocked,air,water=ledgers
            if blocked!=before or air["breach_discharge"]<=blocked["breach_discharge"] \
                    or air["breach_ingress"]!=blocked["breach_ingress"] \
                    or water["breach_ingress"]<=air["breach_ingress"] or water["breach_discharge"]!=air["breach_discharge"]:
                raise ValueError("Blocked, actual air and submerged aperture states must retain their distinct passive-flow laws")
        return row
    if name == "test_pixelboats_voyage_dialog":
        prefix="PIXELBOATS_VOYAGE_DIALOG_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        footers=re.findall(r"^PIXELBOATS_VOYAGE_DIALOG: (\d+) checks, 0 failures$",output,re.M)
        if len(rows)!=1 or len(footers)!=1:
            raise ValueError("Unique complete ordinary voyage-dialog receipts are required")
        row=rows[0];dialog=row.get("dialog",{})
        if row.get("suite")!="pixelboats_voyage_dialog" or any(row.get(k) is not True for k in ("passed","completed")) \
                or row.get("failures")!=[] or type(row.get("checks")) is not int or row["checks"]<41 \
                or int(footers[0])!=row["checks"] or row.get("fresh_process") is not False or dialog.get("restored") is not True \
                or not re.fullmatch(r"[0-9a-f]{40}",str(row.get("source_revision",""))) \
                or not re.fullmatch(r"[0-9a-f]{64}",str(row.get("native_sha256",""))) \
                or not re.fullmatch(r"[0-9a-f]{64}",str(dialog.get("saved_sha256",""))) \
                or type(dialog.get("saved_native_tick")) is not int or dialog["saved_native_tick"]<0 \
                or type(dialog.get("uses_documents")) is not bool:
            raise ValueError("Voyage chooser must preserve a real saved file through owner teardown and restoration")
        def path(value):
            if not isinstance(value,str):return None
            value=value.replace("\\","/").rstrip("/")
            if not re.match(r"^(?:/|[A-Za-z]:/)",value) or ".." in value.split("/"):return None
            return value.lower() if row.get("platform")=="Windows" else value
        project=path(dialog.get("project"));initial=path(dialog.get("initial_directory"))
        userdata=path(dialog.get("user_data"));selected=path(dialog.get("selected_file"))
        documents=path(dialog.get("documents"))
        if any(value is None for value in (project,initial,userdata,selected)) \
                or path(dialog.get("legacy_unconfigured_directory"))!=project \
                or initial!=(documents if dialog["uses_documents"] else userdata) \
                or initial==project or initial.startswith(project+"/") \
                or not selected.startswith(userdata+"/pixelboats/dialog-") \
                or not selected.endswith("/my retained voyage.cyboat"):
            raise ValueError("Implicit voyage paths must be durable and the custom selected path must survive unchanged")
        chosen=selected.rsplit("/",1)[0];dialogs=dialog.get("dialogs",[])
        expected=(("fresh Save voyage",True,initial),("fresh Open voyage",False,initial),
                  ("Save after user navigation",True,chosen),("Open in a new application owner",False,initial))
        if not isinstance(dialogs,list) or len(dialogs)!=4:
            raise ValueError("All four actual Save/Open chooser lifetimes are required")
        for observed,(label,saving,directory) in zip(dialogs,expected):
            if observed.get("label")!=label or observed.get("saving") is not saving or path(observed.get("directory"))!=directory \
                    or (saving and path(observed.get("current_path"))!=directory+"/pixelboats-voyage.cyboat"):
                raise ValueError("An ordinary voyage dialog changed its directory, operation or selected filename")
        return row
    if name == "test_pixelboats_trench_workbench":
        prefix="PIXELBOATS_TRENCH_WORKBENCH_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows)!=1:
            raise ValueError("Missing unique actual authored Trench voyage")
        row=rows[0];voyage=row.get("voyage",{})
        # 34 guaranteed structural checks include four phase ledgers and six untouched loading checks; snapshot counts vary.
        if row.get("suite")!="pixelboats_trench_workbench" or row.get("passed") is not True or row.get("failures")!=[] \
                or type(row.get("checks")) is not int or row["checks"]<34 or row.get("headless") is not True \
                or voyage.get("scene")!="coastal_trench" or voyage.get("extent")!=[1024,512] or voyage.get("sea")!=297 \
                or voyage.get("body_count")!=7 or voyage.get("original_roster") is not True or voyage.get("completed") is not True \
                or voyage.get("water_quantity")!=41633340 or voyage.get("final_water_quantity")!=41633340 \
                or voyage.get("exact_water") is not True or voyage.get("ordinary_f9_controls") is not True:
            raise ValueError("Complete original authored Trench, seven bodies and exact Water custody are required")
        ids=voyage.get("original_body_ids",[])
        if not isinstance(ids,list) or len(ids)!=7 or any(type(v) is not int or v<=0 for v in ids) \
                or len(set(ids))!=7 or voyage.get("final_body_ids")!=ids:
            raise ValueError("Authored Trench must retain all seven original physical body identities")
        def finite(number):return type(number) in (int,float) and math.isfinite(number)
        def point(vector):return isinstance(vector,list) and len(vector)==2 and all(finite(n) for n in vector)
        loading=voyage.get("loading_receipts",[])
        initial=voyage.get("initial_parameters",{})
        if len(loading)!=2 or any(not finite(initial.get(key)) for key in ("ballast","trim","shaft_power")):
            raise ValueError("Both ordinary F9 depth edits require exact original physical loading receipts")
        for edit,target in zip(loading,(345,317)):
            if edit.get("target")!=target or edit.get("unchanged") is not True \
                    or any(not finite(edit.get(side,{}).get(key)) or edit[side][key]!=initial[key]
                           for side in ("before","after") for key in ("ballast","trim","shaft_power")):
                raise ValueError("An unrelated F9 depth edit rounded or changed live ballast, trim or shaft power")
        phases=voyage.get("phases",[])
        expected=(("descent and depth hold",1800),("continuous submerged propulsion",1200),
                  ("controlled ascent",1800),("emergency surface recovery",900))
        if len(phases)!=4:
            raise ValueError("All complete authored descent, propulsion, ascent and emergency phases are required")
        for phase,(label,duration) in zip(phases,expected):
            if phase.get("label")!=label or phase.get("requested_ticks")!=duration or phase.get("exact_water") is not True \
                    or phase.get("final_water_quantity")!=41633340 \
                    or type(phase.get("observed_native_completions")) is not int or phase["observed_native_completions"]<1 \
                    or any(type(phase.get(key)) is not int or phase[key]<minimum for key,minimum in
                        (("physical_ticks",duration),("native_ticks",duration-1))):
                raise ValueError("An authored Trench phase was shortened or lost conservative native progression")
            if any(not finite(phase.get(key)) for key in ("minimum_y","maximum_y","mean_y","minimum_immersion","maximum_pitch")) \
                    or not phase["minimum_y"]<=phase["mean_y"]<=phase["maximum_y"] \
                    or phase.get("body",{}).get("instance_id")!=1 or phase.get("body",{}).get("model")!="pixelboat_tug" \
                    or not point(phase.get("body",{}).get("position")) \
                    or phase.get("machinery",{}).get("gravity_multiplier")!=1.0 \
                    or not finite(phase.get("machinery",{}).get("water_mass")) or phase["machinery"]["water_mass"]<0:
                raise ValueError("Each Trench phase must observe the same actual Tug and real Water ballast")
        deep,forward,ascent,surface=phases;travel=voyage.get("travel",{})
        begin=travel.get("start");end=travel.get("finish");distance=travel.get("horizontal_cells")
        if not point(begin) or not point(end) or not finite(distance) or distance<=120 \
                or not math.isclose(distance,end[0]-begin[0],abs_tol=.001) \
                or abs(deep["mean_y"]-345)>=8 or forward["minimum_y"]<=322 or forward["maximum_y"]>=369 \
                or forward["minimum_immersion"]<=.9 or abs(ascent["mean_y"]-317)>=8 \
                or surface["mean_y"]>=315 or surface["machinery"]["water_mass"]>=.01:
            raise ValueError("Authored Trench did not complete physical submerged travel, controlled ascent and empty-tank recovery")
        return row
    if name in ("test_pixelboats_trench_navigation","test_pixelboats_submerged_navigation"):
        model="pixelboat_tug" if name=="test_pixelboats_trench_navigation" else "pixelboat_survey"
        found=re.findall(r"^PIXELBOATS_SUBMERGED_NAVIGATION: (\d+) checks, 0 failures$",output,re.M)
        prefix="PIXELBOATS_SUBMERGED_NAVIGATION_METRICS "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(found)!=1 or int(found[0])<6506 or len(rows)!=1 or set(rows[0])!={model}:
            raise ValueError("The complete unchanged 6506-check selected vessel subsystem population is required")
        value=rows[0][model]
        def finite(number):
            return type(number) in (int,float) and math.isfinite(number)
        def point(vector):
            return isinstance(vector,list) and len(vector)==2 and all(finite(n) for n in vector)
        for key in ("ballast","trim","minimum_y","maximum_y","maximum_pitch","minimum_immersion","maximum_speed"):
            if not finite(value.get(key)):
                raise ValueError("Tug submerged navigation has a missing or nonfinite physical observation")
        begin=value.get("start");end=value.get("finish")
        if not point(begin) or not point(end) or end[0]-begin[0]<=120 or end[0]>=980 \
                or value["minimum_y"]<=128 or value["maximum_y"]>=180 or value["maximum_y"]<value["minimum_y"] \
                or value["minimum_immersion"]<=.9 or not 0<=value["maximum_pitch"]<.65 \
                or type(value.get("largest_pump_budget")) is not int or value["largest_pump_budget"]<0:
            raise ValueError("Actual Tug did not travel over 120 cells while submerged under bounded physical trim")
        phases={name:value.get(name,{}) for name in ("deep","ascent","recovered")}
        for phase in phases.values():
            if any(not finite(phase.get(key)) for key in ("mean","minimum","maximum","max_speed")) \
                    or not phase["minimum"]<=phase["mean"]<=phase["maximum"] \
                    or phase.get("state",{}).get("gravity_multiplier")!=1.0 \
                    or not finite(phase.get("state",{}).get("water_mass")) or phase["state"]["water_mass"]<0:
                raise ValueError("Tug depth windows require actual finite Water ballast and ordinary gravity")
        deep=phases["deep"];ascent=phases["ascent"];surface=phases["recovered"]
        attitude=deep.get("state",{}).get("attitude")
        if abs(deep["mean"]-155)>=8 or not finite(attitude) or abs((attitude+math.pi)%(2*math.pi)-math.pi)>=.5 \
                or ascent["mean"]>=deep["mean"]-20 or abs(ascent["mean"]-120)>=8 \
                or surface["mean"]>=115 or surface["state"]["water_mass"]>=.01:
            raise ValueError("Same Tug must descend, navigate, ascend and surface through real tank discharge")
        samples=value.get("samples",[])
        if len(samples)!=10 or [sample.get("tick") for sample in samples]!=list(range(0,1200,120)) \
                or any(not point(sample.get("position")) or not point(sample.get("velocity"))
                    or not finite(sample.get("attitude")) or not finite(sample.get("water_mass")) for sample in samples):
            raise ValueError("Complete 1200-step submerged propulsion observations are required")
        return {"checks":int(found[0]),"failures":0,"scope":model+" loading in a finite subsystem basin; not full Trench traversal","metrics":rows[0]}
    if name == "test_pixelboats_hydro_cavities":
        found=re.findall(r"^PIXELBOATS_HYDRO_CAVITIES: (\d+) checks, 0 failures$",output,re.M)
        if len(found)!=1 or int(found[0])<565:
            raise ValueError("Missing complete legacy geometry, monotone cavity and actual Water controls")
        return {"checks":int(found[0]),"failures":0}
    if name == "test_pixelboats_harbour_rescue":
        prefix="PIXELBOATS_HARBOUR_RESCUE_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows)!=1:
            raise ValueError("Missing unique continuous rough-water harbour rescue")
        row=rows[0]
        operation=row.get("operation",{})
        # 27 guaranteed non-loop assertions; observation counts may coalesce.
        # Complete phase durations and custody are mandatory below, independently
        # of the variable number of per-snapshot checks printed by Godot.
        if row.get("suite")!="pixelboats_harbour_rescue" or row.get("passed") is not True or row.get("failures")!=[] \
                or type(row.get("checks")) is not int or row["checks"]<27 or row.get("headless") is not True \
                or row.get("rendered_fps") is not None or operation.get("body_count")!=11 \
                or any(operation.get(key) is not True for key in ("completed","driver_active","original_roster","exact_water","unpowered_casualty","damaged_casualty")):
            raise ValueError("Full rough-water rescue, original eleven bodies and real damaged unpowered casualty are required")
        ids=operation.get("original_body_ids",[])
        if not isinstance(ids,list) or len(ids)!=11 or any(type(value) is not int or value<=0 for value in ids) \
                or len(set(ids))!=11 or operation.get("final_body_ids")!=ids \
                or operation.get("original_casualty_body") not in ids \
                or operation.get("final_casualty_body")!=operation["original_casualty_body"] \
                or operation.get("casualty_instance")!=2 or operation.get("casualty_model")!="pixelboat_survey":
            raise ValueError("All eleven original body identities and the actual damaged casualty must be unchanged")
        def finite(value):
            return type(value) in (int,float) and math.isfinite(value)
        def point(value):
            return isinstance(value,list) and len(value)==2 and all(finite(x) for x in value)
        for key in ("water_before","pump_start_water","final_water_mass","peak_load","source_y_min","source_y_max",
                    "casualty_y_min","casualty_y_max","sea","coupled_steps_per_second"):
            if not finite(operation.get(key)):
                raise ValueError("Rescue physical observations are missing or nonfinite")
        for key,minimum in (("native_ticks",1277),("physical_ticks",1278),("tow_ticks",1),("sampled_native_completions",1),("changed_faces",1),("water_quantity",1)):
            if type(operation.get(key)) is not int or operation[key]<minimum:
                raise ValueError("Rescue must retain actual coupled progression, driven Water and positive conserved inventory")
        if operation.get("final_water_quantity")!=operation["water_quantity"]:
            raise ValueError("Rescue final Water custody differs from its initial actual inventory")
        phases=operation.get("measured_phases",[])
        if len(phases)!=4:
            raise ValueError("All winch, payout, full recovery and neutral-rearm durations are required")
        for phase,duration in zip(phases,(45,30,1200,3)):
            if phase.get("requested")!=duration or any(type(phase.get(key)) is not int or phase[key]<minimum
                for key,minimum in (("physical_ticks",duration),("native_ticks",max(1,duration-1)))):
                raise ValueError("A rescue physical phase was shortened or did not progress native Water")
        before=operation.get("casualty_before"); arrival=operation.get("harbour_arrival"); final=operation.get("final_position")
        if not all(point(value) for value in (before,arrival,final)) \
                or arrival[0]>=190 or before[0]-arrival[0]<=120 or not 96<final[0]<235 or final[1]>=operation["sea"]+24 \
                or operation["water_before"]<=.1 or operation["pump_start_water"]<=0 \
                or not 0<=operation["final_water_mass"]<min(.01,operation["pump_start_water"]) \
                or operation["peak_load"]<=1 or operation["source_y_max"]-operation["source_y_min"]<=.25 \
                or operation["casualty_y_max"]<operation["casualty_y_min"] or operation["coupled_steps_per_second"]<=0:
            raise ValueError("Original damaged casualty did not physically reach shelter and recover its real Water load")
        attached=operation.get("attached_line",{}); released=operation.get("final_line",{})
        if attached.get("state")!="attached" or attached.get("target_instance")!=2 \
                or released.get("state")!="released" or released.get("target_instance")!=2:
            raise ValueError("Rescue must attach and release the same original casualty")
        for key,identity,model in (("final_tug",1,"pixelboat_tug"),("final_casualty",2,"pixelboat_survey")):
            body=operation.get(key,{})
            if body.get("instance_id")!=identity or body.get("model")!=model or not point(body.get("position")) or not point(body.get("linear_velocity")):
                raise ValueError("Rescue original final hull identity and physical state are required")
        for name in ("native_step_ms","coupled_step_ms"):
            times=operation.get(name,{})
            values=[times.get(key) for key in ("p50","p95","p99")]
            if not all(finite(value) and value>0 for value in values) or values!=sorted(values):
                raise ValueError("Rescue requires separate finite native and coupled timing distributions")
        return row
    if name == "test_pixelboats_lab_campaign":
        prefix="PIXELBOATS_LAB_CAMPAIGN_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows)!=1:
            raise ValueError("Missing unique complete original Lab campaign")
        row=rows[0]
        experiments=row.get("experiments",[])
        # Fixed non-loop population: 16 per schedule, 13 preset-specific
        # physical assertions, one initial owner and two final retirement checks.
        # Additional per-snapshot assertions vary with observation coalescing.
        if row.get("suite")!="pixelboats_lab_campaign" or row.get("passed") is not True or row.get("failures")!=[] \
                or row.get("owners_retired") is not True or type(row.get("checks")) is not int or row["checks"]<192 \
                or len(experiments)!=len(LAB_SCHEDULES):
            raise ValueError("All eleven original Lab schedules and physical owner retirement are required")
        for index,(value,(identity,duration)) in enumerate(zip(experiments,LAB_SCHEDULES)):
            if value.get("id")!=identity or value.get("duration")!=duration \
                    or value.get("model")!=("pixelboat_flood_test" if index in (8,9) else "pixelboat_motor") \
                    or any(value.get(key) is not True for key in ("completed","consecutive_history","retained_water_ledger","exact_water","original_body")) \
                    or any(type(value.get(key)) is not int or value[key]<minimum for key,minimum in
                        (("physical_ticks",duration),("native_ticks",duration-1),("observations",duration),("history",min(duration,900)))) \
                    or value["history"]>900 or type(value.get("initial_quantity")) is not int or value["initial_quantity"]<=0 \
                    or value.get("final_quantity")!=value["initial_quantity"]:
                raise ValueError("Lab duration, per-step history, exact Water or actual hull identity is incomplete")
            for key in ("minimum_weight","maximum_weight","minimum_y","maximum_y","final_y","maximum_water_mass",
                        "final_water_mass","peak_anchor_load","peak_drogue_load","peak_throttle"):
                if type(value.get(key)) not in (int,float) or not math.isfinite(value[key]):
                    raise ValueError("Lab physical outcomes are missing or nonfinite")
            if (index in (1,2,10) and value["maximum_weight"]<=1.5) \
                    or (index in (2,10) and value["minimum_weight"]>=.5) \
                    or (index in (3,4,7,10) and value["peak_throttle"]<=.5) \
                    or (index==6 and value.get("minimum_payloads")!=0) \
                    or (index in (8,9) and value["maximum_water_mass"]<=.1):
                raise ValueError("Original scheduled weight, propulsion, payload or real flooding operation did not occur")
        return row
    if name == "test_pixelboats_pressure_checkpoint":
        found=re.findall(r"^PIXELBOATS_PRESSURE_CHECKPOINT: (\d+) checks, 0 failures$",output,re.M)
        if len(found)!=1 or int(found[0])<663:
            raise ValueError("Missing complete two-law pressure mask custody and actual continuation population")
        return {"checks":int(found[0]),"failures":0}
    if name == "test_pixelboats_pressure_voyage":
        prefix="PIXELBOATS_PRESSURE_VOYAGE_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows)!=1:
            raise ValueError("Missing unique two-law independent pressure voyage receipt")
        row=rows[0]
        profiles=row.get("profiles",[])
        if row.get("suite")!="pixelboats_pressure_voyage" or row.get("passed") is not True or row.get("completed") is not True \
                or row.get("failures")!=[] or type(row.get("checks")) is not int or row["checks"]<202 or len(profiles)!=2:
            raise ValueError("Both complete independent pressure voyage populations are required")
        nonces=[]
        for profile,solver in zip(profiles,("pressure","pressure_bulk")):
            child=profile.get("child",{})
            for value,minimum,child_mode in ((profile,40,False),(child,60,True)):
                count=value.get("checks")
                count_ok=type(count) in (int,float) and math.isfinite(count) and float(count).is_integer() and 0<=count<=2**53
                if value.get("suite")!="pixelboats_pressure_voyage_profile" or value.get("solver")!=solver \
                        or not count_ok or count<minimum or value.get("child_mode") is not child_mode or value.get("creation_only") is not False \
                        or any(value.get(key) is not True for key in ("passed","completed","fresh_process")) or value.get("failures")!=[] \
                        or any(value.get(key)!=row.get(key) for key in ("source_revision","native_sha256")):
                    raise ValueError("Pressure voyage lost its independent process, law, population or exact runtime identity")
                nonce=value.get("process_nonce","")
                if not isinstance(nonce,str) or not re.fullmatch(r"[0-9a-f]{32}",nonce):
                    raise ValueError("Pressure voyage lifetime nonce is missing")
                nonces.append(nonce)
            comparison=child.get("comparison",{})
            if any(comparison.get(key) is not True for key in ("exact_world_bytes","exact_world_hash","exact_internal_cells",
                    "exact_internal_quantity","exact_host_masks","exact_water_options","conserved_continuation")) \
                    or any(type(comparison.get(key)) not in (int,float) or not math.isfinite(comparison[key]) or comparison[key]<=minimum
                        for key,minimum in (("continued_target_distance",.5),("continued_peak_load",0))):
                raise ValueError("Pressure voyage did not retain exact custody and physically continue its original tow")
        if len(set(nonces))!=4:
            raise ValueError("Two pressure laws require four independent actual owner lifetimes")
        return row
    if name == "test_pixelboats_maritime_equipment":
        prefix="PIXELBOATS_MARITIME_EQUIPMENT_RESULT "
        rows=[json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows)!=1:
            raise ValueError("Missing unique physical salvage and delivery receipt")
        row=rows[0]
        operation=row.get("operation",{})
        if row.get("suite")!="pixelboats_maritime_equipment" or row.get("passed") is not True \
                or row.get("failures")!=[] or type(row.get("checks")) is not int or row["checks"]<33 \
                or operation.get("completed") is not True or operation.get("body_count")!=12 or operation.get("cargo_instance")!=3:
            raise ValueError("Complete physical cargo, machinery controls and unchanged roster are required")
        for key in ("cargo_mass","winch_work","peak_load","cargo_displacement"):
            value=operation.get(key)
            if type(value) not in (int,float) or not math.isfinite(value) or value<=0:
                raise ValueError("Actual finite cargo mass, winch work, load and displacement are required")
        points=[operation.get(key) for key in ("submerged","lifted","delivered")]
        if any(not isinstance(point,list) or len(point)!=2 or any(type(n) not in (int,float) or not math.isfinite(n) for n in point) for point in points):
            raise ValueError("Salvage positions are incomplete or nonfinite")
        submerged,lifted,delivered=points
        if not math.isclose(operation["cargo_mass"],2.6,abs_tol=.0001) or submerged[1]<=327 \
                or lifted[1]>=submerged[1]-8 or not 818<delivered[0]<894 or not 319<delivered[1]<349 \
                or operation["cargo_displacement"]<=300 or not math.isclose(operation["cargo_displacement"],math.dist(submerged,delivered),abs_tol=.001) \
                or operation.get("final_line",{}).get("state")!="released":
            raise ValueError("Original submerged cargo was not physically lifted, transported and released inside its receiving cradle")
        if any(type(operation.get(key)) is not int or operation[key]<663 for key in ("native_ticks","physical_ticks")):
            raise ValueError("Salvage did not progress both actual clocks through the complete operation")
        return row
    if name == "test_pixelboats_maritime_science":
        found = re.findall(r"^PIXELBOATS_MARITIME_SCIENCE: (\d+) checks, 0 failures$", output, re.M)
        prefix = "PIXELBOATS_MARITIME_SCIENCE_METRICS "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(found) != 1 or int(found[0]) < 667 or len(rows) != 1:
            raise ValueError("Missing complete nine-vessel scientific population")
        metrics = rows[0]
        def finite(value):
            return type(value) in (int, float) and math.isfinite(value)
        def vector(value):
            return isinstance(value, list) and len(value) == 2 and all(finite(n) for n in value)
        for population in ("force_population", "vessel_population"):
            if not isinstance(metrics.get(population), list) or tuple(row.get("vessel") for row in metrics[population]) != MARITIME_HULLS:
                raise ValueError("Science must retain every authored hull in both actual populations")
        for row in metrics["force_population"]:
            if any(not finite(row.get(key)) for key in ("area", "maximum_displaced_hull_mass", "dry_hull_mass", "restoring_gradient", "timestep_force_error", "timestep_torque_error")) \
                    or row["area"] <= 0 or row["dry_hull_mass"] <= 0 or row["restoring_gradient"] >= 0 \
                    or not math.isclose(row["maximum_displaced_hull_mass"], row["area"]*.02, abs_tol=1e-8) \
                    or not 0 <= row["timestep_force_error"] < .002 or not 0 <= row["timestep_torque_error"] < .002:
                raise ValueError("Actual hull displacement, stiffness or prescribed-duration force comparison failed")
            curves = row.get("curves", [])
            if len(curves) != 6 or [item.get("speed") for item in curves] != [0,12,24,48,72,96]:
                raise ValueError("Actual hull six-speed force curve is incomplete")
            previous = 0.0
            for item in curves:
                if any(not finite(item.get(key)) for key in ("drag", "dynamic_lift", "froude", "wet_area", "resistance_scale", "capacity_scale")) \
                        or item["drag"] < -.0001 or item["drag"] < previous-.001 or item["wet_area"] <= 0:
                    raise ValueError("Hull resistance population is nonfinite or loses its monotone physical response")
                previous = item["drag"]
        for row in metrics["vessel_population"]:
            phases = [row.get(key, {}) for key in ("rest", "loaded", "stern_trim", "bow_trim", "recovered", "driven", "coasting")]
            paired = row.get("paired_trim", [])
            if len(paired) != 2 or [item.get("trim") for item in paired] != [-.6,.6]:
                raise ValueError("Fresh-World paired ballast observations are incomplete")
            for phase in phases + paired:
                if any(not finite(phase.get(key)) for key in ("mean_y", "mean_angle", "mean_vertical_velocity", "mean_absolute_spin", "minimum_dissipation", "hull_mass", "inertia")) \
                        or any(not vector(phase.get(key)) for key in ("position", "velocity", "center_of_mass_local")):
                    raise ValueError("Actual coupled hull observations are missing or nonfinite")
            rest, loaded, stern, bow, recovered, driven, coasting = phases
            if not 82 < rest["mean_y"] < 115 or abs(rest["mean_vertical_velocity"]) >= 4 or rest["mean_absolute_spin"] >= .6 \
                    or abs(loaded["hull_mass"]-rest["hull_mass"]-1) >= .0001 or loaded["inertia"] <= rest["inertia"] \
                    or bow["center_of_mass_local"][0] <= stern["center_of_mass_local"][0]+.1 \
                    or driven["position"][0] <= recovered["position"][0]+5 or driven["velocity"][0] <= 2 \
                    or abs(coasting["velocity"][0]) >= abs(driven["velocity"][0]) or coasting["minimum_dissipation"] < -.0001 \
                    or paired[1]["mean_angle"] <= paired[0]["mean_angle"]+.01:
                raise ValueError("Actual loading, trim, navigation or unpowered dissipation lost the scientific thresholds")
            verify_sustained_loading(row, metrics.get("loading_protocol"))
        return {"checks":int(found[0]), "failures":0, "metrics":metrics}
    if name == "test_pixelboats_pressure_workbench":
        prefix = "PIXELBOATS_PRESSURE_WORKBENCH_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing unique principal pressure consumer receipt")
        row = rows[0]
        profiles = row.get("profiles", [])
        if row.get("suite") != "pixelboats_pressure_workbench" or row.get("passed") is not True \
                or row.get("completed") is not True or row.get("failures") != [] \
                or type(row.get("checks")) is not int or row["checks"] < 1800 or len(profiles) != 2:
            raise ValueError("Both complete principal pressure consumer populations are required")
        for value, solver in zip(profiles, ("pressure", "pressure_bulk")):
            if value.get("solver") != solver or value.get("extent") != [8192,1024] or value.get("body_count") != 11 \
                    or value.get("completed") is not True or value.get("camera_far") is not True \
                    or type(value.get("physical_ticks")) is not int or value["physical_ticks"] < 180 \
                    or type(value.get("native_ticks")) is not int or value["native_ticks"] < 179 \
                    or type(value.get("initial_water_cells")) is not int or value["initial_water_cells"] <= 8192*20 \
                    or type(value.get("water_quantity")) is not int or value["water_quantity"] <= 0 \
                    or value.get("rendered_fps", -1) is not None:
                raise ValueError("Pressure consumer lost real World, roster, Water or independent clock semantics")
            points = [value.get(key) for key in ("start", "finish")]
            if any(not isinstance(point,list) or len(point)!=2 or any(type(n) not in (int,float) or not math.isfinite(n) for n in point) for point in points) \
                    or points[1][0]-points[0][0] <= 12:
                raise ValueError("Principal pressure vessel did not physically progress")
            for clock in ("native_step_ms", "coupled_step_ms"):
                metrics = value.get(clock,{})
                numbers = [metrics.get(key) for key in ("p50","p95","p99")]
                if any(type(n) not in (int,float) or not math.isfinite(n) or n<0 for n in numbers) or numbers != sorted(numbers):
                    raise ValueError("Pressure consumer clocks are missing or inconsistent")
            publication = value.get("publication", [])
            if len(publication) < 6 or any(any(type(item.get(key)) is not int for key in ("rectangles","bytes","render_serial","acknowledged_serial")) \
                    or not 0 <= item["rectangles"] <= 32768 or item["bytes"] < 0 \
                    or item["acknowledged_serial"] > item["render_serial"] for item in publication):
                raise ValueError("Principal pressure publication or acknowledgement population is incomplete")
        if profiles[0]["water_quantity"] != profiles[1]["water_quantity"]:
            raise ValueError("Pressure comparison did not retain identical authored Water supply")
        return row
    if name == "test_pixelboats_pose_publication":
        found = re.findall(r"^PIXELBOATS_POSE_PUBLICATION: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 3800:
            raise ValueError("Missing complete sustained rigid-pose publication and strict refusal population")
        return {"checks": int(found[0]), "failures": 0}
    if name in ("test_pixelboats_pressure_bulk_flooding", "test_pixelboats_pressure_bulk_mechanics"):
        marker, minimum = {"test_pixelboats_pressure_bulk_flooding": ("PIXELBOATS_PRESSURE_BULK_FLOODING", 12451),
                           "test_pixelboats_pressure_bulk_mechanics": ("PIXELBOATS_PRESSURE_BULK_MECHANICS", 481)}[name]
        found = re.findall(r"^" + marker + r": (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < minimum:
            raise ValueError("Missing complete actual-engine B2 Water, machinery and physical vessel population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_maritime_workbench":
        prefix = "PIXELBOATS_MARITIME_WORKBENCH_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing unique authored maritime operations receipt")
        row = rows[0]
        operations = row.get("operations", [])
        if row.get("suite") != "pixelboats_maritime_workbench" or row.get("passed") is not True \
                or row.get("completed") is not True or row.get("failures") != [] \
                or type(row.get("checks")) is not int or row["checks"] < 63 or len(operations) != 2:
            raise ValueError("Both complete authored maritime operations are required")
        for value, route, count in zip(operations, ("cargo_route", "archipelago"), (12, 11)):
            if value.get("route") != route or value.get("body_count") != count \
                    or type(value.get("peak_load")) not in (int, float) or not math.isfinite(value["peak_load"]) or value["peak_load"] <= 1:
                raise ValueError("Authored operation lost its real cargo/body roster or cable load")
            points = [value.get(key) for key in ("target_before", "target_after")]
            if any(not isinstance(point, list) or len(point) != 2 or any(type(n) not in (int, float) or not math.isfinite(n) for n in point) for point in points) \
                    or math.dist(*points) <= 8:
                raise ValueError("Authored casualty was not physically towed through the World")
        return row
    if name == "test_pixelboats_marine_voyage":
        prefix = "PIXELBOATS_MARINE_VOYAGE_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing unique independent marine voyage receipt")
        row = rows[0]
        child = row.get("child", {})
        for value, minimum in ((row, 39), (child, 57)):
            count=value.get("checks") if isinstance(value,dict) else None
            # Godot JSON parses numbers as doubles; an embedded child receipt
            # emits e.g. 57.0. Require an exact finite integer at the same floor.
            count_ok=type(count) is int or (value is child and type(count) is float and
                math.isfinite(count) and count.is_integer() and abs(count)<=2**53)
            if not isinstance(value, dict) or value.get("suite") != "pixelboats_marine_voyage" \
                    or any(value.get(key) is not True for key in ("passed", "completed", "fresh_process")) \
                    or value.get("failures") != [] or not count_ok or count < minimum:
                raise ValueError("Marine voyage did not complete both actual process lifetimes")
        if row.get("child_mode") is not False or child.get("child_mode") is not True \
                or row.get("creation_only") is not False or child.get("creation_only") is not False \
                or row.get("process_nonce") == child.get("process_nonce") \
                or any(not re.fullmatch(r"[0-9a-f]{32}", str(value.get("process_nonce", ""))) for value in (row, child)) \
                or any(child.get(key) != row.get(key) for key in ("source_revision", "native_sha256")):
            raise ValueError("Marine voyage has mismatched process or runtime identity")
        comparison = child.get("comparison", {})
        if any(comparison.get(key) is not True for key in ("exact_world_bytes", "exact_world_hash", "exact_internal_cells", "exact_internal_quantity")) \
                or any(type(comparison.get(key)) not in (int, float) or not math.isfinite(comparison[key])
                       or comparison[key] <= minimum for key, minimum in (("continued_target_distance", .5), ("continued_peak_load", 0))):
            raise ValueError("Marine voyage did not retain exact custody and physically continue towing")
        return row
    if name == "test_pixelboats_render_pending":
        found = re.findall(r"^PIXELBOATS_RENDER_PENDING: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 65:
            raise ValueError("Missing exact pending bytes, immutable snapshots and ACK population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_marine_flooding":
        found = re.findall(r"^PIXELBOATS_MARINE_FLOODING: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 24896:
            raise ValueError("Missing complete Wave/PF ballast, damage and finite custody population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_marine_operations":
        found = re.findall(r"^PIXELBOATS_MARINE_OPERATIONS: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 8767:
            raise ValueError("Missing complete depth, rough-water sinking/refloating and impact damage population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_voyage_migration":
        prefix = "PIXELBOATS_VOYAGE_MIGRATION_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing unique historical voyage migration receipt")
        row = rows[0]
        if row.get("suite") != "pixelboats_voyage_migration" or row.get("passed") is not True \
                or row.get("failures") != [] or type(row.get("checks")) is not int or row["checks"] < 58 \
                or row.get("legacy_file_sha256") != "cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e" \
                or any(row.get(key) is not True for key in ("external_bytes_equal","compartments_equal","continued")):
            raise ValueError("Historical CP05 voyage was not preserved and physically continued")
        return row
    if name == "test_pixelboats_towing":
        found = re.findall(r"^PIXELBOATS_TOWING: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 44:
            raise ValueError("Missing actual coupled towing, breakaway and cargo salvage population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_maritime_hydrodynamics":
        found = re.findall(r"^PIXELBOATS_MARITIME_HYDRODYNAMICS: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 791:
            raise ValueError("Missing complete actual-engine maritime hydrodynamics population")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_legacy_import":
        found = re.findall(r"^PIXELBOATS_LEGACY_IMPORT PASS checks=(\d+) actual_physics_ticks=(\d+) source_commit=99a28299703b94bb4403b27c2cfcd88852e134f1$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 34 or int(found[0][1]) != 12:
            raise ValueError("Missing exact predecessor import and current real-body construction")
        return {"checks": int(found[0][0]), "physical_ticks": 12, "failures": 0, "predecessor_commit": "99a28299703b94bb4403b27c2cfcd88852e134f1"}
    if name == "test_pixelboats_cruise":
        prefix = "PIXELBOATS_CRUISE_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing complete measured cruise receipt")
        row = rows[0]
        if row.get("passed") is not True or type(row.get("failures")) is not int or row["failures"] != 0 \
                or type(row.get("checks")) is not int or row["checks"] < 37 \
                or row.get("world_width") != 1024 or row.get("world_height") != 256:
            raise ValueError("Incomplete actual-runtime cruise trials")
        delta = row.get("semantic_delta")
        if row.get("suite") != "pixelboats_cruise" or type(delta) not in (int, float) \
                or not math.isfinite(delta) or not math.isclose(delta, 1.0 / 60.0, rel_tol=0.0, abs_tol=1e-12) \
                or type(row.get("settling_steps_per_trial")) is not int or row["settling_steps_per_trial"] != 180:
            raise ValueError("Cruise suite or semantic timestep contract differs")
        trials = row.get("trials", [])
        if len(trials) != 3 or [trial.get("trial") for trial in trials] != ["normal_W", "principal_pilot_60Hz", "principal_pilot_15Hz"] \
                or [trial.get("cadence_ticks") for trial in trials] != [1, 1, 4]:
            raise ValueError("Cruise control or input-cadence comparison is missing")
        for trial in trials:
            steps = trial.get("steps", 0)
            if not 600 <= steps <= 1500 or trial.get("physical_steps") != steps or trial.get("steady_seconds", 0) < 5:
                raise ValueError("Cruise trial lacks completed native and physical steps")
            for field in ("mean_progress_speed", "steady_progress_speed", "steady_vx_p10", "steady_vx_p50", "steady_vx_p90", "steady_mean_propulsor_wetness"):
                if not isinstance(trial.get(field), (int, float)) or not math.isfinite(trial[field]):
                    raise ValueError("Nonfinite or absent measured cruise value: " + field)
            end = trial.get("end", [])
            if len(end) != 2 or not all(isinstance(value, (int, float)) and math.isfinite(value) for value in end) or end[0] >= 960:
                raise ValueError("Cruise measurement reached the finite basin wall")
        if row.get("semantic_steps") != 3 * 180 + sum(trial["steps"] for trial in trials) or row["semantic_steps"] < 2340:
            raise ValueError("Cruise semantic clock differs from completed trials")
        return row
    if name == "test_pixelboats_actor_canvas":
        found = re.findall(r"^PIXELBOATS_ACTOR_CANVAS PASS checks=(\d+) actual_physics_ticks=(\d+) ordinary_canvas_presets=7 principal_vessel_types=9$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 150 or int(found[0][1]) < 384:
            raise ValueError("Missing real Rapier admission and teardown across all canvas and vessel presets")
        return {"checks":int(found[0][0]), "physical_ticks":int(found[0][1]), "failures":0, "canvases":7, "vessels":9}
    if name == "test_pixelboats_hydro_geometry":
        found = re.findall(r"^PIXELBOATS_HYDRO_GEOMETRY: (\d+) checks, 0 failures$", output, re.M)
        if len(found) != 1 or int(found[0]) < 20:
            raise ValueError("Missing real native wall-gauge and equivalent-cover witness")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_rectangle_sweep":
        found = re.findall(r"^PIXELBOATS_RECTANGLES PASS checks=(\d+)$", output, re.M)
        if len(found) != 1 or int(found[0]) < 100:
            raise ValueError("Missing independent rectangle-raster oracle")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_large_world_native":
        found = re.findall(r"^PIXELBOATS_LARGE_WORLD_NATIVE PASS checks=(\d+) canvases=7 warmup_per_canvas=64 measured_per_canvas=128 no_gpu_fps_claim=true$", output, re.M)
        if len(found) != 1 or int(found[0]) < 100:
            raise ValueError("Missing seven-canvas native operation and exact continuation")
        return {"checks": int(found[0]), "failures": 0, "canvases": 7, "measured_ticks_per_canvas": 128}
    if name == "test_pixelboats_flooding_workbench" or any(name in (family, family+"_create") for family in VOYAGE_CASES):
        prefix = "PIXELBOATS_FLOODING_WORKBENCH_RESULT " if name.endswith("flooding_workbench") else "PIXELBOATS_VOYAGE_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1 or rows[0].get("passed") is not True or rows[0].get("failures") != [] or rows[0].get("checks", 0) < 20:
            raise ValueError("Missing complete actual-owner receipt for " + name)
        if "voyage" in name:
            row = rows[0]
            principal = name.startswith("test_pixelboats_voyage_principal")
            expected_extent = [8192,1024] if principal else [512,512]
            if row.get("saved_extent") != expected_extent:
                raise ValueError("Voyage did not save the requested actual canvas")
            if principal:
                proof = "far_edge_paint_acknowledged" if name.endswith("_create") else "restored_far_edge_confirmed"
                if row.get("principal_world") is not True or row.get(proof) is not True:
                    raise ValueError("Principal voyage lacks real distant authoring and restoration")
            if row.get("saved_native_tick", 0) < 300 or row.get("saved_physical_tick", 0) < 300:
                raise ValueError("Voyage lacks completed wet-vessel simulation before capture")
            for field in ("voyage_sha256", "witness_sha256", "native_sha256"):
                if not re.fullmatch(r"[0-9a-f]{64}", str(row.get(field, ""))):
                    raise ValueError("Missing voyage process identity: " + field)
            if not re.fullmatch(r"[0-9a-f]{32}", str(row.get("process_nonce", ""))):
                raise ValueError("Missing independent voyage process lifetime nonce")
            if name.endswith("_create"):
                if row.get("creation_only") is not True or row.get("child_mode") is not False:
                    raise ValueError("Voyage creation must terminate before another process reopens it")
            elif row.get("fresh_process") is not True or row.get("child_mode") is not True \
                    or row.get("native_tick", 0) < row["saved_native_tick"] + 119 or row.get("physical_tick", 0) < 120:
                raise ValueError("Voyage must reopen and continue both owners in a fresh engine process")
        return rows[0]
    if name == "test_pixelboats_canvas_contract":
        found = re.findall(r"^PIXELBOATS_CANVAS PASS assertions=(\d+)$", output, re.M)
        if len(found) != 1 or int(found[0]) < 40:
            raise ValueError("Missing complete canvas admission witness")
        return {"checks": int(found[0]), "failures": 0}
    if name == "test_pixelboats_checkpoint":
        found = re.findall(r"^PIXELBOATS_CHECKPOINT PASS checks=(\d+) captured_tick=96 resumed_ticks=96 bytes=(\d+) exact_native_state=true driver_phase_retained=true paused_body_publications=33 body_counterexamples=3 resumed_material_interaction=true$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 100 or int(found[0][1]) <= 0:
            raise ValueError("Missing exact native checkpoint continuation witness")
        return {"checks": int(found[0][0]), "failures": 0, "captured_tick": 96, "resumed_ticks": 96, "bytes": int(found[0][1]),
                "paused_body_publications": 33, "body_counterexamples": 3, "resumed_material_interaction": True}
    if name == "test_pixelboats_renaissance_mechanics":
        found = re.findall(r"^PIXELBOATS_RENAISSANCE_MECHANICS: (\d+) checks, (\d+) failures, (\d+) semantic steps$", output, re.M)
        if len(found) != 1 or int(found[0][0]) <= 0 or int(found[0][1]) != 0 or int(found[0][2]) < 1800:
            raise ValueError("Missing completed real-runtime mechanical stress witness")
        return {"checks": int(found[0][0]), "failures": 0, "semantic_steps": int(found[0][2])}
    if name in ("test_pixelboats_renaissance_contracts", "test_pixelboats_flooding"):
        suite = name.removeprefix("test_")
        rows = []
        for line in output.splitlines():
            if line.startswith("{"):
                try:
                    value = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(value, dict) and value.get("suite") == suite:
                    rows.append(value)
        if len(rows) != 1 or type(rows[0].get("checks")) is not int or rows[0]["checks"] <= 0:
            raise ValueError("Missing completed " + suite + " receipt")
        failed = rows[0].get("failures")
        if not ((type(failed) is int and failed == 0) or (type(failed) is list and not failed)):
            raise ValueError("Failed " + suite + " receipt")
        if name == "test_pixelboats_flooding" and rows[0].get("semantic_ticks", 0) < 1000:
            raise ValueError("Flooding receipt lacks completed material-transfer ticks")
        return rows[0]
    if name in DISPLAY_CASES:
        prefix = "PIXELBOATS_LARGE_WORLD_DISPLAY_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing actual principal-world graphical receipt")
        row = rows[0]
        if row.get("suite") != "pixelboats_principal_graphical_display" or row.get("passed") is not True or row.get("failures") != [] or row.get("checks", 0) < 70 or row.get("extent") != [8192,1024] or row.get("headless") is not False:
            raise ValueError("Principal graphical fixture did not complete on an actual renderer")
        for field in ("neutral_input_rearmed", "pilot_control_acknowledged", "far_edge_paint_acknowledged", "counts_stable", "owners_retired"):
            if row.get(field) is not True:
                raise ValueError("Principal graphical ownership or control proof missing: " + field)
        if row.get("physical_ticks", 0) < 180 or row.get("semantic_ticks", 0) < 179 or row.get("offscreen_native_ticks", 0) < 11 or row.get("offscreen_physical_ticks", 0) < 12:
            raise ValueError("Principal graphical operation lacks completed on/offscreen simulation")
        views = row.get("views", [])
        if len(views) != 10 or row.get("distinct_view_hashes", 0) < 8:
            raise ValueError("Principal graphical coverage is incomplete")
        for view in views:
            if view.get("native_probe_confirmed") is not True or view.get("probe_in_view") is not True or not re.fullmatch(r"[0-9a-f]{64}", str(view.get("screenshot_sha256", ""))):
                raise ValueError("Principal graphical view lacks native probe or rendered image identity")
        if len({view["screenshot_sha256"] for view in views}) < 8:
            raise ValueError("Principal graphical view identities do not establish distinct captures")
        performance = row.get("performance", {})
        if performance.get("pending_compact_enabled") is not name.endswith("_compact"):
            raise ValueError("Graphical consumer used another pending-publication policy")
        if any(type(performance.get(clock)) is not int or performance[clock]<180
               for clock in ("play_native_ticks","play_physical_ticks")):
            raise ValueError("Both actual play clocks must complete before the rendered piloting interval closes")
        for clock in ("frame_wall_ms", "native_step_ms", "coupled_step_ms", "upload_ms"):
            values = performance.get(clock, {})
            if type(values.get("count")) is not int or values["count"] < 1 \
                    or any(type(values.get(field)) not in (int,float) or not math.isfinite(values[field]) or values[field] < 0
                           for field in ("mean","p50","p95","p99","maximum")):
                raise ValueError("Missing finite measured maritime clock: " + clock)
        if len(row.get("publication_trace", [])) < 4:
            raise ValueError("Missing actual moving maritime publication history")
        for sample in row["publication_trace"]:
            if not 0 <= sample.get("rectangles", -1) <= 32768 or sample.get("bytes", -1) < 0 \
                    or not 0 <= sample.get("acknowledged_serial", -1) <= sample.get("render_serial", -1):
                raise ValueError("Invalid maritime rectangle budget or acknowledgement identity")
        return row
    if name == "test_pixelboats_large_world":
        prefix = "PIXELBOATS_LARGE_WORLD_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1:
            raise ValueError("Missing principal physical traversal receipt")
        row = rows[0]
        if row.get("passed") is not True or row.get("failures") != [] or row.get("extent") != [8192, 1024] \
                or row.get("semantic_ticks", 0) < 4000 or row.get("physical_ticks", 0) < 4000 \
                or row.get("furthest_x", 0) < 7984 or row.get("far_edge_paint_acknowledged") is not True \
                or row.get("neutral_input_rearmed") is not True or row.get("pilot_control_acknowledged") is not True:
            raise ValueError("Principal traversal or live far-edge authoring incomplete")
        return row
    if name == "test_pixelboats_worker":
        found = re.findall(r"^PIXELBOATS_WORKER: (\d+) checks, (\d+) failures$", output, re.M)
        if len(found) != 1 or int(found[0][0]) < 23 or int(found[0][1]) != 0:
            raise ValueError("Missing completed mailbox assertions")
        return {"checks":int(found[0][0]),"failures":0}
    if name == "test_pixelboats_water_driver":
        found = re.findall(r"^PIXELBOATS_WATER_DRIVER: PASS \((\d+) checks, 0 failures\)$", output, re.M)
        if len(found) != 1 or int(found[0]) <= 0:
            raise ValueError("Missing native Water actuator completion")
        return {"checks":int(found[0]),"failures":0}
    if name == "test_pixelboats_hydromechanics":
        found = re.findall(r"^PIXELBOATS_HYDROMECHANICS: (\d+) checks, (\d+) failures$", output, re.M)
        if len(found) != 1 or int(found[0][0]) <= 0 or int(found[0][1]) != 0:
            raise ValueError("Missing completed hydromechanics assertions")
        return {"checks":int(found[0][0]),"failures":0}
    if name == "test_pixelboats_workbench":
        prefix = "PIXELBOATS_WORKBENCH_RESULT "
        rows = [json.loads(line[len(prefix):]) for line in output.splitlines() if line.startswith(prefix)]
        if len(rows) != 1 or rows[0].get("failures") != [] or rows[0].get("passed") is not True or rows[0].get("checks",0) <= 0:
            raise ValueError("Missing completed actual-Workbench receipt")
        return rows[0]
    return {}


def verify_voyage_chain(report: dict, directory: Path, family: str = "test_pixelboats_voyage") -> None:
    rows = {row["name"]: row for row in report["results"]}
    if not {family+"_create", family}.issubset(rows):
        raise ValueError("Both sequential voyage processes and original logs are required")
    created = rows[family+"_create"]["completion"]
    reopened = rows[family]["completion"]
    artifact_key = "principal_voyage_artifacts" if family.endswith("_principal") else "voyage_artifacts"
    for field in ("saved_native_tick", "saved_physical_tick", "saved_extent", "voyage_sha256", "witness_sha256"):
        if created.get(field) != reopened.get(field):
            raise ValueError("Voyage process handoff differs: " + field)
    # PIDs can be reused after a process exits. Separate original process logs,
    # natural exits and fresh lifetime nonces prove this sequential handoff.
    if created.get("process_nonce") == reopened.get("process_nonce") \
            or reopened.get("parent_nonce") != created.get("process_nonce") \
            or reopened.get("parent_pid") != created.get("pid"):
        raise ValueError("Voyage was not continued from the recorded creator process")
    for receipt in (created, reopened):
        if receipt.get("source_revision") != report.get("source_commit") or receipt.get("native_sha256") != report.get("native_sha256"):
            raise ValueError("Voyage source/runtime differs from the qualification campaign")
    for name, field in (("voyage", "voyage_sha256"), ("witness", "witness_sha256")):
        artifact = report.get(artifact_key, {}).get(name, {})
        path = (directory / artifact.get("path", "")).resolve()
        if not path.is_relative_to(directory.resolve()) or not path.is_file() \
                or sha(path) != artifact.get("sha256") or artifact.get("sha256") != created[field]:
            raise ValueError("Original voyage handoff artifact is missing or changed: " + name)


def verify_report(path: Path, *, require_graphical: bool = False, required: tuple[str, ...] = FOCUSED) -> dict:
    report = json.loads(path.read_text(encoding="utf-8"))
    if report.get("schema") != "cybersand-pixelboats-qualification-v1" or report.get("status") != "passed" \
            or report.get("development") is not False or report.get("completed") is not True:
        raise ValueError("Qualification report is failed, partial or development-only")
    rows = report.get("results", [])
    names = [row.get("name") for row in rows]
    if len(names) != len(set(names)) or not {"import", *required}.issubset(names):
        raise ValueError("Required qualification cases are missing or duplicated")
    for row in rows:
        if row.get("status") != "passed" or row.get("returncode") != 0 or not row.get("natural_completion"):
            raise ValueError("Unsuccessful actual engine process")
        log = path.parent / row["log"]
        if log.resolve().parent != path.parent.resolve() or sha(log) != row.get("log_sha256"):
            raise ValueError("Original process log changed or escaped evidence directory")
        output = log.read_text(encoding="utf-8",errors="replace")
        if runner.case_diagnostic_error(row["name"],output,row["returncode"]):
            raise ValueError("Original process log contains runtime diagnostics")
        if completion(row["name"],output) != row.get("completion",{}):
            raise ValueError("Assertion receipt differs from original process log")
        if row["name"] in ("test_pixelboats_cruise", "test_pixelboats_large_world", "test_pixelboats_voyage_migration", "test_pixelboats_marine_voyage", "test_pixelboats_maritime_workbench", "test_pixelboats_maritime_equipment", "test_pixelboats_pressure_workbench", "test_pixelboats_pressure_voyage", "test_pixelboats_lab_campaign", "test_pixelboats_harbour_rescue", "test_pixelboats_trench_workbench", "test_pixelboats_voyage_dialog", "test_pixelboats_breach_aperture", "test_pixelboats_breach_head", "test_pixelboats_reef_recovery") + DISPLAY_CASES:
            source = row["completion"].get("source_revision")
            if not isinstance(source, str) or not re.fullmatch(r"[0-9a-f]{40}", source) \
                    or source != report.get("source_commit"):
                raise ValueError("Measured source differs from the qualification campaign")
        if row["name"] in ("test_pixelboats_voyage_migration", "test_pixelboats_marine_voyage", "test_pixelboats_maritime_workbench", "test_pixelboats_maritime_equipment", "test_pixelboats_pressure_workbench", "test_pixelboats_pressure_voyage", "test_pixelboats_lab_campaign", "test_pixelboats_harbour_rescue", "test_pixelboats_trench_workbench", "test_pixelboats_voyage_dialog", "test_pixelboats_breach_aperture", "test_pixelboats_breach_head", "test_pixelboats_reef_recovery") and row["completion"].get("native_sha256") != report.get("native_sha256"):
            raise ValueError("Voyage witness used another native runtime")
    for family in VOYAGE_CASES:
        if family in required: verify_voyage_chain(report, path.parent, family)
    if require_graphical:
        for name in ("test_pixelboats_workbench",) + DISPLAY_CASES:
            boat = next(row for row in rows if row["name"] == name)
            if not boat.get("requires_display") or "--headless" in boat.get("command",[]):
                raise ValueError("Actual graphical boating witness was not executed: " + name)
            if boat["completion"].get("headless") is not False:
                raise ValueError("The boating fixture did not observe a graphical renderer: " + name)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--package", type=Path)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--package-application", action="store_true",
                        help="Run the explicit extracted-application matrix after complete source qualification")
    parser.add_argument("--regressions", action="store_true")
    parser.add_argument("--case", action="append", choices=FOCUSED + REGRESSIONS)
    parser.add_argument("--expedition", choices=("archipelago","coastal_trench","reef_passage","cargo_route"))
    parser.add_argument("--development", action="store_true")
    args = parser.parse_args()
    if args.expedition and (args.case != ["test_pixelboats_large_world"] or args.package or args.package_application or args.regressions or args.graphical):
        raise ValueError("An expedition is a separate headless source-bound physical traversal case")
    if args.package_application and (args.package is None or not args.graphical or args.case or args.development):
        raise ValueError("Packaged application qualification requires a sealed package, graphical execution and the complete application matrix")
    platform = "windows" if sys.platform == "win32" else "linux"
    source = subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    project = args.package.resolve() if args.package else ROOT
    if args.output.exists():
        raise ValueError("Evidence directory must be new; original failures are retained")
    if not args.development and args.candidate is None:
        raise ValueError("Qualification requires an attested source-built candidate")
    if not args.development:
        subprocess.run(["git","diff","--exit-code","HEAD","--","tools/pixelboats"],cwd=ROOT,check=True)
    before = {} if args.development else custody.project_inputs()
    driver = driver_identity()
    candidate = custody.candidate(args.candidate,platform) if args.candidate else None
    runtime = project / custody.NATIVE[platform]
    if candidate and sha(runtime) != candidate["sha256"]:
        raise ValueError("Installed native runtime differs from the attested build")
    rapier = json.loads((ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json").read_text())
    if sha(project / custody.RAPIER[platform]) != rapier["sha256"]:
        raise ValueError("Installed Rapier differs from accepted dependency")
    package_manifest = custody.verify_package(project,candidate) if args.package else None
    engine = args.godot.resolve(strict=True)
    version = subprocess.check_output([str(engine),"--version"],text=True,timeout=30).strip()
    if version != custody.VERSION:
        raise ValueError("Godot version differs from the repository pin")
    requested = (list(PACKAGED_FOCUSED) + list(REGRESSIONS)) if args.package_application else \
        (args.case or list(FOCUSED) + (list(REGRESSIONS) if args.regressions else []))
    if len(requested) != len(set(requested)):
        raise ValueError("Duplicate test request")
    available = {case.name:case for case in runner.discover_cases()}
    if "test_pixelboats_voyage" in available:
        available["test_pixelboats_voyage_principal"] = available["test_pixelboats_voyage"]
    if any(name not in available for name in requested):
        raise ValueError("A requested actual fixture is missing")
    args.output.mkdir(parents=True)
    report = {"schema":"cybersand-pixelboats-qualification-v1","status":"running","completed":False,
              "development":args.development,"platform":platform,"source_commit":source,
              "candidate":candidate,"driver_inputs":driver,"godot_version":version,
              "godot_sha256":sha(engine),"native_sha256":sha(runtime),"rapier_sha256":rapier["sha256"],
              "package":package_manifest,"results":[],"requested_cases":list(requested),
              "qualification_scope":"packaged_application" if args.package_application else ("selected_cases" if args.case else "complete_source")}
    if args.expedition:
        report["expedition"] = args.expedition
    if args.package_application:
        upstream = package_manifest.get("qualification_report_sha256", "")
        if not re.fullmatch(r"[0-9a-f]{64}", str(upstream)):
            raise ValueError("Extracted application has no sealed upstream full qualification identity")
        report["upstream_full_qualification_sha256"] = upstream
    report_path = args.output / "qualification.json"
    write(report_path,report)
    previous_root = runner.ROOT
    runner.ROOT = project
    failed = False
    try:
        cases = [runner.Case("import",("--editor","--quit"),execution_policy.watchdog_seconds("godot_import_seconds"),3)]
        voyage_files = {}
        for name in requested:
            case = available[name]
            graphical = args.graphical and name in ("test_pixelboats_workbench",) + DISPLAY_CASES
            flags = case.flags
            if args.expedition and name == "test_pixelboats_large_world": flags += ("--","--expedition",args.expedition)
            if graphical and platform == "windows": flags += ("--rendering-driver","opengl3_angle")
            timeout = max(case.timeout, 2100) if name == "test_pixelboats_large_world" else \
                (max(case.timeout, 1200) if name in ("test_pixelboats_voyage_principal", "test_pixelboats_maritime_science") else case.timeout)
            if name in VOYAGE_CASES:
                voyage_path = (args.output / (name+"_create-data") / "wet-voyage.cyboat").resolve()
                voyage_files[name+"_create"] = voyage_path
                principal_flags = ("--voyage-principal",) if name.endswith("_principal") else ()
                cases.append(runner.Case(name+"_create", flags+("--", "--voyage-create", str(voyage_path))+principal_flags, timeout, case.weight))
                flags += ("--", "--voyage-reopen", str(voyage_path))+principal_flags
            cases.append(runner.Case(name,flags,timeout,case.weight,graphical))
        for case in cases:
            case_output = (args.output / (case.name + "-data")).resolve()
            case_output.mkdir()
            profile = case_output / "profile"
            profile.mkdir()
            env = dict(os.environ,CYBERSAND_PIXELBOATS_OUTPUT=str(case_output),CYBERSAND_SOURCE_REVISION=source,
                       GODOT_SILENCE_ROOT_WARNING="1",CYBERSAND_MATERIAL_PUBLICATION="auto")
            env.update({key:str(profile) for key in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME")})
            if case.name in DISPLAY_CASES:
                env["CYBERSAND_RENDER_PENDING_COMPACT"] = "1" if case.name.endswith("_compact") else "0"
            row,bad = runner.run_case(str(engine),case,args.output,"pixelboats",env=env)
            try:
                row["completion"] = completion(case.name,(args.output / row["log"]).read_text(encoding="utf-8",errors="replace"))
                if case.name == "test_pixelboats_large_world":
                    models = {"archipelago":"pixelboat_rescue","coastal_trench":"pixelboat_tug","reef_passage":"pixelboat_survey","cargo_route":"pixelboat_platform","long_coast":"pixelboat_motor"}
                    route = args.expedition or "long_coast"
                    if (row["completion"].get("route") != route or row["completion"].get("vessel") != models[route] or row["completion"].get("source_revision") != source):
                        raise ValueError("Physical route, vessel or source does not match the requested traversal")
            except (ValueError,KeyError,json.JSONDecodeError) as error:
                row.update(status="failed",completion_error=str(error))
                bad = True
            report["results"].append(row)
            if case.name in voyage_files:
                voyage_path = voyage_files[case.name]
                artifact_key = "principal_voyage_artifacts" if case.name == "test_pixelboats_voyage_principal_create" else "voyage_artifacts"
                report[artifact_key] = {}
                for name, artifact_path in (("voyage", voyage_path), ("witness", Path(str(voyage_path)+".witness"))):
                    if artifact_path.is_file():
                        report[artifact_key][name] = {"path": artifact_path.relative_to(args.output.resolve()).as_posix(), "sha256": sha(artifact_path)}
            failed |= bad
            write(report_path,report)
        if not failed:
            for family in VOYAGE_CASES:
                if family in requested: verify_voyage_chain(report, args.output, family)
        if not args.development and (custody.project_inputs() != before or driver_identity() != driver):
            raise ValueError("Qualification source changed while engine processes ran")
        if args.package and custody.verify_package(project,candidate) != package_manifest:
            raise ValueError("Extracted evaluator payload changed while engine processes ran")
        report.update(status="failed" if failed else "passed",completed=True)
        if args.package_application and not failed:
            write(report_path,report)
            verify_report(report_path,require_graphical=True,required=PACKAGED_FOCUSED+REGRESSIONS)
    except BaseException as error:
        report.update(status="failed",error=f"{type(error).__name__}: {error}")
        raise
    finally:
        runner.ROOT = previous_root
        write(report_path,report)
    print(json.dumps({key:report[key] for key in ("status","development","platform","source_commit","completed")}))
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
