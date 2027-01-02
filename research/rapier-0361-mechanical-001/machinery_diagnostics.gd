extends SceneTree

# Additive standalone observer diagnostic. No acceptance-lane oracle is changed.
# A tiny project must select the pinned Rapier extension before this script loads.
# The Python companion registers cases and evaluates actual server observations.
const SERVER := &"RapierPhysicsServer2D"
const DT := 1.0 / 60.0
var _request: Dictionary = {}
var _viewport: SubViewport
var _owner: Node2D
var _space: RID
var _bodies: Dictionary = {}
var _callbacks: Dictionary = {}
var _rows: Array = []
var _applied_impulses: Array = []
var _step: int = 0
var _steps_executed: int = 0
var _initial: Dictionary = {}
var _receipt_path := ""
var _state_manager: Node
var _state_exports: Array = []


func _init() -> void:
	var request_path := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--request="):
			request_path = argument.trim_prefix("--request=")
		elif argument.begins_with("--receipt="):
			_receipt_path = argument.trim_prefix("--receipt=")
	if request_path.is_empty() or _receipt_path.is_empty():
		push_error("machinery_diagnostics requires --request=... and --receipt=...")
		quit(2)
		return
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(request_path))
	if not decoded is Dictionary:
		push_error("Invalid diagnostic request JSON")
		quit(2)
		return
	_request = decoded
	call_deferred("_run")


func _v(value: Vector2) -> Array:
	return [value.x, value.y]


func _callback(state: PhysicsDirectBodyState2D, id: String) -> void:
	var entry: Dictionary = _callbacks[id]
	entry.calls += 1
	entry.max_contacts = maxi(int(entry.max_contacts), state.get_contact_count())
	entry.contact_sum += state.get_contact_count()
	if state.get_contact_count() > 0 and entry.first_contact.is_empty():
		entry.first_contact = {"observation_step": _step, "contacts": state.get_contact_count(),
			"position": _v(state.transform.origin), "velocity": _v(state.linear_velocity)}


func _body(id: String, position: Vector2, kind: String, radius: float,
		mass: float, velocity: Vector2, static_body: bool = false) -> void:
	var body := RigidBody2D.new()
	body.name = id
	body.position = position
	body.mass = mass
	body.gravity_scale = 1.0 if str(_request.scenario) == "ground" and not static_body else 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = bool(_request.can_sleep)
	body.max_contacts_reported = int(_request.report_limit)
	body.collision_layer = 0 if str(_request.fault) == "disable_collision" else 1
	body.collision_mask = body.collision_layer
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.0
	body.physics_material_override.bounce = 0.0
	var node := CollisionShape2D.new()
	if kind == "circle":
		var shape := CircleShape2D.new()
		shape.radius = radius
		node.shape = shape
	else:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(radius * 2.0, radius * 2.0)
		if static_body:
			shape.size = Vector2(40.0, 10.0)
		node.shape = shape
	body.add_child(node)
	_owner.add_child(body)
	_bodies[id] = body
	var rid: RID = body.get_rid()
	if static_body:
		PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC)
	var ccd_mode: int = int(_request.ccd_mode)
	if id.begins_with("target_") and _request.target_ccd_mode != null:
		ccd_mode = int(_request.target_ccd_mode)
	elif id.begins_with("projectile_") and _request.projectile_ccd_mode != null:
		ccd_mode = int(_request.projectile_ccd_mode)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(rid, ccd_mode)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	if PhysicsServer2D.has_method("body_set_contacts_reported_depth_threshold"):
		PhysicsServer2D.call("body_set_contacts_reported_depth_threshold", rid, float(_request.depth_threshold))
	ClassDB.class_call_static(SERVER, &"body_set_contact_force_threshold", rid, float(_request.force_threshold))
	_callbacks[id] = {"calls": 0, "max_contacts": 0, "contact_sum": 0, "first_contact": {}}
	if bool(_request.callbacks) and str(_request.callback_phase) == "early":
		PhysicsServer2D.body_set_force_integration_callback(rid, _callback.bind(id))


