extends RefCounted

# Material recipes and ordinary actor spawns, installed by the shared prepared
# owner. Every visible wave is authoritative native Water; these scenes add no
# simulation, secondary host, decorative ocean or per-cell physical objects.
const Setup = preload("res://scripts/workbench_setup.gd")
const Config = preload("res://scripts/pixelboats_config.gd")

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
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
