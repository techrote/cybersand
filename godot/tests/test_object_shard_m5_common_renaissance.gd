extends "res://tests/test_object_shard_m5_common_subset.gd"

const RENAISSANCE_SUBSET: String = "res://tests/fixtures/object_shard_m5_common_renaissance.json"


func common_fixture(specification: Dictionary) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
	var region: Array = specification.world_region
	var result: Dictionary = {"view":view,"host":host,"world":world,"owner":owner,"valid":false}
	if not check(world.diagnostic_reset({"extent":Vector2i(region[2],region[3]),"workbench":true,
		"workers":int(specification.native_workers)}),"common successor actual World and requested workers"):
		return result
	world.set_simulation_window_enabled(false)
	for terrain: Dictionary in specification.terrain_regions:
		var rectangle: Array = terrain.rect
		check(world.diagnostic_fill_rect(Vector2i(rectangle[0],rectangle[1]),
			Vector2i(rectangle[2],rectangle[3]),int(terrain.material)),"exact original terrain authored")
	check(world.simulation_tick(),"actual initial native frontier")
	var admitted: Dictionary = owner.initialize_material_owner(host,world,
		Rect2i(region[0],region[1],region[2],region[3]),float(specification.gravity_cells_s2[1]),"diagnostic_fixed60")
	if not check(admitted.get("accepted",false),"common successor actual selected owner"):
		result["failure"] = admitted
		return result
	# 80 retained cells plus thirteen surviving bridge cells keep the registered
	# 1--64-cell target as the actual detached child, never a synthetic raw body.
	# The 93 extra source atoms remain an explicit partial-comparison deviation.
	for y: int in range(32,40):
		for x: int in range(40,50):
			check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"actual retained source authored")
	for x: int in range(50,64):
		check(world.object_shard_edit_cell(Vector2i(x,32),43,0,0,200).get("ok",false),"actual source bridge authored")
	for atom: Dictionary in specification.cells:
		var position := Vector2i(specification.storage_origin[0]+atom.x,specification.storage_origin[1]+atom.y)
		check(world.object_shard_edit_cell(position,int(atom.material),int(atom.state_a),int(atom.state_b),
			int(atom.temperature)).get("ok",false),"unchanged original occupied material authored")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size()==1,
		"one actual coherent source admitted"):
		return result
	var id: int = int(owner._material_bodies.keys()[0])
	var source: Dictionary = owner._find_material(id)
	var local := Vector2i(63,32)-Vector2i(source.position_x,source.position_y)
	check(owner.request_material_action(id,local.y*int(source.width)+local.x,"erase").get("ok",false),
		"actual original component severed")
	if not check(owner.synchronize_population(false).get("accepted",false),"actual detached geometry acknowledged"):
		return result
	result["source_id"] = id
	result["valid"] = true
	return result


func run() -> void:
	var subset: Variant = JSON.parse_string(FileAccess.get_file_as_string(RENAISSANCE_SUBSET))
	if not check(subset is Dictionary and subset.get("schema","")=="cybersand.m5.common-renaissance-subset.v1"
		and subset.get("matched_execution_authorized",true)==false,"authenticated original successor subset"):
		quit(1)
		return
	check(subset.cases.size()==15 and subset.additional_retained_source_cells==93,"bounded fifteen original identities")
	for entry: Dictionary in subset.cases:
		var previous: int = records.size()
		common_case(entry,true)
		common_case(entry,false)
		for index: int in range(previous,records.size()):
			if records[index].has("representation"):
				records[index].deviations[0] = "Actual Registry fragmentation requires an additional retained 93-cell parent in the same space."
				records[index]["additional_retained_source_cells"] = 93
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all common successor owner leases retired")
	print("M5_RENAISSANCE_COMMON_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"common_registry_sha256":subset.common_registry_sha256,
		"scope":"fifteen original identities, actual paired Registry fragmentation and selected mechanics; PARTIAL_COMPARISON / INCONCLUSIVE",
		"additional_retained_source_cells":93,"matched_execution_count":0,
		"original_case_count":405,"executed_original_ids":15},"",true,true))
	quit(0 if failures.is_empty() else 1)
