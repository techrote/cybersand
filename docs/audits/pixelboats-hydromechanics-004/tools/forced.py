"""HYDROMECHANICS-004 forced-heave analysis.
For a prescribed y=y0+A sin(w t) run, fit the vertical hydro impulse rate
F(t)=Jy/dt over an integer number of whole periods after a settling window:
F = F0 + a*sin + b*cos. The in-phase (with displacement) part is stiffness;
the part in phase with velocity (cos) gives work per cycle W = pi*A*b_v where
b_v is the coefficient on velocity direction. Reports work done BY the fluid
ON the hull per cycle (W>0 = fluid pumps energy into motion) for total,
buoyancy and resistance impulses, plus the phase of F relative to displacement.
Usage: forced.py run.json [skip_cycles]"""
import json, math, sys
d = json.load(open(sys.argv[1]))
skip = int(sys.argv[2]) if len(sys.argv) > 2 else 2
cols = d["columns"]; rows = d["rows"]; c = {k: i for i, k in enumerate(cols)}
A, P, start = [float(x) for x in d["force"].split(":")]
# Held-hull control (A=0): project the same data onto another period with a
# nominal amplitude, giving the ambient-wave work equivalent (noise floor).
if len(sys.argv) > 3: P, A = float(sys.argv[3]), float(sys.argv[4])
P = int(P); start = int(start); dt = 1/60
r = [x for x in rows if x[c["tick"]] > start + skip*P]
n = (len(r)//P)*P; r = r[:n]
ph = [2*math.pi*(x[c["tick"]] - start)/P for x in r]
out = {"label": sys.argv[1].split("/")[-2], "A": A, "P": P, "cycles": n//P}
for name, key in (("total", "jy"), ("buoy", "buoy_y"), ("resist", "resist_y")):
    F = [x[c[key]]/dt for x in r]
    # Whole periods: the 1/sin/cos basis is orthogonal, so projection = LSQ fit.
    f0 = sum(F)/n
    a = 2/n*sum(f*math.sin(p) for f, p in zip(F, ph))
    b = 2/n*sum(f*math.cos(p) for f, p in zip(F, ph))
    # y = A sin, v = A w cos. Work per cycle = integral F v dt = b * A*w * (P*dt)/2
    w = 2*math.pi/(P*dt)
    work = b*A*w*(P*dt)/2
    # direct sum check: sum Jy * v_mid
    # Prescribed (analytic) velocity: the observed vy already includes this
    # step's applied impulse before the next prescription overwrites it.
    v = [A*(2*math.pi/(P*dt))*math.cos(p) for p in ph]
    direct = sum(x[c[key]]*vv for x, vv in zip(r, v))/(n/P)
    out[name] = {"mean": round(f0, 2), "in_phase": round(a, 2), "quadrature": round(b, 2),
                 "phase_deg": round(math.degrees(math.atan2(b, a)), 1),
                 "work_per_cycle": round(work, 2), "work_direct": round(direct, 2)}
print(json.dumps(out))
