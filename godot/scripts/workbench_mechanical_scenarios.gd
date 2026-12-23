extends RefCounted

# Ordinary Setup-v2 starting maps: no World construction or implicit enablement.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES: Array[Dictionary] = [
	{"id":"timber-acid","label":"Timber and Acid","help":"A rooted timber cantilever crosses a native Acid channel. Enable Structures, Play, and add Acid with the ordinary palette. Select detached timber to inspect geometry, split it or give it an impulse.","extent":Vector2i(512,512)},
	{"id":"fire-water","label":"Timber over Lava and Water","help":"Timber falls toward native Lava and Water basins. Chemistry and contact remain native. Liquid contact is experimental; this does not establish complete buoyancy or fluid conservation.","extent":Vector2i(512,512)},
	{"id":"granular","label":"Granular obstruction","help":"Eight pieces of timber fall toward Sand. Paint and erase surrounding terrain, then inspect wake and continuing motion. Quantities remain owned by the same native World.","extent":Vector2i(512,512)},
	{"id":"living-edge","label":"Living landscape edge","help":"Timber moves beside finite soil and native seeds. Living tissues remain native and do not become rigid bodies. Allow growth, then edit nearby material to inspect local disturbance.","extent":Vector2i(512,512)},
	{"id":"authoring","label":"Mechanical authoring canvas","help":"Four wooden blocks above an editable floor. Draw obstacles, add Water or Acid, and pause for precise edits. Save start stores the authored map; moving-material reconstruction remains unsupported.","extent":Vector2i(512,512)},
	{"id":"mixed-large","label":"Mixed material world · 1024 × 1024","help":"Twelve timber pieces, finite botanical beds, Sand, Water and separated Lava share the largest admitted full-world material region. Native ticks, mechanical segments and rendered frames are distinct rates.","extent":Vector2i(1024,1024)}
]

# Keep the original actor-free gallery as isolated controls.
const TRANSFER := {"id":"transfer-quay","label":"Transfer Quay · vehicles",
	"help":"Select Share actor space and Enable while paused. A timber bundle falls onto the Scout. Use Actors to pilot Scout, Wisp or Inlet Runner. Restore start to end Structures."}

static func transfer_quay(policy: PackedInt32Array) -> Dictionary:
	var data := preload("res://scripts/pixelboats_scenes.gd").create("inlet",policy)
	data.pixelboats = preload("res://scripts/pixelboats_config.gd").with_sea(data.pixelboats,"harbour")
	data.pixelboats.enabled = false
	_box(data.edits,340,228,428,9,Setup.WALL)
	_box(data.edits,462,92,4,2,Setup.WOOD)
	data.actors.append(Setup.instance("pixeltank_scout",2,Vector2(464,192)))
	data.actors.append(Setup.instance("pxf_wisp",3,Vector2(634,78)))
	data.next_id = 4
	data.selected = 2
	return data

static func definition(id: String) -> Dictionary:
	for row: Dictionary in SCENES:
		if row.id == id: return row.duplicate(true)
	return {}

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if id == TRANSFER.id: return transfer_quay(policy)
	var row: Dictionary = definition(id)
	if row.is_empty(): return {}
	var size: Vector2i = row.extent
	var result: Dictionary = Setup.fresh(policy,size)
	result.material = Setup.WOOD
	result.brush = 2
	var edits: Array = result.edits
	# Rooted Wall (ID 1) is fixed terrain. Existing palette defaults stay intact.
	_box(edits,0,size.y-48,size.x,8,1)
	_box(edits,0,0,4,size.y,1)
	_box(edits,size.x-4,0,4,size.y,1)
	match id:
		"timber-acid":
			_box(edits,0,220,128,6,1)
			_box(edits,128,220,254,5,7)
			_box(edits,208,280,96,4,1)
			_box(edits,252,284,8,180,1)
			_box(edits,144,208,6,12,12)
			_box(edits,208,250,4,30,1)
			_box(edits,300,250,4,30,1)
			_box(edits,212,263,88,17,12)
			_timber(edits,Vector2i(224,190),Vector2i(32,8))
		"fire-water":
			_basin(edits,48,380,176,84,3)
			_basin(edits,292,380,176,84,8)
			_timber(edits,Vector2i(96,260),Vector2i(52,8))
			_timber(edits,Vector2i(344,260),Vector2i(52,8))
		"granular":
			_box(edits,44,404,424,60,2)
			for index: int in range(8):
				_timber(edits,Vector2i(42+(index%4)*112,140+(index/4)*100),Vector2i(48,10))
		"living-edge":
			_box(edits,300,412,156,52,56)
			_box(edits,332,411,1,1,167)
			_box(edits,412,411,1,1,190)
			_timber(edits,Vector2i(260,300),Vector2i(70,8))
			_timber(edits,Vector2i(160,240),Vector2i(44,12))
			_box(edits,64,424,140,40,2)
		"authoring":
			for index: int in range(4):
				_timber(edits,Vector2i(64+index*100,210),Vector2i(48,12))
		"mixed-large":
			_box(edits,40,850,260,126,56)
			_box(edits,116,849,1,1,186)
			_box(edits,240,849,1,1,173)
			_box(edits,340,900,210,76,2)
			_basin(edits,594,880,180,96,3)
			_basin(edits,824,880,156,96,8)
			for index: int in range(12):
				_timber(edits,Vector2i(64+(index%6)*156,380+(index/6)*190),Vector2i(48,12))
	return result

static func _box(edits: Array, x: int, y: int, width: int, height: int, material: int) -> void:
	edits.append([x,y,width,height,material])

static func _timber(edits: Array, origin: Vector2i, size: Vector2i) -> void:
	_box(edits,origin.x,origin.y,size.x,size.y,7)

static func _basin(edits: Array, x: int, y: int, width: int, height: int, liquid: int) -> void:
	_box(edits,x,y,4,height,1)
	_box(edits,x+width-4,y,4,height,1)
	_box(edits,x,y+height-4,width,4,1)
	_box(edits,x+4,y+height/2,width-8,height/2-4,liquid)
