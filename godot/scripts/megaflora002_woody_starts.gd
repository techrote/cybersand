extends RefCounted

# Seed-only botanical renaissance habitats. Native World constructs every cell
# of living anatomy; this file authors only seeds, substrate and fixed scenery.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"megaflora002-redwood-forest","label":"Botanical Renaissance · Ancient redwood forest · 2048×1024",
		"help":"Eight finite-soil redwood seeds grow substantial tapered trunks and layered crowns. Ferns, grass and moss establish a lower layer. Young trunks appear within several thousand ticks; complete giant crowns can need tens of thousands. Mature tissue rests; erase a limb or excavate a root pocket to wake its local dependants.","selected_material":186,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora002-tree-sanctuary","label":"Botanical Renaissance · Giant tree sanctuary · 1024×1024",
		"help":"Two monumental redwoods have deep isolated soil reserves and ample vertical space. Their heights and crowns differ through deterministic location-based development. Inspect the thick boles and branching roots as native growth progresses. No mature tree, refill, hidden emitter or timed growth event is authored.","selected_material":186,"brush":0,"width":1024,"height":1024},
	{"id":"megaflora002-temperate-woodland","label":"Botanical Renaissance · Temperate woodland · 1024×1024",
		"help":"Broad Oaks, a weeping willow and a blue conifer share a rolling soil bank with bracken, grass and moss. Root competition and occupied branches shape the actual crown overlap. Use single seeds and finite Nano Feed to add another specimen; Save start preserves the authored habitat, not live growth state.","selected_material":167,"brush":0,"width":1024,"height":1024},
	{"id":"megaflora002-tropical-megaforest","label":"Botanical Renaissance · Tropical megaforest · 2048×1024",
		"help":"Broad banyans, mangroves and tall spires form an uneven canopy over bamboo, ferns and ground cover. Climbers start at real timber supports; their later contacts with living wood use the same local support laws. All resource deposits are finite. Watch the layered forest grow, then disturb a small region and compare its wakeup with the resting remainder.","selected_material":187,"brush":0,"width":2048,"height":1024},
]

static func descriptions() -> Array:
	return SCENES.duplicate(true)

static func has_scene(id: String) -> bool:
	for scene: Dictionary in SCENES:
		if scene.id == id: return true
	return false

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	var descriptor: Dictionary = {}
	for scene: Dictionary in SCENES:
		if scene.id == id:
			descriptor = scene
			break
	if descriptor.is_empty(): return {}
	var width := int(descriptor.width)
	var height := int(descriptor.height)
	var data := Setup.fresh(policy,Vector2i(width,height))
	# Legacy setup fields remain schema-valid; the demo descriptor supplies
	# the modern botanical selection and single-cell brush independently.
	data.brush = 2
	data.material = 2
	var edits: Array = data.edits
	_frame(edits,width,height)
	match id:
		"megaflora002-redwood-forest": _redwoods(edits)
		"megaflora002-tree-sanctuary": _sanctuary(edits)
		"megaflora002-temperate-woodland": _temperate(edits)
		"megaflora002-tropical-megaforest": _tropical(edits)
	return data

static func _r(edits: Array,x: int,y: int,width: int,height: int,material: int) -> void:
	if width > 0 and height > 0: edits.append([x,y,width,height,material])

static func _seed(edits: Array,x: int,y: int,material: int) -> void:
	_r(edits,x,y,1,1,material)

static func _frame(edits: Array,width: int,height: int) -> void:
	_r(edits,8,8,width-16,3,100)
	_r(edits,8,11,3,height-22,100)
	_r(edits,width-11,11,3,height-22,100)
	_r(edits,8,height-11,width-16,3,100)

static func _bed(edits: Array,x: int,y: int,width: int,floor_y: int) -> void:
	_r(edits,x,y,width,floor_y-y,56)
	_r(edits,x,floor_y,width,4,100)

static func _understory(edits: Array,x: int,y: int,width: int,index: int) -> void:
	# Fast colonies need an actual establishment gap around the slower woody
	# leader. The first crowded prototype blocked its own trees before crowns
	# existed; these edge seeds still expand and compete through native rules.
	_seed(edits,x+18,y-1,190 if index%3 == 0 else 173)
	_seed(edits,x+width-24,y-1,177 if index%2 == 0 else 190)

static func _tree_hummock(edits: Array,x: int,ground: int,species: int,rise: int) -> void:
	_r(edits,x-42,ground-rise/2,85,rise/2+1,56)
	_r(edits,x-25,ground-rise,51,rise/2+1,56)
	_seed(edits,x,ground-rise-1,species)

static func _redwoods(edits: Array) -> void:
	var relief := [12,34,8,46,62,31,0,19]
	for index: int in range(8):
		var x := 28+index*249
		# The lowest seed still has room for the maximal local leader budget,
		# its terminal crown, and the finite mound below it.
		var ground := 930-int(relief[index])
		_bed(edits,x,ground,249,994)
		_tree_hummock(edits,x+113+(index%3)*7,ground,186,36)
		_understory(edits,x,ground,249,index)
		if index%2 == 0: _seed(edits,x+211,ground-1,177)

static func _sanctuary(edits: Array) -> void:
	_bed(edits,40,878,432,996)
	_bed(edits,550,852,432,996)
	_seed(edits,254,877,186)
	_seed(edits,763,851,186)
	for row: Array in [[80,877,177],[128,877,190],[412,877,173],[590,851,190],[925,851,177]]:
		_seed(edits,int(row[0]),int(row[1]),int(row[2]))
	# A rock gap separates the finite root reserves for visual comparison.
	_r(edits,472,970,78,30,100)

static func _temperate(edits: Array) -> void:
	var families := [167,188,167,169,167]
	var relief := [12,30,53,22,0]
	for index: int in range(5):
		var x := 28+index*194
		var ground := 840-int(relief[index])
		_bed(edits,x,ground,194,996)
		_tree_hummock(edits,x+86+(index%2)*15,ground,int(families[index]),36)
		_understory(edits,x,ground,194,index)

static func _tropical(edits: Array) -> void:
	var families := [187,168,171,187,168,187,171,168]
	var relief := [26,10,45,67,50,17,0,32]
	for index: int in range(8):
		var x := 28+index*249
		var ground := 860-int(relief[index])
		_bed(edits,x,ground,249,996)
		_tree_hummock(edits,x+109+(index%3)*8,ground,int(families[index]),44)
		_understory(edits,x,ground,249,index+2)
		_seed(edits,x+211,ground-1,191)
		if index%2 == 0:
			# Finite old timber is real climbing substrate, not finished flora.
			_r(edits,x+30,ground-76,3,76,88)
			_seed(edits,x+29,ground-1,176)
