#!/usr/bin/env python3
"""Bounded alternating baseline/candidate native measurements; no graphical claims."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess


def plans(max_side):
    island = lambda n: {"ENGINE_BENCH_ISLANDS":str(n), "ENGINE_BENCH_CORES":"8192", "ENGINE_BENCH_TEMP":"islands"}
    return {
        "actors": [("game_mixed",2048,6,warm,120,["--bodies",str(n)],{}) for warm in (0,250) for n in (0,1,5,10)],
        "wave": [("wave_dam",512,6,warm,300,[],{}) for warm in (0,250)],
        "giga": [("island",side,6,60,120,[],island(n)) for side in (2048,4096,8192) if side<=max_side for n in (1,4)],
        "density": [("island",min(max_side,8192),6,60,120,[],island(n)) for n in (1,4,16)],
        "reactive": [(name,1024,6,60,150,[],{}) for name in ("react_acid","react_lava_water","react_combustion","react_layered","react_compound","react_blast")],
    }


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline",type=Path)
    parser.add_argument("candidate",type=Path)
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--plan",choices=("actors","wave","giga","density","reactive","all"),default="all")
    parser.add_argument("--max-side",type=int,choices=(2048,4096,8192),default=4096)
    parser.add_argument("--reps",type=int,default=3)
    args=parser.parse_args()
    if args.reps<1: parser.error("reps must be positive")
    binaries={"baseline":args.baseline.resolve(),"candidate":args.candidate.resolve()}
    identities={k:hashlib.sha256(v.read_bytes()).hexdigest() for k,v in binaries.items()}
    cases=plans(args.max_side)
    selected=list(cases) if args.plan=="all" else [args.plan]
    args.out.parent.mkdir(parents=True,exist_ok=True)
    failed=False
    with args.out.open("w",encoding="utf-8") as stream:
        for plan in selected:
            for case in cases[plan]:
                workload,side,workers,warmup,ticks,extra,overrides=case
                for repeat in range(args.reps):
                    for role in (list(binaries) if repeat%2==0 else list(reversed(binaries))):
                        env={k:v for k,v in os.environ.items() if not k.startswith("ENGINE_BENCH_")}
                        env.update({"ENGINE_BENCH_PJT":"2",**overrides})
                        command=[str(binaries[role]),workload,str(side),str(workers),str(warmup),str(ticks),*extra,"--diag"]
                        row={"plan":plan,"variant":role,"repeat":repeat,"command":command,"environment":{"ENGINE_BENCH_PJT":"2",**overrides},"executable_sha256":identities[role]}
                        try:
                            result=subprocess.run(command,capture_output=True,text=True,env=env,timeout=3600)
                            row["exit"]=result.returncode
                            rows=[json.loads(line) for line in result.stdout.splitlines() if line.startswith("{")]
                            if result.returncode!=0 or len(rows)!=1:
                                raise ValueError(f"exit={result.returncode}; JSON rows={len(rows)}; {result.stderr[-1200:]}")
                            row.update(rows[0])
                            # Completion covers both warm-up and measured ticks.
                            # A successful process exit alone cannot certify that
                            # a quarantined World advanced through the campaign.
                            if row.get("completed_ticks") != warmup + ticks:
                                raise ValueError("World did not complete its requested semantic ticks")
                            row["passed"]=True
                        except (OSError,ValueError,subprocess.TimeoutExpired) as error:
                            row.update(passed=False,error=str(error));failed=True
                        stream.write(json.dumps(row,sort_keys=True)+'\n');stream.flush()
                        print(json.dumps(row,sort_keys=True),flush=True)
    for role,path in binaries.items():
        if hashlib.sha256(path.read_bytes()).hexdigest()!=identities[role]:
            raise RuntimeError("executable changed during measurement")
    return int(failed)

if __name__=='__main__':
    raise SystemExit(main())
