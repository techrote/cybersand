extends SceneTree

# Recipe-domain test. This does not claim native material acceptance or evolved
# graphics; those require the source-matched extension and graphical evaluator.
const Starts = preload("res://scripts/megaflora002_starts.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const PaintHistory = preload("res://scripts/workbench_paint_editor_history.gd")
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
var checks := 0
var failures: Array[String] = []

func check(value: bool,message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func _initialize() -> void:
	var seen := {}
	var descriptions: Array = Starts.descriptions()
	check(ClassDB.class_exists(&"CyberDemoBridge"),"actual native authoring bridge exists")
	if not ClassDB.class_exists(&"CyberDemoBridge"): quit(1); return
	var bridge: RefCounted = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.call(&"default_liquid_policy")
	check(not policy.is_empty(),"actual native liquid policy for authoring")
	check(descriptions.size() == 13,"thirteen integrated Renaissance starts")
	var output := OS.get_environment("MEGAFLORA_STARTS_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	for description: Dictionary in descriptions:
		var id := str(description.id)
		check(not seen.has(id),"unique scene identity: "+id)
		seen[id] = true
		check(Starts.has_scene(id),"provider resolves its descriptor: "+id)
		var start: Dictionary = Starts.create(id,policy)
		check(not start.is_empty(),"authored start exists: "+id)
		check(start.extent == [int(description.width),int(description.height)],"declared canvas: "+id)
		check(int(description.selected_material) >= 167 and int(description.selected_material) <= 197 and int(description.brush) == 0,"descriptor selects one-cell species: "+id)
		check(int(start.material) == 2 and int(start.brush) == 2,"Setup-v2 construction fields remain valid: "+id)
		check(Setup.validate(start).is_empty(),"actual native-supported authored start validates: "+id+" "+Setup.validate(start))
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
	var wide := Starts.create("megaflora002-megatransect",policy)
	check(Setup.write_named("megaflora002-wide-route-test",wide).is_empty(),"wide authored seed habitat saves")
	var reopened := Setup.read_named("megaflora002-wide-route-test")
	check(not reopened.has("error") and reopened.get("setup",{}) == wide,"wide authored seed habitat reopens exactly")
	DirAccess.remove_absolute(Setup._path("megaflora002-wide-route-test"))
	var paint: Dictionary = PaintHistory.prepare(wide,PackedInt32Array([8000,50,186]))
	check(paint.accepted,"ordinary single-cell seed paint is admitted on the wide canvas")
	check(Shapes.line(Vector2i(8000,50),Vector2i(8000,50),0,Vector2i(8192,1024)).accepted,"ordinary one-cell brush plans at the far end of the transect")
	check(not Shapes.rectangle(Vector2i.ZERO,Vector2i(8191,1023),true,Vector2i(8192,1024)).accepted,"wide world never increases paint operation budget")
	for rejected: Array in [[8192,8192],[8256,512],[8192,1088],[511,1024],[513,1024]]:
		var bad := Setup.fresh(policy,Vector2i(rejected[0],rejected[1]))
		check(not Setup.validate(bad).is_empty(),"oversize or misaligned canvas refused: "+str(rejected))
	check(not PaintHistory.stamps(PackedInt32Array([8000,50,186]),Vector2i(8192,8192)).accepted,"paint cannot bypass the area budget")
	check(Starts.create("missing",policy).is_empty(),"unknown scene refuses")
	print("MEGAFLORA_STARTS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
