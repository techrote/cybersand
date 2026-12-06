#!/usr/bin/env python3
"""Retain every allocated host; selected 008 comparison is supplemental, not legacy admission."""
import argparse, json, os, pathlib, sys
sys.path.insert(0, "tools/material_renaissance")
import benchmark
root = pathlib.Path("evidence").resolve()
args = argparse.Namespace(warmup=32, mature_warmup=1024, ticks=128, sparse_ticks=4096, seed=807, timeout=600.0)
cases = [(scene, side, workers) for scene in benchmark.UNCHANGED for side in (512,1024,2048) for workers in (1,4)]
report = {"scope":"complete unchanged selected-008 comparison; original legacy full matrix separately retained", "product_source":os.environ["PRODUCT_SOURCE"], "selected_source":os.environ["SELECTED_SOURCE"], "cpu":benchmark.cpu_model(), "affinity":sorted(os.sched_getaffinity(0)), "cases":cases,"groups":[],"completed":False}
out = root / "selected-full.json"
benchmark.write_json(out,report)
with (root / "selected-full.runs.jsonl").open("x") as raw:
    for scene, side, workers in cases:
        rows = []
        for repeat in range(3):
            for role in (("baseline","candidate") if repeat % 2 == 0 else ("candidate","baseline")):
                row = benchmark.execute(root / ("material-" + ("selected" if role == "baseline" else "candidate")),args,scene,side,workers)
                row.update(role=role,repeat=repeat)
                raw.write(json.dumps(row,sort_keys=True)+"\n"); raw.flush()
                rows.append(row)
        report["groups"].append(benchmark.reduce_group(scene,side,workers,rows))
        benchmark.write_json(out,report)
report["completed"]=True
report["selected_comparison_pass"] = all(g["median_throughput_gate_pass"] and g["tuple_identity_pass"] and not g["tail_review_required"] for g in report["groups"])
original = json.loads((root/"original.json").read_text())
report["original_legacy_gate_pass"] = original["completed"] and original["registered_coverage_complete"] and original["mandatory_numeric_and_identity_gates_pass"] and not original["tail_review_required"]
benchmark.write_json(out,report)
raise SystemExit(0 if report["selected_comparison_pass"] and report["original_legacy_gate_pass"] else 1)
