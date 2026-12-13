extends RefCounted

# Research apparatus; direct server state is authoritative.
const SERVER := &"RapierPhysicsServer2D"
var config: Dictionary
var dt: float = 1.0 / 60.0
var step_index: int = 0
var checks: Array[Dictionary] = []
var metrics: Dictionary = {}
var samples: Array[Dictionary] = []
var lifecycle: Array[Dictionary] = []
var generation: int = 0
var _tree: SceneTree
var _viewport: SubViewport
var _owner: Node2D
var _space: RID
var _bodies: Dictionary = {}
var _joints: Dictionary = {}
var _specs: Dictionary = {}
var _adapter: RefCounted
var _adapter_dirty := true
var _chain := ""
var _sample_file: FileAccess
var _events_file: FileAccess
var _last_rows: Array = []
var _last_rows_serialized := "[]"
var _failure_count := 0
var _sample_total := 0
var _check_total := 0
var _retained_successes := 0
var _successes_dropped := 0
var _check_counts: Dictionary = {}
var _sample_peaks := {"reported_contact_points": 0, "sleeping": 0, "bodies": 0, "joints": 0, "shapes": 0}
var costs := {"create": 0, "destroy": 0, "shape_replace": 0, "joint_create": 0, "teardown": 0, "reconstruction": 0, "create_max": 0, "destroy_max": 0, "teardown_max": 0, "reconstruction_max": 0}
var counts := {"created": 0, "removed": 0, "refused": 0, "peak_bodies": 0, "peak_shapes": 0, "peak_joints": 0, "adapter_rebuilds": 0}

func setup(tree: SceneTree, settings: Dictionary) -> void:
	_tree = tree
	config = settings.duplicate(true)
	if config.has("sample_path"):
		_sample_file = FileAccess.open(str(config.sample_path), FileAccess.WRITE)
		check(_sample_file != null, "sample_file_open")
	if config.has("events_path"):
		_events_file = FileAccess.open(str(config.events_path), FileAccess.WRITE)
		check(_events_file != null, "events_file_open")
	if int(config.get("sample_retention_limit", -1)) >= 0:
		check(_sample_file != null and bool(config.get("streaming_observer", false)), "bounded_observer_requires_stream")
	_new_world()

func _new_world() -> void:
	generation += 1
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(1024, 768)
	_viewport.disable_3d = true
	_viewport.world_2d = World2D.new()
	_tree.root.add_child(_viewport)
	_owner = Node2D.new()
	_viewport.add_child(_owner)
	_space = _viewport.world_2d.space
	PhysicsServer2D.space_set_active(_space, false)
	_adapter_dirty = true
	_event("world_created", {})

func check(condition: bool, code: String, details: Dictionary = {}) -> void:
	var row := {"passed": condition, "code": code, "step": step_index, "generation": generation, "details": _json_value(details)}
	_check_total += 1
	if not _check_counts.has(code):
		_check_counts[code] = {"passed": 0, "failed": 0}
	_check_counts[code]["passed" if condition else "failed"] += 1
	var limit := int(config.get("success_check_retention_limit", -1))
	if not condition or limit < 0 or _retained_successes < limit:
		checks.append(row)
		if condition:
			_retained_successes += 1
	else:
		_successes_dropped += 1
	if not condition:
		_failure_count += 1
		_event("check_failed", row)

func metric(name: String, value: Variant) -> void:
	metrics[name] = _json_value(value)

func _event(kind: String, values: Dictionary) -> void:
	var row := {"kind": kind, "step": step_index, "generation": generation, "values": _json_value(values)}
	lifecycle.append(row)
	if lifecycle.size() > 128:
		lifecycle.pop_front()
	if _events_file != null:
		_events_file.store_line(JSON.stringify(row))
		_events_file.flush()

