extends SceneTree

# Authored recipes only. Live entry, possession and replay belong to the
# Workbench integration test. These fixtures exercise all four save envelopes.
const Setup = preload("res://scripts/workbench_setup.gd")
const Dock = preload("res://scripts/workbench_lift_dock.gd")
const Generated = preload("res://scripts/workbench_generated_map.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WB_ROUTE_CODEC " + label)


func malformed(doc: Dictionary, events: Variant, label: String) -> void:
	var bad := doc.duplicate()
	bad[Setup.ROUTE_EVENTS] = events
	check(Setup.validate(bad).begins_with("Route "), "refuse " + label)


func round_trip(doc: Dictionary, kind: String) -> void:
	var label := "route-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := Setup._path(label)
	check(not FileAccess.file_exists(path), "unused test path " + kind)
	if FileAccess.file_exists(path): return
	var size := Setup.extent_of(doc)
	var error := ""
	var result := {}
	match kind:
		"legacy", "setup":
			error = Setup.write_named(label,doc)
			if error.is_empty() and kind == "setup":
				var digest := FileAccess.get_sha256(path)
				var bad := doc.duplicate(true)
				bad.route_events[1].target = 12
				check(not Setup.write_named(label,bad).is_empty() and FileAccess.get_sha256(path) == digest,
					"passive target cannot replace a saved route")
			result = Setup.read_named(label)
		"layers":
			error = Layers.write_named(label,doc,{}, {},Layers.default_document(size))
			result = Layers.read_named(label)
		"baseline":
			var plane := PackedByteArray()
			plane.resize(size.x*size.y*3)
			error = Baseline.write_named(label,doc,{"schema":Baseline.VERSION,"extent":size,"cells":plane,
				"sha256":Generated.digest(plane)})
			result = Baseline.read_named(label)
		"generated":
			# Codec-only packet with checksummed empty cells, no generation claim.
			var cells := PackedByteArray()
			cells.resize(size.x*size.y)
			var recipe := {"seed":589}
			error = Generated.write_named(label,doc,{"recipe":recipe,"origin":Vector2i.ZERO,
				"extent":size,"cells":cells,"sha256":Generated.digest(cells),
				"recipe_sha256":Generated.recipe_hash(recipe),"generator_fingerprint":"0123456789abcdef",
				"plane_revision":"","generator_revision":1,"receipt_hashes":[]})
			result = Generated.read_named(label)
	if FileAccess.file_exists(path):
		check(DirAccess.remove_absolute(path) == OK,"clean up " + kind)
	check(error.is_empty() and result.has("setup"),kind+" save/load "+error+str(result.get("error","")))
	if not result.has("setup"): return
	var loaded: Dictionary = result.setup
	check(loaded.finish_region == doc.finish_region and loaded.finish_region[0] is int,kind+" finish region")
	if kind == "legacy":
		check(not loaded.has(Setup.ROUTE_EVENTS),"no route field added to old map")
		return
	check(loaded.get(Setup.ROUTE_EVENTS,[]) == doc.route_events,kind+" ordered steps preserved")
	for step: Dictionary in loaded.get(Setup.ROUTE_EVENTS,[]):
		check(step.actor is int and step.target is int and step.region.all(func(n: Variant) -> bool: return n is int),
			kind+" canonical IDs and coordinates "+step.label)


func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var doc := Dock.build(bridge.call(&"default_liquid_policy"))
	doc.edits = []
	# Sparse IDs expose accidental roster index or model lookups.
	doc.actors[0].id = 7
	doc.actors[1].id = 12
	doc.actors[2].id = 31
	doc.next_id = 32
	doc.selected = 7
	doc[Setup.FINISH_REGION] = [480,0,32,512]
	check(Setup.validate(doc).is_empty(),"old map accepted")
	round_trip(doc,"legacy")
	var mark := {"label":"Quay · départ","actor":0,"region":[0,0,1,1],"action":"mark","target":0}
	var pilot := {"label":"Board","actor":7,"region":[256,64,16,12],"action":"pilot","target":31}
	doc[Setup.ROUTE_EVENTS] = [mark]
	check(Setup.validate(doc).is_empty(),"one step with current pilot")
	for i: int in range(1,16):
		doc.route_events.append(mark.merged({"label":"x".repeat(40),"region":[511,511,1,1]},true))
	check(Setup.validate(doc).is_empty(),"16 steps, 40 characters and inclusive last cell")
	malformed(doc,doc.route_events+[mark],"17 steps")
	for invalid: Variant in [null, [], {}, [null], [mark.merged({"completed":true})]]:
		malformed(doc,invalid,"empty, malformed or runtime state")
	for key: String in mark:
		var missing := mark.duplicate()
		missing.erase(key)
		malformed(doc,[missing],"missing "+key)
	var negatives := {
		"label":[null,""," before","after ","\t","a\nb","a\rb","a\u007fb","a\u2028b","a\u2029b",
			"a\u202eb","a\u200bb","\u00a0a","x".repeat(41)],
		"actor":[true,-1,7.1,NAN,1,12,32,"7"],
		"region":[null,[0,1],[-1,0,1,1],[0,0,0,1],[0,0,1,1.5],[511,511,2,1],[0,0,1,513]],
		"action":[null,"","Pilot","teleport"],
		"target":[false,7,0.5]
	}
	for key: String in negatives:
		for bad: Variant in negatives[key]:
			var row := mark.duplicate()
			row[key] = bad
			malformed(doc,[row],"invalid "+key+" "+str(bad))
	for bad: Variant in [0,12,1,32,31.25,INF]:
		malformed(doc,[mark,pilot.merged({"target":bad},true)],"invalid pilot target "+str(bad))
	doc.route_events = [mark,pilot,
		{"label":"Arrive together","actor":31,"region":[280,258,72,58],"action":"together","target":7},

		{"label":"Moor","actor":31,"region":[321,322,33,32],"action":"pause","target":0},
		{"label":"Exit","actor":31,"region":[440,322,33,32],"action":"release","target":0}]
	check(Setup.validate(doc).is_empty(),"mixed route accepted")
	malformed(doc,[pilot.merged({"action":"together","target":7},true)],"same actor cannot be its own cargo")

	var retired := doc.duplicate(true)
	retired.actors.pop_back()
	check(Setup.validate(retired).begins_with("Route step 2"),"reference to a retired pilot refused")
	for kind: String in ["setup","generated","baseline","layers"]:
		round_trip(doc,kind)
	print("WB_ROUTE_CODEC ",JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
