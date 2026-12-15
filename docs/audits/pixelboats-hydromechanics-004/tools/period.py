"""Dominant heave/pitch period of a free run (last N ticks): autocorrelation peak."""
import json, sys, math
for path in sys.argv[1:]:
    d = json.load(open(path)); c = {k: i for i, k in enumerate(d["columns"])}
    out = [path.split("/")[-2]]
    for key in ("y", "rotation", "buoy_y"):
        s = [r[c[key]] for r in d["rows"][-600:]]; m = sum(s)/len(s); s = [x-m for x in s]
        v0 = sum(x*x for x in s) or 1
        ac = [sum(s[i]*s[i+k] for i in range(len(s)-k))/v0 for k in range(0, 200)]
        best = max(range(8, 200), key=lambda k: ac[k] if all(ac[j] < 0.0 or True for j in [0]) and min(ac[:k]) < 0 else -9)
        out.append(f"{key}: P={best} r={ac[best]:.2f}")
    print(" | ".join(out))
