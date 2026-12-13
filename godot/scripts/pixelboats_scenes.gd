extends RefCounted

# Material recipes and ordinary actor spawns, installed by the shared prepared
# owner. Every visible wave is authoritative native Water; these scenes add no
# simulation, secondary host, decorative ocean or per-cell physical objects.
const Setup = preload("res://scripts/workbench_setup.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const MaritimeWorlds = preload("res://scripts/pixelboats_maritime_worlds.gd")

static func _legacy_create(id: String, policy: PackedInt32Array) -> Dictionary:
	if Config.item(Config.SCENES,id).is_empty(): return {}
	var size := Vector2i(512,512) if id in ["flotation","impacts"] else Vector2i(768,512)
	var data := Setup.fresh(policy,size)
	data.material = Setup.WATER
	data.brush = 6
	data[Config.KEY] = Config.defaults(id)
	var e: Array = data.edits
	_box(e,8,300,size.x-8,492,Setup.WATER)
	_box(e,0,492,size.x,512,Setup.WALL)
	_box(e,0,180,8,492,Setup.WALL)
	_box(e,size.x-8,180,size.x,492,Setup.WALL)
	var spawn := Vector2(176,286)
	if id == "inlet":
		# A stepped coastal bed, shallow launching bank, submerged breakwater
		# and deep outer water leave room to accelerate and recover.
		for x: int in range(8,128,8):
			var top := 304 + (x-8)*7/6
			_box(e,x,top,x+8,492,Setup.WALL)
		for x: int in range(128,320,16):
			_box(e,x,440+(x-128)/8,x+16,492,Setup.WALL)
		for x: int in range(328,408,8):
			var rise := absi(x-368)*2
			_box(e,x,328+rise,x+8,492,Setup.WALL)
		# Short dock and four physical wood piles above the sheltered start.
		_box(e,12,278,116,282,Setup.WOOD)
		for x: int in [24,52,80,108]: _box(e,x,282,x+3,344,Setup.WOOD)
		_box(e,20,266,23,278,Setup.WOOD)
		_box(e,100,266,103,278,Setup.WOOD)
		_box(e,20,266,103,268,Setup.WOOD)
		# A low beach on the far side is useful for deliberate grounding.
		for x: int in range(712,760,8):
			_box(e,x,470-(x-712)*2,x+8,492,Setup.WALL)
	elif id == "flotation":
		_box(e,8,420,504,492,Setup.WALL)
		spawn = Vector2(236,290)
	elif id == "wave_tank":
		_box(e,8,436,760,492,Setup.WALL)
		spawn = Vector2(180,288)
	elif id == "impacts":
		spawn = Vector2(180,140)
		data.actors.append(Setup.instance(Setup.BARREL,2,Vector2(362,98)))
	elif id == "current_channel":
		_box(e,8,420,760,492,Setup.WALL)
		spawn = Vector2(190,288)
	elif id == "overtopping":
		_box(e,8,442,760,492,Setup.WALL)
		# Finite raised Water releases into the same pool. Its inventory is
		# present in the recipe rather than repeatedly painted during play.
		_box(e,456,264,512,300,Setup.WATER)
		spawn = Vector2(350,289)
	var boat := Setup.instance(Config.MODEL,1,spawn)
	if id == "impacts": boat["spawn_rotation_degrees"] = 18.0
	data.actors.push_front(boat)
	data.next_id = 3 if id == "impacts" else 2
	data.selected = 1
	return data

static func _box(edits: Array, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	if x1 > x0 and y1 > y0: edits.append([x0,y0,x1-x0,y1-y0,material])

const MODERN := ["neutral_flotation","mechanical_basin","wave_lab","constraint_lab","flooding_lab","channel_run","long_coast","archipelago","coastal_trench","reef_passage","cargo_route"]

static func create(id: String, policy: PackedInt32Array, extent: Vector2i = Vector2i.ZERO) -> Dictionary:
	if Config.item(Config.SCENES,id).is_empty(): return {}
	if extent == Vector2i.ZERO:
		if id not in MODERN: return _legacy_create(id,policy)
		extent = Vector2i(8192,1024) if id in ["long_coast","archipelago","coastal_trench","reef_passage","cargo_route"] else Vector2i(2048,512) if id == "channel_run" else Vector2i(1024,1024) if id == "flooding_lab" else Vector2i(512,512)
	if extent.x < 512 or extent.y < 512 or extent.x > 8192 or extent.y > 8192 or extent.x%64 or extent.y%64 or extent.x*extent.y > 8388608: return {}
	if id in MODERN: return _modern_create(id,policy,extent)
	var data := _legacy_create(id,policy)
	var old := Vector2(float(data.extent[0]),float(data.extent[1]))
	var scale := Vector2(extent)/old
	for edit: Array in data.edits:
		edit[0] = int(round(float(edit[0])*scale.x))
		edit[1] = int(round(float(edit[1])*scale.y))
		edit[2] = maxi(1,int(round(float(edit[2])*scale.x)))
		edit[3] = maxi(1,int(round(float(edit[3])*scale.y)))
		edit[2] = mini(int(edit[2]),extent.x-int(edit[0]))
		edit[3] = mini(int(edit[3]),extent.y-int(edit[1]))
	for actor: Dictionary in data.actors:
		actor.spawn[0] = float(actor.spawn[0])*scale.x
		actor.spawn[1] = float(actor.spawn[1])*scale.y
	data.extent = [extent.x,extent.y]
	return data

static func waterline(extent: Vector2i) -> int:
	return int(round(extent.y*0.58))

static func landmarks(id: String, extent: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var names := ["Start Harbour","Calm Reach","Needle Channel","Shoal Bank","Outer Sound","Skerry Passage","Rough Reach","Old Waterworks","Stone Narrows","Far Harbour"] if id == "long_coast" else ["Launch","Experiment Reach","Destination"]
	# The ten depth zones are genuine route positions; marker labels describe
	# the authored bathymetry, not teleports or a second physical world.
	match id:
		"archipelago": names=["Start Harbour","First Skerry","Deep Channel","Rock Shelf","Outer Sound","Second Skerry","Deep Basin","Narrow Shelf","Sheltered Reach","Far Harbour"]
		"coastal_trench": names=["Start Harbour","Upper Slope","Shelf Break","Trench Descent","Deep Trench West","Deep Trench East","Trench Ascent","Lower Shelf","Coastal Approach","Far Harbour"]
		"reef_passage": names=["Start Harbour","First Reef","Inner Channel","Shallow Shelf","Open Pool","Second Shelf","Reef Channel","Outer Reef","Deep Approach","Far Harbour"]
		"cargo_route": names=["Loading Harbour","Outer Approach","West Sound","Deep Transit West","Midwater West","Midwater East","Deep Transit East","East Sound","Harbour Approach","Unloading Harbour"]
	for i: int in names.size():
		var fraction := 0.04 + 0.92*float(i)/float(maxi(1,names.size()-1))
		result.append({"id":"landmark_%d"%i,"label":names[i],"position":Vector2(extent.x*fraction,waterline(extent)),"x":extent.x*fraction})
	return result

static func _clip_box(edits: Array, extent: Vector2i, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	_box(edits,clampi(x0,0,extent.x),clampi(y0,0,extent.y),clampi(x1,0,extent.x),clampi(y1,0,extent.y),material)

static func _dock(edits: Array, extent: Vector2i, x: int, sea: int, length: int) -> void:
	_clip_box(edits,extent,x,sea-18,x+length,sea-14,Setup.WOOD)
	for pole: int in range(x+8,x+length,24):
		_clip_box(edits,extent,pole,sea-14,pole+3,sea+44,Setup.WOOD)

static func _lantern(edits: Array, extent: Vector2i, x: int, sea: int, color_material: int = Setup.GLASS) -> void:
	_clip_box(edits,extent,x,sea-70,x+4,sea-20,Setup.METAL)
	_clip_box(edits,extent,x-4,sea-80,x+8,sea-70,Setup.METAL)
	_clip_box(edits,extent,x-2,sea-78,x+6,sea-72,color_material)

static func _modern_create(id: String, policy: PackedInt32Array, extent: Vector2i) -> Dictionary:
	var data := Setup.fresh(policy,extent)
	data.material = Setup.WATER
	data.brush = 6
	data[Config.KEY] = Config.defaults(id)
	var edits: Array = data.edits
	var sea := waterline(extent)
	var long_route := id in ["long_coast","channel_run","archipelago","coastal_trench","reef_passage","cargo_route"]
	# Bed and Water are authored by bounded rectangles. There is always a
	# continuous navigable surface band; shoals constrain draft, not passage.
	for x: int in range(8,extent.x-8,32):
		var zone := mini(9,int(float(x)*10.0/extent.x))
		var depth := 150
		if long_route:
			var depths := [88,112,66,32,300,26,230,110,38,86]
			match id:
				"archipelago": depths = [96,42,160,34,220,40,180,32,110,90]
				"coastal_trench": depths = [90,150,250,360,420,420,360,250,150,90]
				"reef_passage": depths = [90,32,50,28,100,28,50,32,100,90]
				"cargo_route": depths = [110,180,220,240,250,250,240,220,180,110]
			depth = int(depths[zone])
			depth += int(8.0*sin(float(x)*0.023))
		elif id == "flooding_lab": depth = mini(340,extent.y-sea-24)
		elif id == "wave_lab": depth = 200
		var bed := clampi(sea+maxi(24,depth),sea+24,extent.y-16)
		var end := mini(extent.x-8,x+32)
		_box(edits,x,sea,end,bed,Setup.WATER)
		_box(edits,x,bed,end,extent.y-16,Setup.BASALT)
	_box(edits,0,extent.y-16,extent.x,extent.y,Setup.WALL)
	_box(edits,0,sea-100,8,extent.y-16,Setup.WALL)
	_box(edits,extent.x-8,sea-100,extent.x,extent.y-16,Setup.WALL)
	_dock(edits,extent,12,sea,96)
	_dock(edits,extent,extent.x-108,sea,96)
	_lantern(edits,extent,24,sea)
	_lantern(edits,extent,extent.x-32,sea)
	if id in ["long_coast","channel_run","archipelago","reef_passage"]:
		for ratio: float in [0.23,0.37,0.53,0.69,0.84]:
			var px := int(extent.x*ratio)
			_clip_box(edits,extent,px,sea+26,px+12,sea+92,Setup.WALL)
		# Raised industrial reservoir has finite Water, an open spill lip and
		# no invisible continuously painted source. The waterfall joins the sea.
		var industrial := int(extent.x*0.74)
		_clip_box(edits,extent,industrial,sea-164,industrial+6,sea-84,Setup.WALL)
		_clip_box(edits,extent,industrial+6,sea-104,industrial+98,sea-84,Setup.WALL)
		_clip_box(edits,extent,industrial+6,sea-154,industrial+90,sea-104,Setup.WATER)
		_clip_box(edits,extent,industrial+90,sea-130,industrial+98,sea-104,Setup.WALL)
		_clip_box(edits,extent,industrial,sea-84,industrial+8,sea-44,Setup.METAL)
		# Overhead navigation arch leaves a generous 64-pixel air gap.
		var arch := int(extent.x*0.87)
		_clip_box(edits,extent,arch-44,sea-82,arch+44,sea-76,Setup.METAL)
		_clip_box(edits,extent,arch-44,sea-76,arch-40,sea-64,Setup.METAL)
		_clip_box(edits,extent,arch+40,sea-76,arch+44,sea-64,Setup.METAL)
	elif not long_route:
		# The depth marks are real terrain, suitable for repeatable grounding.
		for y: int in range(sea+32,extent.y-20,32):
			_clip_box(edits,extent,8,y,20,y+2,Setup.METAL)
		_clip_box(edits,extent,extent.x-136,sea+28,extent.x-72,sea+40,Setup.WALL)
		if id == "constraint_lab":
			_clip_box(edits,extent,extent.x/2,sea+44,extent.x/2+12,sea+132,Setup.WALL)
			_clip_box(edits,extent,extent.x/2+100,sea+66,extent.x/2+112,sea+160,Setup.WALL)
	var spawn := Vector2(168,sea-10)
	data.actors = [Setup.instance(Config.MODEL,1,spawn)]
	data.next_id = 2
	data.selected = 1
	MaritimeWorlds.apply(id,data,extent,sea)
	return data
