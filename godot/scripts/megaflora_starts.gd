extends RefCounted

# MEGAFLORA-001: seed-and-habitat recipes for the ordinary Workbench.
# These are authored starts, not evolved checkpoints or a second simulator.
# Every living placement is a one-cell seed with the native descriptor state.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"megaflora-young-woodland","label":"Megaflora · Young woodland · 1024×512",
		"help":"Oak, spire and blue conifer seeds share finite topsoil with meadow grass. Play to watch the real roots and crowns grow. Cut a branch with Erase; surviving paid roots may coppice. The isolated lower-left tray retains the six original living-material controls.","selected_material":167,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-forest-succession","label":"Megaflora · Mixed woodland · 2048×1024",
		"help":"A large seedling landscape with several tree families, grass clearings and bramble understory. It starts young: substantial crowns must grow from finite soil and feed. Observe active fronts, then mature rest. Dense planting competes for the same space and resources.","selected_material":169,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora-scrubland","label":"Megaflora · Scrubland · 1024×512",
		"help":"Drywood trees, low bramble and grass occupy separated terraced soil beds. Clear a strip to compare root-supported recovery with an entirely excavated gap. The bare rock between beds provides a real expansion boundary.","selected_material":175,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-reed-marsh","label":"Megaflora · Reed marsh · 1024×512",
		"help":"Reeds begin on narrow wet soil hummocks beside Water; floating ferns start at the surface. Their new tissue must pay for growth. Water displacement preserves whole quantities and refuses a filled neighborhood without a vacancy. Open a bank or add a little feed to change the habitat.","selected_material":174,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-mangrove-bank","label":"Megaflora · Mangrove bank · 1024×512",
		"help":"Mangrove seeds stand on stepped shore banks with reeds, vines and floating cover. Root growth consumes finite soil. Erode a bank with Erase or flood an exposed crown with Water, then watch the native support and damage rules respond.","selected_material":171,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-kelp-forest","label":"Megaflora · Stream-fed kelp · 1024×512",
		"help":"A finite overhead reservoir feeds five real Water streams onto kelp seeds. Initial wet cups start short shoots; after roughly 300 ticks, falling Water can carry the wet growth fronts upward into tall frond columns. Stipes bridge only short dry gaps. The upper-right shallow pool and lower-right completely filled pool are growth-limit controls. There are no emitters and kelp never consumes Water.","selected_material":178,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-fungal-cavern","label":"Megaflora · Fungal cavern · 1024×512",
		"help":"Mycelial networks, fungal towers and lantern blooms begin among finite dead timber, ash and damp cave shelves. Watch network growth and fruiting structures emerge from the native materials. Add one feed pellet or cut a fruiting stalk to compare the response.","selected_material":181,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-alien-garden","label":"Megaflora · Alien garden · 1024×1024",
		"help":"Lattice trees, fan coral, prism flora, self-weaving growth and lantern blooms share a large gallery of finite soil and feed. All displayed forms begin as seeds. The lower beds retain Morph Gel, Nano Feed and old Lumen Coral as neighboring material experiments.","selected_material":184,"brush":0,"width":1024,"height":1024},
	{"id":"megaflora-burned-landscape","label":"Megaflora · Burn-and-recover nursery · 1024×512",
		"help":"The left ash bed receives a finite Fire dose beside real seedlings; the separated right bed has an additional Water basin for comparison. These habitats differ. Let the fire finish, add new seeds or feed, and compare surviving roots with destroyed ground.","selected_material":173,"brush":0,"width":1024,"height":512},
	{"id":"megaflora-recovering-landscape","label":"Megaflora · Recovery ravine · 1024×512",
		"help":"A broken timber crossing and patchy soil invite climbing, creeping, hanging vines, moss, bramble and grass. The gaps are real obstacles. Feed is finite; there are no timed spawners. Cut a connector, excavate a root patch, then paint fresh seed to explore different recovery paths.","selected_material":176,"brush":0,"width":1024,"height":512},
]

static func descriptions() -> Array:
	return SCENES.duplicate(true)

static func has_scene(id: String) -> bool:
	for scene: Dictionary in SCENES:
		if scene.id == id: return true
	return false

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	var description: Dictionary = {}
	for scene: Dictionary in SCENES:
		if scene.id == id:
			description = scene
			break
	if description.is_empty(): return {}
	var width := int(description.width)
	var height := int(description.height)
	var data := Setup.fresh(policy,Vector2i(width,height))
	data.brush = 2
	var edits: Array = data.edits
	_frame(edits,width,height)
	match id:
		"megaflora-young-woodland": _woodland(edits,width,height,false)
		"megaflora-forest-succession": _woodland(edits,width,height,true)
		"megaflora-scrubland": _scrub(edits)
		"megaflora-reed-marsh": _marsh(edits)
		"megaflora-mangrove-bank": _mangroves(edits)
		"megaflora-kelp-forest": _kelp(edits)
		"megaflora-fungal-cavern": _cavern(edits)
		"megaflora-alien-garden": _alien(edits)
		"megaflora-burned-landscape": _burn(edits)
		"megaflora-recovering-landscape": _recovery(edits)
	return data

