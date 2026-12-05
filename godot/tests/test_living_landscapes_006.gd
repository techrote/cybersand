extends SceneTree

const Starts = preload("res://scripts/living_landscapes_006.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const WorkbenchScenes = preload("res://scripts/workbench_material_audition_scenes.gd")
var failures: Array[String] = []
var checks := 0

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok: failures.append(detail)

func _initialize() -> void:
	if not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("Source-matched native authoring bridge required")
		quit(1)
		return
	var bridge: RefCounted = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.call(&"default_liquid_policy")
	check(not policy.is_empty(),"native liquid policy")
	var descriptions := Starts.descriptions()
	check(descriptions.size() == 8,"five original and three expanded living starts")
	var seen := {}
	for descriptor: Dictionary in descriptions:
		var id := str(descriptor.id)
		check(not seen.has(id),"unique ID: "+id)
		seen[id] = true
		check(Starts.has_scene(id),"registered: "+id)
		check(WorkbenchScenes.description(id) == descriptor,"ordinary Workbench descriptor: "+id)
		var start := Starts.create(id,policy)
		check(start == Starts.create(id,policy),"deterministic: "+id)
		check(start == WorkbenchScenes.create(id,policy),"ordinary Workbench creation: "+id)
		check(Setup.validate(start).is_empty(),"native-supported setup: "+id+" "+Setup.validate(start))
		check(start.extent == [int(descriptor.width),int(descriptor.height)],"extent: "+id)
		check(start.actors.is_empty() and start.source.is_empty(),"finite cellular-only authoring: "+id)
		check(start.edits.size() <= 32768,"rectangle budget: "+id)
		var seed_positions := {}
		var saw_seed := false
		for row: Array in start.edits:
			check(row.size() == 5,"rectangle shape: "+id)
			if row.size() != 5: continue
			check(row[0] >= 0 and row[1] >= 0 and row[2] > 0 and row[3] > 0 and row[0]+row[2] <= descriptor.width and row[1]+row[3] <= descriptor.height,"bounded rectangle: "+id)
			check(row[4] >= 0 and row[4] <= 197 and row[4] != 10,"allocated material: "+id)
			if row[4] >= 167:
				saw_seed = true
				check(row[2] == 1 and row[3] == 1,"one-cell seed: "+id)
				var p := Vector2i(row[0],row[1])
				check(not seed_positions.has(p),"no duplicate seed: "+id)
				seed_positions[p] = true
			else:
				check(not saw_seed,"terrain must precede all seed placements: "+id)
		check(seed_positions.size() > 5,"substantial seed population: "+id)
		var save_name := "living006-recipe-%d" % seen.size()
		var save_error := Setup.write_named(save_name,start)
		check(save_error.is_empty(),"authored start saves: "+id+" "+save_error)
		if save_error.is_empty():
			var reopened := Setup.read_named(save_name)
			check(not reopened.has("error") and reopened.get("setup",{}) == start,"exact authored start reopens: "+id+" "+str(reopened.get("error","")))
			DirAccess.remove_absolute(Setup._path(save_name))
		else:
			check(false,"exact authored start reopens: "+id+" (save failed)")
		print("LIVING_LANDSCAPE_006 ",id," extent=",start.extent," rectangles=",start.edits.size()," seeds=",seed_positions.size())
	check(Starts.create("missing",policy).is_empty(),"unknown scene refuses")
	print("LIVING_LANDSCAPES_006_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
