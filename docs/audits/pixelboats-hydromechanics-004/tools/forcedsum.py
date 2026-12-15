"""Seeded forced-heave summary: per vessel/model and period, buoyancy and total
work per cycle (A=3) over start seeds x=166/168/170, phase of buoyancy behind
displacement, and the held-hull ambient-wave noise (max |W| over seeds)."""
import json, math, re, statistics as st, sys
runs, noise = {}, {}
for l in open(sys.argv[1]):
    try: d = json.loads(l)
    except Exception: continue
    m = re.match(r"F-(m1|p1|m2)-A3-P(\d+)(-x\d+)?$", d["label"])
    if m: runs.setdefault((m[1], int(m[2])), []).append(d)
for l in open(sys.argv[2]):
    try: d = json.loads(l)
    except Exception: continue
    v = d["label"].split("-")[1]
    noise.setdefault((v, int(d["P"])), []).append(abs(d["total"]["work_per_cycle"]))
print(f"{'case':4} {'P':>4} n | buoyancy W/cycle med [min,max] | lag deg med | resist W/cycle | total W/cycle med [min,max] | ambient |W| max")
for (v, P), ds in sorted(runs.items()):
    bw = [d["buoy"]["work_per_cycle"] for d in ds]; tw = [d["total"]["work_per_cycle"] for d in ds]
    rw = [d["resist"]["work_per_cycle"] for d in ds]
    lag = [math.degrees(math.atan2(d["buoy"]["quadrature"], -d["buoy"]["in_phase"])) for d in ds]
    nz = noise.get((v, P))
    print(f"{v:4} {P:4} {len(ds)} | {st.median(bw):7.0f} [{min(bw):6.0f},{max(bw):6.0f}] | {st.median(lag):5.0f} | {st.median(rw):7.0f} | "
          f"{st.median(tw):7.0f} [{min(tw):6.0f},{max(tw):6.0f}] | {max(nz) if nz else float('nan'):6.0f}")
