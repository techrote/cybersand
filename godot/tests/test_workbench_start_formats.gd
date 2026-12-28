extends SceneTree

# One mixed authored start, three real writers/readers. The test compares
# saved actor and environment metadata, not live poses or World state.
const Setup = preload("res://scripts/workbench_setup.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const SIZE := Vector2i(512,512)
var failures: Array[String] = []
var checks := 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failures.append(label)
	return ok


func _initialize() -> void:
	exercise()
	print("WB_START_FORMATS ",JSON.stringify({"checks":checks,"failures":failures,"passed":failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)


func terrain() -> Dictionary:
	# Same bounded native chunk source as test_explore001_generated_workbench.
	var recipe := {"schema":1,"seed":917,"chunk_size":64,"candidate":"strata",
		"parameters":{"surface_y":0,"relief":0,"fluid_level":64},
		"themes":{"weights":{"basalt":1},"exclude":[]},
		"overrides":[{"id":"inlet","bounds":[320,420,150,56],"material":3},
			{"id":"floor","bounds":[304,620,464,18],"material":58}]}
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	var cfg: Dictionary = generator.configure(recipe)
	if not check(cfg.get("ok",false),"native generator configuration"): return {}
	var cells := PackedByteArray()
	cells.resize(SIZE.x*SIZE.y)
	var receipts := []
	for cy: int in 8:
		for cx: int in 8:
			var p: Dictionary = generator.generate_chunk(Vector2i(4+cx,4+cy))
			if not p.get("ok",false) or p.cells.size()!=4096: return {}
			for i: int in 4096:
				cells[(cy*64+(i>>6))*SIZE.x+cx*64+(i%64)] = p.cells[i]
			receipts.append(p.receipt_hash)
	return {"recipe":recipe,"origin":Vector2i(256,256),"extent":SIZE,"cells":cells,
		"sha256":Generated.digest(cells),"recipe_sha256":Generated.recipe_hash(recipe),
		"generator_fingerprint":cfg.fingerprint,"generator_revision":int(cfg.revision),
		"plane_revision":"","receipt_hashes":receipts}


func exercise() -> void:
	var packet := terrain()
	if not check(not packet.is_empty() and packet.cells.has(Setup.WATER),"generated Water source"): return
	var plane := PackedByteArray()
	plane.resize(packet.cells.size()*3)
	for i: int in packet.cells.size(): plane.encode_u16(i*3,packet.cells[i])
	var baseline := {"schema":Baseline.VERSION,"extent":SIZE,"cells":plane,"sha256":Generated.digest(plane)}
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var doc := Setup.fresh(bridge.default_liquid_policy(),SIZE)
	doc.actors = [Setup.instance(Setup.Pixelboats.MODEL,2,Vector2(128,156)),
		Setup.instance("pixeltank_scout",5,Vector2(310.25,232.75)),
		Setup.instance("pixeltank_scout",9,Vector2(428,220))]
	doc.selected = 9
	doc.next_id = 10
	doc.actors[1].spawn_rotation_degrees = 137.12345678901234
	doc.actors[1].options.mass_multiplier = 1.125
	doc.edits = [[258,292,228,6,Setup.WOOD]]
	doc.pixelboats = Setup.Pixelboats.defaults()
	doc.equipment = Setup.Equipment.empty_config()
	doc.equipment.drain = [148,193,4,4,2]
	doc.ambient_authoring = Setup.AmbientAuthoring.blank()
	if not check(Setup.validate(doc).is_empty(),"mixed setup / "+Setup.validate(doc)): return
	for kind: String in ["setup","generated","flattened"]:
		var name := "formats-%d-%s" % [OS.get_process_id(),kind]
		var path := Setup._path(name)
		if not check(not FileAccess.file_exists(path),"unused test path "+kind): continue
		var save := func(value: Dictionary) -> String:
			if kind=="generated": return Generated.write_named(name,value,packet)
			if kind=="flattened": return Baseline.write_named(name,value,baseline)
			return Setup.write_named(name,value)
		var error: String = save.call(doc)
		if not check(error.is_empty(),kind+" save / "+error): continue
		var result := Generated.read_named(name) if kind=="generated" else (
			Baseline.read_named(name) if kind=="flattened" else Setup.read_named(name))
		var digest := FileAccess.get_sha256(path)
		var bad := doc.duplicate(true)
		bad.actors[2].id = 5
		check(not str(save.call(bad)).is_empty() and FileAccess.get_sha256(path)==digest,
			kind+" duplicate ID cannot replace a valid save")
		check(DirAccess.remove_absolute(path)==OK,kind+" cleanup")
		if not check(result.has("setup"),kind+" reopen / "+str(result.get("error",""))): continue
		var restored: Dictionary = result.setup
		check(restored.selected==9 and restored.next_id==10 and restored.actors[2].id is int
			and restored.actors[2].id==9 and restored.edits==doc.edits and restored.actors[1].options.mass_multiplier==1.125,
			kind+" sparse duplicate identities, tuning and timber")
		check(absf(restored.actors[1].spawn_rotation_degrees-doc.actors[1].spawn_rotation_degrees)<1e-12,
			kind+" saved chassis angle")
		check(restored.pixelboats.period_ticks is int and restored.pixelboats==doc.pixelboats,kind+" sea settings")
		check(restored.equipment.drain[4] is int and restored.equipment==doc.equipment,kind+" drain rate")
		check(restored.ambient_authoring.version is int,kind+" scene library version")
