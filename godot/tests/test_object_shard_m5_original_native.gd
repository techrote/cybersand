extends "res://tests/test_object_shard_m5_matched_contacts.gd"

const ORIGINAL_NATIVE_PATH := "res://tests/fixtures/object_shard_m5_original_native.json"


func paired_fixture(specification: Dictionary) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var owner: RefCounted = MaterialOwner.new()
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
		float(specification.gravity_cells_s2),"diagnostic_fixed60").get("accepted",false),"paired actual selected owner"):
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



func native_observation(value: Dictionary, rid: RID, target_id: int, specification: Dictionary) -> Dictionary:
	var owner: RefCounted = value.owner
	var frame: Dictionary = owner.material_snapshot(true)
	var state: Dictionary = owner.m5_status()
	var native_state: Dictionary = {}
	for key: String in ["world_identity","world_incarnation","owner_generation","native_instance_id",
			"motion_lane_generation","tick","motion_frontier","motion_held","pending","motion_active","motion","debris"]:
		if state.has(key):
			native_state[key] = state[key]
	var cells: PackedInt32Array = frame.world_materials
	var counted: Array[int] = []
	counted.resize(256)
	for material: int in [0,1,2,int(specification.material)]:
		counted[material] = cells.count(material)
	var native_cells: Array[Dictionary] = []
	var cursor: int = cells.find(int(specification.material))
	while cursor >= 0:
		var point := Vector2i(cursor % int(frame.width),cursor / int(frame.width))
		var actual: Dictionary = value.world.object_shard_inspect_cell(point)
		native_cells.append({"x":point.x,"y":point.y,"material":int(actual.get("material",-1)),
			"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
			"temperature":int(actual.get("temperature",-1)),"owner":str(actual.get("owner","")),
			"ok":actual.get("ok",false),"mask":value.world.rigid_body_id_at(point.x,point.y)})
		cursor = cells.find(int(specification.material),cursor+1)
	var full_shards: Array[Dictionary] = []
	var full_physical: Array[Dictionary] = []
	for shard: Dictionary in frame.shards:
		if shard.get("owns_inventory",false):
			full_shards.append(shard.duplicate(true))
			var actual: Dictionary = paired_physical(owner._material_bodies[int(shard.id)].node.get_rid())
			actual["id"] = str(shard.id)
			full_physical.append(actual)
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"inventory":complete_inventory(owner),"status":native_state.duplicate(true),
		"full_shards":full_shards,"full_physical":full_physical,"full_count":owner._material_bodies.size(),
		"target_full_id":str(target_id),"physical":paired_physical(rid) if rid.is_valid() else {},
		"retained_physical":paired_physical(owner._material_bodies[int(value.source_id)].node.get_rid()),
		"native_target_cells":native_cells,"native_pixel_counts":counted,"native_pixel_count":cells.size(),
		"native_world_material_counts":Array(frame.world_material_counts),"space_id":str(owner._space.get_id()),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1)),
		"native_parallel_phases":value.world.get_scheduler_parallel_phases_last_tick(),
		"mechanical":value.world.mechanical_interval_status()}


