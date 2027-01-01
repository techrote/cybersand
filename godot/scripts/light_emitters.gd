class_name CyberLightEmitters
extends RefCounted
## What the Vulkan pass lights with: every authored and carried lamp as a source of its real size. A tube or a panel gives off
## light along its whole length, and the amount that reaches a place is the part of it that place can see. For shadows it is
## cut into sections, each with a ray map of its own; the sections add up to the whole, so none of them shows as a lamp.
## CPU only. light_fixtures.gd holds the saved form, fixture_shadow.compute.txt and material_relief.compute.txt read this one.
const Lights = preload("res://scripts/light_fixtures.gd")
const LAMPS := 32
const STATIONS := 64
const ROWS := 6                        # vec4 a lamp
const HEADER := 16                     # bytes: lamps, stations, lamps that reach the window, lamps that reach an actor
const SIZE := HEADER+LAMPS*ROWS*16+STATIONS*16+STATIONS*4
const SPACING := [30.0,16.0,11.0]      # cells of lamp one section stands for, by quality
const MOST_EACH := [4,8,12]            # sections of one lamp
const SPOT := 0.0
const KEY := 1.0
const TUBE := 2.0
const PANEL := 3.0
const ALL := 0xFFFFFFFF
var lamps := PackedFloat32Array()      # ROWS*4 floats a lamp: place, reach, kind | aim, cosine, edge | colour, shadow | pattern, scale, turn, falloff | half length, half width, first section, sections | source size, profile, owner, half spread
var stations := PackedFloat32Array()   # 4 floats a section: place, half its length, lamp (and 64 when bolted to what it hangs on)
var traced := PackedFloat32Array()     # 8 floats a section, as Lights._touches() reads them
var reach := 0                         # lamps whose light can touch the window
var rays := 0                          # sections that need a ray map now
var bolted := 0                        # sections that look for their mount
var carried := 0                       # lamps worn by actors, the last of the list


func lamp_count() -> int: return lamps.size()/(ROWS*4)
func count() -> int: return stations.size()/4


## Sections a lamp would like, along its longer side.
static func wanted(light: Dictionary, quality: int) -> int:
	if light.kind not in ["strip","panel"]: return 1
	var long := float(light.length)
	if light.kind == "panel" and float(light.spread) >= 359.0: long = maxf(long,float(light.get("width",Lights.OPTIONAL.width)))
	return clampi(ceili(long/SPACING[quality]),1,MOST_EACH[quality])


