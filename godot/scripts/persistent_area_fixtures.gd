extends RefCounted

# GEN-006's first profile deliberately uses three ordinary authored starts.
# These recipes initialize an area once. Re-entry must use its native CYPS
# continuation, including Empty edits and simulation-only changes.
const Setup = preload("res://scripts/workbench_setup.gd")
const EXTENT := Vector2i(512,512)
const IDS := ["a","b","c"]
const EXTRA_IDS := ["d","e","f","g"]
const AREAS := [
	{"id":"a","letter":"A","label":"Industrial fire",
		"help":"Watch the timber and Oil burn. Erase part of the timber or paint a firebreak, visit another area, then return to its retained fire and smoke.",
		"landmark":[248,236],"empty_edit":[120,384],"paint_edit":[248,472]},
	{"id":"b","letter":"B","label":"Waterworks",
		"help":"Water and Sand settle in the terraces. Erase the marked wooden gate at the lower reservoir, then return after spending game time elsewhere.",
		"landmark":[270,432],"empty_edit":[270,432],"paint_edit":[448,472]},
	{"id":"c","letter":"C","label":"Foundry gallery",
		"help":"The twin arches and glass tower identify this area. Sand falls through the central chute. Leave a material mark or remove a piece of the gallery and revisit it.",
		"landmark":[252,312],"empty_edit":[58,390],"paint_edit":[400,472]},
]

const EXTRA_AREAS := [
	{"id":"d","letter":"D","label":"Mountain quarry",
		"help":"Excavate the layered quarry benches; remove the timber support or release the sand hopper. Revisit the same excavated rock.",
		"landmark":[260,326],"empty_edit":[260,326],"paint_edit":[448,472]},
	{"id":"e","letter":"E","label":"Forest valley",
		"help":"The sheltered valley has seed beds, native plants, a creek and a timber bridge. Cut or repair the bridge, or irrigate a seed bed with Water, then revisit your changes.",
		"landmark":[240,340],"empty_edit":[240,340],"paint_edit":[400,472]},
	{"id":"f","letter":"F","label":"Coastal settlement",
		"help":"A sea basin, breakwater, houses and a dock. Cut the wooden flood barrier and revisit the resulting water distribution.",
		"landmark":[248,388],"empty_edit":[248,388],"paint_edit":[440,472]},
	{"id":"g","letter":"G","label":"Chemical laboratory",
		"help":"Three glass-lined bays contain Acid, Salt/Water and Ice/Lava. Erase the wooden shelf beneath the Salt or the glass shelf beneath the Ice, then observe the actual native reactions.",
		"landmark":[248,350],"empty_edit":[248,350],"paint_edit":[480,450]},
]


static func areas_for(ids: Array = IDS) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in ids:
		var area := description(id)
		if not area.is_empty(): result.append(area)
	return result


static func description(area_id: String) -> Dictionary:
	for area: Dictionary in AREAS + EXTRA_AREAS:
		if area.id == area_id: return area.duplicate(true)
	return {}


static func create(area_id: String, policy: PackedInt32Array) -> Dictionary:
	if not area_id in IDS and not area_id in EXTRA_IDS: return {}
	var authored := Setup.fresh(policy,EXTENT)
	authored.brush = 6
	var edits: Array = authored.edits
	# A finite hard frame keeps each authored area visually and mechanically
	# bounded. It is native material, not a renderer-only outline.
	_box(edits,8,32,16,500,Setup.WALL)
	_box(edits,496,32,504,500,Setup.WALL)
	_box(edits,8,488,504,500,Setup.WALL)
	match area_id:
		"a":
			_industrial(edits)
			authored.material = Setup.WOOD
		"b":
			_waterworks(edits)
			authored.material = Setup.WATER
		"c":
			_gallery(edits)
			authored.material = Setup.SAND
		"d":
			_quarry(edits)
			authored.material = Setup.STONE
		"e":
			_forest(edits)
			authored.material = Setup.SEED
		"f":
			_coast(edits)
			authored.material = Setup.WATER
		"g":
			_laboratory(edits)
			authored.material = Setup.ACID
	return authored


