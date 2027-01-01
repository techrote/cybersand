class_name CyberLightFixtures
extends RefCounted

## Lights an author places: spots, tubes, panels, patterned projectors, and a key light from the sky.
## They are part of the layered scene and saved with it. Presentation only: nothing here reaches
## the simulation. Desktop Compatibility stores the list. Web can preview its unshadowed beams.
## light_emitters.gd turns them into the finite sources the Vulkan pass lights with. pack() below is the older form, a few
## points along a tube: the web preview and the legacy picture still use it.
const KINDS := ["spot","strip","projector","key","panel"]
const KIND_NAMES := ["Spot","Tube or strip","Projector","Sky key","Panel"]
const PATTERNS := ["none","bars","grid","fan","dots","hazard","caustic"]
const PATTERN_NAMES := ["Plain","Bars","Window grid","Turning fan","Perforated","Hazard stripes","Water ripple"]
const PROFILES := ["even","diffuse","focused"]
const PROFILE_NAMES := ["Even","Diffuse","Focused, with spill"]
const MOST := 20
const SLOTS := 24                  # older form: a strip is lit from three points along it
const BINS := 2048                 # rays round a light, or across a key light
# name, least, most, default
const RANGES := {"aim":[-360.0,360.0,90.0],"spread":[4.0,360.0,50.0],"reach":[24.0,2400.0,360.0],"falloff":[0.0,2.0,0.8],
	"soft":[0.0,1.0,0.25],"strength":[0.0,4.0,1.4],"scale":[0.25,4.0,1.0],"drift":[-2.0,2.0,0.0],"length":[4.0,512.0,64.0]}
const KEYS := ["kind","name","on","at","aim","spread","reach","falloff","soft","strength","colour","pattern","scale","drift","length","shadows","mounted"]
# Optional, and absent from lamps that stand in Play: it hangs on the wall behind. It lights that wall past whatever stands in
# front, and Play takes only an edge of it.
const REAR := "rear"
# The others a lamp may leave out. "width" is the short side of a panel. "flicker" is how badly a tube is failing.
const OPTIONAL := {"rear":false,"width":16.0,"flicker":0.0,"profile":"even"}
const EXTRA := {"width":[1.0,256.0],"flicker":[0.0,1.0]}
# Ready-made lamps for the Add list: a name, the kind, and what differs from a fresh one.
const STARTERS := [
	["Fluorescent tube","strip",{"length":56.0,"spread":176.0,"reach":210.0,"strength":1.5,"soft":0.25,"colour":"d6efff","profile":"diffuse"}],
	["Ceiling panel","panel",{"length":72.0,"width":8.0,"spread":150.0,"reach":280.0,"strength":1.3,"soft":0.45,"colour":"f0f4ff","profile":"diffuse"}],
	["Lit sign","panel",{"length":60.0,"width":22.0,"spread":360.0,"reach":170.0,"strength":0.9,"soft":0.3,"colour":"ff5fb4"}],
	["Narrow spot","spot",{"spread":24.0,"reach":520.0,"strength":2.4,"soft":0.12,"colour":"fff0d2","profile":"focused"}],
	["Low industrial strip","strip",{"length":120.0,"aim":270.0,"spread":120.0,"reach":110.0,"strength":0.9,"soft":0.2,"colour":"ffb45e"}],
	["Louvred wash","strip",{"length":120.0,"spread":26.0,"reach":340.0,"strength":1.4,"soft":0.3,"colour":"cfe2ff"}],
	["Failing tube","strip",{"length":48.0,"spread":176.0,"reach":190.0,"strength":1.4,"soft":0.25,"colour":"cfeaff","profile":"diffuse","flicker":0.6}],
	["Luminous growth","panel",{"length":34.0,"width":26.0,"spread":360.0,"reach":150.0,"strength":0.75,"soft":1.0,"falloff":1.1,"colour":"6ff5d2"}]]


