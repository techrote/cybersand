#!/usr/bin/env python3
"""Bounded matched observations, not a new admission gate or a historical hash rebase."""
import csv
import json
import math
import os
from pathlib import Path
import statistics
import subprocess
import sys

CASES = {
    "deep-exact": ("deep", ["w=512", "h=512", "variant=2", "gas=0", "ballistic=0"], [1, 2, 4, 6]),
    "rooms-fast-gas": ("rooms", ["w=512", "h=512", "variant=2", "gas=1", "gascad=4", "recheck=8", "ballistic=0"], [1, 2, 4, 6]),
    "vessels-b2": ("vessels", ["w=512", "h=512", "variant=b2", "gas=0", "inertia=1", "pour=8", "ballistic=1", "bcap=32768"], [1, 2, 4, 6]),
    "owner-b2": ("water-silly-adv-canvas", ["variant=b2", "gas=0", "inertia=1", "pour=8", "ballistic=1", "bcap=32768"], [1, 6]),
}
case = sys.argv[1]
scene, flags, workers = CASES[case]
out = Path("evidence").resolve()
out.mkdir(exist_ok=True)
warm, ticks, period = 60, 120, 10
runs = []
failures = []
traces = {}
def fields(line):
    return dict(x.split("=", 1) for x in line.split()[1:])
for n in workers:
    for ordinal, source in enumerate(("accepted", "candidate", "candidate", "accepted"), 1):
        tag = f"{source}-w{n}-{ordinal}"
        cmd = [str(out / f"bench-{source}"), scene, *flags, f"workers={n}", f"warmup={warm}", f"ticks={ticks}", f"verify={period}", f"csv={out/tag}.csv"]
        (out / f"{tag}.command.json").write_text(json.dumps(cmd, indent=2))
        try:
            with (out / f"{tag}.stdout").open("w") as stdout, (out / f"{tag}.stderr").open("w") as stderr:
                p = subprocess.run(cmd, cwd=source, stdout=stdout, stderr=stderr, timeout=600)
            if p.returncode != 0:
                raise RuntimeError(f"exit={p.returncode}")
            result_lines = [l for l in (out/f"{tag}.stdout").read_text().splitlines() if l.startswith("RESULT ")]
            if len(result_lines) != 1:
                raise RuntimeError("missing or duplicate RESULT")
            result = fields(result_lines[0])
            if int(result["workers"]) != n or int(result["ticks"]) != ticks or result["scene"] != scene:
                raise RuntimeError("result configuration mismatch")
            trace = [fields(l) for l in (out/f"{tag}.stderr").read_text().splitlines() if l.startswith("CHECK ")]
            if [int(t["tick"]) for t in trace] != list(range(period, warm+ticks+1, period)):
                raise RuntimeError("incomplete checkpoint sequence")
            with (out/f"{tag}.csv").open() as f:
                count = sum(1 for _ in csv.DictReader(f))
            if count != warm+ticks:
                raise RuntimeError(f"unexpected per-tick CSV count {count}")
            for key in ("p50_ms", "p95_ms", "p99_ms", "mean_ms"):
                if not math.isfinite(float(result[key])) or float(result[key]) < 0:
                    raise RuntimeError(f"invalid timing: {key}")
            traces[tag] = trace
            runs.append({"tag":tag,"source":source,"workers":n,"result":result})
            print(f"OBSERVATION {case} {tag} {result_lines[0]}", flush=True)
        except Exception as exc:
            failures.append({"tag":tag,"error":str(exc)})
            print(f"FAILED_OBSERVATION {tag}: {exc}", flush=True)

parity = {}
for source in ("accepted","candidate"):
    subset = [r for r in runs if r["source"] == source]
    complete = len(subset) == 2*len(workers)
    identical = bool(complete and all(traces[r["tag"]] == traces[subset[0]["tag"]] and r["result"]["stream"] == subset[0]["result"]["stream"] and r["result"]["final_hash"] == subset[0]["result"]["final_hash"] for r in subset))
    parity[source] = {"complete":complete,"strict_within_source_parity":identical}
    if not identical:
        failures.append({"source":source,"error":"incomplete or nondeterministic strict trace"})
cross = []
for n in workers:
    pair = {}
    for source in ("accepted","candidate"):
        pair[source] = [r for r in runs if r["workers"]==n and r["source"]==source]
    if not all(len(v)==2 for v in pair.values()):
        continue
    a,b = (pair[s][0] for s in ("accepted","candidate"))
    ta,tb = traces[a["tag"]],traces[b["tag"]]
    row = {"workers":n,"strict_cross_source_hash_equal":ta==tb and a["result"]["stream"]==b["result"]["stream"],
           "cross_source_quantity_checkpoints_equal":[{k:t[k] for k in ("tick","visible","overfill","ballistic")} for t in ta]==[{k:t[k] for k in ("tick","visible","overfill","ballistic")} for t in tb]}
    for key in ("mean_ms","p50_ms","p95_ms","p99_ms"):
        med={s:statistics.median(float(r["result"][key]) for r in v) for s,v in pair.items()}
        row[key]={**med,"candidate_over_accepted":med["candidate"]/med["accepted"] if med["accepted"] else None}
    cross.append(row)
    print("MATCHED_OBSERVATION "+json.dumps(row,sort_keys=True),flush=True)
receipt = {"case":case,"warmup":warm,"measured_ticks":ticks,"checkpoint_period":period,"order":"ABBA","runs":runs,"parity":parity,"cross_source":cross,"failures":failures,
           "interpretation":"Cross-source strict hash differences retained; catalogue identity is not normalized. Quantity equality is a narrower witness, not full physical equivalence. Short hosted timing observations do not replace original admission benchmarks."}
(out/"receipt.json").write_text(json.dumps(receipt,indent=2))
print("OBSERVATION_RECEIPT "+json.dumps({"case":case,"runs":len(runs),"parity":parity,"failures":failures}),flush=True)
sys.exit(bool(failures))
