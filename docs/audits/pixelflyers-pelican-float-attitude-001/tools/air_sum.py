"""Summarise a test_aircraft_hydromechanics report: endpoints and 30-tick traces."""
import json, sys, math
r = json.load(open(sys.argv[1])); print("checks", r["checks"], "failures", r["failures"], "native", r["native_sha256"][:16])
C = {c["id"]: c for c in r["cases"]}
for k, c in C.items():
    if "end" not in c: continue
    e = c["end"]; i = c["initial"]
    print(f"{k:24} m={i['mass']:.3f} I={i['inertia']:.1f} end y={e['position'][1]:.2f} x={e['position'][0]:.2f} ang={e['angle']:.4f} v=({e['velocity'][0]:.2f},{e['velocity'][1]:.2f}) w={e['angular_velocity']:.3f} wet_max={c['maximum_wet_area']:.1f} cells={c['current_structure'].get('occupied_cells')} pend={c['current_structure'].get('pending_material_cells')}")
if len(sys.argv) > 2:
    for k in sys.argv[2].split(","):
        print("==", k)
        for t in C[k]["trace"]:
            s = t["state"]; h = t["hydromechanics"]
            print(f" t={t['tick']:4} y={s['position'][1]:7.2f} ang={s['angle']:+.4f} w={s['angular_velocity']:+.3f} vy={s['velocity'][1]:+.2f} wet={h.get('wet_area',0):6.1f} Jy={t['impulse'][1]:+.3f} tq={t['torque']:+.3f} bJy={h.get('buoyancy_impulse',[0,0])[1]:+.3f} btq={h.get('buoyancy_torque',0):+.3f} rtq={h.get('resistance_torque',0):+.3f} cont={t['contacts']}")
