extends RefCounted

# Independent, finite, seed-authored expedition starts. The original 23
# botanical recipes remain byte-identical. The native World owns all growth.
const Setup = preload("res://scripts/workbench_setup.gd")
const SCENES := [
	{"id":"megaflora006-wetland-succession","label":"Living landscapes · Wetland succession · 512×512","help":"Three shallow pools with different depths, finite soil fingers and shoreline seeds. Reeds, lilies and floating ferns compete for exposed space. Remove a divider or add Water to examine the native response; no submerged-growth or recovery outcome is promised.","selected_material":174,"brush":0,"width":512,"height":512},
	{"id":"megaflora006-alpine-conifers","label":"Living landscapes · Alpine conifer terraces · 1024×1024","help":"A terraced mountain slope with blue conifers, grass, moss and bracken rooted in finite soil above basalt. Compare exposed ridge and deep valley reserves. Excavate a terrace or prune a crown after maturity.","selected_material":169,"brush":0,"width":1024,"height":1024},
	{"id":"megaflora006-fungal-underworld","label":"Living landscapes · Fungal underworld · 2048×1024","help":"Eight cave chambers contain finite timber, ash and soil resources. Myco networks, tower fungi, puffballs and shelf fungi develop from one-cell seeds. Open a partition or remove a timber support to inspect native competition and severance.","selected_material":180,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora006-mangrove-delta","label":"Living landscapes · Mangrove delta · 4096×1024","help":"Twelve finite tidal basins contain islands, mangroves, kelp and lily shorelines. Compare shallow and deeper basins; manually open a partition to permit ordinary Water redistribution. There is no automatic tide, refill or altered liquid law.","selected_material":171,"brush":0,"width":4096,"height":1024},
	{"id":"megaflora006-redwood-valley","label":"Living landscapes · Giant redwood valley · 8192×1024","help":"A continuous valley of sixteen deep finite-soil catchments with giant redwood seeds, scattered banyans and fern understory. Long growth horizons are expected. Mature-world cost and post-pruning recovery must be measured rather than inferred from this recipe.","selected_material":186,"brush":0,"width":8192,"height":1024},
	{"id":"megaflora006-riparian-woodland","label":"Living landscapes · Ancient riparian woodland · 2048×1024","help":"Mixed oak, willow, banyan and mangrove woodland surrounds a finite river channel. Different soil depths and shoreline reeds form distinct root catchments. Open a bank or prune a branch with ordinary PAINT; the river is not a replenishing emitter.","selected_material":167,"brush":0,"width":2048,"height":1024},
	{"id":"megaflora006-redwood-ravine","label":"Living landscapes · Redwood ravine · 4096×1024","help":"Six deep woodland terraces flank a steep-sided flooded ravine. Monumental redwoods, conifers and fern colonies establish from finite seeds. The gorge has an ordinary conserved pool and distinct soil depths; long growth windows reveal the vertical structure.","selected_material":186,"brush":0,"width":4096,"height":1024},
	{"id":"megaflora006-epiphyte-canyon","label":"Living landscapes · Epiphyte canyon · 2048×1024","help":"Rock buttresses carry old timber ledges with finite humus pockets for hanging epiphytes. Rooted trees and ferns colonise the floor while vines ascend the supports. Cut a lintel or excavate a soil pocket to observe attachment loss and paid repair without free tissue regeneration.","selected_material":193,"brush":0,"width":2048,"height":1024},
]

static func descriptions() -> Array:
	return SCENES.duplicate(true)

static func has_scene(id: String) -> bool:
	for row: Dictionary in SCENES:
		if row.id == id: return true
	return false

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	var description: Dictionary = {}
	for row: Dictionary in SCENES:
		if row.id == id:
			description = row
			break
	if description.is_empty(): return {}
	var w := int(description.width)
	var h := int(description.height)
	var data := Setup.fresh(policy, Vector2i(w, h))
	data.material = 2
	data.brush = 2
	var terrain: Array = data.edits
	var seeds: Array = []
	_rect(terrain, 8, 8, w-16, 3, 100)
	_rect(terrain, 8, 11, 3, h-22, 100)
	_rect(terrain, w-11, 11, 3, h-22, 100)
	_rect(terrain, 8, h-11, w-16, 3, 100)
	match id:
		"megaflora006-wetland-succession": _wetland(terrain, seeds)
		"megaflora006-alpine-conifers": _alpine(terrain, seeds)
		"megaflora006-fungal-underworld": _fungal(terrain, seeds)
		"megaflora006-mangrove-delta": _delta(terrain, seeds)
		"megaflora006-redwood-valley": _valley(terrain, seeds)
		"megaflora006-riparian-woodland": _riparian(terrain, seeds)
		"megaflora006-redwood-ravine": _ravine(terrain, seeds)
		"megaflora006-epiphyte-canyon": _epiphyte_canyon(terrain, seeds)
	# Finish all substrate before placing living cells, so later landscape
	# painting cannot silently overwrite a seed.
	terrain.append_array(seeds)
	return data

static func _rect(out: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	if w > 0 and h > 0: out.append([x,y,w,h,material])

static func _seed(out: Array, x: int, y: int, material: int) -> void:
	_rect(out,x,y,1,1,material)

static func _wetland(t: Array, s: Array) -> void:
	_rect(t,24,484,464,5,100)
	for i: int in range(3):
		var x := 24+i*156
		var top := 365-i*25
		var floor_y := 450+i*10
		_rect(t,x,floor_y,144,484-floor_y,56)
		_rect(t,x,top-12,4,floor_y-top+12,100)
		_rect(t,x+140,top-12,4,floor_y-top+12,100)
		_rect(t,x+4,top,136,floor_y-top,3)
		for j: int in range(5):
			var px := x+14+j*23
			_rect(t,px,top-4,5,floor_y-top+4,56)
			_seed(s,px+2,top-5,174 if j%2 == 0 else 177)
		_seed(s,x+27,top-1,192)
		_seed(s,x+94,top-1,179)
		_rect(t,x+26,top-1,1,1,139)

static func _alpine(t: Array, s: Array) -> void:
	_rect(t,24,990,976,6,100)
	var rises := [0,72,160,234,288,248,178,96]
	for i: int in range(8):
		var x := 24+i*122
		var y := 875-int(rises[i])
		var depth := 36+(i%3)*27
		_rect(t,x,y+depth,122,990-y-depth,100)
		_rect(t,x,y,122,depth,56)
		_seed(s,x+61,y-1,169)
		_seed(s,x+16,y-1,173 if i%2 == 0 else 177)
		_seed(s,x+106,y-1,190)
		if i%3 == 0: _rect(t,x+60,y-1,1,1,139)

static func _fungal(t: Array, s: Array) -> void:
	_rect(t,24,990,2000,5,100)
	for i: int in range(8):
		var x := 32+i*248
		var y := 850-(i%4)*52
		_rect(t,x,y,232,990-y,56)
		_rect(t,x+18,y-2,82,2,90)
		_rect(t,x+120,y-3,78,3,7)
		_seed(s,x+56,y-3,180)
		_seed(s,x+155,y-4,181 if i%2 == 0 else 195)
		_seed(s,x+108,y-1,195)
		var roof := 350+(i%3)*65
		_rect(t,x,roof,8,y-roof,100)
		_rect(t,x,roof,194,8,100)
		_rect(t,x+44,roof+8,108,4,7)
		_seed(s,x+85,roof+12,194)
		_rect(t,x+84,roof+12,1,1,139)
		_rect(t,x+199,y-45,18,45,134)
		_seed(s,x+208,y-46,180)

static func _delta(t: Array, s: Array) -> void:
	_rect(t,24,990,4048,5,100)
	for i: int in range(12):
		var x := 40+i*336
		var top := 755+(i%4)*35
		var bottom := 927+(i%2)*21
		_rect(t,x,bottom,332,990-bottom,56)
		_rect(t,x,top-24,4,bottom-top+24,100)
		_rect(t,x+328,top-24,4,bottom-top+24,100)
		_rect(t,x+4,top,324,bottom-top,3)
		_rect(t,x+40,top-14,70,bottom-top+14,56)
		_rect(t,x+230,top-6,54,bottom-top+6,56)
		_seed(s,x+75,top-15,171)
		_seed(s,x+257,top-7,171 if i%3 != 0 else 188)
		_seed(s,x+46,top-15,174)
		_seed(s,x+238,top-7,174)
		_seed(s,x+139,top-1,192)
		_seed(s,x+174,top-1,179)
		_seed(s,x+294,top-1,178)
		_rect(t,x+138,top-1,1,1,139)
		_rect(t,x+293,top,1,1,56)

static func _valley(t: Array, s: Array) -> void:
	_rect(t,24,994,8144,5,100)
	var relief := [0,18,35,49,63,74,78,90,86,68,59,42,27,19,9,0]
	for i: int in range(16):
		var x := 32+i*508
		var y := 940-int(relief[i])
		_rect(t,x,y,508,994-y,56)
		_rect(t,x+144,y-20,164,20,56)
		_seed(s,x+220+(i%3)*12,y-21,186)
		_seed(s,x+22,y-1,190)
		_seed(s,x+475,y-1,177)
		if i%3 == 0:
			_seed(s,x+397,y-1,187)
		elif i%3 == 1:
			_seed(s,x+397,y-1,169)
		else:
			_seed(s,x+397,y-1,173)
		_rect(t,x+219+(i%3)*12,y-21,1,1,139)

# Broad shared banks rather than isolated seed tanks: finite resource and
# canopy competition emerge from native support/relay/transport rules.
static func _riparian(t: Array, s: Array) -> void:
	_rect(t,24,994,2000,5,100)
	var trees := [167,188,187,171,188,167]
	var grades := [840,858,885,885,858,840]
	for i: int in range(6):
		var x := 32+i*240 if i < 3 else 1296+(i-3)*240
		var y := int(grades[i])
		_rect(t,x,y,240,994-y,56)
		_seed(s,x+110,y-1,int(trees[i]))
		_seed(s,x+20,y-1,190)
		_seed(s,x+210,y-1,177)
		_rect(t,x+109,y-1,1,1,139)
	# Basalt boundaries and a real finite channel; no authored moving water.
	_rect(t,752,852,8,142,100)
	_rect(t,1288,852,8,142,100)
	_rect(t,760,970,528,24,100)
	_rect(t,760,888,528,82,3)
	for i: int in range(7):
		var x := 778+i*72
		_rect(t,x,884+(i%2)*5,10,86-(i%2)*5,56)
		_seed(s,x+4,883+(i%2)*5,174 if i%2 == 0 else 171)
		_seed(s,x+30,887,192 if i%2 == 0 else 179)
		_rect(t,x+29,887,1,1,139)

static func _ravine(t: Array, s: Array) -> void:
	_rect(t,24,994,4048,5,100)
	var grades := [875,845,825,0,0,825,845,875]
	for i: int in range(8):
		if i == 3 or i == 4: continue
		var x := 32+i*504
		var y := int(grades[i])
		var soil_depth := 90+(i%3)*12
		_rect(t,x,y+soil_depth,504,994-y-soil_depth,100)
		_rect(t,x,y,504,soil_depth,56)
		_seed(s,x+200,y-1,186)
		_seed(s,x+380,y-1,169 if i%2 == 0 else 187)
		_seed(s,x+28,y-1,190)
		_seed(s,x+468,y-1,177)
		_rect(t,x+199,y-1,1,1,139)
	# Contiguous central water basin. Terraced shelves create exposed wet
	# margins and retain all authored Water inside the ordinary World.
	_rect(t,1544,835,10,159,100)
	_rect(t,2542,835,10,159,100)
	_rect(t,1554,974,988,20,100)
	_rect(t,1554,906,988,68,3)
	for i: int in range(7):
		var x := 1580+i*137
		var top := 903+(i%3)*4
		_rect(t,x,top,18,974-top,56)
		_seed(s,x+8,top-1,178 if i%2 == 0 else 174)
		_seed(s,x+48,905,179)
		_rect(t,x+47,905,1,1,139)

static func _epiphyte_canyon(t: Array, s: Array) -> void:
	_rect(t,24,994,2000,5,100)
	_rect(t,24,890,2000,104,56)
	for i: int in range(6):
		var x := 36+i*330
		var roof := 290+(i%3)*65
		_rect(t,x,roof,14,890-roof,100)
		_rect(t,x+14,roof,272,12,7)
		_rect(t,x+286,roof,14,890-roof,100)
		for offset: int in [60,134,216]:
			_rect(t,x+offset-12,roof+8,25,4,56)
			_seed(s,x+offset,roof+12,193)
			_rect(t,x+offset-1,roof+12,1,1,139)
			_rect(t,x+offset+1,roof+12,1,1,139)
		_seed(s,x+108,889,187 if i%2 == 0 else 188)
		_seed(s,x+212,889,190)
		_seed(s,x+14,889,176)
		_seed(s,x+285,889,176)
		_seed(s,x+40,889,177)