static func _industrial(edits: Array) -> void:
	# Two metal process bays, joined by an elevated walkway. Existing native
	# Wood/Oil/Coal combustion and Fire->Smoke lifecycle supply progression.
	_box(edits,36,232,44,488,Setup.METAL)
	_box(edits,232,232,240,488,Setup.METAL)
	_box(edits,280,304,288,488,Setup.METAL)
	_box(edits,464,304,472,488,Setup.METAL)
	_box(edits,36,232,472,240,Setup.METAL)
	_box(edits,36,472,240,488,Setup.METAL)
	_box(edits,280,472,472,488,Setup.METAL)
	_box(edits,60,352,216,432,Setup.WOOD)
	for x: int in range(64,216,32):
		_box(edits,x,432,x+12,472,Setup.WOOD)
	_box(edits,64,336,216,352,Setup.FIRE)
	_box(edits,288,404,464,472,Setup.OIL)
	_box(edits,304,388,448,404,Setup.FIRE)
	_box(edits,70,274,134,300,Setup.COAL)
	_box(edits,60,300,144,308,Setup.METAL)
	_box(edits,76,264,124,274,Setup.FIRE)
	# Chimneys and inspection windows make A distinct before any dynamics.
	for x: int in [88,184,328,424]:
		_box(edits,x,112,x+8,232,Setup.METAL)
		_box(edits,x+8,136,x+24,184,Setup.GLASS)
		_box(edits,x+24,112,x+32,232,Setup.METAL)


static func _waterworks(edits: Array) -> void:
	# The upper finite reservoir spills over a ledge; the lower wooden gate
	# admits a clear, repeatable destructive edit without a host-owned valve.
	_box(edits,20,96,136,240,Setup.WATER)
	_box(edits,16,240,168,248,Setup.WALL)
	_box(edits,136,192,144,240,Setup.WALL)
	_box(edits,188,304,328,312,Setup.WALL)
	_box(edits,312,272,320,304,Setup.WALL)
	_box(edits,352,360,480,368,Setup.WALL)
	_box(edits,20,400,264,488,Setup.WATER)
	_box(edits,264,376,276,408,Setup.WALL)
	_box(edits,264,456,276,488,Setup.WALL)
	_box(edits,264,408,276,456,Setup.WOOD)
	# Metal trim marks the gate without blocking the erasable wooden cells.
	_box(edits,254,402,286,408,Setup.METAL)
	_box(edits,254,456,286,462,Setup.METAL)
	for step: int in range(7):
		_box(edits,304+step*20,480-step*12,324+step*20,488,Setup.SAND)
	_box(edits,192,128,252,204,Setup.SAND)
	_box(edits,376,224,424,276,Setup.SAND)
	# Distinct blue glass measuring staff beside the lower basin.
	_box(edits,464,392,472,472,Setup.GLASS)
	for y: int in range(392,472,16):
		_box(edits,460,y,480,y+3,Setup.METAL)


static func _gallery(edits: Array) -> void:
	# Two stepped arches, central glass tower and a real falling Sand chute.
	for left: int in [48,296]:
		_box(edits,left,368,left+20,488,Setup.WOOD)
		_box(edits,left+136,368,left+156,488,Setup.WOOD)
		for step: int in range(5):
			_box(edits,left+step*12,356-step*12,left+step*12+24,380-step*12,Setup.METAL)
			_box(edits,left+132-step*12,356-step*12,left+156-step*12,380-step*12,Setup.METAL)
		_box(edits,left+48,296,left+108,308,Setup.METAL)
		_box(edits,left+40,420,left+116,428,Setup.WOOD)
	_box(edits,232,288,240,488,Setup.METAL)
	_box(edits,272,288,280,488,Setup.METAL)
	_box(edits,240,288,272,324,Setup.GLASS)
	_box(edits,240,344,272,380,Setup.GLASS)
	_box(edits,224,280,288,288,Setup.METAL)
	_box(edits,224,400,288,408,Setup.METAL)
	_box(edits,228,68,284,132,Setup.SAND)
	_box(edits,216,60,224,176,Setup.METAL)
	_box(edits,288,60,296,176,Setup.METAL)
	_box(edits,216,176,248,184,Setup.METAL)
	_box(edits,264,176,296,184,Setup.METAL)
	# Side pockets continue moving even after the central chute has settled.
	_box(edits,80,180,128,240,Setup.SAND)
	_box(edits,376,204,424,252,Setup.DUST)
	_box(edits,48,264,176,272,Setup.METAL)
	_box(edits,336,264,464,272,Setup.METAL)


