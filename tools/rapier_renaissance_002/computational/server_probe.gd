extends SceneTree
# Isolated accepted-runtime PhysicsServer research; no native World or renderer.
const SERVER: StringName = &"RapierPhysicsServer2D"
var fixed_dt: float = 1.0 / 60.0
var config: Dictionary = {}
var failures: Array[String] = []
var bodies: Array[RID] = []
var shapes: Array[RID] = []
var joints: Array[RID] = []
var initial_positions: Array[Vector2] = []
var transforms: Array[Transform2D] = []
var velocities := PackedVector2Array()
var angular := PackedFloat32Array()
var sleeping: Array[bool] = []
var body_index: Dictionary = {}
var space := RID()
var floor_body := RID()
var energy_mass_properties: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func threads() -> int:
	if OS.get_name() != "Linux": return -1
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)
	if file == null: return -1
	while not file.eof_reached():
		var line: String = file.get_line()
		if line.begins_with("Threads:"): return int(line.split(":")[1].strip_edges())
	return -1

func thread_names() -> Dictionary:
	var result: Dictionary = {}
	if OS.get_name() != "Linux": return result
	for entry: String in DirAccess.get_directories_at("/proc/self/task"):
		var file := FileAccess.open("/proc/self/task/" + entry + "/comm", FileAccess.READ)
		if file == null: continue
		var label: String = file.get_line()
		result[label] = int(result.get(label, 0)) + 1
	return result

func resources() -> Dictionary:
	var result: Dictionary = {"scope":"Linux process status; resident threads are not runnable demand"}
	if OS.get_name() != "Linux":
		result["available"] = false
		return result
	var file := FileAccess.open("/proc/self/status",FileAccess.READ)
	if file == null:
		result["available"] = false
		return result
	result["available"] = true
	while not file.eof_reached():
		var line: String = file.get_line()
		var split: PackedStringArray = line.split(":",false,1)
		if split.size() == 2 and split[0] in ["Threads","VmRSS","VmSize","VmData","VmStk","voluntary_ctxt_switches","nonvoluntary_ctxt_switches"]:
			result[split[0]] = split[1].strip_edges()
	return result

func settings() -> Dictionary:
	var result: Dictionary = {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var key: String = str(property.name)
		if key.begins_with("physics/rapier/") or key in ["physics/2d/physics_engine", "physics/2d/run_on_separate_thread"]:
			var value: Variant = ProjectSettings.get_setting(key)
			if value is float or value is int or value is bool or value is String: result[key] = value
	return result

func make_shape(half_extents: Vector2) -> RID:
	var shape := PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, half_extents)
	shapes.append(shape)
	return shape

