extends RefCounted

## Extra sheets behind Play: skylines, ridges, mist, weather, pictures and one real 3D city. A list saved with
## the layered scene, back to front. Each sheet says which drawn layer it stands in front of, how far off it is,
## how solid, and how much it slides against the camera. They are pictures: no cells, no bodies, no wear.
const Bitmap_ = preload("res://scripts/depth/strata_far_bitmap.gd")
const KINDS := ["skyline","ridge","mist","weather","picture","city3d"]
const KIND_NAMES := ["Skyline","Ridge","Drifting mist","Rain and ash","Picture","3D city"]
const FRONT_OF := ["sky","background","effects","scripted"]
const FRONT_NAMES := ["Behind every layer","In front of Background","In front of Atmosphere","In front of Rear architecture"]
const MOST := 6
# least, most, default
const RANGES := {"depth":[0.0,1.0,0.7],"opacity":[0.0,1.0,1.0],"parallax":[0.0,2.0,1.0],"scale":[0.25,4.0,1.0],"height":[-1.0,1.0,0.0],"density":[0.0,1.0,0.5],"drift":[-2.0,2.0,0.2]}
const KEYS := ["kind","on","front_of","colour","source","seed","depth","opacity","parallax","scale","height","density","drift"]
const SOURCES := ["skyline","hollow","basin"]


static func fresh(kind: String) -> Dictionary:
	var row := {"kind":kind,"on":true,"front_of":"sky","colour":"2b3648","source":"skyline","seed":1}
	for key: String in RANGES: row[key] = RANGES[key][2]
	match kind:
		"ridge": row.merge({"colour":"26313a","depth":0.85},true)
		"mist": row.merge({"colour":"6f8296","depth":0.5,"opacity":0.5,"front_of":"background"},true)
		"weather": row.merge({"colour":"a8bccf","depth":0.2,"opacity":0.5,"front_of":"scripted","drift":0.6},true)
		"picture": row.merge({"colour":"ffffff","depth":0.95},true)
		"city3d": row.merge({"colour":"24304a","depth":0.8},true)
	return row


static func valid(value: Variant) -> bool:
	if not value is Array or value.size() > MOST: return false
	var solid := 0
	for row: Variant in value:
		if not row is Dictionary or row.size() != KEYS.size() or not row.has_all(KEYS): return false
		if not row.kind is String or row.kind not in KINDS or not row.on is bool or not row.front_of is String or row.front_of not in FRONT_OF: return false
		if not row.source is String or row.source not in SOURCES or not row.colour is String or row.colour.length() != 6 or not row.colour.is_valid_hex_number(false): return false
		if not (row.seed is int or row.seed is float) or not is_finite(row.seed) or row.seed != int(row.seed) or row.seed < 0 or row.seed > 9999: return false
		for key: String in RANGES:
			if not (row[key] is int or row[key] is float) or not is_finite(row[key]) or row[key] < RANGES[key][0] or row[key] > RANGES[key][1]: return false
		solid += int(row.kind == "city3d")
	return solid <= 1                    # each is a viewport of its own


static func canonical(rows: Array) -> Array:
	var out: Array = []
	for row: Dictionary in rows:
		var next := {}
		for key: String in KEYS: next[key] = float(row[key]) if RANGES.has(key) else row[key]
		next.seed = int(row.seed)
		out.append(next)
	return out
