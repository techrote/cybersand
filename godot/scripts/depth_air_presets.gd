class_name CyberAirPresets
extends RefCounted
## Ready-made air, and the air an author keeps with a map. Presentation only, saved in the layered scene beside its lights.
## Every preset sets the same values of one renderer, so any two can be mixed in any share: that is how zones meet and how a
## choice fades in. Nothing here says what blocks a player.
const VERSION := 1
# Two things, one list. LIGHT is how lamps, glowing surfaces and shade work and is always there. ATMOSPHERE is what hangs
# between the layers, and can be taken away whole without touching the light.
const LIGHT := ["area","carry","soft","bounce","living","layers","cast","shape","ground","rim"]
# What the light finds: how surfaces shine, how wet they are, what water and wet floors reflect, how close things touch.
const SURFACE := ["gloss","wet","damp","reflect","contact"]
const ATMOSPHERE := ["air","aim","drift","settle","depth","motes","sky","tint_r","tint_g","tint_b"]
const MOST_ZONES := 12
# value: least, most, the default of a map that says nothing
const RANGES := {"area":[0.0,1.6,1.0],"carry":[0.0,1.6,1.0],"soft":[0.0,2.0,1.0],"air":[0.0,1.6,0.55],"aim":[0.0,1.0,0.65],"depth":[0.0,1.6,0.6],
	"ground":[0.0,1.6,0.6],"rim":[0.0,1.6,0.6],"bounce":[0.0,1.6,0.6],"layers":[0.0,1.0,0.7],"cast":[0.0,1.0,1.0],"shape":[0.0,1.0,1.0],"gloss":[0.0,1.6,1.0],"wet":[0.0,1.6,1.0],"damp":[0.0,1.0,0.0],"reflect":[0.0,1.6,1.0],"contact":[0.0,1.6,0.7],"living":[0.0,1.6,1.0],"motes":[0.0,1.6,0.2],"sky":[0.0,1.0,0.5],"drift":[0.0,1.0,0.6],"settle":[0.0,1.6,0.5],"tint_r":[0.0,1.0,0.10],"tint_g":[0.0,1.0,0.15],"tint_b":[0.0,1.0,0.19]}
# A mood may also set the daylight, as "day". One that does not leaves it to the map and the player.
const DAY := "day"
const NAMES := {"before":"As before · legacy","night":"Oppressive dark","garden":"Luminous night","industrial":"Neutral industrial","containment":"Containment · high contrast","steam":"Dust and steam","recess":"Deep recess","clear":"Clear air"}
const PRESETS := {
	# The picture this renderer drew before it had any of this, kept to compare with.
	"before":{"area":0.0,"air":0.0,"depth":0.0,"ground":0.0,"rim":0.0,"bounce":0.0,"motes":0.0,"layers":0.0,"cast":0.0,"shape":0.0,"gloss":0.0,"wet":0.0,"reflect":0.0,"contact":0.0},
	"industrial":{},
	"containment":{"area":0.95,"carry":0.75,"soft":0.45,"air":0.5,"aim":0.95,"depth":0.9,"ground":0.95,"rim":1.1,"drift":0.35,"settle":0.3,"tint_r":0.05,"tint_g":0.12,"tint_b":0.14},
	"steam":{"area":1.1,"carry":0.8,"soft":1.6,"air":1.2,"aim":0.75,"depth":0.45,"ground":0.5,"rim":0.6,"drift":1.0,"settle":1.1,"tint_r":0.20,"tint_g":0.175,"tint_b":0.15},
	"recess":{"area":0.85,"carry":0.6,"soft":0.8,"air":0.8,"aim":0.85,"depth":1.15,"ground":0.9,"rim":0.85,"drift":0.7,"settle":0.8,"tint_r":0.045,"tint_g":0.075,"tint_b":0.15},
	"night":{"day":0.06,"sky":0.10,"area":1.25,"carry":0.9,"soft":0.8,"air":0.5,"aim":0.9,"depth":0.4,"ground":0.5,"rim":0.7,"bounce":0.9,"living":0.2,"motes":0.15,"drift":0.5,"settle":0.6,"tint_r":0.03,"tint_g":0.05,"tint_b":0.07},
	"garden":{"day":0.10,"sky":0.35,"area":1.4,"carry":1.25,"soft":1.5,"air":0.7,"aim":0.35,"depth":0.5,"ground":0.45,"rim":0.95,"bounce":1.4,"living":1.6,"motes":1.2,"drift":0.9,"settle":0.8,"tint_r":0.05,"tint_g":0.09,"tint_b":0.16},
	"clear":{"motes":0.0,"air":0.12,"depth":0.2,"ground":0.35,"rim":0.35,"drift":0.3}}


