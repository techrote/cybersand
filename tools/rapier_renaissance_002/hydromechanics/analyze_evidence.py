#!/usr/bin/env python3
"""Deterministic reductions of RR002 raw research records; no new simulation."""
from __future__ import annotations
import argparse, gzip, hashlib, importlib.util, json, math, pathlib, statistics

HERE=pathlib.Path(__file__).resolve().parent

def digest(data): return hashlib.sha256(data).hexdigest()
def read_rows(path):
    raw=path.read_bytes()
    data=gzip.decompress(raw) if path.suffix==".gz" else raw
    return [json.loads(line) for line in data.splitlines() if line],digest(data)

def model():
    spec=importlib.util.spec_from_file_location("rr002_integration",HERE/"integration_model.py")
    value=importlib.util.module_from_spec(spec);spec.loader.exec_module(value)
    return value

def mean(values): return statistics.mean(values)
def rms_about(values,centre): return math.sqrt(mean([(v-centre)**2 for v in values]))

def reduce_adapter(rows):
    m=model();cross=[]
    for row in rows:
        if not row["fixture"].startswith("cover_"):continue
        q=m.midpoint(row["rectangles"],row["angle"],row["position"][1]-96,2)
        h=row["hydromechanics"]
        cross.append(dict(fixture=row["fixture"],model_area=q["area"],native_area=h["wet_area"],area_delta=q["area"]-h["wet_area"],
            torque_delta=q["buoyancy_torque"]-h["buoyancy_torque"]))
    by={row["fixture"]:row for row in rows}
    a,b=by["right_wall_x141"],by["right_wall_x142"]
    wall={"same_water_quantity":a["water_after"]==b["water_after"],"same_body_mask":a["union_mask"]==b["union_mask"],
        "same_immediate_census":a["local_material_census"]==b["local_material_census"],
        "area_ratio":a["hydromechanics"]["wet_area"]/b["hydromechanics"]["wet_area"],
        "torque_delta":a["hydromechanics"]["torque"]-b["hydromechanics"]["torque"]}
    return dict(wall_control=wall,native_model_comparison=cross,
        max_native_model_area_delta=max(abs(r["area_delta"]) for r in cross),
        max_native_model_torque_delta=max(abs(r["torque_delta"]) for r in cross))

def equilibrium(rectangles,mass=3.5):
    m=model();lo,hi=-6.,6.
    for _ in range(80):
        mid=(lo+hi)/2
        if m.midpoint(rectangles,0,mid,2)["area"]<mass/.02:lo=mid
        else:hi=mid
    return 96+(lo+hi)/2

def reduce_dynamics(rows):
    output=[]
    for row in rows:
        states=row["trajectory"];tail=states[-120:];dt=row["dt"]
        y=[s["position"][1] for s in tail];v=[s["velocity"][1] for s in tail];angles=[s["angle"] for s in tail]
        target=96+row["mass"]/(.02*24)-6
        first=states[0];gravity=row["manual_gravity_impulse"]
        expected_v=[(first["applied_impulse"][i]+gravity[i])/row["mass"] for i in range(2)]
        expected_omega=first["applied_torque"]/row["inertia"]
        peaks=[]
        for i in range(121,len(states)):
            if states[i-1]["velocity"][1]>0>=states[i]["velocity"][1]:
                a=states[i-1]["velocity"][1];b=states[i]["velocity"][1]
                peaks.append((i+a/(a-b))*dt)
        periods=[b-a for a,b in zip(peaks,peaks[1:])]
        output.append(dict(fixture=row["fixture"],mode=row["mode"],water_law=row.get("water_law","Wave (initial control)"),
            buoyancy_oracle=row.get("buoyancy_oracle",False),steps=len(states),duration_seconds=len(states)*dt,
            tail_seconds=len(tail)*dt,tail_mean_y=mean(y),tail_rms_y_about_mean=rms_about(y,mean(y)),tail_mean_vy=mean(v),
            tail_rms_angle=rms_about(angles,0),tail_angle_range=max(angles)-min(angles),
            analytic_flat_plane_equilibrium_y=target,midpoint_model_equilibrium_y=equilibrium(row["rectangles"],row["mass"]),
            tail_mean_minus_plane=mean(y)-target,first_velocity=first["velocity"],first_omega=first["omega"],
            first_velocity_impulse_prediction_error=[first["velocity"][i]-expected_v[i] for i in range(2)],
            first_omega_impulse_prediction_error=first["omega"]-expected_omega,
            oscillation_peak_intervals_seconds=periods,mean_peak_interval_seconds=mean(periods) if periods else None,
            capacity_limited_steps=row["capacity_limited_steps"],correction_steps=row["correction_steps"],
            water_quantity_preserved=row["water_start"]==row["water_end"],wake_changed_faces=row.get("wake",{}).get("changed_faces")))
    native=[r["tail_mean_y"] for r in output if r["fixture"].startswith("frozen_float_")]
    oracle=[r["tail_mean_y"] for r in output if r["fixture"].startswith("oracle_float_")]
    return dict(trajectories=output,native_cover_equilibrium_range=max(native)-min(native) if native else None,
        oracle_cover_equilibrium_range=max(oracle)-min(oracle) if oracle else None,
        limitations=["Last-window descriptive statistics are not a universal settling threshold",
            "Short ten-step obstacle controls are not equilibrium estimates",
            "Body kinetic energy alone is not total fluid/body energy",
            "The flat-plane oracle is a research comparison with known reservoir geometry"])

