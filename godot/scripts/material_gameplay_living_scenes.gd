extends RefCounted

# MATERIAL-INTERACTION-AND-GAMEPLAY-LABORATORY-001.
# Ordinary Workbench starts: terrain and finite resources plus one-cell native
# biological seeds. No mature plant is drawn and no growth is scripted here.
const Setup = preload("res://scripts/workbench_setup.gd")
const WIDTH := 1024
const HEIGHT := 512
const GEOMETRY_SEED := 2026121303
const SCENES := [
	{"id":"mig001_living_ruin","label":"Material gameplay · The Living Ruin · 1024×512",
		"help":"A broken conservatory and canal crossing share finite soil with native trees, vines, moss and wetland plants. All organisms start as one-cell seeds. Observe at 256, 1024 and 4096 native ticks; a short preview is not a mature forest. Prune the conservatory oak, then inspect its dependent canopy and surviving roots. Masonry stays native terrain; this scene does not promise physical tree felling.",
		"selected_material":167,"brush":0,"width":WIDTH,"height":HEIGHT},
	{"id":"mig001_fungal_hollow","label":"Material gameplay · The Fungal Hollow · 1024×512",
		"help":"An abandoned timber mine winds through a layered cavern. Myco Network, Tower Fungus, Shelf Fungus and Puffball Colony spend finite soil and deadwood; legacy Mycelium occupies a separate rotten shelf. Allow thousands of native ticks. Ignite the upper catwalk to disturb the habitat. Water is a contact cue, not a fungal moisture or oxygen simulation; consumed timber and depleted cut Wood are different resources.",
		"selected_material":180,"brush":0,"width":WIDTH,"height":HEIGHT},
]

static func descriptions() -> Array:
	return SCENES.duplicate(true)

static func has_scene(id: String) -> bool:
	for row: Dictionary in SCENES:
		if row.id == id: return true
	return false

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if not has_scene(id): return {}
	var data := Setup.fresh(policy,Vector2i(WIDTH,HEIGHT))
	data.brush = 2
	if id == "mig001_living_ruin": _living_ruin(data.edits)
	else: _fungal_hollow(data.edits)
	return data

static func metadata(id: String) -> Dictionary:
	if not has_scene(id): return {}
	var common := {"recipe_version":3,"seed":GEOMETRY_SEED,
		"seed_scope":"Deterministic authored geometry; native construction seed is recorded separately by the host.",
		"width":WIDTH,"height":HEIGHT,"capture_ticks":[0,256,1024,4096,4352,5120,8192],
		"configuration":{"water_solver":"WaveFlow","native_workers":1,
			"material_behaviour_primitives":"default off","pf_gas":false,
			"growth":"native descriptor seeds; finite resource; no replenisher"},
		"evidence_status":"Authored recipe; observations require executed native/application receipts."}
	if id == "mig001_living_ruin":
		common.title = "The Living Ruin"
		common.question = "Can paid cellular growth turn a navigable architectural ruin into a distinct living environment, and what survives a deliberate canopy-support cut?"
		common.material_ids = [0,3,7,42,43,46,49,56,71,81,90,100,103,150,153,167,173,174,175,176,177,179,188,190,192,193]
		common.watch_regions = [{"name":"Conservatory oak","rect":[60,100,250,285]},
			{"name":"Canal wetland","rect":[320,350,340,125]},
			{"name":"Crowded willow bank","rect":[660,310,190,130]},
			{"name":"Overgrown tower","rect":[815,230,160,180]}]
		common.limits = ["Every organism starts as a seed; no instant mature landscape.",
			"Pruned woody tissue converts locally to depleted Wood/Dust; it is not a falling rigid tree.",
			"Water Lily and Floating Fern grow in place and do not drift with the current.",
			"Mossy Cobblestone is a structural material; Carpet Moss is the actual living cover."]
	else:
		common.title = "The Fungal Hollow"
		common.question = "How do finite deadwood and soil support different fungal forms inside an explorable mine, and how does a local catwalk fire disturb those forms?"
		common.material_ids = [0,3,7,43,49,53,56,81,90,100,101,103,134,139,150,151,155,156,166,173,177,180,181,185,193,194,195]
		common.watch_regions = [{"name":"Deadwood brackets","rect":[180,285,100,155]},
			{"name":"Mine catwalk","rect":[75,235,280,95]},
			{"name":"Fruiting floor","rect":[330,130,325,335]},
			{"name":"Puffball basin","rect":[740,250,240,230]}]
		common.limits = ["No humidity, oxygen, photosynthesis or ecological succession model is claimed.",
			"Shelf Fungus consumes Wood/Charred Timber/Driftwood, not living trunks or Oak Timber.",
			"Legacy Mycelium spores and Megaflora fruiting have different state and food rules.",
			"A fire dose is an authored intervention, not a spontaneous ignition claim."]
	return common

