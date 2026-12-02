extends SceneTree

# RAPIER-RENAISSANCE-001: isolated RID-level apparatus. No CyberSand scene,
# cellular worker, player assistance, or production settings are loaded here.
const SERVER: StringName = &"RapierPhysicsServer2D"
var config: Dictionary = {}
var failures: Array[String] = []
var resources: Array[RID] = []
var space: RID

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("Pass exactly one experiment JSON path after --")
		quit(2)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(arguments[0]))
	if not parsed is Dictionary:
		push_error("Invalid experiment JSON")
		quit(2)
		return
	config = parsed
	if not ClassDB.class_exists(SERVER) or not ClassDB.class_has_method(SERVER, &"space_step"):
		push_error("Rapier manual-step server unavailable")
		quit(2)
		return
	if not OS.get_environment("GODOT_RAPIER_NUM_THREADS").is_empty() and not ProjectSettings.has_setting("physics/rapier/solver/num_threads"):
		push_error("This addon does not expose the modern thread-count override; use the automatic baseline arm.")
		quit(2)
		return
	var result: Dictionary = {}
	match str(config.get("case", "capabilities")):
		"capabilities": result = capabilities()
		"freefall": result = freefall()
		"mass_inertia": result = mass_inertia()
		"rest", "stack": result = rest_stack()
		"friction": result = friction_slide()
		"restitution": result = restitution_drop()
		"contact_semantics": result = contact_semantics()
		"query_mutations": result = query_mutations()
		"query_transition": result = query_transition()
		"query_one_way_child": result = query_one_way_child()
		"query_refresh_trace": result = query_refresh_trace()
		"ghost_collision": result = ghost_collision()
		"compound_mutation_cost": result = compound_mutation_cost()
		"ccd": result = ccd_sweep()
		"spring": result = spring_response()
		"pin_motor": result = pin_motor()
		_: failures.append("Unknown experiment case")
	result["schema_version"] = 1
	result["experiment"] = "RAPIER-RENAISSANCE-001"
	result["case"] = config.get("case", "capabilities")
	result["parameters"] = config
	result["failures"] = failures
	result["godot"] = Engine.get_version_info()
	result["layer"] = "godot-addon-rid"
	result["thread_override_supported"] = ProjectSettings.has_setting("physics/rapier/solver/num_threads")
	result["thread_environment"] = OS.get_environment("GODOT_RAPIER_NUM_THREADS")
	result["thread_name_counts"] = thread_inventory()
	print("RAPIER_RESEARCH_JSON ", JSON.stringify(result))
	cleanup()
	quit(0 if failures.is_empty() else 1)

func capabilities() -> Dictionary:
	var methods: Array[String] = []
	for method: Dictionary in ClassDB.class_get_method_list(SERVER, true):
		methods.append(str(method.name))
	methods.sort()
	var settings: Dictionary = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(property.name)
		if key.begins_with("physics/rapier/"):
			settings[key] = ProjectSettings.get_setting(key)
	return {"server_methods": methods, "rapier_settings": settings,
		"server_class": PhysicsServer2D.get_class(),
		"server_selected": ProjectSettings.get_setting("physics/2d/physics_engine"),
		"os_processor_count": OS.get_processor_count(),
		"thread_environment": OS.get_environment("GODOT_RAPIER_NUM_THREADS")}

func thread_inventory() -> Dictionary:
	var counts: Dictionary = {}
	if OS.get_name() != "Linux": return counts
	for name: String in DirAccess.get_directories_at("/proc/self/task"):
		var file := FileAccess.open("/proc/self/task/" + name + "/comm", FileAccess.READ)
		var thread_name := file.get_line().strip_edges() if file else "<unreadable>"
		if thread_name.is_empty(): thread_name = "<empty-procfs-read>"
		counts[thread_name] = int(counts.get(thread_name, 0)) + 1
	return counts

func statistics(values: Array) -> Dictionary:
	if values.is_empty():
		return {"count": 0}
	var ordered: Array = values.duplicate()
	ordered.sort()
	var total: float = 0.0
	for value: float in values:
		total += value
	return {"count": values.size(), "mean": total / values.size(),
		"median": percentile(ordered, 0.5), "p95": percentile(ordered, 0.95),
		"p99": percentile(ordered, 0.99), "min": ordered[0],
		"worst": ordered[-1], "percentile_method": "linear interpolation (n-1)*q"}

func percentile(ordered: Array, quantile: float) -> float:
	var index := (ordered.size() - 1) * quantile
	var low := int(floor(index))
	var high := int(ceil(index))
	return lerpf(float(ordered[low]), float(ordered[high]), index - low)

func state_of(rid: RID) -> Array:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = velocity_of(rid)
	var omega: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	if not transform.origin.is_finite() or not velocity.is_finite() or not is_finite(omega):
		failures.append("Non-finite rigid-body state")
	return [transform.origin.x, transform.origin.y, transform.get_rotation(),
		velocity.x, velocity.y, omega,
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)]

