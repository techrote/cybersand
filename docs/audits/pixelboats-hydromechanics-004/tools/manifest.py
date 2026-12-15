"""Run manifest for HYDROMECHANICS-004: one line per run with its inputs,
native library sha256 (prefix 16), World physical hash and Water custody."""
import glob, json, os
keys = ["vessel", "model", "start", "mass", "drive", "kick", "calm", "force", "relocate", "delay", "cancel", "gauge"]
print("label\t" + "\t".join(keys) + "\tticks\tnative_sha256_16\tphysical_hash\twater_equal")
for p in sorted(glob.glob("/home/i/hydro-003/runs/*/probe.json")):
    l = os.path.basename(os.path.dirname(p))
    if not (l.startswith("F-") or l.startswith("C-") or l.startswith("M-")): continue
    d = json.load(open(p))
    vals = [str(d.get(k, "")) for k in keys]
    print("\t".join([l] + vals + [str(d["ticks"]), d.get("native_sha256", "")[:16], d.get("physical_hash", ""), str(d.get("water_start") == d.get("water_end"))]))