func add_body(id: String, spec: Dictionary) -> bool:
	if _bodies.has(id) or _bodies.size() >= int(config.get("capacity", 4096)):
		counts.refused += 1
		_event("body_refused", {"id": id, "live": _bodies.size()})
		return false
	var start := Time.get_ticks_usec()
	var body := RigidBody2D.new()
	body.position = spec.get("position", Vector2.ZERO)
	body.rotation = float(spec.get("angle", 0.0))
	body.mass = float(spec.get("mass", 1.0))
	body.gravity_scale = float(spec.get("gravity_scale", 1.0))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = float(spec.get("linear_damp", 0.0))
	body.angular_damp = float(spec.get("angular_damp", 0.0))
	body.can_sleep = bool(spec.get("can_sleep", true))
	body.max_contacts_reported = 64
	body.collision_layer = int(spec.get("collision_layer", 1))
	body.collision_mask = int(spec.get("collision_mask", 1))
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = float(spec.get("friction", 0.78))
	body.physics_material_override.bounce = float(spec.get("bounce", 0.0))
	if spec.has("inertia"):
		body.inertia = float(spec.inertia)
	if spec.has("center_of_mass"):
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = spec.center_of_mass
	for item: Dictionary in spec.get("shapes", [{"kind": "box", "size": Vector2(8, 8)}]):
		_attach_shape(body, item)
	_owner.add_child(body)
	_bodies[id] = body
	_specs[id] = spec.duplicate(true)
	if str(spec.get("mode", "dynamic")) == "static":
		PhysicsServer2D.body_set_mode(body.get_rid(), PhysicsServer2D.BODY_MODE_STATIC)
	_set_ccd(id, bool(spec.get("ccd", true)))
	set_velocity(id, spec.get("velocity", Vector2.ZERO), float(spec.get("angular_velocity", 0.0)))
	set_sleeping(id, bool(spec.get("sleeping", false)))
	counts.created += 1
	counts.peak_bodies = maxi(counts.peak_bodies, _bodies.size())
	counts.peak_shapes = maxi(counts.peak_shapes, shape_count())
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.create += elapsed_usec
	costs.create_max = maxi(costs.create_max, elapsed_usec)
	_adapter_dirty = true
	_event("body_created", {"id": id, "mode": spec.get("mode", "dynamic")})
	return true

func _attach_shape(body: RigidBody2D, spec: Dictionary) -> void:
	var node := CollisionShape2D.new()
	node.position = spec.get("position", Vector2.ZERO)
	node.rotation = float(spec.get("angle", 0.0))
	if str(spec.get("kind", "box")) == "circle":
		var shape := CircleShape2D.new()
		shape.radius = float(spec.get("radius", 4.0))
		node.shape = shape
	else:
		var shape := RectangleShape2D.new()
		shape.size = spec.get("size", Vector2(8, 8))
		node.shape = shape
	body.add_child(node)

func remove_body(id: String) -> bool:
	if not _bodies.has(id):
		return false
	var start := Time.get_ticks_usec()
	_release_adapter()
	for joint_id: String in _joints.keys():
		var entry: Dictionary = _joints[joint_id]
		if entry.spec.a == id or entry.spec.b == id:
			remove_joint(joint_id)
	_bodies[id].free()
	_bodies.erase(id)
	_specs.erase(id)
	counts.removed += 1
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.destroy += elapsed_usec
	costs.destroy_max = maxi(costs.destroy_max, elapsed_usec)
	_adapter_dirty = true
	_event("body_removed", {"id": id})
	return true

func add_joint(id: String, spec: Dictionary) -> bool:
	if _joints.has(id) or not _bodies.has(spec.a) or not _bodies.has(spec.b):
		return false
	var start := Time.get_ticks_usec()
	var a: RID = _bodies[spec.a].get_rid()
	var b: RID = _bodies[spec.b].get_rid()
	var joint := PhysicsServer2D.joint_create()
	match str(spec.kind):
		"pin":
			PhysicsServer2D.joint_make_pin(joint, spec.anchor, a, b)
		"spring":
			PhysicsServer2D.joint_make_damped_spring(joint, spec.anchor_a, spec.anchor_b, a, b)
			PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_REST_LENGTH, float(spec.rest_length))
			PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_STIFFNESS, float(spec.stiffness))
			PhysicsServer2D.damped_spring_joint_set_param(joint, PhysicsServer2D.DAMPED_SPRING_DAMPING, float(spec.damping))
		"groove":
			PhysicsServer2D.joint_make_groove(joint, spec.groove_a, spec.groove_b, spec.anchor_b, a, b)
		_:
			PhysicsServer2D.free_rid(joint)
			check(false, "joint_kind", {"spec": spec})
			return false
	PhysicsServer2D.joint_disable_collisions_between_bodies(joint, bool(spec.get("disable_collision", true)))
	_joints[id] = {"rid": joint, "spec": spec.duplicate(true)}
	counts.peak_joints = maxi(counts.peak_joints, _joints.size())
	costs.joint_create += Time.get_ticks_usec() - start
	return true

func remove_joint(id: String) -> bool:
	if not _joints.has(id):
		return false
	PhysicsServer2D.free_rid(_joints[id].rid)
	_joints.erase(id)
	_event("joint_removed", {"id": id})
	return true