func _snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	for id: String in _bodies:
		var rid: RID = _bodies[id].get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
		var contacts: Array = []
		if direct != null:
			for index: int in range(direct.get_contact_count()):
				var other_id := "unknown"
				var other: RID = direct.get_contact_collider(index)
				for candidate: String in _bodies:
					if _bodies[candidate].get_rid() == other:
						other_id = candidate
				contacts.append({"other": other_id,
					"local_position": _v(direct.get_contact_local_position(index)),
					"collider_position": _v(direct.get_contact_collider_position(index)),
					"normal": _v(direct.get_contact_local_normal(index)),
					"impulse": _v(direct.get_contact_impulse(index))})
		var depth_readback: Variant = null
		if PhysicsServer2D.has_method("body_get_contacts_reported_depth_threshold"):
			depth_readback = PhysicsServer2D.call("body_get_contacts_reported_depth_threshold", rid)
		snapshot[id] = {"position": _v(pose.origin), "angle": pose.get_rotation(),
			"velocity": _v(velocity), "angular_velocity": angular,
			"mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
			"mode": PhysicsServer2D.body_get_mode(rid),
			"sleeping": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING),
			"can_sleep": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_CAN_SLEEP),
			"ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(rid),
			"collision_layer": PhysicsServer2D.body_get_collision_layer(rid),
			"collision_mask": PhysicsServer2D.body_get_collision_mask(rid),
			"direct_state_present": direct != null, "contacts": contacts,
			"report_limit": PhysicsServer2D.body_get_max_contacts_reported(rid),
			"depth_threshold": depth_readback,
			"force_threshold": ClassDB.class_call_static(SERVER, &"body_get_contact_force_threshold", rid),
			"finite": pose.origin.is_finite() and velocity.is_finite() and is_finite(angular)}
	return snapshot


func _contact_counts(snapshot: Dictionary) -> Dictionary:
	var counts: Dictionary = {}
	for id: String in snapshot:
		counts[id] = snapshot[id].contacts.size()
	return counts


func _pair_impulses() -> Array:
	var rows: Array = []
	if str(_request.scenario) != "impact":
		return rows
	for index: int in range(int(_request.pairs)):
		var target: RID = _bodies["target_%02d" % index].get_rid()
		var projectile: RID = _bodies["projectile_%02d" % index].get_rid()
		var target_impulse: Vector2 = ClassDB.class_call_static(SERVER, &"bodies_get_contact_impulse", target, projectile)
		var projectile_impulse: Vector2 = ClassDB.class_call_static(SERVER, &"bodies_get_contact_impulse", projectile, target)
		rows.append({"pair": index, "target": _v(target_impulse), "projectile": _v(projectile_impulse)})
	return rows


func _flush() -> void:
	ClassDB.class_call_static(SERVER, &"space_flush_queries", _space)


func _register_callbacks() -> void:
	if not bool(_request.callbacks):
		return
	for id: String in _bodies:
		PhysicsServer2D.body_set_force_integration_callback(_bodies[id].get_rid(), _callback.bind(id))


func _export_state() -> void:
	var requested := false
	for value: Variant in _request.export_steps:
		requested = requested or int(value) == _step
	if _state_manager == null or not requested:
		return
	var exported: Variant = _state_manager.call("export_state", _space, "Json")
	var name: String = "state_%04d.json" % _step
	var path: String = _receipt_path.get_base_dir().path_join(name)
	var handle: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if exported is String and handle != null:
		handle.store_string(exported)
		handle.close()
		_state_exports.append({"step": _step, "name": name, "sha256": FileAccess.get_sha256(path)})
	else:
		push_error("Diagnostic state export unavailable")


