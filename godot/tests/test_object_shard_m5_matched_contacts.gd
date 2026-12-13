extends "res://tests/test_object_shard_m5_micro_roster.gd"

const INPUT_PATH := "res://tests/fixtures/object_shard_m5_matched_contacts.json"


func paired_physical(rid: RID) -> Dictionary:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		shapes.append({"resource_id":str(shape.get_id()),"type":PhysicsServer2D.shape_get_type(shape),
			"half_extents":[half.x,half.y],"transform":[local.x.x,local.x.y,local.y.x,local.y.y,local.origin.x,local.origin.y]})
	var contacts: Array[String] = []
	if direct != null:
		for index: int in range(direct.get_contact_count()):
			contacts.append(str(direct.get_contact_collider(index).get_id()))
	var effective_com: Vector2 = direct.center_of_mass_local if direct != null else Vector2.ZERO
	var world_com: Vector2 = transform*com
	return {"resource_id":str(rid.get_id()),"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"direct_state_available":direct!=null,
		"pose":[transform.origin.x,transform.origin.y,transform.get_rotation()],
		"velocity":[velocity.x,velocity.y,PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),"com":[com.x,com.y],
		"world_com":[world_com.x,world_com.y],"effective_local_com":[effective_com.x,effective_com.y],
		"effective_inverse_mass":direct.inverse_mass if direct!=null else null,
		"effective_inverse_inertia":direct.inverse_inertia if direct!=null else null,
		"sleeping":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_SLEEPING),
		"contacts":contacts,"shapes":shapes,"layer":PhysicsServer2D.body_get_collision_layer(rid),
		"mask":PhysicsServer2D.body_get_collision_mask(rid),"ccd":PhysicsServer2D.body_get_continuous_collision_detection_mode(rid),
		"gravity_scale":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
		"friction":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_FRICTION),
		"bounce":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_BOUNCE),
		"linear_damp":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP),
		"angular_damp":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP),
		"linear_damp_mode":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE),
		"angular_damp_mode":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE)}


func full_payload(owner: RefCounted, id: int) -> Dictionary:
	var source: Dictionary = owner._find_material(id)
	return owner._m5_operation("inspect_full_payload",owner._material_bodies[id].node,
		{"id":id,"generation":int(source.generation)})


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
				check(world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"paired actual retained source")
	for point: Array in specification.cells:
		check(world.object_shard_edit_cell(Vector2i(specification.storage_origin[0]+point[0],
			specification.storage_origin[1]+point[1]),43,0,0,200).get("ok",false),"paired actual selected occupied material")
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


func finish_paired_fixture(value: Dictionary, specification: Dictionary, node: RigidBody2D, cut_index: int) -> Dictionary:
	var owner: RefCounted = value.owner
	var preparation: Dictionary = value.preparation
	var id: int = value.source_id
	if int(specification.launch_intervals)==1:
		var scale_before: float = node.gravity_scale
		node.gravity_scale = 0.0
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp = 0.0
		var actual: Dictionary = paired_physical(node.get_rid())
		var impulse := Vector2(specification.launch_linear[0],specification.launch_linear[1])*float(actual.mass)
		var torque: float = float(specification.launch_angular)*float(actual.inertia)
		var commands: Array[Dictionary] = [{"kind":"impulse","body_id":id,"impulse":impulse,"torque":torque}]
		preparation.launch = {"before":actual,"command":{"body_id":id,"impulse":[impulse.x,impulse.y],"torque":torque},
			"receipt":owner.run_material_interval(4,commands)}
		node.gravity_scale = scale_before
		preparation.launch["after"] = paired_physical(node.get_rid())
		if not check(preparation.launch.receipt.get("accepted",false) and owner._material_bodies.size()==1,
			"paired actual translating and rotating one-shot source launch"):
			return value
	preparation["before_cut"] = owner._find_material(id).duplicate(true)
	preparation["before_cut_physical"] = paired_physical(node.get_rid())
	preparation["cut"] = owner.request_material_action(id,cut_index,"erase")
	if not check(preparation.cut.get("ok",false) and owner.synchronize_population(false).get("accepted",false),
		"paired actual bridge destruction and selected geometry acknowledgement"):
		return value
	preparation["after_cut"] = owner._find_material(id).duplicate(true)
	preparation["after_cut_physical"] = paired_physical(node.get_rid())
	preparation["after_cut_payload"] = full_payload(owner,id)
	preparation["after_cut_inventory"] = complete_inventory(owner)
	value.valid = true
	return value


