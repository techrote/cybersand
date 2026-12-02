extends RefCounted
# Finite habitats: every flora edit is one ordinary seed. Native World builds
# every stalk, cap, root, branch and pendant; no evolved tissue is authored.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"megaflora002-fungal-undercity","label":"Botanical Renaissance · Fungal undercity · 2048×1024","help":"A layered basalt cavern contains finite soil, deadwood and buried Nano Feed pockets that pay for monumental towers among competing colonies. Play for 4096–8192 native ticks. Caps are bounded solid tissue. Cut a stalk or add one finite feed grain to an attached wound; detached caps do not become free nutrient.","selected_material":180,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-alien-biosphere","label":"Botanical Renaissance · Alien biosphere · 2048×1024","help":"Prismatic candelabra, interwoven living lattices, broad fans and curled corals share finite soil and space. Lanterns and pale fungal colonies occupy the understory. Tide-pool Water is painted once. Fully packed submerged growth still requires displacement capacity.","selected_material":197,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-lantern-grotto","label":"Botanical Renaissance · Lantern grotto · 1024×1024","help":"Terraced cave gardens support large cellular lantern pendants, amber shelf fungi and climbing vegetation. Every globe grows from a finite funded shoulder. Erase a narrow connector to inspect exact support loss and local reactivation.","selected_material":185,"brush":0,"width":1024,"height":1024},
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
	var data := Setup.fresh(policy,Vector2i(int(description.width),int(description.height)))
	# Setup-v2 keeps its legacy construction brush/material fields. The
	# ordinary audition installer selects the descriptor's one-cell botanical
	# brush after the native World has been installed, as MEGAFLORA-001 does.
	data.brush = 2
	var edits: Array = data.edits
	_frame(edits,int(description.width),int(description.height))
	match id:
		"megaflora002-fungal-undercity": _undercity(edits)
		"megaflora002-alien-biosphere": _biosphere(edits)
		"megaflora002-lantern-grotto": _grotto(edits)
	return data
static func _r(edits: Array,x: int,y: int,width: int,height: int,material: int) -> void:
	if width > 0 and height > 0: edits.append([x,y,width,height,material])
static func _seed(edits: Array,x: int,y: int,species: int) -> void:
	_r(edits,x,y,1,1,species)
static func _frame(edits: Array,width: int,height: int) -> void:
	_r(edits,8,8,width-16,4,100)
	_r(edits,8,12,4,height-24,100)
	_r(edits,width-12,12,4,height-24,100)
	_r(edits,8,height-12,width-16,4,100)
static func _soil_shelf(edits: Array,x: int,y: int,width: int,depth: int = 24) -> void:
	_r(edits,x,y,width,depth,56)
	_r(edits,x-5,y+depth,width+10,8,100)
	_r(edits,x+12,y+depth+8,width-24,10,100)
	_r(edits,x+34,y+depth+18,width-68,8,100)
static func _deadwood(edits: Array,x: int,y: int,width: int) -> void:
	_r(edits,x,y,width,5,88)
	_r(edits,x+8,y-3,width-19,3,7)
static func _undercity(edits: Array) -> void:
	var floor_levels := [912,900,884,872,880,896,916,928,916,900,884,876,888,912,928,936]
	for index: int in range(16):
		var x := 24+index*125
		var y := int(floor_levels[index])
		_r(edits,x,y,125,1008-y,56)
		_r(edits,x,y+58,125,1008-y-58,100)
		if index%3 != 2: _r(edits,x+28,y+4,24,4,139)
		if index%3 == 0:
			_deadwood(edits,x+8,y-5,96)
			_seed(edits,x+40,y-9,180)
		else: _seed(edits,x+65,y-1,181 if index%3 == 1 else 195)
		_seed(edits,x+104,y-1,194 if index%2 == 0 else 185)
	for index: int in range(31):
		var x := 24+index*64
		var depth := 46+(index*37)%67
		_r(edits,x,24,64,depth,100)
		if index%3 != 0:
			_r(edits,x+18,24+depth,21,18+(index*17)%37,100)
			_r(edits,x+24,42+depth+(index*17)%37,9,16,100)
	var shelves := [[82,640,440],[650,478,390],[1124,630,356],[1540,510,400]]
	for row: Array in shelves:
		var x := int(row[0])
		var y := int(row[1])
		var width := int(row[2])
		_soil_shelf(edits,x,y,width,28)
		# Finite buried deposits pay for the large fruiting classes through
		# ordinary native uptake, alongside competition for the shared soil.
		for pocket: int in range(26,width-24,74):
			_r(edits,x+pocket-9,y+4,18,4,139)
		_r(edits,x+width/2-13,y+54,26,202,100)
		_r(edits,x+width/2-23,y+236,46,12,100)
		_deadwood(edits,x+18,y-5,68)
		for offset: int in range(26,width-24,74):
			_seed(edits,x+offset,y-9 if offset < 86 else y-1,180 if offset%3 == 0 else 181)
			if offset+30 < width-16: _seed(edits,x+offset+30,y-9 if offset+30 < 86 else y-1,195)
		_seed(edits,x+34,y-9,180)
		_seed(edits,x+width-36,y-1,185)
		_r(edits,x+width/2+13,y+70,14,130,7)
		_seed(edits,x+width/2+27,y+190,194)
