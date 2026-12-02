extends SceneTree

# Recipe-domain test. This does not claim native material acceptance or evolved
# graphics; those require the source-matched extension and graphical evaluator.
const Starts = preload("res://scripts/megaflora002_colony_starts.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool,message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func _initialize() -> void:
	if not ClassDB.class_exists(&"CyberDemoBridge"):
		push_error("MEGAFLORA_STARTS: source-native CyberDemoBridge is required for real setup validation")
		quit(1)
		return
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	check(not policy.is_empty(),"actual native bridge provides a liquid policy")
	var seen := {}
	var descriptions: Array = Starts.descriptions()
	check(descriptions.size() == 4,"four colony Renaissance starts")
	var output := OS.get_environment("MEGAFLORA_STARTS_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	for description: Dictionary in descriptions:
		var id := str(description.id)
		check(not seen.has(id),"unique scene identity: "+id)
		seen[id] = true
		check(Starts.has_scene(id),"provider resolves its descriptor: "+id)
		var start: Dictionary = Starts.create(id,policy)
		check(not start.is_empty(),"authored start exists: "+id)
		var validation_error := Setup.validate(start)
		check(validation_error.is_empty(),"actual setup validator accepts "+id+": "+validation_error)
		check(start.brush == 2 and start.material == 2,"legacy setup envelope remains valid: "+id)
		check(int(description.brush) == 0 and int(description.selected_material) >= 167,
		    "demo descriptor retains botanical selection and one-cell brush: "+id)
		check(start.extent == [int(description.width),int(description.height)],"declared canvas: "+id)
		check(start.actors.is_empty() and start.source.is_empty(),"no entity plants or free emitters: "+id)
		check(start.edits.size() > 0 and start.edits.size() <= 32768,"bounded authored rectangles: "+id)
		var living_seeds := 0
		for edit: Array in start.edits:
			check(edit.size() == 5,"native rectangle shape: "+id)
			if edit.size() != 5: continue
			check(edit[0] >= 0 and edit[1] >= 0 and edit[2] > 0 and edit[3] > 0 \
				and edit[0]+edit[2] <= start.extent[0] and edit[1]+edit[3] <= start.extent[1],
				"rectangle inside canvas: "+id)
			check(edit[4] >= 0 and edit[4] <= 197 and edit[4] != 10,"valid allocated material: "+id)
			if edit[4] >= 167:
				living_seeds += 1
				check(edit[2] == 1 and edit[3] == 1,"all megaflora starts are seeds, not drawn mature shapes: "+id)
		check(living_seeds > 0,"actual native megaflora seed present: "+id)
		check(start == Starts.create(id,policy),"deterministic authoring: "+id)
		print("MEGAFLORA_START ",id," extent=",start.extent," rectangles=",start.edits.size()," seeds=",living_seeds)
		if not output.is_empty():
			var file := FileAccess.open(output.path_join(id+".json"),FileAccess.WRITE)
			check(file != null,"normalized authored export: "+id)
			if file != null: file.store_string(JSON.stringify(start,"\t"))
			var rectangles := FileAccess.open(output.path_join(id+".rects"),FileAccess.WRITE)
			check(rectangles != null,"native rectangle replay export: "+id)
			if rectangles != null:
				rectangles.store_line("%d %d %d" % [start.extent[0],start.extent[1],start.edits.size()])
				for row: Array in start.edits:
					rectangles.store_line("%d %d %d %d %d" % row)
	check(Starts.create("missing",policy).is_empty(),"unknown scene refuses")
	print("MEGAFLORA_STARTS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	bridge = null
	quit(0 if failures.is_empty() else 1)