func paired_terrain(owner: RefCounted) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var ids: Array = owner._material_terrain.keys()
	ids.sort()
	for id: int in ids:
		var tile: Dictionary = owner._material_terrain[id]
		var actual: Dictionary = paired_physical(tile.node.get_rid())
		actual["id"] = id
		actual["revision"] = str(tile.revision)
		actual["digest"] = str(tile.digest)
		result.append(actual)
	return result


func paired_observation(value: Dictionary, rid: RID, target_id: int) -> Dictionary:
	var owner: RefCounted = value.owner
	var frame: Dictionary = owner.material_snapshot()
	var sources: Array[Dictionary] = []
	for source: Dictionary in frame.shards:
		if source.get("owns_inventory",false):
			sources.append(source.duplicate(true))
	return {"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
		"world_identity":str(owner.m5_status().world_identity),"space_id":str(owner._space.get_id()),
		"inventory":complete_inventory(owner),"full_shards":sources,"physical":paired_physical(rid),
		"retained_physical":paired_physical(owner._material_bodies[int(value.source_id)].node.get_rid()),
		"full_count":owner._material_bodies.size(),"target_full_id":str(target_id),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1)),
		"terrain_native":frame.terrain_chunks.duplicate(true)}


func paired_case(entry: Dictionary, compact: bool) -> void:
	var specification: Dictionary = entry.input
	var value: Dictionary = paired_fixture(specification)
	var owner: RefCounted = value.owner
	var record: Dictionary = {"case_id":specification.case_id,"input_sha256":entry.input_sha256,"input":specification,
		"representation":"compact" if compact else "full","preparation":value.preparation,
		"project_default_gravity":float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0)),
		"scope":"actual matching source preparation and selected backend; supplementary input, original405 statuses unchanged"}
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
		"paired exact actual Registry component capture"):
		record["failure"] = "actual component capture"
		records.append(record)
		close(value)
		return
	var rid: RID
	var target_id: int = 0
	if compact:
		var receipt: Dictionary = owner.request_m5_microfragment(source_id)
		record["admission"] = receipt.duplicate(true)
		if not check(receipt.get("accepted",false),"paired actual compact material admission"):
			record["failure"] = "compact admission"
			records.append(record)
			close(value)
			return
		rid = owner._m5_micro_destination._slots[int(receipt.transaction)].rid
	else:
		var receipt: Dictionary = owner.synchronize_population()
		record["admission"] = receipt.duplicate(true)
		if not check(receipt.get("accepted",false) and owner._material_bodies.size()==2,
			"paired ordinary full fragmentation through existing Registry"):
			record["failure"] = "ordinary full fragmentation"
			records.append(record)
			close(value)
			return
		for id: int in owner._material_bodies:
			if id!=source_id:
				target_id = id
				rid = owner._material_bodies[id].node.get_rid()
	record["initial"] = paired_observation(value,rid,target_id)
	record["initial_retained_payload"] = full_payload(owner,source_id)
	record["initial_target_payload"] = full_payload(owner,target_id) if target_id else {}
	record["initial_terrain"] = paired_terrain(owner)
	if not check(record.initial_retained_payload.get("accepted",false) and
		(target_id==0 or record.initial_target_payload.get("accepted",false)),"paired actual full schedule observations"):
		record["failure"] = "actual full payload readback unavailable"
		records.append(record)
		close(value)
		return
	var rows: Array[Dictionary] = []
	for interval: int in range(int(specification.native_intervals)):
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(int(specification.segments_per_interval))
		var elapsed: int = Time.get_ticks_usec()-started
		if not check(advanced.get("accepted",false),"paired shared native and mechanical continuation"):
			record["failure"] = {"interval":interval,"receipt":advanced,"native":owner.m5_status()}
			break
		var sample: Dictionary = paired_observation(value,rid,target_id)
		sample["interval_usec"] = elapsed
		rows.append(sample)
	record["rows"] = rows
	record["final"] = paired_observation(value,rid,target_id)
	record["final_retained_payload"] = full_payload(owner,source_id)
	record["final_target_payload"] = full_payload(owner,target_id) if target_id else {}
	record["final_terrain"] = paired_terrain(owner)
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["raw_resources_retired"] = helper==null or (helper._slots.is_empty() and helper._shapes.is_empty())
	records.append(record)


func run() -> void:
	var selected: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT_PATH))
	if not check(selected is Dictionary and selected.get("schema","")=="cybersand.m5.paired-actual-contact-inputs.v1",
		"registered supplementary paired contact inputs"):
		quit(1)
		return
	for entry: Dictionary in selected.cases:
		paired_case(entry,false)
		paired_case(entry,true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"paired actual owners retired")
	print("M5_RENAISSANCE_MATCHED_CONTACTS_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"original405_matched_execution_count":0},"",true,true))
	quit(0 if failures.is_empty() else 1)
