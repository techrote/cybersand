extends "res://tests/test_object_shard_m5_original_native.gd"

var trace_representation: String = ""

func paired_fixture(specification: Dictionary) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = preload("res://m5_original_population_trace_owner.gd").new()
	owner.set("trace_representation",trace_representation)
	var region: Array = specification.world_region
	var result: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false,"preparation":{}}
	if not check(world.diagnostic_reset({"extent":Vector2i(region[2],region[3]),"workbench":true,
		"workers":int(specification.native_workers)}),"paired actual World"):
		return result
	world.set_simulation_window_enabled(false)
	for terrain: Dictionary in specification.terrain_regions:
		var rect: Array = terrain.rect
		check(world.diagnostic_fill_rect(Vector2i(rect[0],rect[1]),Vector2i(rect[2],rect[3]),int(terrain.material)),
			"paired exact actual native hard terrain")
	check(world.simulation_tick(),"paired initial actual native frontier")
	if not check(owner.initialize_material_owner(host,world,Rect2i(region[0],region[1],region[2],region[3]),
		float(specification.gravity_cells_s2)).get("accepted",false),"paired actual selected owner"):
		return result
	for rect: Array in [specification.retained_rect,specification.bridge_rect]:
		for y: int in range(int(rect[1]),int(rect[1])+int(rect[3])):
			for x: int in range(int(rect[0]),int(rect[0])+int(rect[2])):
				check(world.object_shard_edit_cell(Vector2i(x,y),int(specification.material),0,0,200).get("ok",false),"paired actual retained source")
	for point: Array in specification.cells:
		check(world.object_shard_edit_cell(Vector2i(specification.storage_origin[0]+point[0],
			specification.storage_origin[1]+point[1]),int(specification.material),0,0,200).get("ok",false),"paired actual selected occupied material")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==1,
		"paired one actual connected source"):
		return result
	var id: int = int(owner._material_bodies.keys()[0])
	var source: Dictionary = owner._find_material(id).duplicate(true)
	var node: RigidBody2D = owner._material_bodies[id].node
	var cut_local := Vector2i(specification.cut_world_at_authoring[0]-int(source.position_x),
		specification.cut_world_at_authoring[1]-int(source.position_y))
	var cut_index: int = cut_local.y*int(source.width)+cut_local.x
	var preparation: Dictionary = {"initial_source":source,"initial_inventory":complete_inventory(owner),
		"initial_tick":world.get_tick_index(),"initial_physics_step":owner._manual_step_count,
		"cut_index":cut_index,"initial_physical":paired_physical(node.get_rid()),"launch":{}}
	result["source_id"] = id
	result.preparation = preparation
	return finish_paired_fixture(result,specification,node,cut_index)




func run() -> void:
	var selected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_NATIVE_PATH))
	for entry: Dictionary in selected.cases:
		if entry.input.case_id != "M5-v1-0291-32-compact-43-rest":
			continue
		trace_representation = "full"
		native_case(entry,false)
		trace_representation = "native"
		native_case(entry,true)
	check(records.size()==2,"case0291 both representation controls")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"case0291 owners retired")
	print("M5_ORIGINAL_POPULATION_RESULT ",JSON.stringify({"records":records,"checks":checks,"failures":failures},"",true,true))
	quit(0 if failures.is_empty() else 1)
