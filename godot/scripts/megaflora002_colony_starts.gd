extends RefCounted

# All living placements are one-cell seeds. Native World constructs the plants
# from authored terrain, finite deposits and conserved Water.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"megaflora002-prehistoric-understory","label":"Botanical Renaissance · Prehistoric understory · 2048×1024",
		"help":"A few monumental trees rise over layered fern and bamboo colonies on finite terraced soil, with grass, bramble and moss between them. Every rachis, cane sheath and leaf is native tissue. Grow, clip a strip, then excavate a root bed to compare surviving and severed lineages.","selected_material":190,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-overgrown-cloister","label":"Botanical Renaissance · Overgrown cloister · 2048×1024",
		"help":"Vines climb ruined walls while epiphytes draw finite humus from pockets in timber lintels and form hanging gardens. Moss and ferns occupy ledges and ground. Vegetation begins as single seeds; nearby food is finite. Erase a lintel together with its humus pocket, or cut a drape, to observe directed support loss.","selected_material":193,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-wetland-mosaic","label":"Botanical Renaissance · Wetland mosaic · 2048×1024",
		"help":"Dense reed beds alternate with open lily ponds, floating fern and wide wooded fern banks. Water is finite and conserved. Fully submerged growth still needs a nearby vacancy: this is a surface and shoreline habitat, with no hidden Water-to-biomass law.","selected_material":192,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-shoreline-kelp","label":"Botanical Renaissance · Shoreline kelp laboratory · 2048×1024",
		"help":"An open estuary, finite runoff cascade and sealed submerged control separate useful wet-front growth from its limits. Kelp has broader real fronds and bounded dry bridging. Dense fully submerged growth remains unqualified; no fluid is invented or consumed.","selected_material":178,"brush":0,"width":2048,"height":1024},
]

static func descriptions() -> Array:
	return SCENES.duplicate(true)

static func has_scene(id: String) -> bool:
	for scene: Dictionary in SCENES:
		if scene.id == id: return true
	return false

static func create(id: String,policy: PackedInt32Array) -> Dictionary:
	var description: Dictionary = {}
	for scene: Dictionary in SCENES:
		if scene.id == id: description = scene
	if description.is_empty(): return {}
	var data := Setup.fresh(policy,Vector2i(int(description.width),int(description.height)))
	# The legacy setup envelope has a restricted material and brush domain.
	# The demo descriptor applies the botanical selection and one-cell brush.
	data.brush = 2
	data.material = 2
	var edits: Array = data.edits
	_r(edits,8,8,2032,3,100)
	_r(edits,8,11,3,1002,100)
	_r(edits,2037,11,3,1002,100)
	_r(edits,8,1013,2032,3,100)
	match id:
		"megaflora002-prehistoric-understory": _understory(edits)
		"megaflora002-overgrown-cloister": _cloister(edits)
		"megaflora002-wetland-mosaic": _wetland(edits)
		"megaflora002-shoreline-kelp": _shoreline(edits)
	return data

static func _r(edits: Array,x: int,y: int,width: int,height: int,material: int) -> void:
	if width > 0 and height > 0: edits.append([x,y,width,height,material])

static func _seed(edits: Array,x: int,y: int,species: int) -> void:
	_r(edits,x,y,1,1,species)

static func _feed(edits: Array,x: int,y: int) -> void:
	_r(edits,x,y+1,1,1,100)
	_r(edits,x,y,1,1,139)

static func _understory(edits: Array) -> void:
	var rises := [0,30,70,112,140,120,82,46,12,0,35,80,110,70,32,0]
	_r(edits,28,920,1992,80,56)
	_r(edits,28,1000,1992,4,100)
	for i: int in range(16):
		var x := 28+i*124
		var y := 920-int(rises[i])
		_r(edits,x,y,124,1000-y,56)
		_seed(edits,x+60,y-1,191 if i%3 == 0 else 190)
		_feed(edits,x+59,y-1)
		if i%4 == 0:
			_seed(edits,x+24,y-1,186)
			_feed(edits,x+23,y-1)
		elif i%2 == 0:
			_seed(edits,x+24,y-1,175)
		if i == 7 or i == 11:
			_seed(edits,x+104,y-1,188)
			_feed(edits,x+103,y-1)
		_seed(edits,x+92,y-1,173)
		_seed(edits,x+108,y-1,177)
	for row: Array in [[260,806,108],[900,840,84],[1520,780,126]]:
		_r(edits,row[0],row[1],row[2],5,7)
		_seed(edits,row[0]+18,row[1]-1,177)

