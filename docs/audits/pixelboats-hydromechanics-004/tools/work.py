"""Work-to-work ledger over stated intervals (HYDROMECHANICS-004 correction of #1042).
For each run and interval [t0,t1): sum of relocation dPE proxy (rho*g*lift), spray
launch energy proxy, and work done on the hull by buoyancy, resistance and the
total coupling wrench (J . v_mid, as logged per tick). Same units throughout."""
import json, sys
INTERVALS = [(0, 1200), (240, 1200), (960, 1200)]
print("run interval relocation_dPE spray_E W_buoy W_resist W_total hull_E_change")
for path in sys.argv[1:]:
    d = json.load(open(path)); c = {k: i for i, k in enumerate(d["columns"])}
    rows = d["rows"]
    for t0, t1 in INTERVALS:
        r = [x for x in rows if t0 <= x[c["tick"]] < t1]
        if not r: continue
        s = lambda k: sum(x[c[k]] for x in r)
        print(path.split("/")[-2], f"[{t0},{t1})", *(f"{v:.0f}" for v in (s("water_pe_relocation"), s("water_energy_spray"),
              s("work_buoyancy"), s("work_resistance"), s("work_total"), r[-1][c["hull_energy"]] - r[0][c["hull_energy"]])))
