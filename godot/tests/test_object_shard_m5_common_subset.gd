extends "res://tests/test_object_shard_m5_micro_lifecycle.gd"

const SUBSET_PATH: String = "res://tests/fixtures/object_shard_m5_common_subset.json"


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
		"workers":int(specification.native_workers)}),"common actual World extent and requested workers"):
		return result
	world.set_simulation_window_enabled(false)
	for terrain: Dictionary in specification.terrain_regions:
		var rectangle: Array = terrain.rect
		check(world.diagnostic_fill_rect(Vector2i(rectangle[0],rectangle[1]),
			Vector2i(rectangle[2],rectangle[3]),int(terrain.material)),"exact common terrain authored")
	check(world.simulation_tick(),"actual initial native frontier")
	var admitted: Dictionary = owner.initialize_material_owner(host,world,
		Rect2i(region[0],region[1],region[2],region[3]),float(specification.gravity_cells_s2[1]),"diagnostic_fixed60")
	if not check(admitted.get("accepted",false),"common actual selected owner"):
		result["failure"] = admitted
		return result
	# A real retained parent is required to exercise Registry fragmentation.
	# These additional atoms are explicit deviations from the original fixture.
	for y: int in range(32,36):
		for x: int in range(54,58):
			check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"actual retained source authored")
	for x: int in range(58,64):
		check(world.object_shard_edit_cell(Vector2i(x,32),43,0,0,200).get("ok",false),"actual source bridge authored")
	for atom: Dictionary in specification.cells:
		var position := Vector2i(specification.storage_origin[0] + atom.x,specification.storage_origin[1] + atom.y)
		check(world.object_shard_edit_cell(position,int(atom.material),int(atom.state_a),int(atom.state_b),int(atom.temperature)).get("ok",false),
			"unchanged common occupied material authored")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size() == 1,
		"one actual coherent source admitted"):
		return result
	var id: int = int(owner._material_bodies.keys()[0])
	var source: Dictionary = owner._find_material(id)
	var local := Vector2i(63,32) - Vector2i(source.position_x,source.position_y)
	check(owner.request_material_action(id,local.y * int(source.width) + local.x,"erase").get("ok",false),
		"actual common source bridge severed")
	if not check(owner.synchronize_population(false).get("accepted",false),"actual detached source geometry acknowledged"):
		return result
	result["source_id"] = id
	result["valid"] = true
	return result


func physical_rid(rid: RID) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		shapes.append({"resource_id":str(shape.get_id()),"type":PhysicsServer2D.shape_get_type(shape),
			"half_extents":[half.x,half.y],"transform":[local.x.x,local.x.y,local.y.x,local.y.y,local.origin.x,local.origin.y]})
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var contacts: Array[String] = []
	if state != null:
		for index: int in range(state.get_contact_count()):
			contacts.append(str(state.get_contact_collider(index).get_id()))
	var world_com: Vector2 = transform * com
	return {"resource_id":str(rid.get_id()),"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"pose":[transform.origin.x,transform.origin.y,transform.get_rotation()],
		"velocity":[velocity.x,velocity.y,PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"com":[com.x,com.y],"world_com":[world_com.x,world_com.y],
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),
		"effective_inverse_mass":state.inverse_mass if state != null else null,
		"effective_inverse_inertia":state.inverse_inertia if state != null else null,
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),"contacts":contacts,"shapes":shapes}