func state(id: String) -> Dictionary:
	if not _bodies.has(id):
		return {}
	var rid: RID = _bodies[id].get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	return {"position": pose.origin, "angle": pose.get_rotation(),
		"velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"sleeping": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING),
		"mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
		"inertia": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA),
		"center_of_mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
		"mode": "static" if PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_STATIC else "dynamic",
		"shape_count": PhysicsServer2D.body_get_shape_count(rid),
		"ccd_mode": PhysicsServer2D.body_get_continuous_collision_detection_mode(rid),
		"contacts": direct.get_contact_count() if direct != null else 0,
		"inverse_mass": direct.inverse_mass if direct != null else null,
		"inverse_inertia": direct.inverse_inertia if direct != null else null}

func body_ids() -> Array:
	return _bodies.keys()

func shape_count() -> int:
	var count := 0
	for body: RigidBody2D in _bodies.values():
		count += PhysicsServer2D.body_get_shape_count(body.get_rid())
	return count

func apply_impulse(id: String, impulse: Vector2, torque: float = 0.0) -> void:
	if not _bodies.has(id):
		check(false, "impulse_missing_body", {"id": id})
		return
	PhysicsServer2D.body_apply_central_impulse(_bodies[id].get_rid(), impulse)
	if torque != 0.0:
		PhysicsServer2D.body_apply_torque_impulse(_bodies[id].get_rid(), torque)

func apply_force(id: String, force: Vector2, position: Vector2 = Vector2.ZERO) -> void:
	PhysicsServer2D.body_apply_force(_bodies[id].get_rid(), force, position)

func set_velocity(id: String, velocity: Vector2, angular: float = 0.0) -> void:
	var rid: RID = _bodies[id].get_rid()
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, angular)

func set_sleeping(id: String, sleeping: bool) -> void:
	PhysicsServer2D.body_set_state(_bodies[id].get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, sleeping)

func set_mass(id: String, mass: float) -> void:
	_bodies[id].mass = mass
	_specs[id].mass = mass

func set_inertia(id: String, inertia: float) -> void:
	_bodies[id].inertia = inertia
	_specs[id].inertia = inertia

func set_center_of_mass(id: String, center: Vector2) -> void:
	_bodies[id].center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	_bodies[id].center_of_mass = center
	_specs[id].center_of_mass = center

func set_mode(id: String, mode: String) -> void:
	# Mode changes keep the same live node/RID membership in the selected owner.
	PhysicsServer2D.body_set_mode(_bodies[id].get_rid(), PhysicsServer2D.BODY_MODE_STATIC if mode == "static" else PhysicsServer2D.BODY_MODE_RIGID)
	_specs[id].mode = mode

func replace_shapes(id: String, shapes: Array) -> void:
	var start := Time.get_ticks_usec()
	var body: RigidBody2D = _bodies[id]
	for node: Node in body.get_children():
		node.free()
	for spec: Dictionary in shapes:
		_attach_shape(body, spec)
	_specs[id].shapes = shapes.duplicate(true)
	costs.shape_replace += Time.get_ticks_usec() - start
	_event("shapes_replaced", {"id": id, "count": shapes.size()})

func _set_ccd(id: String, enabled: bool) -> void:
	PhysicsServer2D.body_set_continuous_collision_detection_mode(_bodies[id].get_rid(), PhysicsServer2D.CCD_MODE_CAST_SHAPE if enabled else PhysicsServer2D.CCD_MODE_DISABLED)

func _release_adapter() -> void:
	if _adapter != null:
		_adapter.call("shutdown")
		_adapter = null
		PhysicsServer2D.space_set_active(_space, false)
	_adapter_dirty = true

func prepare_adapter() -> bool:
	var kind := str(config.get("adapter", "direct"))
	if kind == "direct" or not _adapter_dirty:
		return true
	var start := Time.get_ticks_usec()
	_release_adapter()
	var path := "res://scripts/rapier_owned_session.gd" if kind == "owned" else "res://scripts/rapier_physics_bridge.gd"
	if not ResourceLoader.exists(path):
		check(false, "adapter_unavailable", {"path": path})
		return false
	var script: Script = load(path)
	_adapter = script.new()
	var members: Array[RigidBody2D] = []
	var sizes := PackedVector2Array()
	for id: String in _bodies.keys():
		if str(_specs[id].get("mode", "dynamic")) == "static":
			continue
		members.append(_bodies[id])
		var bounds := Vector2.ONE
		for shape: Dictionary in _specs[id].get("shapes", []):
			var size: Vector2 = shape.get("size", Vector2.ONE * float(shape.get("radius", 0.5)) * 2.0)
			bounds = bounds.max(size + Vector2(shape.get("position", Vector2.ZERO)).abs() * 2.0)
		sizes.append(bounds)
	if members.is_empty():
		check(false, "adapter_empty_members")
		_adapter = null
		return false
	var error: int = _adapter.call("initialize", _space, members, sizes)
	check(error == OK, "adapter_initialize", {"error": error, "members": members.size()})
	if error != OK:
		_adapter = null
		return false
	# Preserve declared CCD treatments after bridge initialization forces CCD on.
	for id: String in _bodies:
		_set_ccd(id, bool(_specs[id].get("ccd", true)))
	_adapter_dirty = false
	counts.adapter_rebuilds += 1
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.reconstruction += elapsed_usec
	costs.reconstruction_max = maxi(costs.reconstruction_max, elapsed_usec)
	return true