func build() -> void:
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	var count: int = int(config.get("bodies", 0))
	var compound: int = int(config.get("compound_rects", 1))
	var scenario: String = config.get("scenario", "empty")
	velocities.resize(count)
	angular.resize(count)
	var rectangle := make_shape(Vector2(4, 4))
	for index: int in range(count):
		var body := PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_RIGID)
		PhysicsServer2D.body_set_space(body, space)
		var mass: float = float(config.get("tip_mass", 1.0)) if scenario == "chain" and index == count - 1 else 1.0
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_MASS, mass)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 1.0 if scenario in ["pile", "chain"] else 0.0)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 0.0)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, 0.0)
		for shape_index: int in range(compound):
			PhysicsServer2D.body_add_shape(body, rectangle, Transform2D(0.0, Vector2((shape_index % 8) * 8, (shape_index / 8) * 8)))
		var position := Vector2((index % 32) * 96, (index / 32) * 96)
		if scenario == "pile": position = Vector2((index % 16) * 8.1, 480.0 - (index / 16) * 8.1)
		if scenario == "chain":
			position = Vector2(index * 8, 0)
			PhysicsServer2D.body_set_collision_mask(body, 0)
		PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, position))
		PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_CAN_SLEEP, bool(config.get("can_sleep",scenario != "free")))
		if scenario == "free": PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(12, 0))
		if scenario == "sleeping" and config.get("sleep_admission", "before-first-step") == "before-first-step":
			PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		bodies.append(body)
		initial_positions.append(position)
		transforms.append(Transform2D(0.0, position))
		sleeping.append(scenario == "sleeping")
		body_index[body] = index
	if scenario == "pile":
		floor_body = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(floor_body, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(floor_body, space)
		PhysicsServer2D.body_add_shape(floor_body, make_shape(Vector2(4000, 8)))
		PhysicsServer2D.body_set_state(floor_body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(0, 500)))
	if scenario == "chain":
		# Accepted addon does not install a pin when the second RID is empty.
		# Use a real static anchor, also retained in the no-joint control.
		floor_body = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(floor_body, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(floor_body, space)
		PhysicsServer2D.body_set_state(floor_body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(-4, 0)))
	if scenario == "chain" and bool(config.get("joints_enabled", true)):
		var links: int = int(config.get("links_per_chain",count))
		if links < 1 or links > count or count%links != 0:
			failures.append("invalid_equal_chain_partition")
			return
		for index: int in range(count):
			var joint := PhysicsServer2D.joint_create()
			var previous := floor_body if index%links == 0 else bodies[index - 1]
			PhysicsServer2D.joint_make_pin(joint, Vector2(index * 8 - 4, 0), bodies[index], previous)
			PhysicsServer2D.joint_disable_collisions_between_bodies(joint, true)
			if PhysicsServer2D.joint_get_type(joint) != PhysicsServer2D.JOINT_TYPE_PIN: failures.append("pin_joint_type_not_installed")
			joints.append(joint)

func constraint_error(poses: Array[Transform2D]) -> Dictionary:
	var maximum: float = 0.0
	var squared: float = 0.0
	var links: int = maxi(1,int(config.get("links_per_chain",bodies.size())))
	for index: int in range(joints.size()):
		var own: Vector2 = poses[index] * Vector2(-4, 0)
		var other: Vector2 = Vector2(index*8-4,0) if index%links == 0 else poses[index - 1] * Vector2(4, 0)
		var error: float = own.distance_to(other)
		maximum = maxf(maximum, error)
		squared += error * error
	return {"maximum_pixels":maximum, "rms_pixels":sqrt(squared / maxf(1, joints.size())), "joints":joints.size()}

