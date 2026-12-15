#!/bin/bash
set -e
H=/home/i/air-001; cd $H/fix
git checkout -q -- godot/native_extension
cp $H/src/godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so godot/addons/cybersand_native/bin/   # exact-source build 8b2858b2
python3 - <<'P'
def rep(p,a,b):
    s=open(p).read(); assert s.count(a)==1,(p,a[:60]); open(p,'w').write(s.replace(a,b))
rep('godot/scripts/pixelflyers/catalogue.gd','''		if value.geometry!="floatplane" or not value.hydromechanics is Dictionary or value.hydromechanics.size()!=3: return false''','''		# Optional "model" selects an existing qualified Water force policy. A
		# floatplane promising displaced-volume buoyancy uses "maritime-v2", which
		# excludes the legacy per-cell Water contact reaction from support.
		if value.geometry!="floatplane" or not value.hydromechanics is Dictionary: return false
		var with_model: bool = value.hydromechanics.has("model")
		if value.hydromechanics.size()!=3+(1 if with_model else 0): return false
		if with_model and value.hydromechanics.model not in ["wet-surface-v1","maritime-v2"]: return false''')
rep('godot/authoring/pixelflyers/catalogue.json','''      "hydromechanics": {
        "density": 0.02,
        "drag": 1.0,
        "slam": 1.0
      }''','''      "hydromechanics": {
        "density": 0.02,
        "drag": 1.0,
        "slam": 1.0,
        "model": "maritime-v2"
      }''')
P
git diff --stat -- godot/scripts godot/authoring