func contact_of(rid: RID) -> Dictionary:
	var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", rid)
	var friction: float = ClassDB.class_call_static(SERVER, &"body_get_total_friction_impulse", rid)
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	return {"normal_impulse": [impulse.x, impulse.y], "friction_magnitude": friction,
		"reported_count": state.get_contact_count() if state else -1}

func freefall() -> Dictionary:
	var gravity := float(config.get("gravity", 980.0))
	var dt := float(config.get("dt", 1.0 / 60.0))
	var steps := int(config.get("steps", 120))
	make_space(gravity)
	var moving := body(rectangle(Vector2(5.0, 5.0)), Vector2.ZERO, true, float(config.get("mass", 1.0)))
	var times: Array = []
	var trace: Array = []
	for index: int in range(steps):
		times.append(step(dt))
		trace.append(state_of(moving))
	var duration := dt * steps
	return {"final_state": state_of(moving), "step_us": statistics(times),
		"ideal_constant_acceleration": {"vy": gravity * duration, "y": 0.5 * gravity * duration * duration},
		"trace_sha256": JSON.stringify(trace).sha256_text(), "simulation_seconds": duration,
		"trace": trace if config.get("keep_trace", false) else []}

func mass_inertia() -> Dictionary:
	make_space(0.0)
	var mass := float(config.get("mass", 2.0))
	var width := float(config.get("width", 20.0))
	var height := float(config.get("height", 10.0))
	var moving := body(rectangle(Vector2(width, height) * 0.5), Vector2.ZERO, true, mass)
	step(1.0 / 60.0)
	var direct := PhysicsServer2D.body_get_direct_state(moving)
	var measured_inverse_mass: float = direct.inverse_mass
	var measured_inverse_inertia: float = direct.inverse_inertia
	var impulse := Vector2(float(config.get("impulse_x", 10.0)), 0.0)
	var offset := Vector2(0.0, float(config.get("offset_y", 5.0)))
	PhysicsServer2D.body_apply_impulse(moving, impulse, offset)
	var immediate := state_of(moving)
	step(1.0 / 60.0)
	var expected_inertia := mass * (width * width + height * height) / 12.0
	return {"measured_inverse_mass": measured_inverse_mass,
		"measured_inverse_inertia": measured_inverse_inertia,
		"analytic_rectangle_inertia": expected_inertia,
		"analytic_vx": impulse.x / mass,
		"analytic_omega": offset.cross(impulse) / expected_inertia,
		"immediate_after_impulse": immediate, "after_one_step": state_of(moving)}

func rest_stack() -> Dictionary:
	var scale := float(config.get("scale", 1.0))
	var gravity := float(config.get("gravity", 980.0)) * scale
	var dt := float(config.get("dt", 1.0 / 60.0))
	var steps := int(config.get("steps", 1200))
	var warmup := int(config.get("warmup", 600))
	var count := int(config.get("count", 1 if config.get("case") == "rest" else 16))
	var half := float(config.get("half_extent", 5.0)) * scale
	var floor_top := 100.0 * scale
	make_space(gravity)
	body(rectangle(Vector2(1000.0, 5.0) * scale), Vector2(0.0, floor_top + 5.0 * scale), false)
	var shape := rectangle(Vector2(half, half))
	var bodies: Array[RID] = []
	var random := RandomNumberGenerator.new()
	random.seed = int(config.get("seed", 3721))
	for index: int in range(count):
		var offset := random.randf_range(-0.1, 0.1) * scale if count > 1 else 0.0
		bodies.append(body(shape, Vector2(offset, floor_top - half - index * half * 2.0 - 20.0 * scale),
			true, float(config.get("mass", 1.0))))
	var step_times: Array = []
	var speed: Array = []
	var penetration: Array = []
	var awake: Array = []
	var normal_impulse: Array = []
	var trace: Array = []
	var first_sleep := -1
	var min_y := 1.0e30
	var max_y := -1.0e30
	for index: int in range(steps):
		var elapsed := step(dt)
		var states: Array = []
		var maximum_speed := 0.0
		var awake_count := 0
		for rid: RID in bodies:
			var state := state_of(rid)
			states.append(state)
			maximum_speed = maxf(maximum_speed, Vector2(state[3], state[4]).length())
			if not state[6]: awake_count += 1
		if awake_count == 0 and first_sleep < 0:
			first_sleep = index + 1
		trace.append(states)
		if index >= warmup:
			step_times.append(elapsed)
			speed.append(maximum_speed)
			awake.append(awake_count)
			var base_y: float = states[0][1]
			penetration.append(base_y + half - floor_top)
			min_y = minf(min_y, base_y)
			max_y = maxf(max_y, base_y)
			var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", bodies[0])
			normal_impulse.append(-impulse.y)
		if index % 300 == 0:
			print("RAPIER_RESEARCH_PROGRESS ", index)
	return {"step_us": statistics(step_times), "tail_max_body_speed": statistics(speed),
		"tail_base_penetration": statistics(penetration), "tail_awake_bodies": statistics(awake),
		"tail_base_normal_impulse": statistics(normal_impulse), "first_all_sleep_step": first_sleep,
		"tail_base_y_range": max_y - min_y, "final_states": trace[-1],
		"final_base_contacts": contact_of(bodies[0]),
		"trace_sha256": JSON.stringify(trace).sha256_text(),
		"simulation_seconds": steps * dt, "warmup_steps": warmup,
		"trace": trace if config.get("keep_trace", false) else []}