func _run() -> void:
	if not ClassDB.class_exists(SERVER) or ProjectSettings.get_setting("physics/2d/physics_engine") != "Rapier2D":
		push_error("The diagnostic requires the actual Rapier2D backend")
		quit(2)
		return
	if int(_request.pairs) < 1 or int(_request.pairs) > 16 or int(_request.steps) < 60 or int(_request.steps) > 600:
		push_error("Diagnostic population/duration out of bounds")
		quit(2)
		return
	ProjectSettings.set_setting("physics/2d/default_gravity", 156.0)
	ProjectSettings.set_setting("physics/2d/default_linear_damp", 0.0)
	ProjectSettings.set_setting("physics/2d/default_angular_damp", 0.0)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1024, 768)
	_viewport.disable_3d = true
	_viewport.world_2d = World2D.new()
	root.add_child(_viewport)
	_owner = Node2D.new()
	_viewport.add_child(_owner)
	_space = _viewport.world_2d.space
	PhysicsServer2D.space_set_active(_space, false)
	for index: int in range(int(_request.pairs)):
		var position := Vector2(float(_request.origin_x) + float(index) * 160.0, float(_request.origin_y))
		var suffix: String = "%02d" % index
		if str(_request.scenario) == "ground":
			_body("target_" + suffix, position, "circle", 3.0, 4.0, Vector2.ZERO)
			if str(_request.fault) != "omit_floor":
				_body("floor_" + suffix, position + Vector2(0, 100), "box", 5.0, 1.0, Vector2.ZERO, true)
		elif str(_request.scenario) == "impulse":
			_body("target_" + suffix, position, "box", 6.0, float(_request.target_mass), Vector2.ZERO)
		else:
			_body("target_" + suffix, position, str(_request.target_shape), 6.0,
				float(_request.target_mass), Vector2.ZERO)
			_body("projectile_" + suffix, position - Vector2(float(_request.separation), 0),
				str(_request.projectile_shape), 1.0, float(_request.projectile_mass),
				Vector2(float(_request.velocity), 0))
	_initial = _snapshot()
	if str(_request.callback_phase) == "after_initial":
		_register_callbacks()
	if not _request.export_steps.is_empty():
		_state_manager = ClassDB.instantiate(&"StateManager2D")
		root.add_child(_state_manager)
		_state_manager.set("root_node", _owner)
	var created: int = _bodies.size()
	var automatic: bool = str(_request.cadence) == "automatic"
	if automatic:
		PhysicsServer2D.space_set_active(_space, true)
	var initial_physics_frame: int = Engine.get_physics_frames()
	for tick: int in range(int(_request.steps)):
		_step = tick + 1
		if str(_request.callback_phase) == "each_step":
			_register_callbacks()
		if str(_request.scenario) == "impulse" and tick == 30:
			for index: int in range(int(_request.pairs)):
				var id: String = "target_%02d" % index
				var before: Dictionary = _snapshot()[id]
				if str(_request.fault) != "omit_impulse":
					PhysicsServer2D.body_apply_central_impulse(_bodies[id].get_rid(), Vector2(8.0, 0))
				_applied_impulses.append({"step": _step, "body": id, "requested": [8.0, 0.0],
					"omitted": str(_request.fault) == "omit_impulse", "before": before,
					"after": _snapshot()[id]})
		var phase_counts: Dictionary = {"before": _contact_counts(_snapshot())}
		if str(_request.cadence) == "flush_then_step":
			_flush()
		if automatic:
			await physics_frame
			await process_frame
		else:
			if str(_request.fault) != "skip_step":
				ClassDB.class_call_static(SERVER, &"space_step", _space, DT)
				_steps_executed += 1
		var after_step: Dictionary = _snapshot()
		phase_counts["after_step"] = _contact_counts(after_step)
		if not automatic and str(_request.cadence) in ["step_flush", "double_flush", "yield_frame"]:
			_flush()
		elif not automatic and str(_request.cadence) == "alternate_flush" and tick % 2 == 1:
			_flush()
		phase_counts["after_flush"] = _contact_counts(_snapshot())
		if str(_request.cadence) == "double_flush":
			_flush()
			phase_counts["after_second_flush"] = _contact_counts(_snapshot())
		if str(_request.cadence) == "yield_frame":
			await process_frame
		_rows.append({"step": _step, "engine_physics_frame": Engine.get_physics_frames(),
			"states": _snapshot(), "phase_contact_counts": phase_counts, "pair_impulses": _pair_impulses()})
		_export_state()
	var final_physics_frame: int = Engine.get_physics_frames()
	var callbacks_before_teardown: Dictionary = _callbacks.duplicate(true)
	PhysicsServer2D.space_set_active(_space, false)
	_flush()
	if _state_manager != null:
		_state_manager.free()
		_state_manager = null
	for id: String in _bodies.keys():
		_bodies[id].free()
	_bodies.clear()
	_viewport.free()
	_viewport = null
	_owner = null
	_space = RID()
	var result: Dictionary = {"schema": "cybersand.rapier-adversarial.machinery-diagnostics.v1",
		"configuration": _request, "completed": true, "godot_version": Engine.get_version_info(),
		"depth_threshold_api_supported": PhysicsServer2D.has_method("body_set_contacts_reported_depth_threshold"),
		"project_settings": {"predictive_allowance": ProjectSettings.get_setting("physics/rapier/solver/predictive_contact_allowance_threshold"),
			"length_unit": ProjectSettings.get_setting("physics/rapier/solver/length_unit_2d", null)},
		"initial": _initial, "samples": _rows, "callback_observations": _callbacks,
		"callbacks_before_teardown": callbacks_before_teardown, "state_exports": _state_exports,
		"impulses": _applied_impulses, "steps_requested": int(_request.steps),
		"manual_steps_executed": _steps_executed, "automatic": automatic,
		"engine_physics_frames_elapsed": final_physics_frame - initial_physics_frame,
		"bodies_created": created, "bodies_removed": created, "live_bodies": _bodies.size()}
	var handle: FileAccess = FileAccess.open(_receipt_path, FileAccess.WRITE)
	if handle == null:
		push_error("Cannot write diagnostic receipt")
		quit(2)
		return
	handle.store_string(JSON.stringify(result, "  ") + "\n")
	handle.close()
	print("MACHINERY_DIAGNOSTIC ", JSON.stringify({"id": _request.id, "receipt": _receipt_path,
		"bodies": created, "observations": _rows.size(), "manual_steps": _steps_executed}))
	quit(0)