static func _quarry(edits: Array) -> void:
	# Native stone benches and a suspended sand pocket, not cosmetic meshes.
	for i: int in range(6):
		var y := 226 + i * 40
		_box(edits,16,y,112+i*22,y+40,Setup.STONE)
		_box(edits,400-i*16,y,496,y+40,Setup.STONE)
		_box(edits,112+i*22,y,126+i*22,y+10,Setup.METAL)
	_box(edits,220,124,300,190,Setup.SAND)
	_box(edits,212,116,220,216,Setup.METAL)
	_box(edits,300,116,308,216,Setup.METAL)
	_box(edits,220,208,300,216,Setup.WOOD)
	_box(edits,248,310,272,342,Setup.WOOD)
	_box(edits,208,342,304,350,Setup.METAL)
	_box(edits,224,438,320,488,Setup.SAND)


static func _forest(edits: Array) -> void:
	# Sheltered terraces, live material seed beds and a creek.
	for i: int in range(5):
		var y := 366+i*24
		_box(edits,16,y,106+i*14,y+24,Setup.STONE)
		_box(edits,406-i*14,y,496,y+24,Setup.STONE)
		_box(edits,24,y-10,100+i*14,y,Setup.SAND)
		_box(edits,412-i*14,y-10,488,y,Setup.SAND)
		for j: int in range(4):
			_box(edits,32+j*17,y-13,35+j*17,y-10,Setup.SEED)
			_box(edits,428+j*15-i*8,y-15,433+j*15-i*8,y-10,Setup.PLANT)
	_box(edits,188,420,324,488,Setup.WATER)
	_box(edits,180,408,188,488,Setup.STONE)
	_box(edits,324,408,332,488,Setup.STONE)
	_box(edits,180,336,332,344,Setup.WOOD)
	_box(edits,180,344,192,408,Setup.WOOD)
	_box(edits,320,344,332,408,Setup.WOOD)
	_box(edits,62,310,84,346,Setup.WOOD)
	_box(edits,38,288,108,312,Setup.PLANT)
	_box(edits,420,286,442,346,Setup.WOOD)
	_box(edits,396,262,466,290,Setup.PLANT)


static func _coast(edits: Array) -> void:
	_box(edits,16,350,240,488,Setup.WATER)
	_box(edits,240,340,256,376,Setup.STONE)
	_box(edits,240,376,256,408,Setup.WOOD)
	_box(edits,240,408,256,488,Setup.STONE)
	_box(edits,16,332,192,342,Setup.WOOD)
	for x: int in [40,100,160]:
		_box(edits,x,342,x+8,488,Setup.WOOD)
	_box(edits,304,440,496,488,Setup.SAND)
	for x: int in [300,402]:
		_box(edits,x,366,x+8,440,Setup.WOOD)
		_box(edits,x+72,366,x+80,440,Setup.WOOD)
		_box(edits,x,358,x+80,366,Setup.METAL)
		_box(edits,x+28,386,x+50,410,Setup.GLASS)
	_box(edits,448,216,472,354,Setup.STONE)
	_box(edits,440,200,480,216,Setup.GLASS)


static func _laboratory(edits: Array) -> void:
	for x: int in [36,184,332]:
		_box(edits,x,280,x+8,472,Setup.GLASS)
		_box(edits,x+128,280,x+136,472,Setup.GLASS)
		_box(edits,x,472,x+136,488,Setup.WALL)
		_box(edits,x+8,272,x+128,280,Setup.METAL)
	_box(edits,44,406,164,472,Setup.ACID)
	_box(edits,192,418,312,472,Setup.WATER)
	_box(edits,208,300,288,342,Setup.SALT)
	_box(edits,192,346,312,354,Setup.WOOD)
	_box(edits,340,416,460,472,Setup.LAVA)
	_box(edits,368,300,432,344,Setup.ICE)
	_box(edits,340,360,460,368,Setup.GLASS)


static func _box(edits: Array, x0: int, y0: int, x1: int, y1: int, material: int) -> void:
	edits.append([x0,y0,x1-x0,y1-y0,material])
