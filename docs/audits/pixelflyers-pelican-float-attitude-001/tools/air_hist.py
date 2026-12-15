"""Pelican history analysis. For each run report:
- angle/y at tick 599 (the gate endpoint, 600 steps) and late statistics (ticks 300-899)
- |delta angle| damaged-intact at 600 and its range over ticks 540-660 and 300-899
- time-averaged vertical support and torque split (ticks 300-599): buoyancy, resistance,
  non-hydro contact path (row - hydro), weight = m*g*dt."""
import json, sys, statistics as st
G = 156.0/60.0
def cases(path):
    r = json.load(open(path)); out = {}
    for c in r["cases"]:
        if "history" not in c: continue
        cols = {k: i for i, k in enumerate(c["history_columns"])}
        out[c["id"]] = (c, cols)
    return r, out
for path in sys.argv[1:]:
    r, C = cases(path)
    print("##", path.split("/")[-2], "failures:", [f[:60] for f in r["failures"]][:4])
    ang = {}
    for k, (c, i) in C.items():
        H = c["history"]; a = [h[i["angle"]] for h in H]; y = [h[i["y"]] for h in H]; ang[k] = a
        win = [h for h in H if 300 <= h[i["tick"]] < 600]
        if not win: continue
        m = win[0][i["mass"]]; W = m*G
        f = lambda key: st.mean(h[i[key]] for h in win)
        other_y = f("row_jy") - f("buoy_jy") - f("resist_jy"); other_t = f("row_torque") - f("buoy_torque") - f("resist_torque")
        late = a[300:900] if len(a) >= 900 else a[300:]
        print(f"  {k:16} end600 ang={a[599]:+.4f} y={y[599]:.2f} | late ang mean={st.mean(late):+.4f} min={min(late):+.4f} max={max(late):+.4f} y mean={st.mean(y[300:]):.2f}"
              f" | support/weight: buoy={-f('buoy_jy')/W:.3f} resist={-f('resist_jy')/W:.3f} contact={-other_y/W:.3f} | torque: buoy={f('buoy_torque'):+.2f} resist={f('resist_torque'):+.2f} contact={other_t:+.2f} applied={f('applied_torque'):+.2f}"
              f" | m={m:.3f} I={win[0][i['inertia']]:.1f} lcom=({win[0][i['local_com_x']]:.2f},{win[0][i['local_com_y']]:.2f}) wet={f('wet_area'):.1f} contacts={f('contacts'):.0f} corr={max(h[i['correction']] for h in H):.3f}")
    if "intact_float" in ang and "damaged_float" in ang:
        a, b = ang["intact_float"], ang["damaged_float"]; n = min(len(a), len(b))
        d = [abs(b[t]-a[t]) for t in range(n)]
        w1 = d[540:661]; w2 = d[300:n]
        print(f"  |d angle| @599={d[599]:.4f}  540-660: min={min(w1):.4f} max={max(w1):.4f} frac>0.2={sum(x>0.2 for x in w1)/len(w1):.2f}"
              f"  300-{n}: mean={st.mean(w2):.4f} frac>0.2={sum(x>0.2 for x in w2)/len(w2):.2f}  mean-angle diff={st.mean(b[300:n])-st.mean(a[300:n]):+.4f}")