static func fresh(kind: String, at: Vector2) -> Dictionary:
	var light := {"kind":kind,"name":KIND_NAMES[KINDS.find(kind)],"on":true,"at":[roundi(at.x),roundi(at.y)],"colour":"ffd9a0","pattern":"none","shadows":true,"mounted":false}
	for key: String in RANGES: light[key] = RANGES[key][2]
	match kind:
		"strip": light.merge({"spread":170.0,"reach":180.0,"soft":0.6,"colour":"bfe8ff","strength":1.0},true)
		"projector": light.merge({"spread":34.0,"reach":620.0,"soft":0.08,"colour":"4fe9ff","pattern":"grid","strength":1.8},true)
		"key": light.merge({"aim":62.0,"soft":0.3,"colour":"b9c8ff","strength":0.7},true)
		"panel": light.merge({"spread":150.0,"reach":260.0,"soft":0.4,"colour":"eaf3ff","strength":1.2,"width":16.0},true)
	return light


static func starter(index: int, at: Vector2) -> Dictionary:
	var row: Array = STARTERS[index]
	var light := fresh(row[1],at)
	light.merge(row[2],true)
	light.name = row[0]
	return light


static func _sound(light: Dictionary) -> bool:
	for key: Variant in light:
		if key is String and key in KEYS: continue
		if not OPTIONAL.has(key): return false
		var value: Variant = light[key]
		if EXTRA.has(key):
			if not (value is int or value is float) or not is_finite(value) or value < EXTRA[key][0] or value > EXTRA[key][1]: return false
		elif key == REAR and not value is bool: return false
		elif key == "profile" and (not value is String or value not in PROFILES): return false
	return true


static func valid(value: Variant, extent: Vector2i) -> bool:
	if not value is Array or value.size() > MOST: return false
	for light: Variant in value:
		if not light is Dictionary or not light.has_all(KEYS) or not _sound(light): return false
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
		for key: String in OPTIONAL: if light.has(key) and light[key] != OPTIONAL[key]: row[key] = float(light[key]) if EXTRA.has(key) else light[key]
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
		if out[i] == 1 and lights[i].kind in ["strip","panel"] and free >= 2:
			out[i] = 3
			free -= 2
	return out


# Header: point count, mounted, in range, needs rays. Each of the three masks fits
# exactly in 24 float32 significand bits. Keep the slot number (and shadow grain)
# independent of camera position even when the light cannot reach this window.
# What the two compute passes read, four rows of four a slot:
#   place, reach, -1 when bolted to the wall it hangs on | aim, cosine of half the spread, softness | colour, shadow | pattern, scale, turn, falloff
# A key light instead: first bin's offset across it, cells a bin, mount x, 1 | the way it travels, mount y, softness | the same two.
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
		var end := [colour.r,colour.g,colour.b,2.0 if light.get(REAR,false) else 1.0 if light.shadows else 0.0,
			PATTERNS.find(light.pattern),float(light.scale),fmod(clock*float(light.drift),TAU*64.0),float(light.falloff)]
		if light.kind == "key":
			var across := Vector2(-aim.y,aim.x)
			var low := INF; var high := -INF
			for corner: Vector2 in [window.position,window.end,Vector2(window.end.x,window.position.y),Vector2(window.position.x,window.end.y)]:
				low = minf(low,corner.dot(across)); high = maxf(high,corner.dot(across))
			rows.append_array([low-8.0,maxf(1.0,(high-low+16.0)/bins),at.x,1.0,aim.x,aim.y,at.y,float(light.soft)]+end)
			_record(rows,light,true)
			continue
		var parts := points[index]
		for part: int in parts:
			var place := at+Vector2(-aim.y,aim.x)*float(light.length)*(float(part)-1.0)/3.0 if parts == 3 else at
			var half := deg_to_rad(float(light.spread))*0.5
			rows.append_array([place.x,place.y,float(light.reach),-1.0 if light.mounted else 0.0,aim.x,aim.y,-2.0 if light.spread >= 359.0 else cos(half),float(light.soft)]+end)
			if light.kind in ["strip","panel"]:
				for i: int in 3: rows[rows.size()-8+i] *= 0.42 if parts == 3 else 1.26      # as bright either way
				# Each point stands for its share of the tube, so its edge of shade is at least that wide and three never show as three.
				rows[rows.size()-9] = maxf(float(light.soft),minf(float(light.length)/(130.0 if parts == 3 else 52.0),1.6))
			_record(rows,light,_touches(rows,rows.size()-16,window,bins))
	return rows