func friction_slide() -> Dictionary:
	var dt := float(config.get("dt", 1.0 / 60.0))
	var steps := int(config.get("steps", 360))
	var gravity := float(config.get("gravity", 980.0))
	make_space(gravity)
	var ground := body(rectangle(Vector2(2000.0, 5.0)), Vector2(0.0, 105.0), false)
	PhysicsServer2D.body_set_param(ground, PhysicsServer2D.BODY_PARAM_FRICTION, float(config.get("floor_friction", 0.5)))
	var moving := body(rectangle(Vector2(5.0, 5.0)), Vector2(0.0, 95.0), true, float(config.get("mass", 1.0)))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(float(config.get("speed", 100.0)), 0.0))
	var times: Array = []
	var trace: Array = []
	var impulse_sum := 0.0
	var stop_step := -1
	for index: int in range(steps):
		times.append(step(dt))
		var state := state_of(moving)
		var contact := contact_of(moving)
		trace.append({"state": state, "contact": contact})
		impulse_sum += float(contact.friction_magnitude)
		if absf(state[3]) < 0.01 and stop_step < 0:
			stop_step = index + 1
	return {"step_us": statistics(times), "stop_step": stop_step,
		"distance": position_of(moving).x, "friction_magnitude_sum": impulse_sum,
		"final_state": state_of(moving), "trace_sha256": JSON.stringify(trace).sha256_text(),
		"trace": trace if config.get("keep_trace", false) else []}

func restitution_drop() -> Dictionary:
	var dt := float(config.get("dt", 1.0 / 120.0))
	var steps := int(config.get("steps", 360))
	make_space(float(config.get("gravity", 980.0)))
	var ground := body(rectangle(Vector2(500.0, 5.0)), Vector2(0.0, 105.0), false)
	PhysicsServer2D.body_set_param(ground, PhysicsServer2D.BODY_PARAM_BOUNCE, 0.0)
	var moving := body(circle(5.0), Vector2(0.0, 5.0))
	var trace: Array = []
	var times: Array = []
	var first_collision_step := -1
	var incoming_speed := 0.0
	var outgoing_speed := 0.0
	var previous_velocity := 0.0
	var apex_after_bounce := 100.0
	for index: int in range(steps):
		times.append(step(dt))
		var state := state_of(moving)
		var contact := contact_of(moving)
		trace.append({"state": state, "contact": contact})
		if first_collision_step < 0 and previous_velocity > 0.0 and state[4] <= 0.0:
			first_collision_step = index + 1
			incoming_speed = previous_velocity
			outgoing_speed = -float(state[4])
		if first_collision_step > 0:
			apex_after_bounce = minf(apex_after_bounce, state[1])
		previous_velocity = state[4]
	return {"step_us": statistics(times), "first_collision_step": first_collision_step,
		"incoming_speed_previous_step": incoming_speed, "outgoing_speed_collision_step": outgoing_speed,
		"observed_restitution_ratio": outgoing_speed / incoming_speed if incoming_speed > 0.0 else null,
		"apex_y_after_first_bounce": apex_after_bounce,
		"trace_sha256": JSON.stringify(trace).sha256_text(), "final_state": state_of(moving),
		"trace": trace if config.get("keep_trace", false) else []}

func contact_semantics() -> Dictionary:
	var dt := float(config.get("dt", 1.0 / 60.0))
	var gravity := float(config.get("gravity", 980.0))
	var mass := float(config.get("mass", 1.0))
	make_space(gravity)
	body(rectangle(Vector2(500.0, 5.0)), Vector2(0.0, 105.0), false)
	var moving := body(rectangle(Vector2(5.0, 5.0)), Vector2(0.0, 95.0), true, mass)
	var records: Array = []
	for index: int in range(240):
		step(dt)
		if index in [0, 1, 2, 15, 30, 60, 120, 239]:
			records.append({"phase": "settle", "step": index + 1, "dt": dt,
				"state": state_of(moving), "contact": contact_of(moving)})
	for index: int in range(4):
		step(dt * 0.5)
		records.append({"phase": "sleeping_half_dt", "step": index + 1, "dt": dt * 0.5,
			"state": state_of(moving), "contact": contact_of(moving)})
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	for index: int in range(4):
		step(dt * 0.5)
		records.append({"phase": "awake_half_dt", "step": index + 1, "dt": dt * 0.5,
			"state": state_of(moving), "contact": contact_of(moving)})
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_SLEEPING, true)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 0.0)
	for index: int in range(4):
		step(dt)
		records.append({"phase": "sleeping_zero_gravity", "step": index + 1, "dt": dt,
			"state": state_of(moving), "contact": contact_of(moving)})
	return {"records": records, "analytic_awake_normal_impulse": mass * gravity * dt,
		"analytic_awake_normal_impulse_half_dt": mass * gravity * dt * 0.5,
		"interpretation_scope": "Inspect sleeping state and last solver participation before dividing cached impulses by delta."}

