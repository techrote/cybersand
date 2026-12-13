extends SceneTree

# Additive, deliberately small reproductions. No production adapter or repair
# helper is loaded. Every intervention is named in the receipt and API trace.
const SCHEMA := "rapier.flight_diagnostics.v1"
const SERVER := &"RapierPhysicsServer2D"
const DEFAULT_DT := 1.0 / 60.0
const LINEAR_EPSILON := 0.0001
const ANGULAR_EPSILON := 0.0001
const CCD_PENETRATION_ALLOWANCE := 0.25
const BOX_SIZE := Vector2(8.0, 4.0)
const INPUT_FORCE := Vector2(0.0, 120.0)
const INPUT_OFFSET := Vector2(3.0, 0.0)

var _request: Dictionary = {}
var _receipt_path := ""
var _world: Dictionary = {}
var _probe: Dictionary = {}
var _results: Array[Dictionary] = []
var _step_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--request="):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(argument.trim_prefix("--request=")))
			if parsed is Dictionary:
				_request = parsed
		if argument.begins_with("--receipt="):
			_receipt_path = argument.trim_prefix("--receipt=")
	if _receipt_path.is_empty():
		push_error("flight diagnostics requires --receipt=/absolute/path.json")
		quit(2)
		return
	if not ClassDB.class_exists(SERVER) or str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) != "Rapier2D":
		_write_receipt({"schema": SCHEMA, "status": "APPARATUS_ERROR", "error": "Rapier2D is not selected and registered"})
		quit(2)
		return
	var catalog := _catalog()
	var selected: Array = _request.get("probe_ids", [])
	for spec: Dictionary in catalog:
		if not selected.is_empty() and spec.id not in selected:
			continue
		if str(_request.get("family", "all")) not in ["all", str(spec.family)]:
			continue
		if spec.family == "ccd":
			_run_ccd(spec)
		else:
			_run_response(spec)
	var failures := 0
	var controls_detected := 0
	var controls_invalid := 0
	for result: Dictionary in _results:
		if result.status == "FAIL":
			failures += 1
		elif result.status == "CONTROL_DETECTED":
			controls_detected += 1
		elif result.status == "CONTROL_INVALID":
			controls_invalid += 1
	var valid_selection := not _results.is_empty()
	if not selected.is_empty():
		valid_selection = valid_selection and _results.size() == selected.size()
	var exit_code := 0 if valid_selection and failures == 0 and controls_invalid == 0 else 1
	var script_path: String = get_script().resource_path
	var receipt := {
		"schema": SCHEMA,
		"status": "PASS" if exit_code == 0 else "FAIL",
		"scope": "manual PhysicsServer2D diagnostic; no candidate architecture acceptance",
		"request": _request,
		"runtime": {
			"godot": Engine.get_version_info(),
			"os": OS.get_name(),
			"engine_executable": OS.get_executable_path(),
			"engine_sha256": FileAccess.get_sha256(OS.get_executable_path()),
			"script_path": script_path,
			"script_sha256": FileAccess.get_sha256(script_path),
			"project_physics_fps": ProjectSettings.get_setting("physics/common/physics_ticks_per_second"),
			"physics_engine": ProjectSettings.get_setting("physics/2d/physics_engine"),
			"registered_solver_settings": _solver_settings(),
			"project_path": ProjectSettings.globalize_path("res://"),
		},
		"summary": {"probes": _results.size(), "failing_treatments": failures,
			"controls_detected": controls_detected, "controls_invalid": controls_invalid,
			"selection_complete": valid_selection, "manual_steps": _step_count},
		"probes": _results,
	}
	_write_receipt(receipt)
	print("FLIGHT_DIAGNOSTICS ", JSON.stringify(receipt.summary), " status=", receipt.status)
	quit(exit_code)


