#!/usr/bin/env python3
"""Controlled ablation of existing barrier; no production selection or admission claim."""
import argparse, json, pathlib, statistics, subprocess, sys, os
sys.path.insert(0,"tools/material_renaissance")
import benchmark
root=pathlib.Path("evidence").resolve()
if "--prepare" in sys.argv:
    for name in ("material_renaissance.cpp","material_dispatch_profile.cpp"):
        path=root/"staged"/name
        src=path.read_text()
        needle="World world(config);"
        assert src.count(needle)==1
        src=src.replace(needle, "#if defined(MEGAFLORA009_DIAGNOSTIC_BARRIER)\n        config.pubpres_task_completion_barrier = true;\n#endif\n        "+needle)
        path.write_text(src)
    raise SystemExit(0)
args=argparse.Namespace(warmup=32,mature_warmup=1024,ticks=128,sparse_ticks=4096,seed=807,timeout=600.0)
report={"scope":"diagnostic only; profiling instruments work and disables C certified-rest shortcut; active fixtures only; no production default change","cpu":benchmark.cpu_model(),"product_source":os.environ["PRODUCT_SOURCE"],"ordinary":[],"profile":[],"complete":False}
out=root/"phase-review.json"
benchmark.write_json(out,report)
with (root/"phase-ordinary.runs.jsonl").open("x") as raw:
    for side in (512,2048):
        rows=[]
        for repeat in range(3):
            for role in (("baseline","candidate") if repeat%2==0 else ("candidate","baseline")):
                row=benchmark.execute(root/("ordinary-"+("original" if role=="baseline" else "barrier")),args,"active_liquids",side,4)
                row.update(role=role,repeat=repeat)
                raw.write(json.dumps(row)+"\n"); raw.flush(); rows.append(row)
        report["ordinary"].append(benchmark.reduce_group("active_liquids",side,4,rows))
        benchmark.write_json(out,report)
        for i,mode in enumerate(("original","barrier","barrier","original")):
            cmd=[str(root/("profile-"+mode)),"--scene","active_liquids","--size",str(side),"--workers","4","--ticks","128","--warmup","32","--seed","807"]
            p=subprocess.run(cmd,capture_output=True,text=True,timeout=600)
            (root/f"profile-{side}-{i}-{mode}.stdout").write_text(p.stdout)
            (root/f"profile-{side}-{i}-{mode}.stderr").write_text(p.stderr)
            p.check_returncode()
            v=json.loads(p.stdout)
            assert v["semantic_ticks"]==128 and len(v["rows"])==128 and v["side"]==side and v["workers"]==4
            times=[r["elapsed_ns"] for r in v["rows"]]
            slow=sorted(v["rows"],key=lambda r:r["elapsed_ns"],reverse=True)[:3]
            report["profile"].append({"side":side,"order":i,"mode":mode,"setup_tuple_digest":v["setup_tuple_digest"],"final_tuple_digest":v["final_tuple_digest"],"median_elapsed_ns":statistics.median(times),"slowest_three_intervals":slow})
            benchmark.write_json(out,report)
report["profile_tuple_identity"]=all(len({r[k] for r in report["profile"] if r["side"]==side})==1 for side in (512,2048) for k in ("setup_tuple_digest","final_tuple_digest"))
report["complete"]=True
benchmark.write_json(out,report)
raise SystemExit(0 if report["profile_tuple_identity"] and all(r["tuple_identity_pass"] for r in report["ordinary"]) else 1)