func query_at(position: Vector2, radius: float = 1.0) -> Array:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, position)
	var hits := PhysicsServer2D.space_get_direct_state(space).intersect_shape(query, 64)
	var indices: Array = []
	for hit: Dictionary in hits:
		indices.append(int(hit.shape))
	indices.sort()
	return indices

func query_mutations() -> Dictionary:
	make_space(0.0)
	var shared := rectangle(Vector2(5.0, 5.0))
	body(shared, Vector2(-500.0, 0.0), false)
	step(1.0 / 60.0)
	var update_available := ClassDB.class_has_method(SERVER, &"space_update_queries") and bool(config.get("refresh_queries", true))
	var records: Array = []
	var moving := body(shared, Vector2(200.0, 0.0), false)
	query_phases(records, "added_body", [Vector2(200.0, 0.0)], update_available)
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(300.0, 0.0)))
	query_phases(records, "moved_body", [Vector2(200.0, 0.0), Vector2(300.0, 0.0)], update_available)
	PhysicsServer2D.body_add_shape(moving, shared, Transform2D(0.0, Vector2(20.0, 0.0)))
	query_phases(records, "add_compound_child", [Vector2(300.0, 0.0), Vector2(320.0, 0.0)], update_available)
	PhysicsServer2D.body_set_shape_transform(moving, 1, Transform2D(0.0, Vector2(40.0, 0.0)))
	query_phases(records, "move_compound_child", [Vector2(320.0, 0.0), Vector2(340.0, 0.0)], update_available)
	PhysicsServer2D.shape_set_data(shared, Vector2(12.0, 5.0))
	query_phases(records, "resize_shared_resource", [Vector2(-490.0, 0.0), Vector2(310.0, 0.0), Vector2(350.0, 0.0)], update_available)
	PhysicsServer2D.body_remove_shape(moving, 0)
	query_phases(records, "remove_first_compound_child", [Vector2(300.0, 0.0), Vector2(340.0, 0.0)], update_available)
	PhysicsServer2D.body_clear_shapes(moving)
	PhysicsServer2D.body_add_shape(moving, shared, Transform2D(0.0, Vector2(60.0, 0.0)))
	query_phases(records, "clear_readd_compound", [Vector2(340.0, 0.0), Vector2(360.0, 0.0)], update_available)
	PhysicsServer2D.free_rid(moving)
	resources.erase(moving)
	var replacement := body(shared, Vector2(400.0, 0.0), false)
	query_phases(records, "free_and_reuse", [Vector2(360.0, 0.0), Vector2(400.0, 0.0)], update_available)
	return {"update_queries_available": update_available, "records": records,
		"replacement_shape_count": PhysicsServer2D.body_get_shape_count(replacement)}

func shape_topology(rid: RID) -> Array:
	var result: Array = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var transform := PhysicsServer2D.body_get_shape_transform(rid, index)
		var shape := PhysicsServer2D.body_get_shape(rid, index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		result.append({"index": index, "x": transform.origin.x, "y": transform.origin.y,
			"shape_rid": shape.get_id(), "half_extents": [half.x, half.y]})
	return result

func query_details_at(position: Vector2, subject: RID) -> Array:
	var shape := CircleShape2D.new()
	shape.radius = 1.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, position)
	var result: Array = []
	for hit: Dictionary in PhysicsServer2D.space_get_direct_state(space).intersect_shape(query, 64):
		var rid: RID = hit.rid
		result.append({"body_rid": rid.get_id(), "subject_rid_matches": rid == subject, "shape_index": hit.shape})
	return result

func query_snapshot(subject: RID, probes: Array, label: String) -> Dictionary:
	var queries: Array = []
	for probe: Vector2 in probes:
		queries.append({"probe": [probe.x, probe.y], "hits": query_details_at(probe, subject)})
	return {"phase": label, "subject_rid": subject.get_id(),
		"shape_count": PhysicsServer2D.body_get_shape_count(subject),
		"topology": shape_topology(subject), "queries": queries}