func _catalog() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for factory: String in ["raw", "node"]:
		for properties: String in ["custom_both", "auto_inertia", "auto_com", "auto_both"]:
			for warmup: int in [0, 1]:
				for input: String in ["force", "impulse"]:
					result.append({"id": "initial_%s_%s_warm%d_%s" % [factory, properties, warmup, input],
						"family": "initial", "factory": factory, "properties": properties,
						"warmup": warmup, "input": input})
		for intervention: String in ["readback_only", "flush_only", "zero_impulse", "pending_inertia_pulse", "properties_after_attach"]:
			result.append({"id": "initial_%s_custom_%s_force" % [factory, intervention],
				"family": "initial", "factory": factory, "properties": "custom_both",
				"warmup": 0, "input": "force", "intervention": intervention})
		for intervention: String in ["none", "readback_only", "flush_only", "zero_impulse", "one_step", "pending_inertia_pulse"]:
			for input: String in ["force", "impulse"]:
				result.append({"id": "mutation_%s_%s_%s" % [factory, intervention, input],
					"family": "mutation", "factory": factory, "properties": "custom_both",
					"warmup": 1, "input": input, "mutate": true, "intervention": intervention})
		for properties: String in ["auto_inertia", "auto_com", "auto_both"]:
			result.append({"id": "mutation_%s_%s_impulse" % [factory, properties],
				"family": "mutation", "factory": factory, "properties": properties,
				"warmup": 1, "input": "impulse", "mutate": true})
		for order: String in ["mass_only", "inertia_only", "com_only", "reversed"]:
			result.append({"id": "mutation_%s_%s_impulse" % [factory, order],
				"family": "mutation", "factory": factory, "properties": "custom_both",
				"warmup": 1, "input": "impulse", "mutate": true, "mutation_order": order})
		result.append({"id": "initial_%s_omitted_force_control" % factory,
			"family": "initial", "factory": factory, "properties": "custom_both", "warmup": 1,
			"input": "force", "omit_input": true, "expected_failure_codes": ["INPUT_LINEAR_RESPONSE", "INPUT_ANGULAR_RESPONSE"]})
		result.append({"id": "mutation_%s_input_before_mutation_control" % factory,
			"family": "mutation", "factory": factory, "properties": "custom_both", "warmup": 1,
			"input": "impulse", "mutate": true, "input_before_mutation": true,
			"expected_failure_codes": ["INPUT_LINEAR_RESPONSE", "INPUT_ANGULAR_RESPONSE"]})
	# Force conversion in the addon uses configured FPS, not space_step's delta.
	for dt: float in [1.0 / 30.0, 1.0 / 120.0]:
		result.append({"id": "force_manual_dt_%dhz" % roundi(1.0 / dt), "family": "timing",
			"factory": "raw", "properties": "custom_both", "warmup": 1, "input": "force", "dt": dt})
	# Original static geometry is retained as a diagnostic pair. New pairs vary
	# target body type because this exact crate sweeps fixed colliders by default.
	for factory: String in ["raw", "node"]:
		for target_mode: String in ["static", "kinematic", "dynamic"]:
			for tiny: bool in [false, true]:
				for enabled: bool in [false, true]:
					result.append({"id": "ccd_%s_%s_%s_%s" % [factory, target_mode,
						"tiny" if tiny else "original", "enabled" if enabled else "disabled"],
						"family": "ccd", "factory": factory, "target_mode": target_mode,
						"radius": 0.125 if tiny else 1.0, "wall_width": 0.25 if tiny else 1.0,
						"ccd": enabled, "target_ccd": false})
		result.append({"id": "ccd_%s_both_dynamic_flagged_tiny" % factory, "family": "ccd",
			"factory": factory, "target_mode": "dynamic", "radius": 0.125, "wall_width": 0.25,
			"ccd": true, "target_ccd": true})
		for target_mode: String in ["kinematic", "dynamic"]:
			result.append({"id": "ccd_%s_%s_disabled_control" % [factory, target_mode],
				"family": "ccd", "factory": factory, "target_mode": target_mode,
				"radius": 0.125, "wall_width": 0.25, "ccd": false, "target_ccd": false,
				"expected_failure_codes": ["CCD_PENETRATION", "CCD_FULL_TRAVERSAL", "CCD_CONTACT_MISSING", "CCD_VELOCITY_NOT_ARRESTED"]})
		result.append({"id": "ccd_%s_missing_barrier_control" % factory, "family": "ccd",
			"factory": factory, "target_mode": "static", "radius": 0.125, "wall_width": 0.25,
			"ccd": true, "omit_barrier": true,
			"expected_failure_codes": ["CCD_PENETRATION", "CCD_FULL_TRAVERSAL", "CCD_CONTACT_MISSING", "CCD_VELOCITY_NOT_ARRESTED"]})
	return result


func _new_world(factory: String) -> void:
	_world = {"factory": factory, "bodies": {}, "shapes": [], "nodes": [], "steps": 0}
	if factory == "node":
		var viewport := SubViewport.new()
		viewport.size = Vector2i(320, 240)
		viewport.disable_3d = true
		viewport.world_2d = World2D.new()
		root.add_child(viewport)
		_world.viewport = viewport
		_world.space = viewport.world_2d.space
	else:
		_world.space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(_world.space, false)