static func _record(rows: PackedFloat32Array, light: Dictionary, visible: bool) -> void:
	var bit := 1 << int(rows[0])
	rows[0] += 1
	if not visible: return
	if light.mounted: rows[1] += bit
	rows[2] += bit
	if light.shadows and not light.get(REAR,false): rows[3] += bit


# Reject only rectangles wholly outside the traced rays, including cone padding
# from fixture_shadow.compute.txt. Sky rays run from the edge of the World.
# Two spare cells cover rounding of the projected origin and stepped samples.
static func _touches(rows: PackedFloat32Array, at: int, area: Rect2, bins: int) -> bool:
	var aim := Vector2(rows[at+4],rows[at+5])
	var half_size := area.size*0.5 + Vector2(2,2)
	if rows[at+3] > 0.5:
		var across := Vector2(-aim.y,aim.x)
		var centre := area.get_center().dot(across) - rows[at]
		var radius := half_size.dot(across.abs())
		return centre + radius >= 0.0 and centre - radius <= bins*rows[at+1]
	var delta := area.get_center() - Vector2(rows[at],rows[at+1])
	var nearest := (delta.abs()-half_size).max(Vector2.ZERO)
	if nearest.length_squared() > rows[at+2]*rows[at+2]: return false
	var cone := rows[at+6]-0.12
	if cone <= -1.0 or nearest == Vector2.ZERO: return true
	# A narrow cone is the intersection of its inward half-planes. A wide
	# cone needs only one side. Test the most favourable corner for each.
	var forward := aim*sqrt(1.0-cone*cone)
	var side := Vector2(-aim.y,aim.x)*cone
	var left := forward+side
	var right := forward-side
	var l := left.dot(delta)+left.abs().dot(half_size) >= 0.0
	var r := right.dot(delta)+right.abs().dot(half_size) >= 0.0
	return (l and r) if cone >= 0.0 else (l or r)


# Compare the exact float32 inputs read by the trace, in physical row order.
# A disabled, hidden or repurposed slot never inherits a stale ray map. Colour,
# softness, pattern animation and mount checks have no part in the trace.
static func changed_rows(before: PackedFloat32Array, now: PackedFloat32Array, changes: Array[Rect2i], bins: int) -> int:
	var active := int(now[3])
	if before.is_empty(): return active
	if active == 0 or (changes.is_empty() and before == now): return 0
	var dirty := active & ~int(before[3])
	for i: int in int(now[0]):
		var bit := 1 << i
		if (active & ~dirty & bit) == 0: continue
		var at := 4+i*16
		var key := now[at+3] > 0.5
		if key != (before[at+3] > 0.5) or now[at] != before[at] or now[at+1] != before[at+1] \
				or now[at+4] != before[at+4] or now[at+5] != before[at+5] \
				or (not key and (now[at+2] != before[at+2] or now[at+6] != before[at+6])):
			dirty |= bit
			continue
		# Reject distant debris cheaply before doing the cone test.
		var radius := ceili(now[at+2])+4
		var bounds := Rect2i(Vector2i(int(now[at]),int(now[at+1])),Vector2i.ONE).grow(radius)
		for area: Rect2i in changes:
			if not key and not bounds.intersects(area): continue
			if _touches(now,at,Rect2(area),bins):
				dirty |= bit
				break
	return dirty