static func interventions(id: String) -> Array:
	if id == "mig001_living_ruin":
		return [{"id":"prune_oak","title":"Prune the conservatory oak","at_tick":4096,
			"edits":[[149,320,43,6,0]],
			"expected_source_behavior":"Erase removes the actual intersected tissue. Dependent unsupported Megaflora tissue retires through native parent links; surviving funded roots may repair. This is not a promise of a rigid tree falling or complete regrowth."}]
	if id == "mig001_fungal_hollow":
		return [{"id":"ignite_catwalk","title":"Ignite the timber catwalk","at_tick":4096,
			"edits":[[264,288,8,5,6]],
			"expected_source_behavior":"A finite Fire dose contacts the ordinary Wood catwalk. Native combustion and local fungal hazard response govern all subsequent changes. Fire spread, extinction and surviving growth must be observed, not inferred from this recipe."}]
	return []

static func _r(edits: Array, x: int, y: int, width: int, height: int, material: int) -> void:
	if width > 0 and height > 0: edits.append([x,y,width,height,material])

static func _seed(edits: Array, x: int, y: int, species: int) -> void:
	_r(edits,x,y,1,1,species)

static func _line(edits: Array, from: Vector2i, to: Vector2i, thickness: int, material: int) -> void:
	var steps := maxi(absi(to.x-from.x),absi(to.y-from.y))
	for step: int in range(steps+1):
		var fraction := float(step)/float(maxi(steps,1))
		var x := roundi(lerpf(from.x,to.x,fraction))
		var y := roundi(lerpf(from.y,to.y,fraction))
		_r(edits,x,y,thickness,thickness,material)

static func _ellipse(edits: Array, cx: int, cy: int, rx: int, ry: int, material: int) -> void:
	for dy: int in range(-ry,ry+1):
		var width := floori(float(rx)*sqrt(maxf(0.0,1.0-float(dy*dy)/float(ry*ry))))
		_r(edits,cx-width,cy+dy,width*2+1,1,material)

static func _ruin_surface(x: int) -> int:
	if x < 300: return 361+roundi(6.0*sin(float(x+GEOMETRY_SEED%31)/43.0))
	if x < 356: return roundi(lerpf(364.0,454.0,float(x-300)/56.0))
	if x < 615: return 455+roundi(6.0*sin(float(x)/41.0))
	if x < 700: return roundi(lerpf(454.0,379.0,float(x-615)/85.0))
	return 377+roundi(6.0*sin(float(x)/57.0))