func _body(id: String, spec: Dictionary) -> RID:
	var rid: RID
	var shape: Shape2D
	if spec.get("shape", "box") == "circle":
		shape = CircleShape2D.new()
		shape.radius = float(spec.get("radius", 1.0))
	else:
		shape = RectangleShape2D.new()
		shape.size = spec.get("size", BOX_SIZE)
	var properties: String = spec.get("properties", "auto_both")
	var custom_inertia := properties in ["custom_both", "auto_com"]
	var custom_com := properties in ["custom_both", "auto_inertia"]
	var postpone := bool(spec.get("properties_after_attach", false))
	if _world.factory == "node":
		var node := RigidBody2D.new()
		node.position = spec.get("position", Vector2.ZERO)
		node.mass = float(spec.get("mass", 2.0))
		node.gravity_scale = 0.0
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp = 0.0
		node.can_sleep = false
		node.max_contacts_reported = 8
		node.physics_material_override = PhysicsMaterial.new()
		node.physics_material_override.friction = 0.0
		node.physics_material_override.bounce = 0.0
		if custom_inertia and not postpone:
			node.inertia = float(spec.get("inertia", 200.0))
		if custom_com and not postpone:
			node.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
			node.center_of_mass = spec.get("center_of_mass", Vector2.ZERO)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		node.add_child(collision)
		_world.viewport.add_child(node)
		rid = node.get_rid()
		_world.nodes.append(node)
		_world.bodies[id] = {"rid": rid, "node": node}
	else:
		rid = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_RIGID)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, float(spec.get("mass", 2.0)))
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP_MODE, PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP_MODE, PhysicsServer2D.BODY_DAMP_MODE_REPLACE)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 0.0)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP, 0.0)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION, 0.0)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_BOUNCE, 0.0)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
		PhysicsServer2D.body_set_max_contacts_reported(rid, 8)
		if custom_inertia and not postpone:
			PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, float(spec.get("inertia", 200.0)))
		if custom_com and not postpone:
			PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, spec.get("center_of_mass", Vector2.ZERO))
		PhysicsServer2D.body_add_shape(rid, shape.get_rid())
		PhysicsServer2D.body_set_space(rid, _world.space)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, spec.get("position", Vector2.ZERO)))
		_world.bodies[id] = {"rid": rid}
	_world.shapes.append(shape)
	var mode: String = spec.get("mode", "dynamic")
	if mode == "static":
		PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC)
	elif mode == "kinematic":
		PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_KINEMATIC)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(rid,
		PhysicsServer2D.CCD_MODE_CAST_SHAPE if bool(spec.get("ccd", false)) else PhysicsServer2D.CCD_MODE_DISABLED)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, spec.get("velocity", Vector2.ZERO))
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	_event("create_body", {"id": id, "spec": spec, "properties_before_space_attachment": not postpone}, id)
	if postpone:
		if custom_inertia:
			_set_property(id, "inertia", float(spec.get("inertia", 200.0)))
		if custom_com:
			_set_property(id, "center_of_mass", spec.get("center_of_mass", Vector2.ZERO))
	return rid


func _state(id: String) -> Dictionary:
	var rid: RID = _world.bodies[id].rid
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	var shape_count := PhysicsServer2D.body_get_shape_count(rid)
	var shape_rid := PhysicsServer2D.body_get_shape(rid, 0) if shape_count > 0 else RID()
	var shape_type := PhysicsServer2D.shape_get_type(shape_rid) if shape_rid.is_valid() else -1
	return {"position": pose.origin, "angle": pose.get_rotation(),
		"velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
		"inertia": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA),
		"center_of_mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
		"inverse_mass": direct.inverse_mass if direct != null else null,
		"inverse_inertia": direct.inverse_inertia if direct != null else null,
		"contacts": direct.get_contact_count() if direct != null else 0,
		"mode": PhysicsServer2D.body_get_mode(rid),
		"shape_count": shape_count,
		"shape_kind": "circle" if shape_type == PhysicsServer2D.SHAPE_CIRCLE else "box" if shape_type == PhysicsServer2D.SHAPE_RECTANGLE else "other",
		"shape_data": PhysicsServer2D.shape_get_data(shape_rid) if shape_rid.is_valid() else null,
		"ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(rid)}