func query_transition() -> Dictionary:
	make_space(0.0)
	var shared := rectangle(Vector2(5.0, 5.0))
	var moving := body(shared, Vector2.ZERO, false)
	var shape_count := int(config.get("shape_count", 2))
	for index: int in range(1, shape_count):
		var shape := shared if bool(config.get("shared_resource", true)) else rectangle(Vector2(5.0, 5.0))
		PhysicsServer2D.body_add_shape(moving, shape, Transform2D(0.0, Vector2(index * 40.0, 0.0)))
	step(1.0 / 60.0)
	var before: Array = []
	var probes: Array = []
	for index: int in range(shape_count):
		probes.append(Vector2(index * 40.0, 0.0))
		before.append(query_at(probes[-1]))
	var snapshots: Array = [query_snapshot(moving, probes, "before_remove")]
	PhysicsServer2D.body_remove_shape(moving, int(config.get("remove_index", 0)))
	snapshots.append(query_snapshot(moving, probes, "after_remove_before_flush"))
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	snapshots.append(query_snapshot(moving, probes, "after_flush"))
	if ClassDB.class_has_method(SERVER, &"space_update_queries") and bool(config.get("refresh_queries", true)):
		ClassDB.class_call_static(SERVER, &"space_update_queries", space)
		snapshots.append(query_snapshot(moving, probes, "after_update"))
	step(1.0 / 60.0)
	snapshots.append(query_snapshot(moving, probes, "after_one_step"))
	var records: Array = []
	var after_five_steps: Array = []
	for index: int in range(5): step(1.0 / 60.0)
	for probe: Vector2 in probes: after_five_steps.append(query_at(probe))
	snapshots.append(query_snapshot(moving, probes, "after_five_more_steps"))
	PhysicsServer2D.free_rid(moving)
	resources.erase(moving)
	step(1.0 / 60.0)
	var after_free: Array = []
	for probe: Vector2 in probes: after_free.append(query_at(probe))
	return {"before_remove": before, "records": records, "snapshots": snapshots,
		"after_five_more_steps": after_five_steps, "after_body_free_and_step": after_free}

func ghost_collision() -> Dictionary:
	make_space(980.0)
	var first := rectangle(Vector2(5.0, 5.0))
	var second := rectangle(Vector2(5.0, 5.0))
	var terrain := body(first, Vector2(0.0, 100.0), false)
	PhysicsServer2D.body_add_shape(terrain, second, Transform2D(0.0, Vector2(40.0, 0.0)))
	step(1.0 / 60.0)
	var remove_index := int(config.get("remove_index", 0))
	PhysicsServer2D.body_remove_shape(terrain, remove_index)
	step(1.0 / 60.0)
	var drops: Array[RID] = []
	for x: float in [0.0, 40.0]:
		var moving := body(circle(2.0), Vector2(x, 60.0))
		PhysicsServer2D.body_set_continuous_collision_detection_mode(moving, PhysicsServer2D.CCD_MODE_CAST_SHAPE)
		drops.append(moving)
	var checkpoints: Array = []
	var impulse_peaks: Array = [0.0, 0.0]
	for index: int in range(180):
		step(1.0 / 60.0)
		for child: int in range(2):
			var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", drops[child])
			impulse_peaks[child] = maxf(impulse_peaks[child], impulse.length())
		if index % 15 == 0 or index == 179:
			checkpoints.append({"step": index + 1, "left": state_of(drops[0]), "right": state_of(drops[1]),
				"left_contact": contact_of(drops[0]), "right_contact": contact_of(drops[1])})
	return {"removed_index": remove_index, "remaining_topology": shape_topology(terrain),
		"left_final": state_of(drops[0]), "right_final": state_of(drops[1]),
		"contact_impulse_peaks": impulse_peaks, "checkpoints": checkpoints,
		"removed_footprint_supports_body": position_of(drops[remove_index]).y < 150.0,
		"retained_footprint_supports_body": position_of(drops[1 - remove_index]).y < 150.0}

func query_one_way_child() -> Dictionary:
	make_space(0.0)
	var shapes: Array[RID] = [rectangle(Vector2(5.0, 5.0)), rectangle(Vector2(5.0, 5.0)), rectangle(Vector2(5.0, 5.0))]
	var replacement := rectangle(Vector2(15.0, 5.0))
	var terrain := body(shapes[0], Vector2.ZERO, false)
	PhysicsServer2D.body_add_shape(terrain, shapes[1], Transform2D(0.0, Vector2(40.0, 0.0)))
	PhysicsServer2D.body_add_shape(terrain, shapes[2], Transform2D(0.0, Vector2(80.0, 0.0)))
	PhysicsServer2D.body_set_shape_as_one_way_collision(terrain, 2, true, 1.0)
	step(1.0 / 60.0)
	var probes: Array = [Vector2(0.0, 0.0), Vector2(40.0, 0.0), Vector2(80.0, 0.0), Vector2(92.0, 0.0)]
	var snapshots: Array = [query_snapshot(terrain, probes, "before_mutation")]
	match str(config.get("mutation", "resize")):
		"resize": PhysicsServer2D.shape_set_data(shapes[2], Vector2(15.0, 5.0))
		"replace": PhysicsServer2D.body_set_shape(terrain, 2, replacement)
		"remove": PhysicsServer2D.body_remove_shape(terrain, 2)
		_: failures.append("Unknown one-way mutation")
	snapshots.append(query_snapshot(terrain, probes, "after_mutation"))
	if bool(config.get("refresh_queries", false)) and ClassDB.class_has_method(SERVER, &"space_update_queries"):
		ClassDB.class_call_static(SERVER, &"space_update_queries", space)
		snapshots.append(query_snapshot(terrain, probes, "after_update"))
	for index: int in range(6): step(1.0 / 60.0)
	snapshots.append(query_snapshot(terrain, probes, "after_six_steps"))
	return {"snapshots": snapshots}