func energy_diagnostics() -> Array:
	# Deliberately separate authoritative observations from bridge-like readback.
	# These API reads occur after the other timed phases, and their cost is retained.
	var started: int = Time.get_ticks_usec()
	if not bool(config.get("observe_energy", false)): return [0.0, 0.0, 0.0, 0.0, 0]
	var kinetic: float = 0.0
	var potential: float = 0.0
	var characteristic: float = 0.0
	var capture_properties: bool = energy_mass_properties.is_empty()
	for index: int in range(bodies.size()):
		var body: RID = bodies[index]
		if capture_properties:
			var mass: float = float(PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_MASS))
			var inertia: float = float(PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_INERTIA))
			var com: Vector2 = PhysicsServer2D.body_get_param(body, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
			var direct := PhysicsServer2D.body_get_direct_state(body)
			energy_mass_properties.append({"mass":mass,"inertia":inertia,"local_com":[com.x,com.y],
				"inverse_mass":direct.inverse_mass,"inverse_inertia":direct.inverse_inertia,
				"observed_total_gravity":[direct.total_gravity.x,direct.total_gravity.y]})
			var expected_inertia: float = mass * (8.0 * 8.0 + 8.0 * 8.0) / 12.0
			if not is_equal_approx(inertia, expected_inertia) or com.length_squared() > 0.000001:
				failures.append("energy_square_mass_property_oracle")
		var properties: Dictionary = energy_mass_properties[index]
		var pose: Transform2D = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = float(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var centre: Vector2 = pose * Vector2(properties.local_com[0],properties.local_com[1])
		var gravity: Vector2 = Vector2(properties.observed_total_gravity[0],properties.observed_total_gravity[1])
		kinetic += 0.5 * float(properties.mass) * velocity.length_squared() + 0.5 * float(properties.inertia) * omega * omega
		potential -= float(properties.mass) * gravity.dot(centre)
		# Horizontal chain's potential drop to a straight vertical chain, no arbitrary unit normalization.
		var links: int = maxi(1,int(config.get("links_per_chain",bodies.size())))
		characteristic += float(properties.mass) * gravity.y * (4.0 + 8.0 * (index%links))
		if not pose.is_finite() or not velocity.is_finite() or not is_finite(omega): failures.append("energy_nonfinite_authoritative_state")
	return [kinetic + potential, kinetic, potential, characteristic, Time.get_ticks_usec() - started]

func one_step(step_index: int) -> Array:
	var started: int = Time.get_ticks_usec()
	var mutation_count: int = 0
	var mutation: String = config.get("mutation", "none")
	if mutation != "none" and not bodies.is_empty():
		var body: RID = bodies[step_index % bodies.size()]
		if mutation == "local-transform":
			PhysicsServer2D.body_set_shape_transform(body, 0, Transform2D(0.0, Vector2(float(step_index % 2) * .25, 0)))
		elif mutation == "remove-add":
			PhysicsServer2D.body_remove_shape(body, 0)
			PhysicsServer2D.body_add_shape(body, shapes[0])
		mutation_count = 1
	var after_mutation: int = Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", space, fixed_dt)
	var after_step: int = Time.get_ticks_usec()
	var active: Array = ClassDB.class_call_static(SERVER, &"space_get_active_bodies", space)
	var after_active: int = Time.get_ticks_usec()
	var active_transforms: Array = ClassDB.class_call_static(SERVER, &"space_get_bodies_transform", space, active)
	for index: int in range(mini(active.size(), active_transforms.size())):
		if body_index.has(active[index]): transforms[int(body_index[active[index]])] = active_transforms[index]
	var after_transforms: int = Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	var after_flush: int = Time.get_ticks_usec()
	for index: int in range(bodies.size()):
		var body: RID = bodies[index]
		if config.get("readback", "three-state-calls") == "direct-state-object":
			var direct := PhysicsServer2D.body_get_direct_state(body)
			velocities[index] = direct.linear_velocity
			angular[index] = direct.angular_velocity
			sleeping[index] = direct.sleeping
		else:
			velocities[index] = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			angular[index] = float(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
			sleeping[index] = bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING))
	var after_readback: int = Time.get_ticks_usec()
	var packed := PackedFloat32Array()
	for index: int in range(bodies.size()):
		var pose := transforms[index]
		packed.append_array(PackedFloat32Array([index + 1, pose.origin.x, pose.origin.y, pose.get_rotation(), 8, 8,
			velocities[index].x, velocities[index].y, angular[index], 1.0, step_index]))
	var after_pack: int = Time.get_ticks_usec()
	var hits: int = 0
	var queries: int = int(config.get("queries", 0))
	if queries > 0:
		var direct := PhysicsServer2D.space_get_direct_state(space)
		for index: int in range(queries):
			var y: float = float((index % maxi(1, (bodies.size() + 31) / 32)) * 96)
			var parameters := PhysicsRayQueryParameters2D.create(Vector2(-100, y), Vector2(4000, y))
			if not direct.intersect_ray(parameters).is_empty(): hits += 1
	var after_queries: int = Time.get_ticks_usec()
	if active.size() != active_transforms.size(): failures.append("active_transform_count_mismatch")
	if packed.size() != bodies.size() * 11: failures.append("packed_count_mismatch")
	var error: Dictionary = constraint_error(transforms)
	var energy: Array = energy_diagnostics()
	var reported_sleeping: int = sleeping.count(true)
	if bool(config.get("observe_energy",false)) and not bool(config.get("can_sleep",true)) and reported_sleeping != 0:
		failures.append("energy_no_sleep_control_reports_sleeping")
	return [after_mutation - started, after_step - after_mutation, after_active - after_step,
		after_transforms - after_active, after_flush - after_transforms, after_readback - after_flush,
		after_pack - after_readback, after_queries - after_pack, active.size(), hits, mutation_count,
		error.maximum_pixels, error.rms_pixels,
		energy[0],energy[1],energy[2],energy[3],energy[4],reported_sleeping]

func final_state(total_steps: int) -> Dictionary:
	var max_error: float = 0.0
	var asleep: int = 0
	var finite: bool = true
	var state: Array = []
	var poses: Array[Transform2D] = []
	var installed_shapes: int = 0
	for index: int in range(bodies.size()):
		var pose: Transform2D = PhysicsServer2D.body_get_state(bodies[index], PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(bodies[index], PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = float(PhysicsServer2D.body_get_state(bodies[index], PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		poses.append(pose)
		installed_shapes += PhysicsServer2D.body_get_shape_count(bodies[index])
		finite = finite and pose.is_finite() and velocity.is_finite() and is_finite(omega)
		asleep += int(bool(PhysicsServer2D.body_get_state(bodies[index], PhysicsServer2D.BODY_STATE_SLEEPING)))
		var expected := initial_positions[index]
		if config.get("scenario") == "free": expected.x += 12.0 * fixed_dt * total_steps
		if config.get("scenario") in ["free", "sleeping"]: max_error = maxf(max_error, pose.origin.distance_to(expected))
		state.append([pose.origin.x, pose.origin.y, pose.get_rotation(), velocity.x, velocity.y, omega])
	if installed_shapes != bodies.size() * int(config.get("compound_rects", 1)): failures.append("installed_shape_count_mismatch")
	return {"finite":finite, "sleeping_bodies":asleep, "kinematic_expected_position_max_error_pixels":max_error,
		"constraint_error":constraint_error(poses), "positions_and_velocities":state,
		"expected_dynamic_constraint_components":bodies.size()/maxi(1,int(config.get("links_per_chain",bodies.size()))) if not joints.is_empty() else bodies.size(),
		"constraint_component_scope":"Authored graph excluding the immovable anchor; not an observed engine island counter",
		"actual_body_count":bodies.size(), "actual_dynamic_shape_count":installed_shapes,
		"actual_static_anchor_bodies":int(config.get("scenario") == "chain"),
		"actual_static_body_count":int(floor_body.is_valid()),
		"state_fields":["x","y","angle_radians","vx","vy","angular_velocity_radians_per_second"],
		"collider_count_interpretation":"Enabled rectangle attachment maps to one collider in accepted wrapper; no underlying set inspection."}

func lifecycle(report: Dictionary) -> void:
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, false)
	var shape := make_shape(Vector2(4, 4))
	var sentinel: bool = bool(config.get("sentinel", false))
	if sentinel:
		floor_body = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(floor_body, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(floor_body, space)
		PhysicsServer2D.body_add_shape(floor_body, shape)
		PhysicsServer2D.body_set_state(floor_body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(-10000, -10000)))
	report["threads_after_space"] = threads()
	report["thread_names_after_space"] = thread_names()
	var warmup: int = int(config.get("warmup", 10))
	var steps: int = int(config.get("steps", 100))
	var samples: Array = []
	for index: int in range(warmup + steps):
		var started: int = Time.get_ticks_usec()
		var body := PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_RIGID)
		PhysicsServer2D.body_set_space(body, space)
		PhysicsServer2D.body_add_shape(body, shape)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		var created: int = Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER, &"space_step", space, fixed_dt)
		ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
		var stepped: int = Time.get_ticks_usec()
		var pose: Transform2D = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)
		if not pose.is_finite() or pose.origin.length_squared() > .001: failures.append("lifecycle_body_moved")
		var retirement_started: int = Time.get_ticks_usec()
		PhysicsServer2D.free_rid(body)
		var retired: int = Time.get_ticks_usec()
		var observed_threads: int = threads() if index % 10 == 0 else -1
		if index >= warmup: samples.append([created - started, stepped - created, retired - retirement_started, observed_threads])
	report["samples"] = samples
	report["columns"] = ["create_body_and_shape_usec", "space_step_and_flush_usec", "retire_body_usec", "sampled_os_thread_count"]
	report["final"] = {"finite":failures.is_empty(), "completed_lifecycle_cycles":warmup + steps,
		"remaining_dynamic_bodies":0, "retained_static_sentinel":sentinel}
	if floor_body.is_valid(): PhysicsServer2D.free_rid(floor_body)
	PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	report["threads_after_teardown"] = threads()
	OS.delay_usec(10000)
	report["threads_after_teardown_settled"] = threads()
	report["thread_names_after_teardown"] = thread_names()
	finish(report)

func multiple_spaces(report: Dictionary) -> void:
	var count: int = int(config.get("spaces",1))
	var per_space: int = int(config.get("bodies_per_space",1))
	if count < 1 or count > 8 or per_space < 1 or count*per_space > 8:
		failures.append("space_count_out_of_bounds")
		finish(report)
		return
	var worlds: Array[RID] = []
	var rectangle: RID = make_shape(Vector2(4,4))
	var admission: Array[Dictionary] = []
	report["resources_before_admission"] = resources()
	for index: int in range(count):
		var started: int = Time.get_ticks_usec()
		var world: RID = PhysicsServer2D.space_create()
		PhysicsServer2D.space_set_active(world,false)
		for local: int in range(per_space):
			var body: RID = PhysicsServer2D.body_create()
			PhysicsServer2D.body_set_mode(body,PhysicsServer2D.BODY_MODE_RIGID)
			PhysicsServer2D.body_set_space(body,world)
			PhysicsServer2D.body_set_param(body,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
			PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_CAN_SLEEP,false)
			PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(12,0))
			var position := Vector2((index*per_space+local)*24,0) if bool(config.get("global_position_identity",false)) else Vector2(local*24,0)
			PhysicsServer2D.body_set_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.0,position))
			PhysicsServer2D.body_add_shape(body,rectangle)
			initial_positions.append(position)
			bodies.append(body)
		worlds.append(world)
		var elapsed: int = Time.get_ticks_usec() - started
		admission.append({"spaces":index+1,"bodies":bodies.size(),"space_body_admission_usec":elapsed,"resources":resources()})
	report["admission"] = admission
	report["threads_after_space"] = threads()
	report["thread_names_after_space"] = thread_names()
	var warmup: int = int(config.get("warmup",20))
	var measured: int = int(config.get("steps",120))
	var samples: Array = []
	var measured_start: int = 0
	for index: int in range(warmup+measured):
		if index == warmup:
			report["threads_after_warmup"] = threads()
			measured_start = Time.get_ticks_usec()
		var step_time: int = 0
		var flush_time: int = 0
		for world: RID in worlds:
			var started: int = Time.get_ticks_usec()
			ClassDB.class_call_static(SERVER,&"space_step",world,fixed_dt)
			var stepped: int = Time.get_ticks_usec()
			ClassDB.class_call_static(SERVER,&"space_flush_queries",world)
			step_time += stepped-started
			flush_time += Time.get_ticks_usec()-stepped
		if index >= warmup: samples.append([step_time,flush_time])
	report["measurement_loop_wall_usec"] = Time.get_ticks_usec()-measured_start
	report["resources_after_measurement"] = resources()
	report["columns"] = ["all_spaces_sequential_step_usec","all_spaces_sequential_flush_usec"]
	report["samples"] = samples
	var state: Array = []
	var maximum_error: float = 0.0
	var installed_shapes: int = 0
	var displacement := Vector2(12.0*fixed_dt*(warmup+measured),0)
	for index: int in range(bodies.size()):
		var body: RID = bodies[index]
		installed_shapes += PhysicsServer2D.body_get_shape_count(body)
		var pose: Transform2D = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		maximum_error = maxf(maximum_error,pose.origin.distance_to(initial_positions[index]+displacement))
		state.append([pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y])
		if not pose.is_finite() or not velocity.is_finite(): failures.append("multispace_nonfinite_state")
	if maximum_error > 0.01: failures.append("multispace_free_motion_error_over_point_zero_one_pixel")
	if installed_shapes != bodies.size(): failures.append("multispace_installed_shape_count_mismatch")
	report["final"] = {"finite":failures.is_empty(),"actual_spaces":worlds.size(),"actual_body_count":bodies.size(),
		"actual_dynamic_shape_count":installed_shapes,"positions_and_velocities":state,
		"kinematic_expected_position_max_error_pixels":maximum_error,
		"step_scheduling":"Sequential manual calls, one active caller at a time; pools coexist but are not deliberately scheduled concurrently"}
	var teardown: int = Time.get_ticks_usec()
	for body: RID in bodies: PhysicsServer2D.free_rid(body)
	PhysicsServer2D.free_rid(rectangle)
	for world: RID in worlds: PhysicsServer2D.free_rid(world)
	report["teardown_usec"] = Time.get_ticks_usec()-teardown
	report["threads_after_teardown"] = threads()
	report["resources_after_teardown"] = resources()
	OS.delay_usec(10000)
	report["threads_after_teardown_settled"] = threads()
	report["resources_after_teardown_10ms"] = resources()
	finish(report)

