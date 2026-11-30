#!/usr/bin/env python3
"""Independent hydromechanics review of computational rigid-energy records."""
from __future__ import annotations
import argparse, hashlib, json, math, pathlib


def sha(data): return hashlib.sha256(data).hexdigest()


def inspect(row):
    m=row["measurement"];columns={k:i for i,k in enumerate(m["columns"])}
    observations=m["warmup_samples"]+m["samples"]
    states=m["final"]["positions_and_velocities"]
    properties=m["mass_properties_after_first_step"]
    kinetic=potential=drop=0.0
    for i,(state,p) in enumerate(zip(states,properties)):
        x,y,theta,vx,vy,omega=state;mass=p["mass"];inertia=p["inertia"]
        assert p["local_com"]==[0,0] and p["observed_total_gravity"]==[0,156]
        assert math.isclose(inertia,mass*128/12,rel_tol=2e-7)
        kinetic+=.5*mass*(vx*vx+vy*vy)+.5*inertia*omega*omega
        potential-=mass*156*y
        drop+=mass*156*(4+8*i)
    def col(name): return [s[columns[name]] for s in observations]
    assert not m["failures"] and m["pass"] and m["energy_protocol"]["can_sleep"] is False
    assert max(col("reported_sleeping_bodies"))==0
    assert max(abs(e-k-u) for e,k,u in zip(col("mechanical_energy_mass_pixel2_per_second2"),
        col("kinetic_energy_mass_pixel2_per_second2"),col("potential_energy_mass_pixel2_per_second2")))<1e-6
    recorded=col("mechanical_energy_mass_pixel2_per_second2")[-1]
    # The source observer uses Godot float32 Vector2 squared length/dot products.
    # This independently recomputes from serialized coordinates in Python doubles.
    bound=5e-7*(abs(kinetic)+abs(potential)+1)
    assert abs(recorded-kinetic-potential)<bound
    count=len(states);connected=row["config"].get("joints_enabled",True)
    assert m["final"]["constraint_error"]["joints"]==(count if connected else 0)
    assert len(observations)==int(row["config"]["warmup"]+row["config"]["steps"])
    duration=len(observations)*row["config"]["fixed_dt"]
    assert math.isclose(duration,7,rel_tol=1e-12)
    first=col("mechanical_energy_mass_pixel2_per_second2")[0]
    reference=None
    if not connected:
        # A diagnostic semi-implicit freefall reference, not a general solver model.
        dt=row["config"]["fixed_dt"];iterations=row["config"]["solver_iterations"]
        reference=-.5*sum(p["mass"] for p in properties)*156**2*dt**2/iterations
        assert math.isclose(first,reference,rel_tol=2e-6,abs_tol=1e-5)
    return {"case":row["case"],"repeat":row["repeat"],"observed_steps":len(observations),
        "duration":duration,"maximum_sleeping":max(col("reported_sleeping_bodies")),
        "final_recorded_energy":recorded,"independently_recomputed_final_energy":kinetic+potential,
        "energy_readback_roundoff_bound":bound,"first_step_energy":first,"freefall_first_step_reference":reference,
        "drop_reference":drop if connected else None,"loss_fraction":-recorded/drop if connected else None,
        "maximum_anchor_error":max(col("joint_anchor_max_error_pixels")),
        "final_state_sha256":sha(json.dumps(states,separators=(",",":"),sort_keys=True).encode()),
        "passed":True}


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--principal",type=pathlib.Path,required=True);ap.add_argument("--pgs",type=pathlib.Path,required=True)
    ap.add_argument("--output",type=pathlib.Path,required=True);args=ap.parse_args()
    reviewed=[];inputs=[];lookup={}
    for path in (args.principal,args.pgs):
        raw=path.read_bytes();data=json.loads(raw)
        assert data["pass"] and not data["failures"]
        inputs.append({"name":path.name,"sha256":sha(raw),"apparatus_sha256":data["apparatus_sha256"]})
        for row in data["runs"]:
            reviewed.append(inspect(row));lookup[row["case"],row["repeat"]]=row
    equivalence=[]
    for a,b in [("freefall32-hz60-iterations8-tip1","freefall32-hz120-iterations4-tip1"),
                ("freefall32-hz60-iterations4-tip1","freefall32-hz60-iterations4-pgs4-tip1")]:
        for repeat in range(3):
            left=lookup[a,repeat]["measurement"]["final"]["positions_and_velocities"]
            right=lookup[b,repeat]["measurement"]["final"]["positions_and_velocities"]
            assert left==right
            equivalence.append({"a":a,"b":b,"repeat":repeat,"exact_recorded_state_equal":True})
    result={"schema":"rr002.independent-rigid-energy-review.v1","classification":"independent reduction of actual accepted-Rapier diagnostics",
        "apparatus_sha256":sha(pathlib.Path(__file__).read_bytes()),"inputs":inputs,"runs":reviewed,"equivalence":equivalence,
        "passed":True,"limitations":["No independent runtime rerun; independent source and raw-record analysis",
            "Double recomputation differs slightly from Godot float32 vector arithmetic",
            "First-step freefall reference is not a general model of contacts, constraints or externally sampled fluid forces",
            "No owner physical-quality threshold or whole-application cadence conclusion"]}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"reviewed_runs":len(reviewed),"passed":True,"input_identities":inputs}))


if __name__=="__main__": main()