func compound_mutation_cost() -> Dictionary:
	var count := int(config.get("shape_count", 256))
	var cycles := int(config.get("cycles", 30))
	var mode := str(config.get("mutation", "replace_one"))
	make_space(980.0)
	var shapes: Array[RID] = []
	var transforms: Array[Transform2D] = []
	var terrain := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(terrain, PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_set_space(terrain, space)
	var setup_start := Time.get_ticks_usec()
	for index: int in range(count):
		shapes.append(rectangle(Vector2(5.0, 5.0)))
		transforms.append(Transform2D(0.0, Vector2((index % 32) * 12.0, 100.0 + (index / 32) * 12.0)))
		PhysicsServer2D.body_add_shape(terrain, shapes[-1], transforms[-1])
	resources.append(terrain)
	var setup_us := Time.get_ticks_usec() - setup_start
	var moving := body(rectangle(Vector2(2.0, 2.0)), Vector2(0.0, 90.0))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	for index: int in range(int(config.get("warmup", 120))): step(1.0 / 60.0)
	var timings_mutation: Array = []
	var timings_step: Array = []
	var timings_refresh: Array = []
	var speeds: Array = []
	var impulses: Array = []
	var positions: Array = []
	var timings_query: Array = []
	var records: Array = []
	var refresh := bool(config.get("refresh_queries", false)) and ClassDB.class_has_method(SERVER, &"space_update_queries")
	for cycle: int in range(cycles):
		if mode not in ["identical", "replace_same", "clear_same"]:
			transforms[-1].origin.y += 1.0 if cycle % 2 == 0 else -1.0
		var start := Time.get_ticks_usec()
		match mode:
			"replace_one", "replace_same":
				PhysicsServer2D.body_remove_shape(terrain, count - 1)
				PhysicsServer2D.body_add_shape(terrain, shapes[-1], transforms[-1])
			"clear_rebuild", "clear_same":
				PhysicsServer2D.body_clear_shapes(terrain)
				for index: int in range(count):
					PhysicsServer2D.body_add_shape(terrain, shapes[index], transforms[index])
			"move_one":
				PhysicsServer2D.body_set_shape_transform(terrain, count - 1, transforms[-1])
			"identical":
				pass
			_:
				failures.append("Unknown compound mutation mode")
		var mutation_us := Time.get_ticks_usec() - start
		var refresh_us := 0
		if refresh:
			start = Time.get_ticks_usec()
			ClassDB.class_call_static(SERVER, &"space_update_queries", space)
			refresh_us = Time.get_ticks_usec() - start
		var step_us := step(1.0 / 60.0)
		var impulse: Vector2 = ClassDB.class_call_static(SERVER, &"body_get_total_contact_impulse", moving)
		timings_mutation.append(mutation_us)
		timings_step.append(step_us)
		timings_refresh.append(refresh_us)
		speeds.append(velocity_of(moving).length())
		impulses.append(-impulse.y)
		positions.append(position_of(moving).y)
		start = Time.get_ticks_usec()
		var query_hits := query_at(transforms[-1].origin, 0.1)
		var query_us := Time.get_ticks_usec() - start
		timings_query.append(query_us)
		records.append({"cycle": cycle, "mutation_us": mutation_us, "refresh_us": refresh_us,
			"step_us": step_us, "rest_body": state_of(moving), "normal_impulse": -impulse.y,
			"query_us": query_us, "query_indices_at_mutated_center": query_hits,
			"shape_count": PhysicsServer2D.body_get_shape_count(terrain)})
		if query_hits != [count - 1]:
			failures.append("Query topology mismatch after mutation; stopped further cycles")
			break
		if cycle % 5 == 0: print("RAPIER_RESEARCH_PROGRESS mutation ", cycle)
	return {"initial_shape_install_us": setup_us, "mutation_us": statistics(timings_mutation),
		"step_us": statistics(timings_step), "refresh_us": statistics(timings_refresh),
		"query_us": statistics(timings_query),
		"rest_body_speed": statistics(speeds), "rest_body_y": statistics(positions),
		"rest_body_normal_impulse": statistics(impulses), "records": records,
		"refresh_executed": refresh, "remaining_shape_count": PhysicsServer2D.body_get_shape_count(terrain)}

func query_refresh_trace() -> Dictionary:
	var refresh := bool(config.get("refresh_queries", false))
	if refresh and not ClassDB.class_has_method(SERVER, &"space_update_queries"):
		failures.append("Requested query refresh is unavailable in this addon")
		return {}
	make_space(980.0)
	var floor_shape := rectangle(Vector2(300.0, 5.0))
	body(floor_shape, Vector2(0.0, 105.0), false)
	var moving: Array[RID] = []
	for index: int in range(3):
		moving.append(body(rectangle(Vector2(5.0, 5.0)), Vector2((index - 1) * 20.0, 60.0)))
	var distant := body(rectangle(Vector2(5.0, 5.0)), Vector2(200.0, 0.0), false)
	var trace: Array = []
	var query_records: Array = []
	var refresh_times: Array = []
	var step_times: Array = []
	var dt := float(config.get("dt", 1.0 / 60.0))
	for index: int in range(int(config.get("steps", 180))):
		if index == 30:
			PhysicsServer2D.body_set_state(moving[0], PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(-20.0, 50.0)))
		if index == 60:
			PhysicsServer2D.body_set_state(distant, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(160.0, 0.0)))
		if index == 90:
			PhysicsServer2D.shape_set_data(floor_shape, Vector2(320.0, 5.0))
		var record: Dictionary = {"step": index + 1}
		if index in [0, 30, 60, 90]:
			record["before"] = [query_details_at(Vector2(-20.0, 50.0), moving[0]), query_details_at(Vector2(160.0, 0.0), distant), query_details_at(Vector2(200.0, 0.0), distant)]
		if refresh:
			var started := Time.get_ticks_usec()
			ClassDB.class_call_static(SERVER, &"space_update_queries", space)
			refresh_times.append(Time.get_ticks_usec() - started)
		if index in [0, 30, 60, 90]:
			record["after_optional_refresh"] = [query_details_at(Vector2(-20.0, 50.0), moving[0]), query_details_at(Vector2(160.0, 0.0), distant), query_details_at(Vector2(200.0, 0.0), distant)]
		step_times.append(step(dt))
		var states: Array = []
		for rid: RID in moving: states.append(state_of(rid))
		trace.append(states)
		if index in [0, 30, 60, 90]:
			record["after_step"] = [query_details_at(Vector2(-20.0, 50.0), moving[0]), query_details_at(Vector2(160.0, 0.0), distant), query_details_at(Vector2(200.0, 0.0), distant)]
			query_records.append(record)
	return {"trace_sha256": JSON.stringify(trace).sha256_text(), "final_states": trace[-1],
		"trace": trace if config.get("keep_trace", false) else [],
		"step_us": statistics(step_times), "refresh_us": statistics(refresh_times),
		"query_records": query_records, "refresh_executed": refresh}