func common_case(entry: Dictionary, compact: bool) -> void:
	var specification: Dictionary = entry.fixture
	var label: String = str(specification.case_id)
	var value: Dictionary = common_fixture(specification)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":label,"fixture_sha256":str(entry.fixture_sha256),
		"representation":"micro" if compact else "rigid","disposition":"PARTIAL_COMPARISON",
		"physical_disposition":"INCONCLUSIVE","original_fixture":specification,
		"deviations":["Actual Registry fragmentation requires an additional retained 21-cell parent in the same space.",
			"Native source lineage is authored through the actual World at completed tick 1; original incarnation/birth/due are not fabricated.",
			"Padded native storage origin differs; occupied World coordinates and physical COM are matched.",
			"The rigid readback exposes final incarnation but not every final schedule clock.",
			"Requested worker count is preserved; actual worker participation is not independently established."]}
	if not value.valid:
		record["execution"] = "SETUP_FAILED"
		record["failure"] = value.get("failure",{})
		records.append(record)
		close(value)
		return
	var source_id: int = value.source_id
	var source: Dictionary = owner._find_material(source_id)
	var inspection: Dictionary = owner._m5_operation("inspect",owner._material_bodies[source_id].node,
		{"id":source_id,"generation":int(source.generation)})
	if not check(inspection.get("ok",false),label + ":actual common fragment capture"):
		record["execution"] = "CAPTURE_REFUSED"
		record["failure"] = inspection
		records.append(record)
		close(value)
		return
	var capture: Dictionary = inspection.capture
	record["capture"] = capture
	record["initial_inventory"] = complete_inventory(owner)
	var captured_coordinates: Array[Vector2i] = []
	for atom: Dictionary in capture.atoms:
		captured_coordinates.append(Vector2i(int(capture.proposed_pose[0]) + int(atom.local_index) % int(capture.bounds[2]),
			int(capture.proposed_pose[1]) + int(atom.local_index) / int(capture.bounds[2])))
	check(captured_coordinates.size() == int(specification.occupied_cells),label + ":exact original occupied quantity")
	for atom: Dictionary in specification.cells:
		check(captured_coordinates.has(Vector2i(specification.storage_origin[0]+atom.x,specification.storage_origin[1]+atom.y)),
			label + ":exact original occupied World coordinate")
	var rid: RID
	if compact:
		var transfer: Dictionary = owner.request_m5_microfragment(source_id)
		record["transfer"] = transfer.duplicate(true)
		if not check(transfer.get("accepted",false),label + ":actual common compact transfer"):
			record["execution"] = "DESTINATION_REFUSED"
			records.append(record)
			close(value)
			return
		exact_source_partition(transfer,label)
		rid = owner._m5_micro_destination._slots.values()[0].rid
	else:
		var split: Dictionary = owner.synchronize_population()
		record["ordinary_fragmentation"] = split
		if not check(split.get("accepted",false) and owner._material_bodies.size() == 2,label + ":actual ordinary rigid fragmentation control"):
			record["execution"] = "RIGID_REFUSED"
			records.append(record)
			close(value)
			return
		for id: Variant in owner._material_bodies:
			if int(id) != source_id:
				rid = owner._material_bodies[id].node.get_rid()
				record["reference_child_id"] = str(id)
	var initial_physical: Dictionary = physical_rid(rid)
	record["initial_physical"] = initial_physical
	record["post_transfer_inventory"] = complete_inventory(owner)
	check(initial_physical.space_id == str(value.view.world_2d.space.get_id()),label + ":actual same-space installation")
	check(abs(float(initial_physical.mass) - float(specification.occupied_cells)) < 1e-5,label + ":common unit-square mass")
	check(Vector2(initial_physical.world_com[0],initial_physical.world_com[1]).distance_to(
		Vector2(specification.initial_com_world[0],specification.initial_com_world[1])) < 1e-5,label + ":original physical COM")
	check(Vector2(initial_physical.velocity[0],initial_physical.velocity[1]).distance_to(
		Vector2(specification.velocity_cells_s[0],specification.velocity_cells_s[1])) < 1e-5
		and abs(float(initial_physical.velocity[2]) - float(specification.omega_rad_s)) < 1e-5,
		label + ":original completed initial velocity")
	check(abs(float(initial_physical.pose[2]) - float(specification.angle_rad)) < 1e-5,label + ":original initial orientation")
	check(record.initial_inventory.complete_material_counts == record.post_transfer_inventory.complete_material_counts,
		label + ":exact transfer complete all-material census")
	var start_tick: int = value.world.get_tick_index()
	var start_step: int = owner._manual_step_count
	var rows: Array[Dictionary] = []
	var interval_usec: Array[int] = []
	var observation_usec: Array[int] = []
	var completed: int = 0
	var failure: Dictionary = {}
	for interval: int in range(int(specification.native_intervals)):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(int(specification.segments_per_interval))
		interval_usec.append(Time.get_ticks_usec() - started)
		if not advanced.get("accepted",false):
			failure = {"interval":interval,"result":advanced,"status":owner.m5_status(),
				"native":value.world.mechanical_interval_status(),"actual_physical":physical_rid(rid)}
			break
		completed += 1
		var observing: int = Time.get_ticks_usec()
		rows.append({"interval":completed,"native_tick":value.world.get_tick_index(),
			"physics_step":owner._manual_step_count,"physical":physical_rid(rid),
			"native_parallel_phases":value.world.get_scheduler_parallel_phases_last_tick()})
		observation_usec.append(Time.get_ticks_usec() - observing)
	record["execution"] = "COMPLETED" if failure.is_empty() else "PHYSICAL_REFUSAL"
	record["physical_failure"] = failure
	record["completed_intervals"] = completed
	record["start_tick"] = start_tick
	record["final_tick"] = value.world.get_tick_index()
	record["start_physics_step"] = start_step
	record["final_physics_step"] = owner._manual_step_count
	record["rows"] = rows
	record["interval_usec"] = interval_usec
	record["observation_usec"] = observation_usec
	record["final_inventory"] = complete_inventory(owner)
	record["final_status"] = owner.m5_status()
	check(completed == int(specification.native_intervals),label + ":all original requested intervals executed")
	if failure.is_empty():
		check(record.final_tick - start_tick == completed
			and owner._manual_step_count - start_step == completed * int(specification.segments_per_interval),
			label + ":actual one native tick and admitted mechanical segments per interval")
	check(record.final_inventory.complete_material_counts == record.initial_inventory.complete_material_counts,
		label + ":complete exact all-material census after physical progression")
	records.append(record)
	if compact:
		close_micro(value,label)
	else:
		close(value)


func run() -> void:
	var source: String = FileAccess.get_file_as_string(SUBSET_PATH)
	var subset: Variant = JSON.parse_string(source)
	if not check(subset is Dictionary and subset.get("schema","") == "cybersand.m5.common-subset.v1",
		"authenticated common subset schema"):
		quit(1)
		return
	check(subset.cases.size() == 3,"exact declared three original cases")
	for entry: Dictionary in subset.cases:
		common_case(entry,true)
		common_case(entry,false)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all completed common subset owner leases retired")
	print("M5_COMMON_SUBSET_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"common_registry_sha256":subset.common_registry_sha256,
		"scope":"three original identities, actual paired Registry fragmentation and selected mechanics; PARTIAL_COMPARISON / INCONCLUSIVE",
		"matched_execution_count":0,"original_case_count":405,"executed_original_ids":3}))
	quit(0 if failures.is_empty() else 1)