func _solver_settings() -> Dictionary:
	var result := {}
	for property: Dictionary in ProjectSettings.get_property_list():
		var name: String = property.name
		if name.begins_with("physics/rapier/solver/"):
			result[name] = ProjectSettings.get_setting(name)
	return result


func _event(operation: String, arguments: Dictionary = {}, id: String = "subject") -> void:
	var state := _state(id) if _world.bodies.has(id) else {}
	_probe.events.append({"sequence": _probe.events.size(), "manual_step": _world.steps,
		"operation": operation, "arguments": _json(arguments), "state": _json(state)})


func _set_property(id: String, property: String, value: Variant) -> void:
	var entry: Dictionary = _world.bodies[id]
	if _world.factory == "node":
		if property == "center_of_mass":
			entry.node.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		entry.node.set(property, value)
	else:
		var param: int = {"mass": PhysicsServer2D.BODY_PARAM_MASS, "inertia": PhysicsServer2D.BODY_PARAM_INERTIA,
			"center_of_mass": PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS}[property]
		PhysicsServer2D.body_set_param(entry.rid, param, value)
	_event("set_" + property, {"value": value, "api": "node_property" if _world.factory == "node" else "body_set_param"}, id)


func _step(dt: float, label: String = "space_step") -> void:
	ClassDB.class_call_static(SERVER, &"space_step", _world.space, dt)
	_world.steps += 1
	_step_count += 1
	_event(label, {"dt": dt})
	ClassDB.class_call_static(SERVER, &"space_flush_queries", _world.space)
	_event("space_flush_queries")


func _intervene(spec: Dictionary, inertia: float) -> void:
	var rid: RID = _world.bodies.subject.rid
	match str(spec.get("intervention", "none")):
		"readback_only":
			_event("readback_only")
		"flush_only":
			ClassDB.class_call_static(SERVER, &"space_flush_queries", _world.space)
			_event("flush_only_without_step")
		"zero_impulse":
			PhysicsServer2D.body_apply_central_impulse(rid, Vector2.ZERO)
			_event("zero_central_impulse_without_pending_transition")
		"one_step":
			_step(float(spec.get("dt", DEFAULT_DT)), "explicit_post_mutation_step")
		"pending_inertia_pulse":
			# Source-grounded diagnostic intervention. This is deliberately visible,
			# not a repair hidden inside creation, readback, or force submission.
			_set_property("subject", "inertia", 0.0)
			_set_property("subject", "inertia", inertia)
			PhysicsServer2D.body_apply_central_impulse(rid, Vector2.ZERO)
			_event("zero_central_impulse_after_pending_transition")


func _mutate(spec: Dictionary) -> Dictionary:
	var properties: String = spec.properties
	var expected := {"mass": 10.0, "inertia": 1000.0, "center_of_mass": Vector2(2.0, 0.0)}
	var order: String = spec.get("mutation_order", "normal")
	if order == "mass_only":
		expected.inertia = 200.0
		expected.center_of_mass = Vector2.ZERO
		_set_property("subject", "mass", expected.mass)
	elif order == "inertia_only":
		expected.mass = 2.0
		expected.center_of_mass = Vector2.ZERO
		_set_property("subject", "inertia", expected.inertia)
	elif order == "com_only":
		expected.mass = 2.0
		expected.inertia = 200.0
		_set_property("subject", "center_of_mass", expected.center_of_mass)
	else:
		var keys: Array = ["mass", "inertia", "center_of_mass"]
		if order == "reversed":
			keys.reverse()
		for key: String in keys:
			if key == "inertia" and properties in ["auto_inertia", "auto_both"]:
				continue
			if key == "center_of_mass" and properties in ["auto_com", "auto_both"]:
				continue
			_set_property("subject", key, expected[key])
	if properties in ["auto_inertia", "auto_both"]:
		expected.inertia = expected.mass * (BOX_SIZE.x * BOX_SIZE.x + BOX_SIZE.y * BOX_SIZE.y) / 12.0
	if properties in ["auto_com", "auto_both"]:
		expected.center_of_mass = Vector2.ZERO
	return expected


func _submit_input(spec: Dictionary, expected: Dictionary) -> void:
	var rid: RID = _world.bodies.subject.rid
	if bool(spec.get("omit_input", false)):
		_event("omitted_input_hostile_control")
		return
	if spec.input == "force":
		PhysicsServer2D.body_apply_force(rid, INPUT_FORCE, INPUT_OFFSET)
		_event("body_apply_force", {"force": INPUT_FORCE, "world_axis_offset_from_origin": INPUT_OFFSET})
	else:
		# The offset-impulse API probes COM and effective inertia as well as mass.
		PhysicsServer2D.body_apply_impulse(rid, INPUT_FORCE * DEFAULT_DT, INPUT_OFFSET)
		_event("body_apply_impulse", {"impulse": INPUT_FORCE * DEFAULT_DT,
			"world_axis_offset_from_origin": INPUT_OFFSET, "oracle_properties": expected})