func query_phases(records: Array, label: String, probes: Array, can_update: bool) -> void:
	var before: Array = []
	var after_update: Array = []
	var after_step: Array = []
	for point: Vector2 in probes: before.append(query_at(point))
	var update_us: int = -1
	if can_update:
		var start := Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER, &"space_update_queries", space)
		update_us = Time.get_ticks_usec() - start
		for point: Vector2 in probes: after_update.append(query_at(point))
	var step_us := step(1.0 / 60.0)
	for point: Vector2 in probes: after_step.append(query_at(point))
	var coordinates: Array = []
	for point: Vector2 in probes: coordinates.append([point.x, point.y])
	records.append({"mutation": label, "probes": coordinates,
		"before_refresh": before, "after_update_queries": after_update,
		"after_step": after_step, "update_us": update_us, "step_us": step_us})

func ccd_sweep() -> Dictionary:
	make_space(0.0)
	var thickness := float(config.get("wall_thickness", 1.0))
	var speed := float(config.get("speed", 6000.0))
	var dt := float(config.get("dt", 1.0 / 60.0))
	var radius := float(config.get("radius", 1.0))
	var wall_x := float(config.get("wall_x", 50.0))
	var target_mode := str(config.get("target_mode", "static"))
	var target := body(rectangle(Vector2(thickness * 0.5, 100.0)), Vector2(wall_x, 0.0),
		target_mode == "dynamic", float(config.get("target_mass", 1000.0)))
	if target_mode == "kinematic":
		PhysicsServer2D.body_set_mode(target, PhysicsServer2D.BODY_MODE_KINEMATIC)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(target, int(config.get("target_ccd_mode", 0)))
	var moving := body(circle(radius), Vector2.ZERO)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(moving, int(config.get("ccd_mode", PhysicsServer2D.CCD_MODE_CAST_SHAPE)))
	PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(speed, 0.0))
	var trace: Array = []
	var times: Array = []
	for index: int in range(int(config.get("steps", 6))):
		times.append(step(dt))
		trace.append({"state": state_of(moving),
			"target_state": state_of(target), "relative_x": position_of(moving).x - position_of(target).x,
			"ccd_active": ClassDB.class_call_static(SERVER, &"body_is_ccd_active", moving)})
	return {"trace": trace, "step_us": statistics(times),
		"tunneled": position_of(moving).x > position_of(target).x + thickness * 0.5 + radius,
		"projectile_ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(moving),
		"target_ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(target),
		"max_ccd_substeps": ProjectSettings.get_setting("physics/rapier/solver/max_ccd_substeps"),
		"displacement_per_step": speed * dt, "wall_thickness": thickness}

