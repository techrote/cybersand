class_name CyberLightFixtures
extends RefCounted

## Lights an author places: spots, strips, patterned projectors, and a key light from the sky.
## They are part of the layered scene and saved with it. Presentation only: nothing here reaches
## the simulation, and the Compatibility renderer keeps the list and draws without it.
const KINDS := ["spot","strip","projector","key"]
const KIND_NAMES := ["Spot","Strip","Projector","Sky key"]
const PATTERNS := ["none","bars","grid","fan","dots","hazard","caustic"]
const PATTERN_NAMES := ["Plain","Bars","Window grid","Turning fan","Perforated","Hazard stripes","Water ripple"]
const MOST := 12
const SLOTS := 24                  # a strip is lit from three points along it
const BINS := 2048                 # rays round a light, or across a key light
# name, least, most, default
const RANGES := {"aim":[-360.0,360.0,90.0],"spread":[4.0,360.0,50.0],"reach":[24.0,2400.0,360.0],"falloff":[0.0,2.0,0.8],
	"soft":[0.0,1.0,0.25],"strength":[0.0,4.0,1.4],"scale":[0.25,4.0,1.0],"drift":[-2.0,2.0,0.0],"length":[4.0,512.0,64.0]}
const KEYS := ["kind","name","on","at","aim","spread","reach","falloff","soft","strength","colour","pattern","scale","drift","length","shadows","mounted"]


static func fresh(kind: String, at: Vector2) -> Dictionary:
	var light := {"kind":kind,"name":KIND_NAMES[KINDS.find(kind)],"on":true,"at":[roundi(at.x),roundi(at.y)],"colour":"ffd9a0","pattern":"none","shadows":true,"mounted":false}
	for key: String in RANGES: light[key] = RANGES[key][2]
	match kind:
		"strip": light.merge({"spread":170.0,"reach":180.0,"soft":0.6,"colour":"bfe8ff","strength":1.0},true)
		"projector": light.merge({"spread":34.0,"reach":620.0,"soft":0.08,"colour":"4fe9ff","pattern":"grid","strength":1.8},true)
		"key": light.merge({"aim":62.0,"soft":0.3,"colour":"b9c8ff","strength":0.7},true)
	return light


static func valid(value: Variant, extent: Vector2i) -> bool:
	if not value is Array or value.size() > MOST: return false
	for light: Variant in value:
		if not light is Dictionary or light.size() != KEYS.size() or not light.has_all(KEYS): return false
		if not light.kind is String or light.kind not in KINDS or not light.pattern is String or light.pattern not in PATTERNS: return false
		if not light.name is String or light.name.length() > 40: return false
		if not light.colour is String or light.colour.length() != 6 or not light.colour.is_valid_hex_number(false): return false
		for key: String in ["on","shadows","mounted"]: if not light[key] is bool: return false
		if not light.at is Array or light.at.size() != 2: return false
		for i: int in 2:
			var number: Variant = light.at[i]
			if not (number is int or number is float) or not is_finite(number) or number != int(number) or number < 0 or number >= extent[i]: return false
		for key: String in RANGES:
			if not (light[key] is int or light[key] is float) or not is_finite(light[key]) or light[key] < RANGES[key][0] or light[key] > RANGES[key][1]: return false
	return true


static func canonical(lights: Array) -> Array:
	var out: Array = []
	for light: Dictionary in lights:
		var row := {}
		for key: String in KEYS: row[key] = float(light[key]) if RANGES.has(key) else light[key]
		row.at = [int(light.at[0]),int(light.at[1])]
		out.append(row)
	return out


# How the ray maps are shared out: for each light, 0 dark, 1 one point, 3 a whole strip. Every light that
# is on gets one before any strip gets its other two, so no order of lights can leave one out. Strips
# later in the list are the first to be drawn from their middle alone.
static func share(lights: Array, power: float = 1.0) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(lights.size())
	var free := SLOTS
	for i: int in lights.size():
		if free > 0 and lights[i].on and float(lights[i].strength)*power > 0.0:
			out[i] = 1
			free -= 1
	for i: int in lights.size():
		if out[i] == 1 and lights[i].kind == "strip" and free >= 2:
			out[i] = 3
			free -= 2
	return out


# What the two compute passes read, four rows of four a slot:
#   place, reach, -1 when bolted to the wall it hangs on | aim, cosine of half the spread, softness | colour, shadow | pattern, scale, turn, falloff
# A key light instead: first bin's offset across it, cells a bin, 0, 1 | the way it travels, 0, softness | the same two.
static func pack(lights: Array, window: Rect2, clock: float, power: float = 1.0, bins: int = BINS) -> PackedFloat32Array:
	var rows := PackedFloat32Array([0,0,0,0])
	var points := share(lights,power)
	for index: int in lights.size():
		if points[index] == 0: continue
		var light: Dictionary = lights[index]
		var angle := deg_to_rad(float(light.aim))
		var aim := Vector2.from_angle(angle)
		var at := Vector2(light.at[0],light.at[1])+Vector2(0.5,0.5)
		var colour := Color.html(light.colour).srgb_to_linear()*float(light.strength)*power
		var end := [colour.r,colour.g,colour.b,1.0 if light.shadows or light.mounted else 0.0,
			PATTERNS.find(light.pattern),float(light.scale),fmod(clock*float(light.drift),TAU*64.0),float(light.falloff)]
		if light.kind == "key":
			var across := Vector2(-aim.y,aim.x)
			var low := INF; var high := -INF
			for corner: Vector2 in [window.position,window.end,Vector2(window.end.x,window.position.y),Vector2(window.position.x,window.end.y)]:
				low = minf(low,corner.dot(across)); high = maxf(high,corner.dot(across))
			rows.append_array([low-8.0,maxf(1.0,(high-low+16.0)/bins),0.0,1.0,aim.x,aim.y,0.0,float(light.soft)]+end)
			rows[0] += 1
			continue
		var parts := points[index]
		for part: int in parts:
			var place := at+Vector2(-aim.y,aim.x)*float(light.length)*(float(part)-1.0)/3.0 if parts == 3 else at
			var half := deg_to_rad(float(light.spread))*0.5
			rows.append_array([place.x,place.y,float(light.reach),-1.0 if light.mounted else 0.0,aim.x,aim.y,-2.0 if light.spread >= 359.0 else cos(half),float(light.soft)]+end)
			if light.kind == "strip": for i: int in 3: rows[rows.size()-8+i] *= 0.42 if parts == 3 else 1.26      # as bright either way
			rows[0] += 1
	return rows