func _run_response(spec: Dictionary) -> void:
	_probe = {"id": spec.id, "family": spec.family, "spec": spec.duplicate(true), "events": [], "checks": []}
	_new_world(spec.factory)
	var properties: String = spec.properties
	var expected := {"mass": 2.0, "inertia": 200.0, "center_of_mass": Vector2.ZERO}
	if properties in ["auto_inertia", "auto_both"]:
		expected.inertia = 2.0 * (BOX_SIZE.x * BOX_SIZE.x + BOX_SIZE.y * BOX_SIZE.y) / 12.0
	_body("subject", {"properties": properties, "mass": 2.0, "inertia": 200.0,
		"properties_after_attach": spec.get("intervention", "none") == "properties_after_attach"})
	var dt: float = spec.get("dt", DEFAULT_DT)
	for _warmup: int in range(int(spec.warmup)):
		_step(dt, "explicit_initial_warmup")
	var before_input: Dictionary = _state("subject")
	if bool(spec.get("input_before_mutation", false)):
		_submit_input(spec, expected)
	if bool(spec.get("mutate", false)):
		expected = _mutate(spec)
	_intervene(spec, float(expected.inertia))
	if not bool(spec.get("input_before_mutation", false)):
		before_input = _state("subject")
		_submit_input(spec, expected)
	var immediate: Dictionary = _state("subject")
	_step(dt, "measurement_step")
	var after_step: Dictionary = _state("subject")
	var observed: Dictionary = immediate if spec.input == "impulse" else after_step
	var impulse: Vector2 = INPUT_FORCE * (dt if spec.input == "force" else DEFAULT_DT)
	var expected_linear: Vector2 = impulse / float(expected.mass)
	var expected_angular: float = (INPUT_OFFSET - Vector2(expected.center_of_mass)).cross(impulse) / float(expected.inertia)
	var actual_linear: Vector2 = Vector2(observed.velocity) - Vector2(before_input.velocity)
	var actual_angular: float = float(observed.angular_velocity) - float(before_input.angular_velocity)
	_probe.measurement = _json({"expected_properties": expected, "before_input": before_input,
		"immediate_after_input": immediate, "after_measurement_step": after_step,
		"observation_phase": "immediate" if spec.input == "impulse" else "after_step",
		"expected_delta_velocity": expected_linear, "actual_delta_velocity": actual_linear,
		"expected_delta_angular_velocity": expected_angular, "actual_delta_angular_velocity": actual_angular,
		"manual_dt": dt, "force_conversion_dt_from_project": 1.0 / float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"))})
	_check(actual_linear.distance_to(expected_linear) <= LINEAR_EPSILON, "INPUT_LINEAR_RESPONSE",
		{"error": actual_linear.distance_to(expected_linear), "tolerance": LINEAR_EPSILON})
	_check(absf(actual_angular - expected_angular) <= ANGULAR_EPSILON, "INPUT_ANGULAR_RESPONSE",
		{"error": absf(actual_angular - expected_angular), "tolerance": ANGULAR_EPSILON})
	_finish_probe(spec)


func _run_ccd(spec: Dictionary) -> void:
	_probe = {"id": spec.id, "family": spec.family, "spec": spec.duplicate(true), "events": [], "checks": [], "trajectory": []}
	_new_world(spec.factory)
	var radius: float = spec.radius
	var width: float = spec.wall_width
	_body("subject", {"shape": "circle", "radius": radius, "mass": 1.0,
		"position": Vector2(16.0, 32.0), "velocity": Vector2(12000.0, 0.0), "ccd": spec.ccd})
	var barrier_present := not bool(spec.get("omit_barrier", false))
	if barrier_present:
		_body("target", {"size": Vector2(width, 64.0), "mass": 1000000.0,
			"position": Vector2(128.0, 32.0), "mode": spec.target_mode, "ccd": spec.get("target_ccd", false)})
	var delivered: Dictionary = _state("subject")
	_check((int(delivered.ccd_mode) != PhysicsServer2D.CCD_MODE_DISABLED) == bool(spec.ccd), "CCD_MODE_DELIVERED")
	_check(int(delivered.mode) == PhysicsServer2D.BODY_MODE_RIGID, "SUBJECT_BODY_MODE_DELIVERED")
	_check(int(delivered.shape_count) == 1 and delivered.shape_kind == "circle" and float(delivered.shape_data) == radius, "SUBJECT_GEOMETRY_DELIVERED")
	if barrier_present:
		var target: Dictionary = _state("target")
		_check((int(target.ccd_mode) != PhysicsServer2D.CCD_MODE_DISABLED) == bool(spec.get("target_ccd", false)), "TARGET_CCD_MODE_DELIVERED")
		var expected_mode: int = {"static": PhysicsServer2D.BODY_MODE_STATIC, "kinematic": PhysicsServer2D.BODY_MODE_KINEMATIC, "dynamic": PhysicsServer2D.BODY_MODE_RIGID}[spec.target_mode]
		_check(int(target.mode) == expected_mode, "TARGET_BODY_MODE_DELIVERED")
		_check(int(target.shape_count) == 1 and target.shape_kind == "box" and Vector2(target.shape_data) == Vector2(width * 0.5, 32.0), "TARGET_GEOMETRY_DELIVERED")
	var max_penetration := -INF
	var max_contacts := 0
	var fully_crossed := false
	var first_crossing := -1
	for tick: int in range(12):
		_step(DEFAULT_DT)
		var subject: Dictionary = _state("subject")
		var target_state := _state("target") if barrier_present else {}
		var target_x := float(Vector2(target_state.position).x) if barrier_present else 128.0
		var x := float(Vector2(subject.position).x)
		max_penetration = maxf(max_penetration, x + radius - (target_x - width * 0.5))
		max_contacts = maxi(max_contacts, int(subject.contacts))
		if x - radius > target_x + width * 0.5:
			fully_crossed = true
			if first_crossing < 0:
				first_crossing = tick
		_probe.trajectory.append(_json({"step": tick, "subject": subject, "target": target_state}))
	var final_state: Dictionary = _state("subject")
	_probe.measurement = {"max_penetration": max_penetration, "penetration_allowance": CCD_PENETRATION_ALLOWANCE,
		"full_traversal": fully_crossed, "first_full_traversal_step": first_crossing,
		"max_contacts": max_contacts, "final_velocity_x": Vector2(final_state.velocity).x,
		"declared_displacement_per_step": 12000.0 * DEFAULT_DT,
		"gap_before_initial_step": 128.0 - width * 0.5 - (16.0 + radius),
		"observation_limit": "States are sampled after manual steps; no assertion about substep peak penetration."}
	_check(max_penetration <= CCD_PENETRATION_ALLOWANCE, "CCD_PENETRATION")
	_check(not fully_crossed, "CCD_FULL_TRAVERSAL")
	_check(max_contacts > 0, "CCD_CONTACT_MISSING")
	_check(absf(Vector2(final_state.velocity).x) <= 1.0, "CCD_VELOCITY_NOT_ARRESTED")
	_finish_probe(spec)


func _check(passed: bool, code: String, details: Dictionary = {}) -> void:
	_probe.checks.append({"passed": passed, "code": code, "details": details})


func _finish_probe(spec: Dictionary) -> void:
	var failures: Array[String] = []
	for check: Dictionary in _probe.checks:
		if not check.passed:
			failures.append(str(check.code))
	var expected: Array = spec.get("expected_failure_codes", [])
	var status := "PASS" if failures.is_empty() else "FAIL"
	if not expected.is_empty():
		var all_expected := failures.size() == expected.size()
		for code: String in expected:
			all_expected = all_expected and code in failures
		status = "CONTROL_DETECTED" if all_expected else "CONTROL_INVALID"
	_probe.status = status
	_probe.failure_codes = failures
	_probe.manual_steps = _world.steps
	_results.append(_probe.duplicate(true))
	if _world.factory == "node":
		_world.viewport.free()
	else:
		for entry: Dictionary in _world.bodies.values():
			PhysicsServer2D.free_rid(entry.rid)
		PhysicsServer2D.free_rid(_world.space)
	_world.clear()


func _write_receipt(receipt: Dictionary) -> void:
	var file := FileAccess.open(_receipt_path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write flight diagnostic receipt: " + _receipt_path)
		quit(2)
		return
	file.store_string(JSON.stringify(_json(receipt), "\t", true, true))
	file.close()


func _json(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[str(key)] = _json(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(_json(item))
		return result
	return value