func spring_response() -> Dictionary:
	make_space(0.0)
	var shape := circle(2.0)
	var anchor := body(shape, Vector2.ZERO, false)
	var moving := body(shape, Vector2(60.0, 0.0), true, float(config.get("mass", 1.0)))
	var joint := PhysicsServer2D.joint_create()
	resources.append(joint)
	PhysicsServer2D.joint_make_damped_spring(joint, Vector2.ZERO, Vector2(60.0, 0.0), anchor, moving)
	PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_REST_LENGTH, 40.0)
	PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_STIFFNESS, float(config.get("stiffness", 20.0)))
	PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_DAMPING, float(config.get("damping", 1.0)))
	var trace: Array = []
	var times: Array = []
	var steps := int(config.get("steps", 720))
	var dt := float(config.get("dt", 1.0 / 120.0))
	var reconfigure_step := int(config.get("reconfigure_step", -1))
	for index: int in range(steps):
		if index == reconfigure_step:
			PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_REST_LENGTH, 20.0)
			PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_STIFFNESS, float(config.get("stiffness", 20.0)) * 2.0)
			PhysicsServer2D.body_set_state(moving, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		times.append(step(dt))
		trace.append(state_of(moving))
	var reaction: Vector2 = ClassDB.class_call_static(SERVER, &"joint_get_reaction_impulse", joint)
	return {"step_us": statistics(times), "final_state": state_of(moving),
		"trace_sha256": JSON.stringify(trace).sha256_text(), "trace": trace,
		"final_reaction_impulse": [reaction.x, reaction.y]}

func pin_motor() -> Dictionary:
	make_space(0.0)
	var anchor := body(circle(2.0), Vector2.ZERO, false)
	var moving := body(rectangle(Vector2(20.0, 2.0)), Vector2(20.0, 0.0), true, float(config.get("mass", 1.0)))
	PhysicsServer2D.body_add_collision_exception(anchor, moving)
	var joint := PhysicsServer2D.joint_create()
	resources.append(joint)
	PhysicsServer2D.joint_make_pin(joint, Vector2.ZERO, anchor, moving)
	PhysicsServer2D.pin_joint_set_flag(joint, PhysicsServer2D.PIN_JOINT_FLAG_MOTOR_ENABLED, true)
	PhysicsServer2D.pin_joint_set_param(joint, PhysicsServer2D.PIN_JOINT_MOTOR_TARGET_VELOCITY, float(config.get("target_velocity", 2.0)))
	var steps := int(config.get("steps", 360))
	var reconfigure_step := int(config.get("reconfigure_step", 180))
	var trace: Array = []
	var times: Array = []
	for index: int in range(steps):
		if index == reconfigure_step:
			PhysicsServer2D.pin_joint_set_param(joint, PhysicsServer2D.PIN_JOINT_MOTOR_TARGET_VELOCITY, -float(config.get("target_velocity", 2.0)))
		times.append(step(float(config.get("dt", 1.0 / 60.0))))
		trace.append(state_of(moving))
	var reaction: Vector2 = ClassDB.class_call_static(SERVER, &"joint_get_reaction_impulse", joint)
	return {"step_us": statistics(times), "final_state": state_of(moving),
		"trace_sha256": JSON.stringify(trace).sha256_text(), "trace": trace,
		"joint_reaction": [reaction.x, reaction.y]}

func make_space(gravity: float = 980.0) -> RID:
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, gravity)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2.DOWN)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_ANGULAR_DAMP, 0.0)
	return space

func rectangle(half_extents: Vector2) -> RID:
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, half_extents)
	resources.append(shape)
	return shape

func circle(radius: float) -> RID:
	var shape := PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(shape, radius)
	resources.append(shape)
	return shape

func body(shape: RID, position: Vector2, dynamic: bool = true, mass: float = 1.0) -> RID:
	var result := PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(result, PhysicsServer2D.BODY_MODE_RIGID if dynamic else PhysicsServer2D.BODY_MODE_STATIC)
	PhysicsServer2D.body_add_shape(result, shape)
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_MASS, mass)
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_FRICTION, float(config.get("friction", 0.5)))
	PhysicsServer2D.body_set_param(result, PhysicsServer2D.BODY_PARAM_BOUNCE, float(config.get("restitution", 0.0)))
	PhysicsServer2D.body_set_state(result, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))
	PhysicsServer2D.body_set_state(result, PhysicsServer2D.BODY_STATE_CAN_SLEEP, bool(config.get("can_sleep", true)))
	PhysicsServer2D.body_set_collision_layer(result, 1)
	PhysicsServer2D.body_set_collision_mask(result, 1)
	PhysicsServer2D.body_set_max_contacts_reported(result, 32)
	PhysicsServer2D.body_set_space(result, space)
	resources.append(result)
	return result

func step(dt: float) -> int:
	var start := Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", space, dt)
	var elapsed := Time.get_ticks_usec() - start
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	return elapsed

func position_of(rid: RID) -> Vector2:
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	return transform.origin

func velocity_of(rid: RID) -> Vector2:
	return PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func cleanup() -> void:
	for index: int in range(resources.size() - 1, -1, -1):
		PhysicsServer2D.free_rid(resources[index])
	resources.clear()
	if space.is_valid():
		PhysicsServer2D.free_rid(space)
		space = RID()
