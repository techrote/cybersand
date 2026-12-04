extends "res://backend_probe_base.gd"

# Supplemental production boundaries; the frozen donor probe remains unchanged.
const DT := 1.0 / 60.0

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("Pass one production fixture JSON path")
		quit(2)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	if not parsed is Dictionary:
		push_error("Invalid production fixture JSON")
		quit(2)
		return
	config = parsed
	var result: Dictionary = {}
	match str(config.get("case", "")):
		"authored_mass": result = authored_mass()
		"query_reuse": result = query_reuse()
		"ccd_dynamic": result = ccd_dynamic()
		_: failures.append("Unknown production fixture")
	cleanup()
	result["parameters"] = config
	result["failures"] = failures
	result["godot"] = Engine.get_version_info()
	print("RAPIER_PRODUCTION_BACKEND_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func _authored(rid: RID, mass: float, inertia: float, com: Vector2) -> void:
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, mass)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, inertia)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, com)

func authored_mass() -> Dictionary:
	make_space(0.0)
	var shape := rectangle(Vector2(2.0, 1.0))
	var rid := PhysicsServer2D.body_create()
	resources.append(rid)
	PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_add_shape(rid, shape)
	PhysicsServer2D.body_set_collision_layer(rid, 0)
	PhysicsServer2D.body_set_collision_mask(rid, 0)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, 0.0)
	var phase := str(config["phase"])
	var kind := str(config["input"])
	var mass := 2.0
	var inertia := 20.0
	var com := Vector2(0.5, -0.25)
	var angle := float(config.get("angle", 0.0))
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(angle, Vector2.ZERO))
	if phase != "post_attach":
		_authored(rid, mass, inertia, com)
	PhysicsServer2D.body_set_space(rid, space)
	var steps_before_input := 0
	if phase == "post_attach":
		_authored(rid, mass, inertia, com)
	if phase in ["awake_mutation", "sleeping_mutation", "replace_geometry"]:
		step(DT)
		steps_before_input += 1
		if phase == "sleeping_mutation":
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		if phase == "replace_geometry":
			var replacement := rectangle(Vector2(5.0, 1.0))
			PhysicsServer2D.body_set_shape(rid, 0, replacement)
		mass = 4.0
		inertia = 40.0
		com = Vector2(0.75, -0.5)
		_authored(rid, mass, inertia, com)
	if phase == "reattach":
		PhysicsServer2D.body_set_space(rid, RID())
		PhysicsServer2D.body_set_space(rid, space)
	var before := state_of(rid)
	var mass_before := mass_sample(rid)
	var impulse := Vector2(12.0, 4.0)
	var point := Vector2(3.0, 2.0)
	var torque := 7.0
	match kind:
		"central": PhysicsServer2D.body_apply_central_impulse(rid, impulse)
		"offset": PhysicsServer2D.body_apply_impulse(rid, impulse, point)
		"force": PhysicsServer2D.body_apply_force(rid, impulse / DT, point)
		"torque": PhysicsServer2D.body_apply_torque_impulse(rid, torque)
		_: failures.append("Unknown authored mass input")
	# This readback precedes all integration after the wrench or property mutation.
	var immediate := state_of(rid)
	var mass_immediate := mass_sample(rid)
	step(DT)
	return {"phase":phase,"input":kind,"mass":mass,"inertia":inertia,
		"com":[com.x,com.y],"angle":angle,"impulse":[impulse.x,impulse.y],
		"application_point":[point.x,point.y],"torque":torque,
		"steps_before_input":steps_before_input,"before":before,
		"mass_before":mass_before,"immediate":immediate,"mass_immediate":mass_immediate,
		"completed":state_of(rid),"completed_mass":mass_sample(rid)}

func _has_body(rid: RID, position: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = position
	for hit: Dictionary in PhysicsServer2D.space_get_direct_state(space).intersect_point(query, 32):
		if hit.get("rid", RID()) == rid:
			return true
	return false

func query_reuse() -> Dictionary:
	make_space(0.0)
	var count := int(config["count"])
	var shape := rectangle(Vector2(3.0, 3.0))
	var objects: Array[RID] = []
	for i in range(count):
		objects.append(body(shape, Vector2(float(i % 32) * 32.0, float(floori(i / 32.0)) * 80.0), false))
	step(DT)
	var manager := make_manager()
	if manager == null:
		return {}
	var rows: Array = []
	for iteration in range(24):
		var location := Vector2(0.0, -20.0 - float(iteration) * 10.0)
		PhysicsServer2D.body_set_state(objects[0], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, location))
		var before := export_bytes(manager)
		var start := Time.get_ticks_usec()
		var first := bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space))
		var first_us := Time.get_ticks_usec() - start
		var repeated: Array = []
		var repeats_ok := true
		for repeat in range(8):
			start = Time.get_ticks_usec()
			repeats_ok = bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space)) and repeats_ok
			repeated.append(Time.get_ticks_usec() - start)
		var current_hit := _has_body(objects[0], location)
		var old_absent := not _has_body(objects[0], Vector2.ZERO)
		var after := export_bytes(manager)
		rows.append({"iteration":iteration,"first":first,"repeats_ok":repeats_ok,
			"first_us":first_us,"repeat_us":repeated,"current_hit":current_hit,
			"old_absent":old_absent,"snapshot_unchanged":not before.is_empty() and before == after})
	var removed := objects[0]
	PhysicsServer2D.free_rid(removed)
	resources.erase(removed)
	var refreshed_after_retire := bool(ClassDB.class_call_static(SERVER, &"space_update_queries", space))
	var retired_absent := not _has_body(removed, Vector2(0.0, -250.0))
	manager.get_parent().free()
	return {"count":count,"rows":rows,"refreshed_after_retire":refreshed_after_retire,"retired_absent":retired_absent}

func ccd_dynamic() -> Dictionary:
	make_space(0.0)
	var target := body(rectangle(Vector2(2.0, 80.0)), Vector2(-250.0, float(config.get("target_y", 0.0))), bool(config.get("dynamic", true)), 1000000.0)
	var moving := body(circle(5.0), Vector2(-500.0, 0.0))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	PhysicsServer2D.body_set_state(target, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(moving, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(30000.0, 0.0))
	PhysicsServer2D.body_set_state(target, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(float(config.get("target_vx", 0.0)), float(config.get("target_vy", 0.0))))
	var free_control := body(circle(5.0), Vector2(-500.0, 100000.0))
	PhysicsServer2D.body_set_collision_layer(free_control, 0)
	PhysicsServer2D.body_set_collision_mask(free_control, 0)
	PhysicsServer2D.body_set_state(free_control, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(30000.0, 0.0))
	var before: Array = [state_of(moving),state_of(target)]
	step(DT)
	return {"before":before,"after":[state_of(moving),state_of(target)],"free_control":state_of(free_control),"dt":DT,
		"scope":"Actual Godot selected-line applicability; dynamic-target trajectories require independent interpretation"}
