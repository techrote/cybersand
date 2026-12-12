import hashlib,json,sys
from pathlib import Path
root=Path(sys.argv[1]);profile=sys.argv[2]
mode="orig" if profile=="raw" else "gameplay"
d=json.loads((root/f"capture-{mode}.json").read_text())
assert not d["failures"] and d["fixture"]=="setup-water-wall.json"
assert d["terrain_sha256"]=="9b8b4ef6339c4d922c499dd3240198209a8a3cfcca9f9fd49cf1b6fa918f91f5"
assert d["native_sha256"]=="8c3864a9b8db91db2f7d12f38f774c7edfb0f3003079bdcd95280522669bf1b2"
assert [r["tag"] for r in d["rows"]]==["t0000","t0060","t0120","t0300"]
assert len(d["captures"])==8
assert len({r["water_quantity"] for r in d["rows"]})==1 and int(d["rows"][0]["water_quantity"])>0
for row in d["rows"]:
    p,s=row["parameters"],row["spill"]
    if profile=="fast-lip":
        assert p["coast"]==256 and s["launch_budget"]==1024 and s["launch_speed"]==512 and s["parcels_capacity"]==32768
    elif profile=="gameplay":
        assert p["coast"]==32 and s["launch_budget"]==128 and s["parcels_capacity"]==4096
    else:
        assert not s["enabled"] and not s["parcels"] and p["coast"]==16
for entry in d["captures"]:
    assert hashlib.sha256((root/entry["file"]).read_bytes()).hexdigest()==entry["sha256"]
print("OWNER_WALL_REPLAY",profile,"4/4 tick receipts, 8/8 frame hashes, conserved quantity",d["rows"][0]["water_quantity"])
