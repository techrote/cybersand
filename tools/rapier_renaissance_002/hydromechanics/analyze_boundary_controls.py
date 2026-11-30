#!/usr/bin/env python3
"""Reduce actual supplementary-native surface/wake and backend property controls."""
from __future__ import annotations
import argparse, hashlib, json, math, pathlib


def sha(b):return hashlib.sha256(b).hexdigest()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--evidence-root",type=pathlib.Path,required=True);p.add_argument("--output",type=pathlib.Path,required=True)
    a=p.parse_args();data={};identities={}
    for name in ["surface-controls-01","wake-order-01","wake-order-02","wake-order-03","dynamics-readback-01"]:
        root=a.evidence_root/name;raw=(root/"adapter-results.jsonl").read_bytes();meta=json.loads((root/"adapter-metadata.json").read_text())
        assert meta["passed"]
        data[name]={r["fixture"]:r for r in map(json.loads,raw.splitlines())}
        identities[name]={"raw_sha256":sha(raw),"metadata_sha256":sha((root/"adapter-metadata.json").read_bytes()),
            "snapshot_sha256":meta["snapshot_sha256"],"native_sha256":meta["native_sha256"],
            "godot_sha256":meta["godot_sha256"],"rapier_sha256":meta.get("rapier_sha256"),"terminal":meta["terminal"]}
    surface=data["surface-controls-01"]
    assert all(r["resistance_kinetic_energy_change"]<=1e-5 for r in surface.values())
    wet=surface["frame_wet_cavity_moving"];dry=surface["frame_dry_cavity_moving"]
    assert wet["local_material_census"]["cavity_water"]==160 and dry["local_material_census"]["cavity_empty"]==160
    assert wet["hydromechanics"]==dry["hydromechanics"]
    moving={k:r for k,r in surface.items() if k.startswith("moving_cover_")}
    assert len({r["union_mask"]["boolean_sha256"] for r in moving.values()})==1
    moving_summary={k:{n:r["hydromechanics"][n] for n in ["wet_area","wetted_surface","resistance_impulse","resistance_torque"]} for k,r in moving.items()}
    timestep=[]
    for hz in [30,60,120]:
        r=surface["small_mass_capacity_dt_"+str(hz)];h=r["hydromechanics"]
        assert math.isclose(-h["impulse"][1],32*r["mass"],rel_tol=1e-6)
        timestep.append({"hz":hz,"dt":r["dt"],"mass":r["mass"],"upward_impulse":-h["impulse"][1],
            "upward_force_equivalent":-h["impulse"][1]/r["dt"],"capacity_scale":h["capacity_scale"]})
    for name in ["wake-order-01"]:
        assert all(r["wake"]["changed_faces"]==0 for r in data[name].values())
    wake=data["wake-order-03"]
    for prefix in ["current_","wave_","current_small_","wave_small_","wave_reverse_"]:
        left=wake[prefix+"columns_ascending"];right=wake[prefix+"columns_descending"]
        assert left["union_mask"]==right["union_mask"]
        assert left["water_quantity"]==right["water_quantity"] and left["rectangles"]==list(reversed(right["rectangles"]))
        if prefix in ["current_","current_small_","wave_small_"]:
            assert left["flux_after"]==right["flux_after"]
            assert left["hydromechanics"]["resistance_impulse"]==right["hydromechanics"]["resistance_impulse"]
            assert abs(left["hydromechanics"]["torque"]-right["hydromechanics"]["torque"])<1e-10
        else:
            assert left["flux_after"]!=right["flux_after"]
            assert left["flux_after"]["sum_flux"]==right["flux_after"]["sum_flux"]
    wake_summary={k:{"area":r["area"],"velocity":r["velocity"],"mask":r["union_mask"],"wake":r["wake"],
        "sum_flux":r["flux_after"]["sum_flux"],"resistance_impulse":r["hydromechanics"]["resistance_impulse"],
        "resistance_torque":r["hydromechanics"]["resistance_torque"],"water_quantity":r["water_quantity"]} for k,r in wake.items()}
    properties=[r["actual_properties_after_first_step"] for r in data["dynamics-readback-01"].values()]
    assert all(r==properties[0] for r in properties)
    expected={"mass":3.5,"inertia":210.,"local_com":[0,0],"direct_local_com":[0,0],"direct_total_gravity":[0,0],
        "gravity_scale":0,"linear_damp":0,"angular_damp":0,"can_sleep":False,"is_sleeping":False}
    assert all(properties[0][k]==v for k,v in expected.items())
    result={"schema":"rr002.hydro-boundary-controls.v1","classification":"actual native/accepted-Rapier records reduced without a new runtime",
        "identities":identities,"analysis_source_sha256":sha(pathlib.Path(__file__).read_bytes()),"passed":True,
        "cavity":{"wet_cavity_cells":160,"dry_cavity_cells":160,"hydro_wrench_equal":True,"wetted_surface":wet["hydromechanics"]["wetted_surface"],
            "resistance_impulse":wet["hydromechanics"]["resistance_impulse"],"interpretation":"Reconstructed solid-volume/wet-surface model does not distinguish these interior fluid states; no trapped-air model is claimed"},
        "moving_equivalent_covers":moving_summary,"saturated_timestep_controls":timestep,
        "submerged_vertical_resistance":{k:{"velocity":r["velocity"],"slam":r["slam"],"resistance":r["hydromechanics"]["resistance_impulse"]}
            for k,r in surface.items() if k.startswith("fully_submerged_")},
        "wake_order":wake_summary,"common_backend_properties":properties[0],
        "limitations":["Supplementary donor native, not accepted-main coupling","Wake-order-01 has resolve_overlaps=false, so feedback is gated off and the wake hypothesis was not exercised",
            "Corrected wake controls empty the initial solid footprint; no overlap displacement/correction occurs",
            "Small-control total torque differs only at ~1e-15 due to summation order; do not claim whole-dictionary bitwise identity",
            "Static native witnesses do not establish actual Pixelboats handling, a live mutable-hull defect or production improvement"]}
    a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"passed":True,"surface_cases":len(surface),"wake_cases":len(wake),"property_cases":len(properties)}))


if __name__=="__main__":main()