func submit_owned(commands: Array) -> Dictionary:
	if _adapter == null or not _adapter.has_method("submit_commands"):
		return {"accepted": false, "reason": "adapter_unavailable"}
	return _adapter.call("submit_commands", {"generation": _adapter.call("generation"), "sequence": int(_adapter.get("_accepted_sequence")) + 1, "target_step": _adapter.call("next_step"), "commands": commands})

func owned_observation() -> Dictionary:
	return _adapter.call("observe") if _adapter != null and _adapter.has_method("observe") else {}

func advance() -> Dictionary:
	if not prepare_adapter():
		return {"completed": false}
	var start := Time.get_ticks_usec()
	var solver_usec := 0
	var flush_usec := 0
	var publication_usec := 0
	var treatment := str(config.get("fault", "none"))
	var skip_integration := treatment == "skip_step" or (treatment == "skip_step_after_warmup" and step_index >= int(config.get("fault_after_step", -1)))
	if skip_integration:
		pass # Explicit apparatus sensitivity control only.
	elif _adapter == null:
		ClassDB.class_call_static(SERVER, &"space_step", _space, dt)
		solver_usec = Time.get_ticks_usec() - start
		var flush_start := Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER, &"space_flush_queries", _space)
		flush_usec = Time.get_ticks_usec() - flush_start
	else:
		if _adapter.has_method("advance"):
			var outcome: Dictionary = _adapter.call("advance")
			check(bool(outcome.get("accepted", false)) and outcome.get("reason") == "stepped", "owned_step_completed", outcome)
			if not bool(outcome.get("accepted", false)):
				return {"completed": false}
			publication_usec = int(outcome.get("publication_usec", 0))
		else:
			_adapter.call("step")
		solver_usec = roundi(float(_adapter.call("last_step_time_ms")) * 1000.0)
		flush_usec = roundi(float(_adapter.call("last_flush_time_ms")) * 1000.0)
	var total_usec := Time.get_ticks_usec() - start
	step_index += 1
	return {"completed": true, "step_usec": total_usec, "solver_usec": solver_usec, "flush_usec": flush_usec, "publication_usec": publication_usec, "semantic_step_executed": not skip_integration}

func sample(timing: Dictionary) -> Dictionary:
	var start := Time.get_ticks_usec()
	var rows: Array = []
	var sleeping := 0
	var dynamic := 0
	var contacts := 0
	var saturated := 0
	var max_speed := 0.0
	var finite := true
	var ids := _bodies.keys()
	ids.sort()
	for id: String in ids:
		var s := state(id)
		var position: Vector2 = s.position
		var velocity: Vector2 = s.velocity
		finite = finite and position.is_finite() and velocity.is_finite() and is_finite(float(s.angle)) and is_finite(float(s.angular_velocity))
		if s.mode == "dynamic":
			dynamic += 1
			if s.sleeping:
				sleeping += 1
		contacts += int(s.contacts)
		if int(s.contacts) >= 64:
			saturated += 1
		max_speed = maxf(max_speed, velocity.length())
		rows.append([id, s.mode, snappedf(position.x, 0.0001), snappedf(position.y, 0.0001), snappedf(float(s.angle), 0.0001), snappedf(velocity.x, 0.0001), snappedf(velocity.y, 0.0001), snappedf(float(s.angular_velocity), 0.0001), bool(s.sleeping), float(s.mass)])
	if not finite:
		check(false, "nonfinite_state")
	var serialized := JSON.stringify(rows)
	var digest := serialized.sha256_text()
	_chain = (_chain + digest).sha256_text()
	_last_rows = rows
	_last_rows_serialized = serialized
	var row := {"step": step_index, "generation": generation, "bodies": ids.size(), "dynamic_bodies": dynamic, "static_bodies": ids.size() - dynamic, "shapes": shape_count(), "joints": _joints.size(), "sleeping": sleeping, "reported_contact_points": contacts, "contact_report_saturated_bodies": saturated, "max_speed": max_speed, "finite": finite, "state_digest": digest, "trace_digest": _chain, "godot_static_memory_bytes": OS.get_static_memory_usage()}
	row.merge(timing)
	row["observer_usec"] = Time.get_ticks_usec() - start
	_sample_total += 1
	for key: String in _sample_peaks:
		_sample_peaks[key] = maxi(int(_sample_peaks[key]), int(row[key]))
	var retention := int(config.get("sample_retention_limit", -1))
	if retention != 0:
		samples.append(row)
		if retention > 0 and samples.size() > retention:
			samples.pop_front()
	if _sample_file != null:
		_sample_file.store_line(JSON.stringify(row))
		if step_index % 30 == 0:
			_sample_file.flush()
	return row