static func _cloister(edits: Array) -> void:
	_r(edits,28,920,1992,80,56)
	_r(edits,28,1000,1992,4,100)
	for bay: int in range(7):
		var x := 80+bay*270
		var roof := 390+(bay%3)*45
		_r(edits,x,roof,15,920-roof,100)
		_r(edits,x+205,roof,15,920-roof,100)
		_r(edits,x,roof,220,14,7)
		if bay%2 == 1: _r(edits,x+205,roof+160,15,56,0)
		_r(edits,x-14,720,72,9,100)
		_r(edits,x-12,714,68,6,56)
		_seed(edits,x-1,919,176)
		_seed(edits,x+220,919,176)
		_seed(edits,x+35,713,177)
		_seed(edits,x+118,919,190)
		for offset: int in [42,100,160]:
			# Finite humus pockets fund real holdfast growth; the surrounding
			# timber remains attachment rather than a free food source.
			_r(edits,x+offset-14,roof+10,29,4,56)
			_seed(edits,x+offset,roof+14,193)
			_feed(edits,x+offset-1,roof+14)
			_feed(edits,x+offset+1,roof+14)
		_seed(edits,x+245,919,173)
		if bay%2 == 0: _seed(edits,x+18,919,175)

static func _wetland(edits: Array) -> void:
	_r(edits,28,940,1992,60,56)
	_r(edits,28,1000,1992,4,100)
	for i: int in range(6):
		var x := 36+i*330
		var surface := 742+(i%3)*58
		var depth := 24+(i%3)*8
		# A continuous finite soil bed connects banks below a shallow pool.
		# Its roots can spread without a deep artificial planting shaft.
		_r(edits,x,surface+depth,330,1000-surface-depth,56)
		_r(edits,x,surface-8,4,depth+8,56)
		_r(edits,x+248,surface-8,4,depth+8,56)
		_r(edits,x+4,surface,244,depth,3)
		# Closely spaced finite soil fingers create actual reed beds rather
		# than a handful of demonstration poles. Open centers keep ponds.
		for n: int in range(19):
			if i%3 == 1 and n > 4 and n < 14: continue
			if i%3 == 2 and n%2 == 1: continue
			var offset := 12+n*12
			_r(edits,x+offset,surface,2,depth,56)
			_seed(edits,x+offset,surface-1,174)
		_seed(edits,x+105,surface-1,192)
		_feed(edits,x+104,surface-1)
		_seed(edits,x+151,surface-1,179)
		# Wide finite banks fund a separate woody canopy and fern understory.
		# These are seed placements; no finished trunks or roots are drawn.
		_r(edits,x+252,surface-28,78,968-surface,56)
		var woody := 186 if i%3 == 0 else 188 if i%3 == 1 else 171
		_seed(edits,x+286,surface-29,woody)
		_feed(edits,x+285,surface-29)
		_seed(edits,x+262,surface-29,190)
		_seed(edits,x+316,surface-29,177)

static func _shoreline(edits: Array) -> void:
	# Left: a natural free surface with shallow ledges and ordinary marginal growth.
	_r(edits,28,936,1992,64,56)
	_r(edits,28,1000,1992,4,100)
	_r(edits,28,790,4,146,100)
	_r(edits,1110,790,4,146,100)
	_r(edits,28,932,1086,4,100)
	_r(edits,32,838,1078,94,3)
	for i: int in range(13):
		var x := 64+i*79
		var top := 838+(i%3)*12
		_r(edits,x,top,14,932-top,56)
		_seed(edits,x+6,top-1,178)
		if i%3 == 0: _seed(edits,x+26,837,192)
		if i%3 == 1: _seed(edits,x+35,837,179)
	# Right: finite hillside runoff. The open gaps are real liquid outlets.
	_r(edits,1180,260,792,5,100)
	_r(edits,1180,104,4,156,100)
	_r(edits,1968,104,4,156,100)
	_r(edits,1184,160,784,100,3)
	for x: int in [1240,1405,1570,1735,1900]:
		_r(edits,x,260,1,5,0)
		_seed(edits,x,935,178)
		_r(edits,x+1,935,1,1,3)
		_r(edits,x+2,935,1,1,71)
	# A compact sealed control exposes the retained submerged-growth refusal.
	_r(edits,48,180,160,5,71)
	_r(edits,48,185,5,90,71)
	_r(edits,203,185,5,90,71)
	_r(edits,48,275,160,5,71)
	_r(edits,53,185,150,90,3)
	_seed(edits,128,240,178)
