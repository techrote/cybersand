extends SceneTree
## Verify the actual authored start contract and the three deployment envelopes.
## This test compiles the map, it does not simulate actors or award playability.
const Recipe = preload("res://scripts/workbench_wideworld.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Palette = preload("res://scripts/material_appearance_lut.gd")
var failures: Array[String] = []
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.call(&"default_liquid_policy")
	var setup := Recipe.make(policy)
	check(Setup.extent_of(setup) == Vector2i(8192,512), "one wide canvas")
	check(Recipe.STOPS.size() == 8, "eight stops")
	var last := 0
	for stop: Array in Recipe.STOPS:
		var point: Vector2i = stop[1]
		check(point.x > last and point.x < 8192 and point.y == 256 and not stop[0].is_empty() and not stop[2].is_empty(), "ordered stop "+stop[0])
		last = point.x
	var validation := Setup.validate(setup)
	check(validation.is_empty(), "valid setup " + validation)
	check(setup.actors.is_empty() and setup.source.is_empty() and Array(policy) == setup.liquid_policy,"no undeclared actors or liquid policy overrides")
	check(Recipe.make(policy) == setup,"repeatable recipe")
	check(JSON.stringify(setup).to_utf8_buffer().size() < Setup.BYTE_LIMIT, "editable save fits named start")
	var budget := Setup.native_rectangle_budget()
	var started := Time.get_ticks_msec()
	var compiled := Setup.compile_rectangles(setup)
	var elapsed := Time.get_ticks_msec() - started
	var runs: Array = compiled.get("runs",[])
	check(not runs.is_empty() and runs.size() <= 5*budget, "native construction capacity "+str(compiled.get("error","")))
	var deploy := setup.duplicate(true)
	var footprints: Array[Rect2] = []
	for item: Array in [["pixeltank_scout",Vector2(244,294)],["pxf_wisp",Vector2(410,64)],["pixelboat_motor",Vector2(3560,316)]]:
		var actor := Setup.instance(item[0],deploy.next_id,item[1])
		deploy.actors.append(actor)
		deploy.next_id += 1
		var bounds := Setup.ActorCatalog.bounds(item[0])
		bounds.position += item[1]
		check(bounds.has_area(), "actor bounds " + item[0])
		footprints.append(bounds)
	var spawn_check := Setup.validate(deploy)
	check(spawn_check.is_empty(), "deployed setup "+spawn_check)
	var water := 0
	var blocked := false
	var markers := {Vector2i(244,320):Setup.WALL,Vector2i(3560,330):Setup.WATER,
		Vector2i(440,395):Recipe.AMBER,Vector2i(1370,333):Recipe.AMBER,Vector2i(1674,333):Recipe.AMBER,
		Vector2i(2372,259):Recipe.AMBER,Vector2i(4920,284):Recipe.AMBER,
		Vector2i(5550,264):Setup.WOOD,Vector2i(6594,252):Recipe.AMBER,Vector2i(7680,284):Recipe.AMBER}
	# Each amber cut must have the advertised charge immediately above and
	# a genuine empty drop below. This is a geometry check, not a flow claim.
	var drop_space: Array[Vector2i] = []
	for cut: Array in [[440,394,398,Setup.SAND],[1370,330,336,Setup.SAND],
			[1674,330,336,Setup.RUST],[2372,248,278,Setup.WATER],[4920,282,288,Setup.SAND],
			[6594,242,262,Setup.WATER],[7680,278,288,Setup.DUST]]:
		markers[Vector2i(cut[0],cut[1]-1)] = cut[3]
		drop_space.append(Vector2i(cut[0],cut[2]))
	var clear_drop := true
	var proof_path := OS.get_environment("WIDEWORLD_COLOUR_PROOF")
	var proof: Image
	if not proof_path.is_empty():
		proof = Image.create_empty(8192,512,false,Image.FORMAT_RGBA8)
		proof.fill(Color.hex(Palette.BASE_RGBA8[0]))
	for offset: int in range(0,runs.size(),5):
		var rect := Rect2i(runs[offset],runs[offset+1],runs[offset+2],runs[offset+3])
		var material := int(runs[offset+4])
		if material == Setup.WATER: water += rect.get_area()
		for area: Rect2 in footprints:
			if area.intersects(Rect2(rect)): blocked = true
		for point: Vector2i in drop_space:
			if rect.has_point(point): clear_drop = false
		for point: Vector2i in markers.keys():
			if rect.has_point(point) and material == markers[point]: markers.erase(point)
		if proof != null: proof.fill_rect(rect,Color.hex(Palette.BASE_RGBA8[material]))
	check(not blocked,"all actor envelopes clear of every material")
	check(markers.is_empty(), "drive surface, sea and cuts in place "+str(markers))
	check(clear_drop, "empty landing under every gate")
	check(water > 0, "real Water")
	if proof != null: check(proof.save_png(proof_path) == OK, "compiled-cell colour proof")
	print("WIDEWORLD_RECIPE ",JSON.stringify({"checks":checks,"failures":failures,"stamps":setup.edits.size(),
		"rectangles":runs.size()/5,"capacity":budget,"water":water,"compile_ms":elapsed,
		"bytes":JSON.stringify(setup).to_utf8_buffer().size()}))
	quit(0 if failures.is_empty() else 1)