func native_case(entry: Dictionary, native: bool) -> void:
	var specification: Dictionary = entry.input
	var value: Dictionary = paired_fixture(specification)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":specification.case_id,"input_sha256":entry.input_sha256,"input":specification,
		"representation":"native" if native else "full","preparation":value.preparation,
		"project_default_gravity":float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0)),
		"scope":"explicit original-ID full/native partial comparison; fixed distinct physical laws"}
	if not value.valid:
		record["failure"] = "actual source preparation"
		records.append(record)
		close(value)
		return
	var source_id: int = value.source_id
	var source: Dictionary = owner._find_material(source_id)
	var inspected: Dictionary = owner._m5_operation("inspect",owner._material_bodies[source_id].node,
		{"id":source_id,"generation":int(source.generation)})
	record["inspection"] = inspected.duplicate(true)
	if not check(inspected.get("ok",false) and inspected.capture.atoms.size()==int(specification.occupied_cells),
		"native comparison exact actual Registry component capture"):
		record["failure"] = "actual component capture"
		records.append(record)
		close(value)
		return
	var rid: RID
	var target_id: int = 0
	if native:
		var receipt: Dictionary = owner.request_m5_transfer(source_id,true)
		record["admission"] = receipt.duplicate(true)
		if not check(receipt.get("accepted",false),"original native actual material-preserving admission"):
			record["failure"] = "native admission"
			records.append(record)
			close(value)
			return
	else:
		var receipt: Dictionary = owner.synchronize_population()
		record["admission"] = receipt.duplicate(true)
		if not check(receipt.get("accepted",false) and owner._material_bodies.size()==2,
			"original native ordinary full fragmentation"):
			record["failure"] = "ordinary full fragmentation"
			records.append(record)
			close(value)
			return
		for id: int in owner._material_bodies:
			if id!=source_id:
				target_id = id
				rid = owner._material_bodies[id].node.get_rid()
	record["initial"] = native_observation(value,rid,target_id,specification)
	record["initial_retained_payload"] = full_payload(owner,source_id)
	record["initial_target_payload"] = full_payload(owner,target_id) if target_id else {}
	record["initial_terrain"] = paired_terrain(owner)
	var rows: Array[Dictionary] = []
	for interval: int in range(int(specification.native_intervals)):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(int(specification.segments_per_interval))
		var elapsed: int = Time.get_ticks_usec()-started
		if not check(advanced.get("accepted",false),"original native shared completed interval"):
			record["failure"] = {"interval":interval,"receipt":advanced,"native":owner.m5_status()}
			break
		var sample: Dictionary = native_observation(value,rid,target_id,specification)
		sample["interval_usec"] = elapsed
		check(sample.inventory.complete_material_counts==record.initial.inventory.complete_material_counts,
			"original native exact complete per-material census")
		check(sample.tick==int(record.initial.tick)+interval+1 and
			sample.physics_step==int(record.initial.physics_step)+(interval+1)*int(specification.segments_per_interval),
			"original native prescribed completed native/mechanical clocks")
		rows.append(sample)
	record["rows"] = rows
	record["final"] = native_observation(value,rid,target_id,specification)
	record["final_retained_payload"] = full_payload(owner,source_id)
	record["final_target_payload"] = full_payload(owner,target_id) if target_id else {}
	record["final_terrain"] = paired_terrain(owner)
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	records.append(record)


func run() -> void:
	var selected: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGINAL_NATIVE_PATH))
	if not check(selected is Dictionary and selected.get("schema","")=="cybersand.m5.original-native-partial-inputs.v1"
		and selected.get("original_case_count",0)==405 and selected.get("original_matched_executions",-1)==0,
		"frozen original 405 native comparison register"):
		quit(1)
		return
	check(selected.cases.size()==65 and selected.original405_admission_matrix.size()==405,
		"all sixty-five prescribed original native IDs and complete admission matrix")
	var selected_limit: int = 65
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--original-native-probe="):
			selected_limit = clampi(int(argument.get_slice("=",1)),1,65)
	var completed_pairs: int = 0
	for entry: Dictionary in selected.cases:
		if completed_pairs==selected_limit:
			break
		native_case(entry,false)
		native_case(entry,true)
		check(records.size()==2,"both actual full/native representations recorded")
		for record: Dictionary in records:
			check(record.has("final") and record.has("whole_owner_retirement") and
				record.get("rows",[]).size()==120,"complete original native trajectory and disposal")
		completed_pairs += 1
		print("M5_ORIGINAL_NATIVE_PAIR_RESULT ",JSON.stringify({"case_id":entry.input.case_id,
			"records":records,"checks":checks,"failures":failures.size()},"",true,true))
		records.clear()
		print("M5_ORIGINAL_NATIVE_PROGRESS ",JSON.stringify({"case_id":entry.input.case_id,
			"completed_pairs":completed_pairs,"checks":checks,"failures":failures.size()}))
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all original native comparison owners retired")
	print("M5_ORIGINAL_NATIVE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"streamed_pairs":completed_pairs,"declared_pairs":65,"probe_only":selected_limit!=65,
		"common_registry_sha256":selected.common_registry_sha256,
		"original405_admission_matrix":selected.original405_admission_matrix,
		"original405_matched_execution_count":0,"scope":"65 original rest IDs; explicit partial preparations and distinct physical laws; equivalence INCONCLUSIVE"},"",true,true))
	quit(0 if failures.is_empty() else 1)
