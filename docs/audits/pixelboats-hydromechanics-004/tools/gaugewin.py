"""Gauge std per 300-tick window (decay check) for each run."""
import json, sys, statistics as st
for path in sys.argv[1:]:
    d = json.load(open(path)); c = {k: i for i, k in enumerate(d["columns"])}
    rows = [r for r in d["rows"] if r[c["gauges"]]]
    out = [path.split("/")[-2]]
    for w0 in range(0, d["ticks"], 300):
        g = [r[c["gauges"]] for r in rows if w0 <= r[c["tick"]] < w0+300]
        if len(g) < 10: continue
        out.append(f"{w0}:" + ",".join(f"{st.pstdev([x[j] for x in g]):.2f}" for j in (0, 1, 2, 4)))
    print(" ".join(out))