static func _r(edits: Array,x: int,y: int,width: int,height: int,material: int) -> void:
	if width > 0 and height > 0: edits.append([x,y,width,height,material])

static func _seed(edits: Array,x: int,y: int,species: int) -> void:
	_r(edits,x,y,1,1,species)

static func _frame(edits: Array,width: int,height: int) -> void:
	_r(edits,8,8,width-16,3,100)
	_r(edits,8,11,3,height-22,100)
	_r(edits,width-11,11,3,height-22,100)
	_r(edits,8,height-11,width-16,3,100)

static func _bed(edits: Array,x: int,y: int,width: int,depth: int = 16) -> void:
	_r(edits,x,y,width,depth,56)
	_r(edits,x,y+depth,width,4,100)

static func _feed(edits: Array,x: int,y: int) -> void:
	# A real finite pellet on a small ledge, never an emitter or a hidden timer.
	_r(edits,x,y+1,1,1,100)
	_r(edits,x,y,1,1,139)

static func _basin(edits: Array,x: int,y: int,width: int,depth: int) -> void:
	_r(edits,x,y,3,depth,100)
	_r(edits,x+width-3,y,3,depth,100)
	_r(edits,x,y+depth-3,width,3,100)

static func _woodland(edits: Array,width: int,height: int,large: bool) -> void:
	var ground := height-110
	var span := 112 if large else 172
	var families := [167,169,168,167,170,169]
	var relief := [0,18,38,62,86,112,128,116,92,70,46,24,8,0,20,42,60,30]
	var floor_y := height-15 if large else 444
	# One connected landscape, with stepped topsoil over a common finite bed.
	# The young world's lower strip stays open for its predecessor controls.
	_r(edits,28,ground,width-56,floor_y-ground,56)
	_r(edits,28,floor_y,width-56,4,100)
	for index: int in range(ceili(float(width-56)/float(span))):
		var x := 28+index*span
		var local_span := mini(span,width-28-x)
		var rise := int(relief[index%relief.size()]) if large else (index*19)%37
		var y := ground-rise
		_r(edits,x,y,local_span,floor_y-y,56)
		var trunk_x := x+local_span/2
		_seed(edits,trunk_x,y-1,int(families[index%families.size()]))
		_feed(edits,trunk_x-1,y-1)
		for offset: int in range(12,local_span-12,29): _seed(edits,x+offset,y-1,173)
		if index%2 == 1 and local_span>32: _seed(edits,x+25,y-1,175)
		if large and index%3 == 0 and local_span>32: _seed(edits,x+local_span-28,y-1,177)
	if not large:
		# Separate predecessor controls: original IDs and native initial state.
		_bed(edits,28,470,300,10)
		for index: int in range(6):
			var x := 42+index*46
			_seed(edits,x,469,150+index)
			if index == 1:
				_r(edits,x+1,469,1,1,3)
				_r(edits,x+2,469,1,1,100)
			if index == 3: _r(edits,x-1,430,1,40,81)
			if index == 5: _r(edits,x-2,470,5,1,7)

static func _scrub(edits: Array) -> void:
	for index: int in range(6):
		var x := 28+index*162
		var y := 410-(index%3)*24
		_bed(edits,x,y,146,10)
		_seed(edits,x+80,y-1,170 if index%2 == 0 else 175)
		for offset: int in [16,42,112,132]: _seed(edits,x+offset,y-1,173)
		if index%2 == 0: _seed(edits,x+28,y-1,177)
	_r(edits,30,472,954,4,100)

static func _marsh(edits: Array) -> void:
	_basin(edits,28,330,966,146)
	_r(edits,31,388,960,85,3)
	_r(edits,31,462,960,11,56)
	for index: int in range(26):
		var x := 46+index*35
		# One-cell banks place every seed beside real Water while leaving
		# an open growth port above the liquid surface.
		_r(edits,x,388,1,74,56)
		_seed(edits,x,387,174)
		if index%6 == 0: _seed(edits,x+12,387,179)
	_bed(edits,46,270,270,12)
	for x: int in [64,118,176,234,286]: _seed(edits,x,269,173)
	# A wet elevated reed control with an isolated, finite Water cup.
	_basin(edits,708,280,240,60)
	_r(edits,711,316,234,21,3)
	_r(edits,785,316,1,21,56)
	_seed(edits,785,315,174)