static func values(id: String) -> Dictionary:
	var out := {}
	for key: String in RANGES: out[key] = float(PRESETS.get(id,{}).get(key,RANGES[key][2]))
	return out


## The same look with nothing in the air: no haze, no dust, no fading with distance. The light stays as it is.
static func without_atmosphere(some: Dictionary) -> Dictionary:
	return some.merged({"air":0.0,"depth":0.0,"motes":0.0},true)


static func mix(a: Dictionary, b: Dictionary, share: float) -> Dictionary:
	var out := {}
	for key: String in RANGES: out[key] = lerpf(float(a[key]),float(b[key]),clampf(share,0.0,1.0))
	return out


static func fresh(id: String = "industrial") -> Dictionary:
	return {"version":VERSION,"preset":id,"values":{},"zones":[]}


static func valid(value: Variant, extent: Vector2i) -> bool:
	if not value is Dictionary or value.size() != 4 or not value.has_all(["version","preset","values","zones"]): return false
	if not (value.version is int or value.version is float) or value.version != VERSION: return false
	if not value.preset is String or not PRESETS.has(value.preset) or not value.values is Dictionary or not value.zones is Array or value.zones.size() > MOST_ZONES: return false
	if not _sound(value.values): return false
	for zone: Variant in value.zones:
		if not zone is Dictionary or zone.size() != 4 or not zone.has_all(["box","edge","preset","values"]): return false
		if not zone.preset is String or not PRESETS.has(zone.preset) or not zone.values is Dictionary or not _sound(zone.values): return false
		if not (zone.edge is int or zone.edge is float) or not is_finite(zone.edge) or zone.edge < 0 or zone.edge > 512: return false
		if not zone.box is Array or zone.box.size() != 4: return false
		for i: int in 4:
			var n: Variant = zone.box[i]
			if not (n is int or n is float) or not is_finite(n) or n != int(n) or n < (0 if i < 2 else 1): return false
		if zone.box[0]+zone.box[2] > extent.x or zone.box[1]+zone.box[3] > extent.y: return false
	return true


static func _sound(some: Dictionary) -> bool:
	for key: Variant in some:
		if key is String and key == DAY and (some[key] is int or some[key] is float) and is_finite(some[key]) and some[key] >= 0.0 and some[key] <= 1.0: continue
		if not RANGES.has(key) or not (some[key] is int or some[key] is float) or not is_finite(some[key]): return false
		if some[key] < RANGES[key][0] or some[key] > RANGES[key][1]: return false
	return true


# Thousandths, written so that a file gives back exactly what it was given.
static func _tidy(value: Variant) -> float: return roundf(float(value)*1000.0)/1000.0


static func canonical(value: Dictionary) -> Dictionary:
	var out := fresh(value.preset)
	for key: String in [DAY]+RANGES.keys(): if value.values.has(key): out.values[key] = _tidy(value.values[key])
	for zone: Dictionary in value.zones:
		var row := {"box":Array(PackedInt32Array(zone.box)),"edge":float(zone.edge),"preset":str(zone.preset),"values":{}}
		for key: String in [DAY]+RANGES.keys(): if zone.values.has(key): row.values[key] = _tidy(zone.values[key])
		out.zones.append(row)
	return out


## The air at a place: the map's own, then each zone over it by how far inside its edge the place lies. Later zones win.
## "ambient" is the daylight there: a mood's own, or the one given.
static func at(map: Dictionary, place: Vector2, daylight: float = 1.0) -> Dictionary:
	var out := values(map.preset).merged(map.values,true)
	var day := float(map.values.get(DAY,PRESETS[map.preset].get(DAY,daylight)))
	for zone: Dictionary in map.zones:
		var box := Rect2(zone.box[0],zone.box[1],zone.box[2],zone.box[3])
		var out_by := (box.position-place).max(place-box.end).max(Vector2.ZERO).length()
		var share := 1.0 if out_by <= 0.0 else 1.0-smoothstep(0.0,maxf(float(zone.edge),0.001),out_by)
		if share > 0.0:
			out = mix(out,values(zone.preset).merged(zone.values,true),share)
			day = lerpf(day,float(zone.values.get(DAY,PRESETS[zone.preset].get(DAY,daylight))),share)
	out.erase(DAY)
	out["ambient"] = day
	return out