func reset_world() -> void:
	var start := Time.get_ticks_usec()
	teardown()
	_new_world()
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.reconstruction += elapsed_usec
	costs.reconstruction_max = maxi(costs.reconstruction_max, elapsed_usec)

func reconstruct_projection() -> void:
	var saved: Array = []
	var saved_joints: Dictionary = {}
	for id: String in _bodies:
		var spec: Dictionary = _specs[id].duplicate(true)
		var s := state(id)
		for key: String in ["position", "angle", "velocity", "angular_velocity", "sleeping", "mass", "mode"]:
			spec[key] = s[key]
		saved.append({"id": id, "spec": spec})
	for id: String in _joints:
		saved_joints[id] = _joints[id].spec.duplicate(true)
	var start := Time.get_ticks_usec()
	var previous: int = costs.reconstruction
	reset_world()
	for row: Dictionary in saved:
		check(add_body(row.id, row.spec), "reconstruction_body")
	for id: String in saved_joints:
		check(add_joint(id, saved_joints[id]), "reconstruction_joint")
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.reconstruction = previous + elapsed_usec
	costs.reconstruction_max = maxi(costs.reconstruction_max, elapsed_usec)
	_event("projection_reconstructed", {"bodies": saved.size(), "exact_solver_state": false})

func teardown() -> void:
	var start := Time.get_ticks_usec()
	_release_adapter()
	for id: String in _joints.keys():
		remove_joint(id)
	for id: String in _bodies.keys():
		remove_body(id)
	if is_instance_valid(_viewport):
		_viewport.free()
	_owner = null
	_viewport = null
	_space = RID()
	var elapsed_usec := Time.get_ticks_usec() - start
	costs.teardown += elapsed_usec
	costs.teardown_max = maxi(costs.teardown_max, elapsed_usec)
	_event("world_retired", {"bodies_remaining": _bodies.size(), "joints_remaining": _joints.size()})

func final_record() -> Dictionary:
	var accounting := counts.duplicate()
	accounting.merge({"live_bodies": _bodies.size(), "live_joints": _joints.size(), "worlds_created": generation,
		"scope": "fixture_registered_resources", "excludes": ["adapter_internal_RIDs", "backend_internal_resources"]})
	return {"checks": checks, "failures": _failure_count, "check_counts": _check_counts,
		"check_accounting": {"total": _check_total, "retained": checks.size(), "successes_dropped": _successes_dropped, "failures_retained": _failure_count},
		"sample_accounting": {"total": _sample_total, "retained": samples.size(), "dropped": _sample_total - samples.size()},
		"sample_peaks": _sample_peaks, "metrics": metrics, "final_state": _last_rows,
		"final_state_serialized": _last_rows_serialized, "final_state_digest": _last_rows_serialized.sha256_text(), "trace_digest": _chain,
		"lifecycle_tail": lifecycle, "resource_accounting": accounting, "cost_usec": costs}

func close_files() -> void:
	var sample_ok := true
	var events_ok := true
	if _sample_file != null:
		_sample_file.flush()
		sample_ok = _sample_file.get_error() == OK
		_sample_file.close()
		_sample_file = null
	if _events_file != null:
		_events_file.flush()
		events_ok = _events_file.get_error() == OK
		_events_file.close()
		_events_file = null
	check(sample_ok, "sample_stream_write")
	check(events_ok, "event_stream_write")

func draw_snapshot() -> Array:
	var out: Array = []
	for id: String in _bodies:
		out.append({"id": id, "state": state(id), "shapes": _specs[id].get("shapes", [])})
	return out

func _json_value(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in value:
			out[str(key)] = _json_value(value[key])
		return out
	if value is Array:
		var out: Array = []
		for item: Variant in value:
			out.append(_json_value(item))
		return out
	return value