func finish(report: Dictionary) -> void:
	report["failures"] = failures
	report["pass"] = failures.is_empty()
	var file := FileAccess.open(str(config.output), FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	print("RR002_SERVER_RESULT ", JSON.stringify({"pass":report["pass"], "scenario":config.scenario,
		"bodies":bodies.size(), "failures":failures}))
	quit(int(not failures.is_empty()))

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--config="): config = JSON.parse_string(FileAccess.get_file_as_string(argument.substr(9)))
	if config.is_empty() or not ClassDB.class_exists(SERVER):
		push_error("Missing config or selected Rapier server")
		quit(2)
		return
	fixed_dt = float(config.get("fixed_dt",1.0 / 60.0))
	if not is_finite(fixed_dt) or fixed_dt <= 0.0 or fixed_dt > 0.1:
		push_error("Invalid bounded fixed dt")
		quit(2)
		return
	var report: Dictionary = {"schema":"rr002-physics-server-v3", "config":config, "godot":Engine.get_version_info().string,
		"platform":OS.get_name(), "logical_processors":OS.get_processor_count(), "threads_before_space":threads(),
		"thread_names_before_space":thread_names(), "rayon_num_threads_environment":OS.get_environment("RAYON_NUM_THREADS"),
		"allocator_environment":{"MALLOC_ARENA_MAX":OS.get_environment("MALLOC_ARENA_MAX"),"GLIBC_TUNABLES":OS.get_environment("GLIBC_TUNABLES")},
		"settings":settings(), "scope":"Isolated selected runtime. No native cell World, Workbench transaction, renderer or owner feel."}
	if config.has("solver_iterations") and int(report.settings.get("physics/rapier/solver/num_iterations",-1)) != int(config.solver_iterations):
		failures.append("requested_solver_setting_not_observed")
	if config.has("internal_pgs_iterations") and int(report.settings.get("physics/rapier/solver/num_internal_pgs_iterations",-1)) != int(config.internal_pgs_iterations):
		failures.append("requested_internal_pgs_setting_not_observed")
	if config.get("scenario") == "lifecycle":
		lifecycle(report)
		return
	if config.get("scenario") == "multiple-spaces":
		multiple_spaces(report)
		return
	var build_start: int = Time.get_ticks_usec()
	build()
	report["setup_usec"] = Time.get_ticks_usec() - build_start
	report["threads_after_space"] = threads()
	report["thread_names_after_space"] = thread_names()
	var warmup: int = int(config.get("warmup", 120))
	var steps: int = int(config.get("steps", 300))
	var warmup_samples: Array = []
	for index: int in range(warmup):
		var sample: Array = one_step(index)
		if bool(config.get("observe_energy",false)): warmup_samples.append(sample)
		if index == 0 and config.get("scenario") == "sleeping" and config.get("sleep_admission") == "after-first-step":
			for body: RID in bodies: PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
	report["threads_after_warmup"] = threads()
	var samples: Array = []
	var measurement_started: int = Time.get_ticks_usec()
	for index: int in range(steps): samples.append(one_step(warmup + index))
	report["measurement_loop_wall_usec"] = Time.get_ticks_usec() - measurement_started
	report["columns"] = ["mutation_usec", "space_step_usec", "active_list_usec", "active_transform_batch_and_copy_usec",
		"query_flush_usec", "dynamic_state_readback_usec", "eleven_value_pack_usec", "spatial_queries_usec",
		"active_bodies", "query_hits", "mutation_count", "joint_anchor_max_error_pixels", "joint_anchor_rms_error_pixels",
		"mechanical_energy_mass_pixel2_per_second2","kinetic_energy_mass_pixel2_per_second2",
		"potential_energy_mass_pixel2_per_second2","vertical_chain_potential_drop_mass_pixel2_per_second2","energy_observer_usec","reported_sleeping_bodies"]
	report["samples"] = samples
	if bool(config.get("observe_energy",false)):
		report["warmup_samples"] = warmup_samples
		report["mass_properties_after_first_step"] = energy_mass_properties
		report["energy_protocol"] = {"initial_energy":0.0,"initial_state":"Horizontal centres at y=0, zero linear/angular velocity",
			"gravity_potential":"U=-sum(m*g dot world_COM); y increases downward",
			"kinetic":"sum(0.5*m*v_COM^2+0.5*I*omega^2)","actuators":false,"self_contacts":false,
			"linear_damping":0.0,"angular_damping":0.0,"can_sleep":bool(config.get("can_sleep",true)),
			"warmup_seconds":warmup * fixed_dt,"measurement_seconds":steps * fixed_dt,
			"observation_scope":"Authoritative state reads after separately timed bridge-like phases; not included in space_step timer"}
	report["final"] = final_state(warmup + steps)
	if not bool(report.final.finite): failures.append("nonfinite_state")
	if config.get("scenario") == "free" and float(report.final.kinematic_expected_position_max_error_pixels) > .1:
		failures.append("free_motion_error_over_point_one_pixel")
	if config.get("scenario") == "sleeping" and (int(report.final.sleeping_bodies) != bodies.size() or float(report.final.kinematic_expected_position_max_error_pixels) > .001):
		failures.append("sleeping_fixture_woke_or_drifted")
	var teardown_start: int = Time.get_ticks_usec()
	for joint: RID in joints: PhysicsServer2D.free_rid(joint)
	for body: RID in bodies: PhysicsServer2D.free_rid(body)
	if floor_body.is_valid(): PhysicsServer2D.free_rid(floor_body)
	for shape: RID in shapes: PhysicsServer2D.free_rid(shape)
	PhysicsServer2D.free_rid(space)
	report["teardown_usec"] = Time.get_ticks_usec() - teardown_start
	report["threads_after_teardown"] = threads()
	OS.delay_usec(10000)
	report["threads_after_teardown_settled"] = threads()
	report["thread_names_after_teardown"] = thread_names()
	finish(report)
