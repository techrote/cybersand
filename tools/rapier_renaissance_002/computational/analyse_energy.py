#!/usr/bin/env python3
"""Reduce controlled chain/freefall traces without inventing quality thresholds."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import statistics

def distribution(values):
    return {"n":len(values),"median":statistics.median(values),"min":min(values),"max":max(values),"values":values}

def analyse_run(run):
    m=run.get("measurement",{})
    valid=bool(m.get("pass",False)) and run.get("returncode")==0 and "ERROR:" not in run.get("stderr","")
    out={"case":run["case"],"repeat":run["repeat"],"valid_apparatus":valid,
         "failures":m.get("failures",[])}
    if not valid:return out
    c=m["config"];dt=float(c["fixed_dt"])
    columns={name:i for i,name in enumerate(m["columns"])}
    measured=m["samples"];warmup=m["warmup_samples"];all_rows=warmup+measured
    def values(name,rows=measured):return [float(row[columns[name]]) for row in rows]
    energy=values("mechanical_energy_mass_pixel2_per_second2",all_rows)
    scale=values("vertical_chain_potential_drop_mass_pixel2_per_second2",all_rows)[-1]
    connected=bool(c.get("joints_enabled",True))
    duration=len(measured)*dt;total_duration=len(all_rows)*dt
    step=values("space_step_usec")
    bridge_indices=[i for name,i in columns.items() if name.endswith("_usec") and name!="energy_observer_usec"]
    bridge=[sum(row[i] for i in bridge_indices) for row in measured]
    property_groups={}
    for properties in m["mass_properties_after_first_step"]:
        key=json.dumps(properties,sort_keys=True,separators=(",",":"))
        group=property_groups.setdefault(key,{"body_count":0,"properties":properties})
        group["body_count"]+=1
    out.update(dt=dt,frequency_hz=1/dt,solver_iterations=c["solver_iterations"],bodies=c["bodies"],
               internal_pgs_iterations=m["settings"].get("physics/rapier/solver/num_internal_pgs_iterations"),
               links_per_chain=c.get("links_per_chain",c["bodies"]),
               expected_constraint_components=m["final"].get("expected_dynamic_constraint_components"),
               tip_mass=c.get("tip_mass",1),connected=connected,measured_steps=len(measured),
               measured_seconds=duration,total_seconds=total_duration,
               actual_installed_joints=m["final"]["constraint_error"]["joints"],
               actual_dynamic_shapes=m["final"]["actual_dynamic_shape_count"],
               reported_sleeping_bodies=m["final"]["sleeping_bodies"],
               reported_sleeping_bodies_max_entire_run=max(values("reported_sleeping_bodies",all_rows)),
               final_state_sha256=hashlib.sha256(json.dumps(m["final"]["positions_and_velocities"],separators=(",",":")).encode()).hexdigest(),
               final_energy=energy[-1],minimum_energy=min(energy),maximum_energy=max(energy),
               energy_after_warmup=energy[len(warmup)-1],
               measured_energy_change=energy[-1]-energy[len(warmup)-1],
               chain_vertical_potential_drop=scale if connected else None,
               final_energy_over_chain_drop=energy[-1]/scale if connected and scale else None,
               maximum_absolute_energy_over_chain_drop=max(map(abs,energy))/scale if connected and scale else None,
               anchor_max_measured=max(values("joint_anchor_max_error_pixels")),
               anchor_max_entire_run=max(values("joint_anchor_max_error_pixels",all_rows)),
               anchor_rms_max_measured=max(values("joint_anchor_rms_error_pixels")),
               step_median_usec=statistics.median(step),
               step_mean_usec=statistics.fmean(step),
               step_total_ms_per_simulated_second=sum(step)/duration/1000,
               step_median_scaled_ms_per_simulated_second=statistics.median(step)/dt/1000,
               bridge_total_ms_per_simulated_second=sum(bridge)/duration/1000,
               energy_observer_total_ms_per_simulated_second=sum(values("energy_observer_usec"))/duration/1000,
               full_measured_loop_ms_per_simulated_second=m["measurement_loop_wall_usec"]/duration/1000,
               mass_properties_sha256=hashlib.sha256(json.dumps(m["mass_properties_after_first_step"],sort_keys=True,separators=(",",":")).encode()).hexdigest(),
               mass_property_groups=list(property_groups.values()))
    if not connected:
        positions=m["final"]["positions_and_velocities"]
        gravity=float(m["mass_properties_after_first_step"][0]["observed_total_gravity"][1])
        y_reference=.5*gravity*total_duration**2;vy_reference=gravity*total_duration
        y_errors=[p[1]-y_reference for p in positions]
        out["freefall"]={"continuous_y":y_reference,"continuous_vy":vy_reference,
            "y_error_min":min(y_errors),"y_error_max":max(y_errors),
            "vy_error_max_abs":max(abs(p[4]-vy_reference) for p in positions),
            "omega_max_abs":max(abs(p[5]) for p in positions),
            "x_error_max_abs":max(abs(p[0]-8*i) for i,p in enumerate(positions)),
            "hypothetical_semiimplicit_y_excess":{str(n):.5*gravity*total_duration*dt/n for n in [1,2,4,8]},
            "model_scope":"Analytical fixed-substep semi-implicit Euler comparison, not an observation of internal solver substeps"}
    return out

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("input",type=Path);p.add_argument("--output",type=Path,required=True)
    args=p.parse_args();raw=args.input.read_bytes()
    data=json.loads(gzip.decompress(raw) if args.input.suffix==".gz" else raw)
    runs=[analyse_run(run) for run in data["runs"]]
    cases={}
    for run in runs:
        group=cases.setdefault(run["case"],{"runs":0,"valid_runs":0,"metrics":{},"final_state_hashes":[]})
        group["runs"]+=1
        if not run["valid_apparatus"]:continue
        group["valid_runs"]+=1;group["final_state_hashes"].append(run["final_state_sha256"])
        for key,value in run.items():
            if key in ["repeat","dt","frequency_hz","solver_iterations","bodies","tip_mass","measured_steps","measured_seconds","total_seconds"]:continue
            if isinstance(value,(int,float)) and not isinstance(value,bool):group["metrics"].setdefault(key,[]).append(value)
    for group in cases.values():
        group["metrics"]={key:distribution(values) for key,values in group["metrics"].items()}
        group["exact_recorded_final_state_repeatability"]=len(set(group["final_state_hashes"]))==1 and group["valid_runs"]>1
    output={"schema":"rr002-constraint-energy-analysis-v1","input":args.input.name,
        "input_sha256":hashlib.sha256(raw).hexdigest(),"apparatus_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "method":"Fresh-process run summaries; equal physical duration, no acceptance thresholds. Energy observer is separately timed.",
        "limitations":["Pinned hosted platform; not owner or whole-application capacity",
                       "Idealized collision-free pins without motors or fluid",
                       "Changing numerical settings can change trajectories; final pose differences are not a failure oracle",
                       "Step cost is inclusive wrapper/engine wall time, not pure solver CPU"],
        "runs":runs,"cases":cases,"source_experiment_pass":data.get("pass"),"failures":data.get("failures",[])}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(output,indent=2,allow_nan=False)+"\n",encoding="utf-8")
    for case,group in cases.items():
        metrics=group["metrics"]
        print(case,"valid",group["valid_runs"],"of",group["runs"],
              "anchor_max",metrics.get("anchor_max_entire_run",{}).get("median"),
              "energy/drop",metrics.get("final_energy_over_chain_drop",{}).get("median"),
              "step_ms/sim_s",metrics.get("step_total_ms_per_simulated_second",{}).get("median"))
    return 0 if all(run["valid_apparatus"] for run in runs) else 1

if __name__=="__main__":raise SystemExit(main())
