#!/usr/bin/env python3
"""Compare actual observations, never equate missing or failed evidence to a pass."""
import json
import math
import sys
from pathlib import Path

root = Path(sys.argv[1])
out = {"schema": "cybersand-rapier-r03-native-comparison/v1",
       "scope": "same-host isolated fixture, accepted patched baseline versus upstream candidate; not migration admission",
       "status": "incomplete"}
reports = {}
for variant in ("accepted", "candidate"):
    path = root / variant / "report.json"
    if path.is_file():
        reports[variant] = json.loads(path.read_text())
out["available"] = {k: v.get("ok") for k, v in reports.items()}
if len(reports) == 2 and all(v.get("ok") for v in reports.values()):
    a, b = reports["accepted"], reports["candidate"]
    aa, bb = a["repeats"][0]["samples"], b["repeats"][0]["samples"]
    if len(aa) != len(bb) or any(len(x) != len(y) for x,y in zip(aa,bb)):
        raise SystemExit("Sample envelope mismatch")
    names = ("x", "y", "basis_xx", "basis_xy", "basis_yx", "basis_yy", "vx", "vy", "omega")
    out.update(status="observed", sample_count=len(aa),
        max_absolute_difference={n: max(abs(x[i]-y[i]) for x,y in zip(aa,bb)) for i,n in enumerate(names)},
        sleep_state_mismatches=sum(x[9] != y[9] for x,y in zip(aa,bb)),
        exact_trace_match=a["repeats"][0]["trace_sha256"] == b["repeats"][0]["trace_sha256"],
        same_process_repeat={k:v["same_process_exact_sample_repeat"] for k,v in reports.items()},
        query_visibility={k:v["query_visibility"] for k,v in reports.items()})
(root/"comparison.json").write_text(json.dumps(out, indent=2)+"\n")
print(json.dumps(out, indent=2))
# A difference is research evidence, but missing/failed fixture coverage is a failed apparatus gate.
raise SystemExit(0 if out["status"] == "observed" else 1)