static func _living_ruin(edits: Array) -> void:
	# A continuous eroded valley with real topsoil, mineral strata and a finite
	# canal pool. Column rectangles keep the terrain irregular and editable.
	for x: int in range(0,WIDTH,2):
		var y := _ruin_surface(x)
		_r(edits,x,y,2,HEIGHT-y,100)
		_r(edits,x,y,2,mini(48,HEIGHT-y),56)
		_r(edits,x,y+43,2,4,103)
		if y > 410 and x > 310 and x < 674: _r(edits,x,410,2,y-410,3)
	_r(edits,0,504,WIDTH,8,100)
	# Natural stone ribs remain visibly separate from resource-bearing soil.
	for x: int in [16,288,684,976]:
		_ellipse(edits,x+12,_ruin_surface(x)+27,17,24,49)
	# Roofless conservatory: arch windows, broken pitched rafters, a tree well.
	_r(edits,73,252,9,108,42)
	_r(edits,275,252,10,109,43)
	_r(edits,82,351,193,7,42)
	_r(edits,84,305,34,4,46)
	_r(edits,238,305,37,4,46)
	_line(edits,Vector2i(75,247),Vector2i(165,214),4,49)
	_line(edits,Vector2i(211,228),Vector2i(281,250),4,49)
	_line(edits,Vector2i(83,251),Vector2i(164,221),3,7)
	_line(edits,Vector2i(212,235),Vector2i(273,254),3,7)
	for x: int in [91,117,238,258]:
		_r(edits,x,270,3,77,46)
		_line(edits,Vector2i(x,270),Vector2i(x+12,258),2,46)
		_line(edits,Vector2i(x+12,258),Vector2i(x+24,270),2,46)
	# A few surviving glass fragments; the open windows are genuine gaps.
	_r(edits,95,276,8,17,71)
	_r(edits,262,287,8,10,71)
	_r(edits,155,348,30,17,0)
	_r(edits,155,365,30,37,56)
	_seed(edits,170,364,167)
	_seed(edits,82,350,176)
	_seed(edits,274,350,150)
	_r(edits,130,252,35,4,7)
	_r(edits,140,256,3,3,56)
	_seed(edits,143,256,193)
	# Small stairs and a three-span masonry crossing establish a readable route.
	for step: int in range(6):
		_r(edits,284+step*6,358+step*2,6,6,43)
	_r(edits,320,369,135,5,42)
	_r(edits,466,369,129,5,42)
	_r(edits,606,369,87,5,42)
	for pier: int in [320,451,591,683]: _r(edits,pier,374,8,84,43)
	for span: Array in [[328,451],[459,591],[599,683]]:
		var left := int(span[0])
		var right := int(span[1])
		var centre := (left+right)/2
		var radius := maxf(float(right-left)/2.0,1.0)
		for x: int in range(left,right,2):
			var d := float(x-centre)/radius
			var arch_y := 378+roundi(22.0*d*d)
			_r(edits,x,arch_y,2,4,43)
	# A rotted missing span and a finite timber walkway on the right bank.
	_line(edits,Vector2i(454,374),Vector2i(463,387),2,90)
	_r(edits,680,371,80,3,81)
	for x: int in [686,720,750]: _r(edits,x,374,3,14,81)
	# Shallow hummocks deliberately touch Water; surface flora does not float.
	for x: int in [347,377,597,629]:
		_r(edits,x,410,3,45,56)
		_seed(edits,x+1,409,174)
	_seed(edits,422,409,192)
	_seed(edits,552,409,179)
	# The tower is an asymmetric shell, not a closed botanical specimen box.
	_r(edits,835,274,9,105,43)
	_r(edits,922,260,9,117,42)
	_r(edits,844,332,78,5,46)
	_r(edits,852,372,71,6,42)
	_r(edits,883,274,39,5,46)
	_line(edits,Vector2i(836,271),Vector2i(875,246),4,49)
	_line(edits,Vector2i(902,252),Vector2i(929,262),4,49)
	_r(edits,838,307,4,22,0)
	_r(edits,923,286,4,17,0)
	_seed(edits,834,376,176)
	_seed(edits,921,371,153)
	_r(edits,886,337,3,3,56)
	_seed(edits,889,337,193)
	# Every seed uses native descriptor state; food is finite authored soil.
	# The first observed recipe put this seed below the surviving walkway;
	# moving it clear still leaves competition with neighbouring ground cover.
	# The retained native observation is a small crowded willow, not a tall crown.
	_seed(edits,786,_ruin_surface(786)-1,188)
	for x: int in [30,55,213,243,704,791,972,1003]:
		_seed(edits,x,_ruin_surface(x)-1,173)
	for x: int in [43,234,710,811,962]: _seed(edits,x,_ruin_surface(x)-1,190)
	for x: int in [16,284,698,798,948]: _seed(edits,x,_ruin_surface(x)-1,177)
	_seed(edits,944,_ruin_surface(944)-1,175)
	# Visible soil pockets on old masonry fund actual moss, not painted foliage.
	_r(edits,481,365,18,4,56)
	_seed(edits,489,364,177)
	_r(edits,639,365,16,4,56)
	_seed(edits,648,364,173)

static func _cave_floor(x: int) -> int:
	return 458+roundi(10.0*sin(float(x+GEOMETRY_SEED%43)/77.0))

