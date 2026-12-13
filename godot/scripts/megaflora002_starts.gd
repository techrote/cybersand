extends RefCounted

# Only terrain, finite resources and one-cell seeds are painted here.
const Setup = preload("res://scripts/workbench_setup.gd")
const Woody = preload("res://scripts/megaflora002_woody_starts.gd")
const Colonies = preload("res://scripts/megaflora002_colony_starts.gd")
const Fungal = preload("res://scripts/megaflora002_fungal_starts.gd")
const SHARED := [
	{"id":"megaflora002-megatransect","label":"Botanical Renaissance · Botanical megatransect · 8192×1024","help":"Eight habitat regions span giant trees, temperate crowns, prehistoric understory, wetlands, fungal colonies, an alien garden and a ruined conservatory. Every organism starts as one cell, with finite soil and food. Allow several thousand native ticks; pan and zoom to inspect individual anatomy. Save start reopens the original seed habitat.","selected_material":186,"brush":0,"width":8192,"height":1024},
	{"id":"megaflora002-recovery-nursery","label":"Botanical Renaissance · Recovery nursery · 1024×512","help":"Finite soil beds compare intact woodland seeds, an ash-covered clearing and deadwood colonisation. Let organisms establish, then paint Fire or Acid, cut a branch, or erase a root pocket. Surviving attached growth may spend remaining resources on local repair. Bare severed tissue does not regenerate for free; physical tree felling is not simulated.","selected_material":167,"brush":0,"width":1024,"height":512},
]

static func descriptions() -> Array:
	return Woody.descriptions()+Colonies.descriptions()+Fungal.descriptions()+SHARED.duplicate(true)

static func has_scene(id: String) -> bool:
	for row: Dictionary in descriptions():
		if row.id == id: return true
	return false

static func create(id: String,policy: PackedInt32Array) -> Dictionary:
	if Woody.has_scene(id): return Woody.create(id,policy)
	if Colonies.has_scene(id): return Colonies.create(id,policy)
	if Fungal.has_scene(id): return Fungal.create(id,policy)
	var descriptor: Dictionary = {}
	for row: Dictionary in SHARED:
		if row.id == id: descriptor = row
	if descriptor.is_empty(): return {}
	var data := Setup.fresh(policy,Vector2i(int(descriptor.width),int(descriptor.height)))
	# Setup-v2 retains its legacy construction selector; the installed scene
	# descriptor selects the native botanical ID and one-cell PAINT brush.
	data.material = 2
	data.brush = 2
	if id == "megaflora002-megatransect": _transect(data.edits)
	else: _recovery(data.edits)
	return data

static func _r(edits: Array,x: int,y: int,w: int,h: int,material: int) -> void:
	if w > 0 and h > 0: edits.append([x,y,w,h,material])

static func _seed(edits: Array,x: int,y: int,species: int) -> void:
	_r(edits,x,y,1,1,species)

static func _frame(edits: Array,w: int,h: int) -> void:
	_r(edits,8,8,w-16,3,100)
	_r(edits,8,11,3,h-22,100)
	_r(edits,w-11,11,3,h-22,100)
	_r(edits,8,h-11,w-16,3,100)

static func _transect(edits: Array) -> void:
	_frame(edits,8192,1024)
	_r(edits,24,1000,8144,4,100)
	var grades := [824,836,836,854,930,820,840,900]
	for bay: int in range(8):
		var x := 24+bay*1018
		_r(edits,x,int(grades[bay]),1018,1000-int(grades[bay]),56)
	# Slow woody leaders have space and separate finite root catchments.
	for row: Array in [[190,823,186],[520,823,186],[850,823,168],
		[1190,835,187],[1530,835,188],[1860,835,189],
		[2200,835,167],[2520,835,169],[2850,835,170]]:
		_seed(edits,row[0],row[1],row[2])
	for row: Array in [[80,823,177],[980,823,173],[1080,835,190],[2010,835,175],
		[2110,835,173],[3030,835,177],[3200,853,191],[3440,853,190],
		[3700,853,191],[3970,853,190],[3090,853,175],[4080,853,173]]:
		_seed(edits,row[0],row[1],row[2])
	# Actual shallow pool: free surface and finite exposed hummocks.
	var wet := 4100
	_r(edits,wet,820,4,110,100)
	_r(edits,wet+990,820,4,110,100)
	_r(edits,wet+4,842,986,88,3)
	for i: int in range(6):
		var x := wet+50+i*160
		_r(edits,x,842,18,88,56)
		_seed(edits,x+8,841,171 if i%3 == 0 else 174)
		_seed(edits,x+50,841,192 if i%2 == 0 else 179)
		_r(edits,x+49,841,1,1,139)
	# Cave ledges retain ordinary deadwood as a finite food source.
	for x: int in range(5160,6060,180):
		_r(edits,x-35,818,70,2,90)
		_seed(edits,x,817,180)
		_seed(edits,x+80,819,181 if x%3 else 195)
		_r(edits,x-30,550,100,8,7)
		_seed(edits,x-31,553,194)
	var exotic := [183,184,185,182,196,197,172]
	for i: int in range(exotic.size()): _seed(edits,6200+i*132,839,int(exotic[i]))
	# A constructed ruin colonised from living seeds.
	for i: int in range(4):
		var x := 7180+i*240
		_r(edits,x,530,12,370,100)
		_r(edits,x,530,200,10,7)
		_seed(edits,x-1,899,176)
		_seed(edits,x+110,540,193)
		_r(edits,x+109,540,1,1,139)
		_seed(edits,x+80,899,190)
		_seed(edits,x+190,899,177)

static func _recovery(edits: Array) -> void:
	_frame(edits,1024,512)
	for bay: int in range(3):
		var x := 30+bay*330
		_r(edits,x,360,300,130,56)
		_r(edits,x,490,300,4,100)
		if bay == 1: _r(edits,x+20,356,260,4,134)
		if bay == 2: _r(edits,x+20,352,260,8,90)
		var y := 355 if bay == 1 else 351 if bay == 2 else 359
		_seed(edits,x+150,y,180 if bay == 2 else 167)
		_seed(edits,x+35,y,173 if bay != 2 else 194)
		_seed(edits,x+265,y,177 if bay != 2 else 195)
