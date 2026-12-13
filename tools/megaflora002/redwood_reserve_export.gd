extends SceneTree

# Optional finite-resource experiment; the published scene provider is unchanged.
const Starts = preload("res://scripts/megaflora002_woody_starts.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var failures: Array[String] = []
var checks := 0

func check(ok: bool, why: String) -> bool:
	checks += 1
	if not ok: failures.append(why); push_error(why)
	return ok

func material_at(edits: Array, p: Vector2i) -> int:
	var found := 0
	for row: Array in edits:
		if Rect2i(row[0],row[1],row[2],row[3]).has_point(p): found = int(row[4])
	return found

func rectangles(path: String, start: Dictionary) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not check(file != null,"rectangle export opens"): return
	file.store_line("%d %d %d" % [start.extent[0],start.extent[1],start.edits.size()])
	for row: Array in start.edits: file.store_line("%d %d %d %d %d" % row)
	file.close()

func _initialize() -> void:
	var output := OS.get_environment("MEGAFLORA_REDWOOD_RESERVE_OUTPUT")
	if not check(not output.is_empty(),"explicit experiment output required"): quit(1); return
	DirAccess.make_dir_recursive_absolute(output)
	if not check(ClassDB.class_exists(&"CyberDemoBridge"),"actual native bridge required"): quit(1); return
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var control: Dictionary = Starts.create("megaflora002-redwood-forest",policy)
	if not check(Setup.validate(control).is_empty(),"published control validates against actual policy"): quit(1); return
	var enriched: Dictionary = control.duplicate(true)
	var seeds: Array = []
	for row: Array in control.edits:
		if int(row[4]) == 186: seeds.append(row.duplicate())
	check(seeds.size() == 8,"eight unchanged Redwood seed positions")
	var deposits: Array = []
	for seed: Array in seeds:
		for dy: int in range(4,113,4):
			for dx: int in range(-44,45,4):
				var p := Vector2i(int(seed[0])+dx,int(seed[1])+dy)
				if material_at(control.edits,p) != 56: continue
				deposits.append([p.x,p.y,1,1,139])
	enriched.edits.append_array(deposits)
	check(enriched.edits.slice(0,control.edits.size()) == control.edits,"all original terrain and seeds retained in order")
	check(Setup.validate(enriched).is_empty(),"finite reserve stays inside ordinary setup budgets")
	check(control.actors.is_empty() and control.source.is_empty() and enriched.source.is_empty(),"no emitters or organism entities")
	for arm: Array in [["control",control],["enriched",enriched]]:
		var name: String = arm[0]
		var start: Dictionary = arm[1]
		var label := "redwood-reserve-"+name
		var path := Setup.DIRECTORY+"/setup-"+label+".json"
		if not check(not FileAccess.file_exists(path),"fresh isolated named start: "+name): continue
		var saved := Setup.write_named(label,start)
		if not check(saved.is_empty(),"ordinary named Save start: "+name): continue
		check(Setup.read_named(label).get("setup",{}) == start,"ordinary named reopen exact: "+name)
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join("setup-"+label+".json")) == OK,"portable authored start copied: "+name)
		rectangles(output.path_join(name+".rects"),start)
		check(DirAccess.remove_absolute(path) == OK,"only experiment-owned named save removed: "+name)
	var receipt := {"schema":"cybersand.megaflora002.redwood-reserve-authoring.v1","ok":failures.is_empty(),"checks":checks,"failures":failures,
		"extent":control.extent,"redwood_seeds":seeds,"original_rectangles":control.edits.size(),"enriched_rectangles":enriched.edits.size(),
		"nano_feed_cells":deposits.size(),"nano_feed_potential_each":200,"replaced_packed_earth_potential_each":64,
		"additional_initial_potential":deposits.size()*136,"terrain_geometry_changed":false,"free_emitters":false,
		"provider_sha256":FileAccess.get_sha256("res://scripts/megaflora002_woody_starts.gd"),"setup_sha256":FileAccess.get_sha256("res://scripts/workbench_setup.gd"),
		"policy":Array(policy),"godot":Engine.get_version_info().string,"scope":"Optional finite-resource authored-start comparison, not equal resources or live-state continuation"}
	var file := FileAccess.open(output.path_join("authoring.json"),FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(receipt,"\t")+"\n"); file.close()
	print("REDWOOD_RESERVE_AUTHORING ",JSON.stringify(receipt))
	bridge = null
	quit(0 if failures.is_empty() else 1)
