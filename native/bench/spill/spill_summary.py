import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spill_metrics as sm, glob
S = os.path.dirname(os.path.abspath(__file__))
g = sm.geometry(sm.read_pgm(sorted(glob.glob(os.path.join(S,'nat','cur_vb2_p8','native_*.pgm')))[0]))
for name in sys.argv[1:]:
    rows = sm.series_native(os.path.join(S,'nat',name), g)
    t = np.array([r['t'] for r in rows]); v = np.array([r['volume'] for r in rows]); h = np.array([r['upstream_depth'] for r in rows])
    c = [-(v[k+2]-v[k-2])/(t[k+2]-t[k-2])/(h[k]-4)**1.5 for k in range(2,len(rows)-2) if t[k]>=150 and h[k]>12 and v[k+2]<v[k-2]]
    pick = {r['t']: r for r in rows}
    print(f"{name:14s} C_eff={np.median(c):.4f} ({np.median(c)/0.1442*100:.0f}% of theory) vol1200={pick[1200]['volume']:.0f} "
          + ' '.join(f"R{tt}={pick[tt]['R']:.2f}" for tt in (300,600,900,1200)) + f" step900={pick[900]['step']:.1f} reach120={np.median([r['reach120'] for r in rows if r['t']>=150]):.0f}")