static func _mangroves(edits: Array) -> void:
	_basin(edits,28,330,966,146)
	_r(edits,31,404,960,69,3)
	for index: int in range(6):
		var x := 40+index*156
		var y := 398+(index%3)*12
		_r(edits,x,y,128,473-y,56)
		_seed(edits,x+62,y-1,171)
		_r(edits,x+134,404,1,69,56)
		_seed(edits,x+134,403,174)
		if index%2 == 0: _seed(edits,x+142,403,179)
	_r(edits,210,230,4,168,81)
	_r(edits,210,230,160,4,81)
	_seed(edits,209,397,176)

static func _kelp(edits: Array) -> void:
	# All Water is painted once. Ordinary native flow through real openings
	# supplies local wet contact and displacement vacancies; no scripted rain.
	_basin(edits,28,48,700,100)
	_r(edits,31,51,694,94,3)
	_bed(edits,28,462,700,20)
	for x: int in [112,244,376,508,640]:
		_r(edits,x,145,1,3,0)
		_seed(edits,x,461,178)
		_r(edits,x+1,461,1,1,3)
		_r(edits,x+2,461,1,1,71)
	# Shallow Water is an honest short-shoot comparison, not a tall dry tree.
	_basin(edits,766,150,210,82)
	_r(edits,769,200,204,29,3)
	_r(edits,769,220,204,9,56)
	_r(edits,870,200,1,20,56)
	_seed(edits,870,199,178)
	# Sealed full-water comparison: one actual seed, no magical volume source.
	_basin(edits,766,302,210,174)
	_r(edits,769,305,204,168,3)
	_r(edits,766,302,210,3,71)
	_seed(edits,870,390,178)
	_r(edits,28,484,948,2,78)

static func _cavern(edits: Array) -> void:
	_r(edits,28,54,966,15,100)
	for index: int in range(14):
		var x := 52+index*66
		_r(edits,x,68,5,18+(index%4)*13,100)
	_bed(edits,28,438,966,26)
	for index: int in range(9):
		var x := 52+index*102
		_r(edits,x,430,74,8,7)
		_seed(edits,x+31,429,181 if index%3 == 0 else 180)
		if index%3 == 1: _seed(edits,x+58,429,185)
	for row: Array in [[84,292,200],[382,250,190],[692,306,220]]:
		_r(edits,row[0],row[1],row[2],7,100)
		_r(edits,row[0]+4,row[1]-4,row[2]-8,4,7)
		_seed(edits,row[0]+row[2]/2,row[1]-5,181)
		_seed(edits,row[0]+24,row[1]-5,180)
		_seed(edits,row[0]+row[2]-26,row[1]-5,185)
	_basin(edits,850,383,108,45)
	_r(edits,853,405,102,20,3)

static func _alien(edits: Array) -> void:
	var families := [172,182,183,184,185,181]
	for row: int in range(2):
		for column: int in range(3):
			var x := 28+column*326
			var y := 430+row*450
			_bed(edits,x,y,308,20)
			_seed(edits,x+154,y-1,int(families[row*3+column]))
			for dx: int in [-1,1]: _feed(edits,x+154+dx,y-1)
			if column == 1:
				_basin(edits,x+242,y-26,62,24)
				_r(edits,x+245,y-20,56,15,3)
				_seed(edits,x+244,y-21,182)
	_bed(edits,36,960,952,16)
	for x: int in [64,224,384,544,704,864]:
		_seed(edits,x,959,154)
		_r(edits,x+44,957,6,3,139)
		_seed(edits,x+44,956,142)
		_seed(edits,x+52,959,143)

static func _burn(edits: Array) -> void:
	for index: int in range(2):
		var x := 34+index*492
		_bed(edits,x,414,450,26)
		_r(edits,x,410,450,4,134)
		for offset: int in [36,112,188,264,340,416]:
			_seed(edits,x+offset,409,173 if offset%3 == 0 else 175)
		_seed(edits,x+224,409,167)
		_r(edits,x+12,396,9,14,7)
		if index == 0:
			_r(edits,x+22,408,2,2,6)
		else:
			_basin(edits,x+362,438,76,30)
			_r(edits,x+365,450,70,15,3)
	_r(edits,498,388,6,87,100)
	_r(edits,34,476,942,4,100)

static func _recovery(edits: Array) -> void:
	for index: int in range(5):
		var x := 30+index*198
		var y := 414-(index%2)*28
		_bed(edits,x,y,174,18)
		_seed(edits,x+25,y-1,173)
		_seed(edits,x+72,y-1,175)
		_seed(edits,x+128,y-1,177)
		_seed(edits,x+155,y-1,176)
		_r(edits,x+156,y-150,3,150,81)
		_r(edits,x+156,y-150,30,3,81)
		if index < 4: _r(edits,x+190,y-150,6,3,81)
		_feed(edits,x+154,y-1)
	_basin(edits,440,440,120,36)
	_r(edits,443,456,114,17,3)
	_seed(edits,466,455,179)
	_r(edits,34,482,944,4,100)