## Every lamp that is on gets one section before any gets a second, then one each in turn. No camera position has a say, so a
## lamp never changes as the view moves.
static func share(lights: Array, power: float, quality: int, kept: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(lights.size())
	var free := STATIONS-kept
	var wants := PackedInt32Array()
	for i: int in lights.size():
		var on: bool = free > 0 and lights[i].on and float(lights[i].strength)*power > 0.0
		wants.append(wanted(lights[i],quality) if on else 0)
		out[i] = int(on)
		free -= int(on)
	var more := true
	while more and free > 0:
		more = false
		for i: int in lights.size():
			if out[i] >= wants[i] or free <= 0: continue
			out[i] += 1
			free -= 1
			more = true
	return out


## lights: the saved list. worn: lamps on actors this frame, see worn_row(). shaped false gives tubes as three points, as before.
static func pack(lights: Array, worn: Array, window: Rect2, clock: float, power: float, bins: int, quality: int, shaped: bool) -> CyberLightEmitters:
	var out := CyberLightEmitters.new()
	var some := worn.slice(0,LAMPS-Lights.SLOTS)
	if shaped:
		var shares := share(lights,power,quality,some.size())
		for i: int in lights.size(): if shares[i] > 0: out._authored(lights[i],shares[i],window,clock,power,bins)
	else: out._as_points(Lights.pack(lights,window,clock,power,bins))
	for row: Dictionary in some: out._carry(row,window,bins)
	out.carried = some.size()
	return out


func _as_points(rows: PackedFloat32Array) -> void:
	for i: int in int(rows[0]):
		var at := 4+i*16
		var key := rows[at+3] > 0.5
		var bit := 1 << i
		var row := rows.slice(at,at+16)
		row[3] = KEY if key else SPOT
		_add(row+PackedFloat32Array([0,0,count(),1,rows[at+7],0,0,acos(clampf(rows[at+6],-1.0,1.0))]),bool(int(rows[2]) & bit))
		_station(Vector2(rows[at],rows[at+1]),0.0,rows.slice(at,at+8),bool(int(rows[1]) & bit),bool(int(rows[3]) & bit))


func _add(row: PackedFloat32Array, touches: bool) -> void:
	if touches: reach |= 1 << lamp_count()
	lamps.append_array(row)


func _station(at: Vector2, half: float, trace: PackedFloat32Array, mounted: bool, needs: bool) -> void:
	var bit := 1 << count()
	if mounted: bolted |= bit
	if needs: rays |= bit
	stations.append_array([at.x,at.y,half,float(lamp_count()-1)+(64.0 if mounted else 0.0)])
	traced.append_array(trace)


func _authored(light: Dictionary, sections: int, window: Rect2, clock: float, power: float, bins: int) -> void:
	if light.kind not in ["strip","panel"]:
		# A point source is what it always was, number for number.
		var rows := Lights.pack([light],window,clock,power,bins)
		rows[7] = KEY if light.kind == "key" else SPOT
		var row := rows.slice(4,20)
		var fail := failing(light,clock)
		for i: int in 3: row[8+i] *= fail
		_add(row+PackedFloat32Array([0,0,count(),1,rows[11],Lights.PROFILES.find(light.get("profile","even")),0,deg_to_rad(float(light.spread))*0.5]),int(rows[2]) == 1)
		_station(Vector2(rows[4],rows[5]),0.0,rows.slice(4,12),light.mounted,int(rows[3]) == 1)
		return
	var aim := Vector2.from_angle(deg_to_rad(float(light.aim)))
	var across := Vector2(-aim.y,aim.x)
	var at := Vector2(light.at[0],light.at[1])+Vector2(0.5,0.5)
	var half := Vector2(float(light.length)*0.5,float(light.get("width",Lights.OPTIONAL.width))*0.5 if light.kind == "panel" else 1.0)
	var round_: bool = light.spread >= 359.0
	# A panel that shines all round is cut across its longer side.
	if round_ and half.y > half.x:
		half = Vector2(half.y,half.x)
		across = aim
		aim = Vector2(across.y,-across.x)
	var colour := Color.html(light.colour).srgb_to_linear()*float(light.strength)*power*failing(light,clock)
	var spread := deg_to_rad(float(light.spread))*0.5
	var box := window.grow(half.length())
	var seen := Lights._touches(PackedFloat32Array([at.x,at.y,float(light.reach),0,aim.x,aim.y,-2.0,0]),0,box,bins)
	_add(PackedFloat32Array([at.x,at.y,float(light.reach),PANEL if light.kind == "panel" else TUBE,aim.x,aim.y,-2.0 if round_ else cos(spread),float(light.soft),
		colour.r,colour.g,colour.b,2.0 if light.get(Lights.REAR,false) else 1.0 if light.shadows else 0.0,
		Lights.PATTERNS.find(light.pattern),float(light.scale),fmod(clock*float(light.drift),TAU*64.0),float(light.falloff),
		half.x,half.y,count(),sections,float(light.soft),Lights.PROFILES.find(light.get("profile","even")),0,PI if round_ else spread]),seen)
	var part := half.x/float(sections)
	for i: int in sections:
		# The sections of a directed panel lie on the face that shines.
		var place := at+across*(part*float(2*i+1)-half.x)+(aim*half.y if light.kind == "panel" and not round_ else Vector2.ZERO)
		_station(place,part,PackedFloat32Array([place.x,place.y,float(light.reach)+2.0*half.x,0,aim.x,aim.y,-2.0 if round_ else cos(spread),0]),
			light.mounted,seen and light.shadows and not light.get(Lights.REAR,false))


## A lamp an actor wears: {at, aim, reach, cone (cosine of half its spread, -2 all round), edge, source, colour (linear, with its
## strength), falloff, profile, owner (1 is the first caster; 0 nobody), shadows}.
func _carry(row: Dictionary, window: Rect2, bins: int) -> void:
	var at: Vector2 = row.at
	var aim: Vector2 = row.aim
	var cone := float(row.cone)
	var trace := PackedFloat32Array([at.x,at.y,float(row.reach),0,aim.x,aim.y,cone,0])
	var seen := Lights._touches(trace,0,window,bins)
	var colour: Color = row.colour
	_add(PackedFloat32Array([at.x,at.y,float(row.reach),SPOT,aim.x,aim.y,cone,float(row.edge),colour.r,colour.g,colour.b,float(row.get("shadows",true)),0,1,0,float(row.falloff),
		0,0,count(),1,float(row.source),float(row.get("profile",0.0)),float(row.get("owner",0)),acos(clampf(cone,-1.0,1.0))]),seen)
	_station(at,0.0,trace,false,seen and row.get("shadows",true))


## A failing tube holds steady for long spells and then stutters. Worked out from the clock alone, so a still picture is still.
static func failing(light: Dictionary, clock: float) -> float:
	var bad := float(light.get("flicker",0.0))
	if bad <= 0.0: return 1.0
	var seed := float(int(light.at[0])*31+int(light.at[1])*17)
	if _chance(seed+floorf(clock*0.45)*7.0) > 0.25+bad*0.65: return 1.0
	return 1.0-bad*(0.85 if _chance(seed+floorf(clock*13.0)*3.0+0.5) < 0.5 else 0.12)


static func _chance(value: float) -> float:
	return fposmod(sin(value*12.9898)*43758.5453,1.0)


## Sections whose ray map no longer holds: another place, aim or reach, or something changed where the rays pass.
static func changed(before: CyberLightEmitters, now: CyberLightEmitters, changes: Array[Rect2i], bins: int) -> int:
	if before == null: return now.rays
	if now.rays == 0: return 0
	var dirty := now.rays & ~before.rays
	for i: int in now.count():
		var bit := 1 << i
		if (now.rays & ~dirty & bit) == 0: continue
		var at := i*8
		var key := now.traced[at+3] > 0.5
		var same := key == (before.traced[at+3] > 0.5)
		for k: int in ([0,1,4,5] if key else [0,1,2,4,5,6]): same = same and now.traced[at+k] == before.traced[at+k]
		if not same:
			dirty |= bit
			continue
		var bounds := Rect2i(Vector2i(int(now.traced[at]),int(now.traced[at+1])),Vector2i.ONE).grow(ceili(now.traced[at+2])+4)
		for area: Rect2i in changes:
			if not key and not bounds.intersects(area): continue
			if Lights._touches(now.traced,at,Rect2(area),bins):
				dirty |= bit
				break
	return dirty


# How much each number of a lamp may differ from one frame to the next before it counts: a torch breathes with its bearer, a
# beam's pattern creeps. What adds up all the same is seen to in turn, see awake() in the shader.
const STEADY := [0.04,0.04,0.5,0.0,0.0015,0.0015,0.0015,0.0, 0.0,0.0,0.0,0.0,0.0,0.0,0.05,0.0, 0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]


## Lamps that are not what they were a frame ago. All of them when the frame before is not known. Whether their shade is another,
## the rays know.
static func stirred(before: CyberLightEmitters, now: CyberLightEmitters) -> int:
	if before == null or before.lamp_count() != now.lamp_count(): return ALL
	var out := 0
	if now.lamps != before.lamps:
		for i: int in now.lamp_count(): if not _same(before.lamps.slice(i*ROWS*4,(i+1)*ROWS*4),now.lamps.slice(i*ROWS*4,(i+1)*ROWS*4)): out |= 1 << i
	return out


static func _same(was: PackedFloat32Array, now: PackedFloat32Array) -> bool:
	if was == now: return true
	var faint := 0.02*maxf(was[8],maxf(was[9],was[10]))+0.001
	for i: int in was.size(): if absf(was[i]-now[i]) > (faint if i in [8,9,10] else STEADY[i]): return false
	return true


static func places(mask: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i: int in STATIONS: if mask & (1 << i): out.append(i)
	return out


## The whole buffer. dirty: the sections to trace, in the order the dispatch takes them. casters: who may stand in the light.
func bytes(dirty: PackedInt32Array, casters: Array = []) -> PackedByteArray:
	var met := 0
	for i: int in lamp_count():
		var at := i*ROWS*4
		var key := lamps[at+3] > 0.5 and lamps[at+3] < 1.5
		var far := lamps[at+2]+lamps[at+16]+lamps[at+17]
		for row: Dictionary in casters:
			if not row.get("body",true): continue
			var box: Rect2 = row.box
			if key or Vector2(lamps[at],lamps[at+1]).distance_squared_to(Vector2(lamps[at],lamps[at+1]).clamp(box.position,box.end)) <= far*far:
				met |= 1 << i
				break
	var out := PackedInt32Array([lamp_count(),count(),reach,met]).to_byte_array()
	var rows := lamps.duplicate()
	rows.resize(LAMPS*ROWS*4)
	out.append_array(rows.to_byte_array())
	rows = stations.duplicate()
	rows.resize(STATIONS*4)
	out.append_array(rows.to_byte_array())
	var list := dirty.duplicate()
	list.resize(STATIONS)
	out.append_array(list.to_byte_array())
	return out