static func _biosphere(edits: Array) -> void:
	var families := [183,197,184,185,196,182,197,183,195,185,184,197]
	var heights := [882,870,846,834,846,862,876,900,914,902,876,858]
	for index: int in range(12):
		var x := 28+index*165
		var y := int(heights[index])
		_r(edits,x,y,165,1008-y,56)
		_r(edits,x,y+70,165,1008-y-70,101)
		_seed(edits,x+80,y-1,int(families[index]))
		_seed(edits,x+48,y-1,195 if index%3 == 0 else 190)
		if index != 6: _seed(edits,x+136,y-1,194 if index%2 == 0 else 185)
	_soil_shelf(edits,130,540,360,24)
	_soil_shelf(edits,742,400,350,24)
	_soil_shelf(edits,1430,576,460,24)
	for row: Array in [[180,539,183],[338,539,197],[804,399,184],[1016,399,185],[1498,575,197],[1744,575,183]]:
		_seed(edits,int(row[0]),int(row[1]),int(row[2]))
	_r(edits,538,688,18,210,101)
	_r(edits,614,688,18,192,101)
	_r(edits,550,666,70,22,101)
	_r(edits,568,654,35,12,122)
	_seed(edits,537,864,176)
	# Shallow pools have genuine finite Water and emergent soil knuckles.
	for row: Array in [[1116,830,152],[1782,788,176]]:
		var x := int(row[0])
		var y := int(row[1])
		var width := int(row[2])
		_r(edits,x,y,3,64,101)
		_r(edits,x+width-3,y,3,64,101)
		_r(edits,x,y+61,width,3,101)
		_r(edits,x+3,y+28,width-6,33,3)
		_r(edits,x+3,y+53,width-6,8,56)
		for offset: int in [24,76,124]:
			if offset < width-10:
				_r(edits,x+offset,y+28,1,25,56)
				_seed(edits,x+offset,y+27,196 if offset == 76 else 182)
static func _grotto(edits: Array) -> void:
	_r(edits,24,936,976,72,56)
	_r(edits,24,984,976,24,100)
	for x: int in [74,202,354,498,656,798,930]:
		_seed(edits,x,935,185)
		_seed(edits,x+30,935,195)
	var shelves := [[44,328,350],[592,344,374],[226,610,526],[42,796,248],[786,774,190]]
	for row: Array in shelves:
		var x := int(row[0])
		var y := int(row[1])
		var width := int(row[2])
		_soil_shelf(edits,x,y,width,24)
		# Real underside humus funds hanging plants; the basalt supplies
		# support while each holdfast consumes its own finite soil pocket.
		for hanging: int in [width/3,2*width/3]:
			_r(edits,x+hanging-14,y+46,29,4,56)
			_seed(edits,x+hanging,y+50,193)
		_deadwood(edits,x+18,y-5,72)
		for offset: int in range(30,width-28,83):
			_seed(edits,x+offset,y-9 if offset < 90 else y-1,185)
			if offset+34 < width-20: _seed(edits,x+offset+34,y-9 if offset+34 < 90 else y-1,194)
		_r(edits,x+width-10,y-124,10,124,88)
		_seed(edits,x+width-11,y-1,176)
		_seed(edits,x+width,y-14,194)
		_seed(edits,x+38,y-9,180)
	_r(edits,24,24,976,28,100)
	for index: int in range(17):
		var x := 34+index*57
		_r(edits,x,52,17,32+(index*19)%62,100)
