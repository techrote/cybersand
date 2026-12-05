extends "res://tests/test_object_shard_m5_destruction_tools.gd"

## Gravity, contact and a continuing loaded cut through the actual workshop.
func crumble_snapshot() -> Dictionary:
	var result: Dictionary = tool_snapshot()
	var motion_rows: Array[Dictionary] = []
	for id: Variant in workshop._owner._material_bodies:
		var node: RigidBody2D = workshop._owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
		var contacts: Array[String] = []
		if direct != null:
			for index: int in range(direct.get_contact_count()):
				contacts.append(str(direct.get_contact_collider(index).get_id()))
		var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
		motion_rows.append({"id":str(id),"resource_id":str(rid.get_id()),
			"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"pose":[transform.origin.x,transform.origin.y,transform.get_rotation()],
			"velocity":[velocity.x,velocity.y,PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
			"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
			"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),
			"com":[com.x,com.y],"gravity_scale":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE),
			"direct_state_available":direct != null,
			"effective_inverse_mass":direct.inverse_mass if direct != null else 0.0,
			"effective_inverse_inertia":direct.inverse_inertia if direct != null else 0.0,
			"effective_local_com":[direct.center_of_mass_local.x,direct.center_of_mass_local.y] if direct != null else [],
			"contacts":contacts})
	var terrain: Array[String] = []
	for row: Dictionary in workshop._owner._material_terrain.values():
		terrain.append(str(row.node.get_rid().get_id()))
	result["full_motion"] = motion_rows
	result["terrain_resources"] = terrain
	return result


func crumble_intervals(destination: Array[Dictionary], count: int) -> bool:
	for index: int in range(count):
		var tick: int = workshop._world.get_tick_index()
		workshop._single_interval()
		if not check(not workshop._stopped and workshop._world.get_tick_index()==tick+1,
			"actual gravity workshop completes one shared interval"):
			return false
		destination.append(crumble_snapshot())
	return true


func actual_crumble() -> void:
	workshop = Workshop.instantiate()
	workshop._scenario = 10
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._paused = true
	workshop._segments = 4
	tool_evidence = {"case_id":"M5-R13-gravity-brick-crumble-001","events":[],"interval_blocks":[],
		"scope":"actual gravity-driven sixteen-body workshop; one loaded cut and compact release; no physical-equivalence claim"}
	if not check(not workshop._stopped and workshop._owner != null,"actual gravity scenario initializes"):
		return
	expected_tools = complete_inventory(workshop._owner).complete_material_counts.duplicate()
	tool_evidence["initial"] = crumble_snapshot()
	check(expected_tools[43]==816 and expected_tools[1]==2048,"actual authored sixteen masonry blocks and floor")
	var parent_id: int = -1
	var parent_origin := Vector2(INF,-INF)
	for id: Variant in workshop._owner._material_bodies:
		var node: RigidBody2D = workshop._owner._material_bodies[id].node
		if node.position.y > parent_origin.y or (node.position.y==parent_origin.y and node.position.x<parent_origin.x):
			parent_id = int(id)
			parent_origin = node.position
	tool_evidence["parent_id"] = str(parent_id)
	var falling: Array[Dictionary] = []
	if not crumble_intervals(falling,90):
		tool_evidence["falling"] = falling
		return
	tool_evidence["falling"] = falling
	tool_evidence["before_cut"] = crumble_snapshot()
	if not tool_cut(parent_id,"actual-loaded-bottom-cut") or not tool_route(parent_id,true,"actual-loaded-compact-release"):
		return
	var continuing: Array[Dictionary] = []
	if not crumble_intervals(continuing,90):
		tool_evidence["continuing"] = continuing
		return
	tool_evidence["continuing"] = continuing
	tool_evidence["final"] = crumble_snapshot()
	var owner: RefCounted = workshop._owner
	var helper: RefCounted = owner._m5_micro_destination
	tool_evidence["owner_retired"] = workshop._retire_world()
	tool_evidence["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	tool_evidence["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	check(tool_evidence.owner_retired and tool_evidence.helper_resources_retired,"actual loaded compact owner disposes all resources")
	workshop.queue_free()


func run() -> void:
	actual_crumble()
	if is_instance_valid(workshop) and workshop._owner != null:
		tool_evidence["failure_status"] = workshop._owner.m5_status().duplicate(true)
		tool_evidence["failure_notice"] = workshop._notice.text
		tool_evidence["failure_interval"] = workshop._owner.interval_status().duplicate(true)
		tool_evidence["failure_native"] = workshop._world.mechanical_interval_status().duplicate(true)
		tool_evidence["failure_snapshot"] = crumble_snapshot()
		workshop._retire_world()
		workshop.queue_free()
	records.append(tool_evidence)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"gravity workshop leaves no selected mechanical-space lease")
	print("M5_RENAISSANCE_CRUMBLE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records},"",true,true))
	quit(0 if failures.is_empty() else 1)
