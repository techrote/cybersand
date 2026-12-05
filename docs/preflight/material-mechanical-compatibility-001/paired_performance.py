#!/usr/bin/env python3
"""Source-paired, alternating-process native timings. Keep every raw result."""
import argparse, json, os, pathlib, subprocess, statistics, sys
BASE = "9f5ff7bcc191220c945971708c1643c95df15a2d"
SOURCES = ["world", "material_rules", "scheduler_geometry", "settled_world_discovery",
           "object_shard", "object_shard_coordinator"]
SCENARIOS = ["ordinary", "botanical", "mixed"]

def run(cmd, cwd, logfile):
    with logfile.open("w", encoding="utf-8") as f:
        result = subprocess.run([str(x) for x in cmd], cwd=cwd, stdout=f,
                                stderr=subprocess.STDOUT, timeout=1800, check=False)
    return result.returncode

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--cxx", default="g++-13")
    p.add_argument("--out", type=pathlib.Path, required=True)
    p.add_argument("--source", required=True)
    a = p.parse_args()
    root = pathlib.Path.cwd()
    out = a.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    if head != a.source:
        raise SystemExit("candidate source mismatch")
    control = out / "control-source"
    subprocess.run(["git","worktree","add","--detach",str(control),BASE],check=True)
    manifest = {"base": BASE, "candidate":head, "compiler":a.cxx,
                "compiler_version":subprocess.check_output([a.cxx,"--version"],text=True),
                "scope":"native World+Coordinator; immutable occupancy, no selected-engine timing",
                "runs":[]}
    def save():
        (out/"receipt.json").write_text(json.dumps(manifest,indent=2)+"\n")
    try:
        bench=root/"native/bench/material_mechanical_compatibility.cpp"
        for name,path in [("base",control),("candidate",root)]:
            cmd=[a.cxx,"-std=c++20","-O2","-DNDEBUG","-pthread","-I",path/"native/include",
                 bench,*[path/f"native/src/{s}.cpp" for s in SOURCES],"-o",out/name]
            rc=run(cmd,path,out/f"build-{name}.log")
            manifest["runs"].append({"arm":name,"build_exit":rc})
            save()
            if rc: return 1
        cases={}
        failed=False
        for scenario in SCENARIOS:
            for repeat in range(3):
                for arm in (["base","candidate"] if repeat%2==0 else ["candidate","base"]):
                    log=out/f"{scenario}-{repeat}-{arm}.log"
                    rc=run([out/arm,scenario],root,log)
                    record={"scenario":scenario,"repeat":repeat,"arm":arm,"exit":rc}
                    manifest["runs"].append(record)
                    if rc: failed=True;save();continue
                    try:
                        rows=[json.loads(line) for line in log.read_text().splitlines() if line.startswith("{")]
                        if sorted(r["workers"] for r in rows)!=[1,4] or any(r["samples"]!=256 for r in rows):
                            raise ValueError("incomplete case")
                        record["rows"]=rows
                        for r in rows: cases[(scenario,repeat,arm,r["workers"])]=r
                    except Exception as exc:
                        record["parse_error"]=str(exc);failed=True
                    save()
        report=[]
        for scenario in SCENARIOS:
            for workers in [1,4]:
                med=[];tails=[]
                for repeat in range(3):
                    b=cases.get((scenario,repeat,"base",workers));c=cases.get((scenario,repeat,"candidate",workers))
                    if b is None or c is None:failed=True;continue
                    equal=all(b[k]==c[k] for k in ["physical_hash","visited","moved","samples"])
                    med.append(c["p50_ms"]/b["p50_ms"]);tails.append(c["p99_ms"]/b["p99_ms"])
                    if not equal:failed=True
                    report.append({"scenario":scenario,"workers":workers,"repeat":repeat,
                                   "exact_work":equal,"p50_candidate_over_base":med[-1],
                                   "p99_candidate_over_base":tails[-1]})
                if len(med)==3:
                    report.append({"scenario":scenario,"workers":workers,"summary":True,
                                   "median_p50_ratio":statistics.median(med),
                                   "median_p99_ratio":statistics.median(tails)})
        manifest["comparisons"]=report
        manifest["complete"]=not failed
        save()
        print(json.dumps(report,indent=2))
        return int(failed)
    finally:
        subprocess.run(["git","worktree","remove","--force",str(control)],check=False)
if __name__=="__main__":
    sys.exit(main())