static func _fungal_hollow(edits: Array) -> void:
	# A continuous cave with an open left approach and irregular roof/floor.
	for x: int in range(0,WIDTH,2):
		var roof := 61+roundi(12.0*sin(float(x)/53.0)+6.0*sin(float(x)/17.0))
		var floor_y := _cave_floor(x)
		_r(edits,x,0,2,roof,100)
		_r(edits,x,roof-8,2,8,49)
		_r(edits,x,floor_y,2,HEIGHT-floor_y,100)
		_r(edits,x,floor_y-25,2,25,56)
		_r(edits,x,floor_y+9,2,4,103)
	for row: Array in [[112,58,22,31],[374,65,31,40],[622,55,38,45],[914,52,27,38]]:
		_ellipse(edits,int(row[0]),int(row[1]),int(row[2]),int(row[3]),100)
	# Curving mineral ribs and a central stone island create several routes.
	_line(edits,Vector2i(522,68),Vector2i(495,153),9,49)
	_line(edits,Vector2i(495,153),Vector2i(514,202),7,100)
	_ellipse(edits,535,448,67,25,100)
	_r(edits,496,422,72,12,56)
	_seed(edits,532,421,181)
	# Timber extraction galleries, sagging braces and an abandoned ore trolley
	# silhouette are authored matter. No fake machine behavior is attached.
	_r(edits,79,282,268,6,7)
	for x: int in [98,187,333]:
		_r(edits,x,288,5,_cave_floor(x)-313,7)
		_line(edits,Vector2i(x,310),Vector2i(x+23,288),3,7)
	for x: int in range(84,341,17): _r(edits,x,278,3,4,81)
	_r(edits,80,274,91,2,53)
	_r(edits,201,306,9,119,7)
	_seed(edits,200,328,194)
	_seed(edits,210,384,194)
	_r(edits,111,261,41,13,43)
	_r(edits,108,259,47,3,49)
	_r(edits,117,274,7,4,101)
	_r(edits,141,274,7,4,101)
	# Sparse deadwood on the floor provides a meaningful destructible resource.
	for row: Array in [[57,58],[251,68],[360,58],[773,53],[875,63]]:
		var x := int(row[0])
		var w := int(row[1])
		var y := _cave_floor(x)-29
		_r(edits,x,y,w,4,90)
		_seed(edits,x+12,y-1,180)
		if x > 700: _seed(edits,x+w-12,y-1,195)
	# Upper ledges connect to the cave wall and retain finite humus/deadwood.
	_line(edits,Vector2i(347,282),Vector2i(416,244),4,7)
	_r(edits,403,241,80,5,7)
	_r(edits,410,238,60,3,56)
	_seed(edits,422,237,185)
	_seed(edits,458,237,177)
	_r(edits,691,122,192,7,7)
	_line(edits,Vector2i(692,128),Vector2i(671,75),4,7)
	_line(edits,Vector2i(879,127),Vector2i(902,68),4,7)
	_r(edits,714,129,3,4,56)
	_seed(edits,717,129,193)
	_r(edits,823,129,3,4,56)
	_seed(edits,826,129,193)
	# A shallow flooded sump is adjacent to the fungal floor, not a wetness
	# simulator. Water quantity is finite and ordinary native flow governs it.
	_r(edits,633,423,121,31,0)
	_r(edits,633,451,121,5,100)
	_r(edits,632,418,4,38,100)
	_r(edits,751,418,4,38,100)
	_r(edits,636,430,115,21,3)
	_r(edits,640,430,3,21,56)
	_seed(edits,641,429,151)
	# Legacy Mycelium and a travelling spore use their own finite mechanism.
	_r(edits,32,354,121,5,7)
	_r(edits,31,359,4,66,100)
	_seed(edits,54,353,155)
	_seed(edits,125,353,155)
	_seed(edits,105,344,156)
	_seed(edits,35,353,150)
	# Native fungal networks, large caps and lanterns occupy distinct spaces.
	_seed(edits,390,_cave_floor(390)-26,181)
	_seed(edits,830,_cave_floor(830)-26,195)
	_seed(edits,956,_cave_floor(956)-26,185)
	_seed(edits,612,_cave_floor(612)-26,180)
	_seed(edits,24,_cave_floor(24)-26,173)
	_seed(edits,987,_cave_floor(987)-26,177)
	# The resource ribbon is a finite existing Nutrient Vein, not an emitter.
	_r(edits,603,_cave_floor(612)-25,18,2,166)
	_r(edits,611,_cave_floor(612)-27,1,1,139)
	# Ash below a small firebrick niche gives a weaker real substrate control.
	_r(edits,905,347,76,5,100)
	_r(edits,910,344,66,3,134)
	_seed(edits,937,343,180)
	_seed(edits,963,343,155)
