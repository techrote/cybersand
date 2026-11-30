#!/usr/bin/env python3
"""Declared prediction for an eight-body bounded wake transaction.

Uses the independently checked one-owner source replay. No World/engine runs.
The optional observation argument cross-checks a later native witness without
altering the model or its previously recorded prediction.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, pathlib, platform
import wake_replay as replay

POSITIONS=[(64,136),(144,136),(224,136),(304,136),(64,184),(144,184),(224,184),(304,184)]


def evaluate(name, split, reverse_ids, wave, stationary_prefix=False):
    rects=[[-14+i*4,0,4,16] for i in range(8)] if split else [[0,0,32,16]]
    order=list(reversed(range(8))) if reverse_ids else list(range(8))
    remaining=1024; bodies=[]; total_faces=total_skips=total_capacity=0
    for ordinal, logical in enumerate(order):
        row=dict(fixture=name, angle=0,omega=0,velocity=[0 if stationary_prefix and logical<6 else 20,0],position=POSITIONS[logical],
                 dt=1/60,mass=20,inertia=20*(32**2+16**2)/12,water_law="Wave" if wave else "Current",area=512,rectangles=rects)
        case=replay.Case(row)
        if remaining:
            flux, diag=case.wake(attempt_budget=remaining)
            status="visited"
        else:
            flux={};diag=dict(changed_faces=0,attempts=0,skips=0,capacity=0);status="not visited after global exhaustion"
        remaining-=diag["attempts"];total_faces+=diag["changed_faces"]
        total_skips+=diag["skips"];total_capacity+=diag["capacity"]
        bodies.append(dict(logical=logical,owner_id=ordinal+1,position=POSITIONS[logical],velocity=row["velocity"],status=status,
                           face_flux=replay.flux_rows(flux),diagnostics=diag,response=case.resistance(flux)))
    return dict(fixture=name,body_count=8,proxy_count=8*len(rects),water_law="Wave" if wave else "Current",
                actual_cells_per_body=512,global_attempts=1024-remaining,total_changed_faces=total_faces,
                total_skipped_faces=total_skips,total_capacity_hits=total_capacity,bodies=bodies)


def run():
    results=[evaluate(*config) for config in [
        ("current_single",False,False,False),("current_split",True,False,False),
        ("wave_single",False,False,True),("wave_split",True,False,True),("wave_split_reverse_ids",True,True,True),
        ("wave_split_six_stationary",True,False,True,True),("wave_split_six_stationary_reverse_ids",True,True,True,True)]]
    by={r["fixture"]:r for r in results};checks=[]
    for name in by:
        checks.append(dict(check="global_bound",fixture=name,passed=by[name]["global_attempts"]<=1024))
    single=by["wave_single"];split=by["wave_split"]
    checks.append(dict(check="single_all_owners_receive_same_work",passed=[b["diagnostics"]["changed_faces"] for b in single["bodies"]]==[48]*8))
    checks.append(dict(check="split_predicted_late_owner_truncation",passed=[b["diagnostics"]["changed_faces"] for b in split["bodies"]]==[48]*6+[22,0]))
    for i in range(6):
        checks.append(dict(check="equivalent_early_owner_fields",logical=i,passed=single["bodies"][i]["face_flux"]==split["bodies"][i]["face_flux"]))
    for i in range(8):
        a,b=by["current_single"]["bodies"][i],by["current_split"]["bodies"][i]
        checks.append(dict(check="Current_cover_control",logical=i,passed=a["response"]["resistance_impulse"]==b["response"]["resistance_impulse"]))
    still=by["wave_split_six_stationary"]
    checks.append(dict(check="zero_velocity_owners_consume_attempt_budget",passed=[b["diagnostics"]["changed_faces"] for b in still["bodies"]]==[0]*6+[22,0]))
    reverse=by["wave_split_six_stationary_reverse_ids"]
    checks.append(dict(check="moving_owners_first_receive_full_feedback",passed=[b["diagnostics"]["changed_faces"] for b in reverse["bodies"]]==[48,48]+[0]*6))
    return results,checks


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--observed",type=pathlib.Path)
    p.add_argument("--output",type=pathlib.Path,required=True)
    a=p.parse_args();a.output.mkdir(parents=True,exist_ok=False)
    results,checks=run(); observed_sha=None
    if a.observed:
        raw=a.observed.read_bytes();observed_sha=hashlib.sha256(raw).hexdigest()
        observed={r["fixture"]:r for r in map(json.loads,raw.splitlines())}
        for r in results:
            actual=observed[r["fixture"]]
            for predicted_key, observed_key in [("global_attempts","last_sample_points"),("total_changed_faces","last_changed_faces"),
                                                 ("total_skipped_faces","skipped_faces"),("total_capacity_hits","capacity_hits")]:
                checks.append(dict(check="native_"+predicted_key,fixture=r["fixture"],passed=r[predicted_key]==actual["wake"][observed_key]))
            fields={b["logical"]:b for b in actual["after"]["bodies"]}
            responses={b["logical"]:b["hydromechanics"] for b in actual["bodies"]}
            for b in r["bodies"]:
                checks.append(dict(check="native_complete_flux_field",fixture=r["fixture"],logical=b["logical"],passed=b["face_flux"]==fields[b["logical"]]["face_flux"]))
                for key in ["resistance_impulse","mean_flow"]:
                    error=max(abs(x-y) for x,y in zip(b["response"][key],responses[b["logical"]][key]))
                    checks.append(dict(check="native_"+key,fixture=r["fixture"],logical=b["logical"],error=error,passed=error<1e-6))
    metadata=dict(schema="rr002.multi-owner-wake-model.v1",classification="executed source-equation prediction" if not a.observed else "source-equation prediction independently compared with later native records",
        recorded_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),source_donor=replay.DONOR,
        apparatus_sha256=hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        dependency_sha256=hashlib.sha256(pathlib.Path(replay.__file__).read_bytes()).hexdigest(),
        python=platform.python_version(),cases=len(results),checks=len(checks),passed=all(c["passed"] for c in checks),
        observed_raw_sha256=observed_sha,limitations=["No native World/engine is executed by this model",
          "Separated fully submerged rectangular solids, initial flux zero, no angular velocity; one transaction only",
          "All external candidate positions are identical for the two covers; internal seams consume attempts",
          "A global budget limits feedback only; later owners still receive their own hydromechanical observation",
          "Native/API admission and default authored capacity are distinct from measured real-time throughput"])
    for name,value in [("multi-owner-predictions.json",results),("multi-owner-checks.json",checks),("multi-owner-metadata.json",metadata)]:
        (a.output/name).write_text(json.dumps(value,indent=2,sort_keys=True)+"\n")
    (a.output/"multi-owner-wake-model.py").write_bytes(pathlib.Path(__file__).read_bytes())
    (a.output/"wake-replay.py").write_bytes(pathlib.Path(replay.__file__).read_bytes())
    print(json.dumps(metadata))
    if not metadata["passed"]:print(json.dumps([c for c in checks if not c["passed"]],indent=2))
    return 0 if metadata["passed"] else 1


if __name__=="__main__": raise SystemExit(main())