def reduce_native(rows):
    successful=[entry for entry in rows if "result" in entry]
    groups={}
    for entry in successful:
        r=entry["result"];key=(r["scenario"],r["mask"],r["workers"])
        groups.setdefault(key,[]).append(r)
    summaries=[]
    for (scenario,mask,workers),values in sorted(groups.items()):
        summaries.append(dict(scenario=scenario,mask=mask,workers=workers,repeats=len(values),
            tick_p50_ms_mean=mean([v["tick_p50_ms"] for v in values]),tick_p50_ms_runs=[v["tick_p50_ms"] for v in values],
            tick_p95_ms_runs=[v["tick_p95_ms"] for v in values],mask_p50_ms_mean=mean([v["mask_p50_ms"] for v in values]),
            tick_total_ms_mean=mean([sum(v["tick_ms"]) for v in values]),
            wave_phase_ms={k:mean([v["wave"][k]/1e6 for v in values]) for k in values[0]["wave"] if k.endswith("_ns")},
            physical_hashes=sorted({v["physical_hash"] for v in values}),content_hashes=sorted({v["content_hash"] for v in values}),
            quiescent_hashes=sorted({v["quiescent_hash"] for v in values}),
            deterministic_counts={k:values[0][k] for k in ["visited_cells","moved_cells","contacts","contact_impulse_x","contact_impulse_y",
                "pair_events","peak_steam_cells","peak_fire_cells","hard_revision_changed_ticks","chunk_allocations","temperature_allocations"]},
            solved_chunks=values[0]["wave"]["solved_chunks"],wave_tasks=values[0]["wave"]["tasks"]))
    pairs=[]
    lookup={(e["result"]["scenario"],e["result"]["mask"],e["result"]["workers"],e["repeat"]):e["result"] for e in successful}
    for (scenario,mask,workers,repeat),a in lookup.items():
        if mask!="static":continue
        b=lookup.get((scenario,"static_retained",workers,repeat))
        if b is None:continue
        keys=["physical_hash","content_hash","quiescent_hash","contacts_per_tick","contact_x_per_tick","contact_y_per_tick","water_per_tick","steam_per_tick",
              "ballistic_impulse_x","ballistic_impulse_y","pair_events","moved_cells"]
        pairs.append(dict(scenario=scenario,workers=workers,repeat=repeat,equality={key:a[key]==b[key] for key in keys}))
    return dict(groups=summaries,retained_mask_pairs=pairs,failed_entries=[r for r in rows if "result" not in r],
        limitations=["Hosted standalone native timings, not owner or whole-application performance",
            "Different mask scenarios change workload and are not optimization pairs",
            "Equal cell content is weaker than equal full future-affecting state",
            "Physical and quiescent hashes include Wave sleep/cache continuation state"])

def main():
    ap=argparse.ArgumentParser();ap.add_argument("kind",choices=["adapter","dynamics","native"])
    ap.add_argument("--input",type=pathlib.Path,required=True);ap.add_argument("--output",type=pathlib.Path,required=True)
    args=ap.parse_args();rows,raw_hash=read_rows(args.input)
    result={"schema":"rr002.hydro-analysis.v1","classification":"reduction of retained raw evidence",
        "input_name":args.input.name,"input_uncompressed_sha256":raw_hash,"analysis_source_sha256":digest(pathlib.Path(__file__).read_bytes()),
        "integration_model_sha256":digest((HERE/"integration_model.py").read_bytes()),"kind":args.kind,
        "analysis":{"adapter":reduce_adapter,"dynamics":reduce_dynamics,"native":reduce_native}[args.kind](rows)}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"output":str(args.output),"input_rows":len(rows),"kind":args.kind}))

if __name__=="__main__": main()
