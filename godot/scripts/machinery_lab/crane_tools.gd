class_name CyberMachineryCraneTools
extends Node2D

# Optional components. The host alone advances the selected Rapier bridge.
# Model units: cells, seconds and authored mass. No gravity-changing controls.
const VERSION: int = 1
const KINDS: Array[String] = ["telescope", "ballast", "turret_azimuth", "turret_elevation"]
const CLAIM_KEY: StringName = &"machinery_lab_tool_claim"
var configured: bool = false
var fault: String = ""
var _chassis: RigidBody2D
var _space: RID
var _kind: String = ""
var _generation: int = 0
var _spec: Dictionary = {}
var _parts: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _joints: Array[Joint2D] = []
var _attachment: Dictionary = {}
var _previous: Dictionary = {}
var _target: float = 0.0
var _released: bool = false
var _closing: bool = false
var _pump_remaining: float = 0.0
var _pulse_cooldown: float = 0.0
var _pump_cooldown: float = 0.0
var _effort: float = 0.0
var _last_impulse: float = 0.0
var _work: float = 0.0
var _last_detach_reason: String = "none"


static func default_spec(kind: String = "telescope") -> Dictionary:
	return {"version": VERSION, "kind": kind, "mass": 3.0 if kind == "ballast" else 0.75,
		"gravity": 0.0 if kind == "turret_azimuth" else 156.0,
		"minimum": -18.0 if kind == "ballast" else 14.0,
		"maximum": 18.0 if kind == "ballast" else 48.0,
		"initial": 0.0 if kind == "ballast" else 20.0,
		"mount": Vector2(0.0, -9.0) if kind == "ballast" else Vector2.ZERO,
		"max_force": 3500.0, "max_torque": 24000.0,
		"stiffness": 45.0, "damping": 12.0, "speed": 18.0,
		"max_power": 30000.0, "kick_impulse": 18.0, "attachment_mass_limit": 4.0, "attachment_moment_limit": 24000.0,
		"lower_angle": -1.3, "upper_angle": 1.3, "angle_speed": 1.0}


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value) and float(value) == floorf(float(value)) and float(value) >= float(low) and float(value) <= float(high)


static func validate_spec(spec: Dictionary) -> String:
	if not _integer(spec.get("version", VERSION), VERSION, VERSION): return "Unknown machinery version."
	if not spec.get("kind", "") is String or str(spec.kind) not in KINDS: return "Unknown machinery kind."
	var bounds: Dictionary = {"mass": Vector2(0.1, 60.0), "gravity": Vector2(0.0, 500.0),
		"minimum": Vector2(-48.0, 64.0), "maximum": Vector2(-48.0, 64.0),
		"initial": Vector2(-48.0, 64.0), "max_force": Vector2(1.0, 20000.0),
		"max_torque": Vector2(1.0, 100000.0), "stiffness": Vector2(1.0, 80.0),
		"damping": Vector2(0.1, 30.0), "speed": Vector2(0.1, 40.0),
		"max_power": Vector2(1.0, 100000.0), "kick_impulse": Vector2(0.0, 100.0), "attachment_mass_limit": Vector2(0.1, 60.0),
		"attachment_moment_limit": Vector2(1.0, 100000.0),
		"lower_angle": Vector2(-1.5, 0.0), "upper_angle": Vector2(0.0, 1.5), "angle_speed": Vector2(0.1, 2.0)}
	for key: String in bounds:
		if not _number(spec.get(key)) or float(spec[key]) < bounds[key].x or float(spec[key]) > bounds[key].y:
			return "Invalid bounded machinery parameter: " + key
	if float(spec.maximum) - float(spec.minimum) < 4.0 or float(spec.maximum) - float(spec.minimum) > 96.0: return "Invalid slider travel."
	if float(spec.initial) < float(spec.minimum) or float(spec.initial) > float(spec.maximum): return "Initial slider position is outside its rail."
	if not spec.get("mount") is Vector2 or not Vector2(spec.mount).is_finite() or Vector2(spec.mount).length() > 64.0: return "Invalid local mount."
	if float(spec.upper_angle) - float(spec.lower_angle) < 0.2: return "Invalid rotary travel."
	if str(spec.kind) == "turret_azimuth" and float(spec.gravity) != 0.0: return "Azimuth is a top-view planar fixture requiring zero gravity."
	return ""


func configure(chassis: RigidBody2D, specification: Dictionary, generation: int, space: RID = RID()) -> Error:
	if configured or _closing: return ERR_ALREADY_IN_USE
	if not is_inside_tree() or not is_instance_valid(chassis) or not chassis.is_inside_tree() or generation < 1: return ERR_INVALID_PARAMETER
	var candidate: Dictionary = default_spec(str(specification.get("kind", "telescope")))
	candidate.merge(specification, true)
	fault = validate_spec(candidate)
	if not fault.is_empty(): return ERR_INVALID_DATA
	var wanted: RID = space if space.is_valid() else chassis.get_world_2d().space
	if not wanted.is_valid() or chassis.get_world_2d().space != wanted: return ERR_INVALID_PARAMETER
	_chassis = chassis
	_space = wanted
	_kind = str(candidate.kind)
	_generation = generation
	_spec = candidate
	_build()
	configured = true
	queue_redraw()
	return OK


static func pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)


static func velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)


static func omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))


static func local_com(body: RigidBody2D) -> Vector2:
	if body.center_of_mass_mode == RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM: return body.center_of_mass
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	return direct.center_of_mass_local if direct != null else body.center_of_mass


static func point_velocity(body: RigidBody2D, point: Vector2) -> Vector2:
	var arm: Vector2 = point - pose(body) * local_com(body)
	return velocity(body) + Vector2(-arm.y, arm.x) * omega(body)


func _slider() -> bool:
	return _kind in ["telescope", "ballast"]


func _joint(joint: Joint2D, a: RigidBody2D, b: RigidBody2D) -> void:
	joint.disable_collision = true
	add_child(joint)
	joint.node_a = joint.get_path_to(a)
	joint.node_b = joint.get_path_to(b)
	_joints.append(joint)


func _build() -> void:
	var frame: Transform2D = pose(_chassis)
	var mount: Vector2 = _spec.mount
	_target = float(_spec.initial) if _slider() else 0.0
	var body := RigidBody2D.new()
	var size: Vector2 = Vector2(8.0, 5.0) if _kind == "ballast" else (Vector2(14.0, 3.0) if _slider() else Vector2(20.0, 3.0))
	body.name = "Machinery_" + _kind
	body.position = to_local(frame * (mount + Vector2(_target if _slider() else 10.0, 0.0)))
	body.rotation = frame.get_rotation() - global_rotation
	body.mass = float(_spec.mass)
	body.inertia = maxf(0.01, body.mass * size.length_squared() / 12.0)
	body.gravity_scale = float(_spec.gravity) / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.02
	body.angular_damp = 0.04
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	_chassis.add_collision_exception_with(body)
	body.add_collision_exception_with(_chassis)
	_parts.append(body)
	_sizes.append(size)
	if _slider():
		# Distinct anchors along the rail provide a first-order rotational
		# lever arm. Merely offsetting parallel rails transversely permits large
		# angular drift before their second-order displacement becomes visible.
		for spacing: float in [-3.0, 3.0]:
			var rail := GrooveJoint2D.new()
			rail.position = to_local(frame * (mount + Vector2(float(_spec.minimum) + spacing, 0.0)))
			rail.rotation = frame.get_rotation() - PI * 0.5 - global_rotation
			rail.length = float(_spec.maximum) - float(_spec.minimum)
			rail.initial_offset = _target - float(_spec.minimum)
			_joint(rail, _chassis, body)
	else:
		var pin := PinJoint2D.new()
		pin.position = to_local(frame * mount)
		pin.softness = 0.0
		pin.angular_limit_enabled = true
		pin.angular_limit_lower = float(_spec.lower_angle)
		pin.angular_limit_upper = float(_spec.upper_angle)
		_joint(pin, _chassis, body)


func bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	result.assign(_parts)
	return result


func body_sizes() -> PackedVector2Array:
	return _sizes.duplicate()


func collision_rects(part_index: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if part_index >= 0 and part_index < _sizes.size():
		result.append({"center": Vector2.ZERO, "size": _sizes[part_index]})
	return result


func _axis(value: Variant) -> float:
	return clampf(float(value), -1.0, 1.0) if _number(value) else 0.0


func _pressed(input: Dictionary, key: String) -> bool:
	return input.get(key, false) == true and not bool(_previous.get(key, false))


func _impulse(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	if body.freeze or impulse.length_squared() < 0.000000001: return
	PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - pose(body).origin)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)


func _reciprocal_impulse(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	# Equal/opposite impulses on the same line preserve total momentum.
	_impulse(body, impulse, point)
	_impulse(_chassis, -impulse, point)


func advance(input: Dictionary, delta: float) -> void:
	if not configured or _closing or not fault.is_empty(): return
	if not is_finite(delta) or delta <= 0.0 or delta > 1.0 / 30.0 + 0.0000001:
		fault = "Machinery requires a bounded finite semantic step."
		clear_actions()
		return
	if not is_instance_valid(_chassis) or not _chassis.is_inside_tree():
		fault = "Machinery chassis ownership ended."
		clear_actions()
		return
	for body: RigidBody2D in [_chassis] + _parts:
		if not is_instance_valid(body) or not body.is_inside_tree() or not pose(body).is_finite() or not velocity(body).is_finite() or not is_finite(omega(body)):
			fault = "Machinery body state or lifetime is invalid."
			clear_actions()
			return
	if not _attachment.is_empty():
		var target: Variant = _attachment.body.get_ref()
		if not is_instance_valid(target) or not target is RigidBody2D or not target.is_inside_tree(): detach_tool("target_removed")
		elif not _payload_load_admitted(target): detach_tool("load_envelope_exceeded")
	_pump_remaining = maxf(0.0, _pump_remaining - delta)
	_pump_cooldown = maxf(0.0, _pump_cooldown - delta)
	_pulse_cooldown = maxf(0.0, _pulse_cooldown - delta)
	_effort = 0.0
	_last_impulse = 0.0
	if _pressed(input, "pump") and _pump_cooldown <= 0.0 and not _released:
		_pump_remaining = 0.25
		_pump_cooldown = 1.0
	if _pressed(input, "drop_weight"): drop_weight()
	if not _released:
		if _slider(): _advance_slider(input, delta)
		else: _advance_turret(input, delta)
	_previous = {"pump": input.get("pump", false) == true, "kick": input.get("kick", false) == true,
		"drop_weight": input.get("drop_weight", false) == true}
	queue_redraw()


func _advance_slider(input: Dictionary, delta: float) -> void:
	var body: RigidBody2D = _parts[0]
	var frame: Transform2D = pose(_chassis)
	var axis: Vector2 = frame.x.normalized()
	var point: Vector2 = pose(body).origin
	var mount: Vector2 = frame * Vector2(_spec.mount)
	var extension: float = (point - mount).dot(axis)
	var speed: float = (point_velocity(body, point) - point_velocity(_chassis, point)).dot(axis)
	var drive: float = _axis(input.get("actuator", input.get("trim", 0.0)))
	_target = clampf(_target + drive * float(_spec.speed) * delta, float(_spec.minimum), float(_spec.maximum))
	# Unweight shifts a physical counterweight to redistribute support load.
	if input.get("unweight", false) == true and _kind == "ballast":
		_target = move_toward(_target, float(_spec.minimum), float(_spec.speed) * delta)
	var inverse_base: float = 0.0 if _chassis.freeze else 1.0 / _chassis.mass
	var reduced_mass: float = 1.0 / (inverse_base + 1.0 / body.mass)
	var stiffness: float = minf(float(_spec.stiffness), 0.20 / (delta * delta))
	var damping: float = minf(float(_spec.damping), 0.8 / delta)
	var force: float = reduced_mass * (stiffness * (_target - extension) - damping * speed)
	force -= body.mass * _gravity().dot(axis)
	var boost: float = 1.5 if _pump_remaining > 0.0 else 1.0
	var limit: float = minf(float(_spec.max_force) * boost, float(_spec.max_power) * boost / maxf(1.0, absf(speed)))
	_effort = clampf(force, -limit, limit)
	_reciprocal_impulse(body, axis * _effort * delta, point)
	_work += absf(_effort * speed * delta)
	if _pressed(input, "kick") and _pulse_cooldown <= 0.0:
		var direction: float = signf(drive) if absf(drive) > 0.001 else signf(_target - extension)
		if direction == 0.0: direction = 1.0
		_last_impulse = direction * float(_spec.kick_impulse)
		_reciprocal_impulse(body, axis * _last_impulse, point)
		_pulse_cooldown = 0.85


func _gravity() -> Vector2:
	return Vector2(ProjectSettings.get_setting("physics/2d/default_gravity_vector", Vector2.DOWN)).normalized() * float(_spec.gravity)


func _advance_turret(input: Dictionary, delta: float) -> void:
	var body: RigidBody2D = _parts[0]
	var frame: Transform2D = pose(_chassis)
	var pivot: Vector2 = frame * Vector2(_spec.mount)
	var angle: float = wrapf(pose(body).get_rotation() - frame.get_rotation(), -PI, PI)
	var speed: float = omega(body) - omega(_chassis)
	_target = clampf(_target + _axis(input.get("actuator", 0.0)) * float(_spec.angle_speed) * delta,
		float(_spec.lower_angle), float(_spec.upper_angle))
	var inertia: float = maxf(0.01, body.inertia + body.mass * 100.0)
	var torque: float = inertia * (float(_spec.stiffness) * wrapf(_target - angle, -PI, PI) - float(_spec.damping) * speed)
	torque -= (pose(body) * local_com(body) - pivot).cross(_gravity() * body.mass)
	if not _attachment.is_empty():
		var payload: Variant = _attachment.body.get_ref()
		if is_instance_valid(payload) and payload is RigidBody2D:
			torque -= (pose(payload) * local_com(payload) - pivot).cross(_gravity() * payload.mass)
	var boost: float = 1.5 if _pump_remaining > 0.0 else 1.0
	var limit: float = minf(float(_spec.max_torque) * boost, float(_spec.max_power) * boost / maxf(1.0, absf(speed)))
	_effort = clampf(torque, -limit, limit)
	if not _chassis.freeze: PhysicsServer2D.body_apply_torque_impulse(_chassis.get_rid(), -_effort * delta)
	PhysicsServer2D.body_apply_torque_impulse(body.get_rid(), _effort * delta)
	_work += absf(_effort * speed * delta)


func socket_point() -> Vector2:
	if _parts.is_empty() or not is_instance_valid(_parts[0]): return Vector2.ZERO
	return pose(_parts[0]) * Vector2(_sizes[0].x * 0.5, 0.0)


func attach_tool(target: RigidBody2D, descriptor: Dictionary, generation: int) -> bool:
	if not configured or _closing or _released or not _attachment.is_empty() or generation != _generation: return false
	if not is_instance_valid(target) or not target.is_inside_tree() or target == _chassis or target in _parts: return false
	if target.get_world_2d().space != _space or target.freeze or not is_finite(target.mass) or target.mass <= 0.0 or target.mass > float(_spec.attachment_mass_limit): return false
	if not descriptor.get("id") is String or str(descriptor.id).is_empty() or str(descriptor.id).length() > 64: return false
	if not descriptor.get("socket") is Vector2 or not Vector2(descriptor.socket).is_finite() or Vector2(descriptor.socket).length() > 64.0: return false
	if not pose(target).is_finite(): return false
	if not _payload_load_admitted(target): return false
	if target.has_meta(CLAIM_KEY):
		var prior: Variant = target.get_meta(CLAIM_KEY)
		if prior is WeakRef and is_instance_valid(prior.get_ref()): return false
	var point: Vector2 = socket_point()
	if point.distance_to(pose(target) * Vector2(descriptor.socket)) > 2.0: return false
	var pin := PinJoint2D.new()
	pin.name = "MachineryToolSocket"
	pin.position = to_local(point)
	pin.softness = 0.0
	_joint(pin, _parts[0], target)
	_parts[0].add_collision_exception_with(target)
	target.add_collision_exception_with(_parts[0])
	target.set_meta(CLAIM_KEY, weakref(self))
	_attachment = {"body": weakref(target), "id": str(descriptor.id), "node": pin,
		"local_tool": pose(_parts[0]).affine_inverse() * point, "local_payload": pose(target).affine_inverse() * point}
	_last_detach_reason = "attached"
	return true


func _payload_load_admitted(target: RigidBody2D) -> bool:
	if not is_finite(target.mass) or target.mass <= 0.0 or target.mass > float(_spec.attachment_mass_limit): return false
	if not is_finite(target.gravity_scale) or not is_equal_approx(target.gravity_scale, _parts[0].gravity_scale): return false
	var centre: Vector2 = local_com(target)
	if not centre.is_finite() or not pose(target).is_finite(): return false
	var arm: Vector2 = pose(target) * centre - pose(_chassis) * Vector2(_spec.mount)
	return arm.length() <= 128.0 and absf(arm.cross(_gravity() * target.mass)) <= float(_spec.attachment_moment_limit)


func detach_tool(reason: String = "operator") -> void:
	if _attachment.is_empty(): return
	var target: Variant = _attachment.body.get_ref()
	if is_instance_valid(target) and target is RigidBody2D:
		if target.has_meta(CLAIM_KEY):
			var claim: Variant = target.get_meta(CLAIM_KEY)
			if claim is WeakRef and claim.get_ref() == self: target.remove_meta(CLAIM_KEY)
		if not _parts.is_empty() and is_instance_valid(_parts[0]):
			target.remove_collision_exception_with(_parts[0])
			_parts[0].remove_collision_exception_with(target)
	_retire_joint(_attachment.node)
	_attachment.clear()
	_last_detach_reason = reason


func attached_payload_bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	if not _attachment.is_empty():
		var target: Variant = _attachment.body.get_ref()
		if is_instance_valid(target) and target is RigidBody2D and target.is_inside_tree(): result.append(target)
	return result


func _retire_joint(joint: Joint2D) -> void:
	if is_instance_valid(joint):
		PhysicsServer2D.joint_clear(joint.get_rid())
		_joints.erase(joint)
		joint.queue_free()


func drop_weight() -> bool:
	if not configured or _kind != "ballast" or _released: return false
	detach_tool("weight_released")
	var joints: Array[Joint2D] = []
	joints.assign(_joints)
	for joint: Joint2D in joints: _retire_joint(joint)
	_released = true
	_pump_remaining = 0.0
	_chassis.remove_collision_exception_with(_parts[0])
	_parts[0].remove_collision_exception_with(_chassis)
	return true


func observation() -> Dictionary:
	var result: Dictionary = {"version": VERSION, "kind": _kind, "configured": configured,
		"fault": fault, "generation": _generation, "body_count": _parts.size(), "joint_count": _joints.size(),
		"released": _released, "applied_effort": _effort, "effort_kind": "force" if _slider() else "torque",
		"pulse_impulse": _last_impulse, "absolute_actuator_work": _work,
		"effort_cap": float(_spec.get("max_force" if _slider() else "max_torque", 0.0)) * (1.5 if _pump_remaining > 0.0 else 1.0),
		"attachment_active": not _attachment.is_empty(), "attachment_reason": _last_detach_reason,
		"attachment_policy": "release_on_reconstruction", "solver_reaction_available": false,
		"plane": "top_view_azimuth" if _kind == "turret_azimuth" else "side_view", "target": _target}
	if not configured or not is_instance_valid(_chassis) or _parts.is_empty(): return result
	var frame: Transform2D = pose(_chassis)
	var body: RigidBody2D = _parts[0]
	result["mass"] = body.mass
	result["body_identity"] = body.get_instance_id()
	result["position"] = pose(body).origin
	result["finite"] = frame.is_finite() and pose(body).is_finite() and velocity(body).is_finite() and is_finite(omega(body))
	result["sleeping"] = bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING))
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	result["contacts"] = direct.get_contact_count() if direct != null else 0
	if _slider():
		var local: Vector2 = frame.affine_inverse() * pose(body).origin - Vector2(_spec.mount)
		result["extension"] = local.x
		result["rail_lateral_error"] = absf(local.y)
		result["limit_error"] = maxf(0.0, maxf(float(_spec.minimum) - local.x, local.x - float(_spec.maximum))) if not _released else 0.0
	else:
		var angle: float = wrapf(pose(body).get_rotation() - frame.get_rotation(), -PI, PI)
		result["angle"] = angle
		result["limit_error"] = maxf(0.0, maxf(float(_spec.lower_angle) - angle, angle - float(_spec.upper_angle)))
		result["pin_anchor_error"] = (frame * Vector2(_spec.mount)).distance_to(pose(body) * Vector2(-10.0, 0.0))
	if not _attachment.is_empty():
		var target: Variant = _attachment.body.get_ref()
		if is_instance_valid(target) and target is RigidBody2D:
			result["attachment_id"] = str(_attachment.id)
			result["attachment_anchor_error"] = (pose(body) * Vector2(_attachment.local_tool)).distance_to(pose(target) * Vector2(_attachment.local_payload))
	return result


func capture_state() -> Dictionary:
	var rows: Array[Dictionary] = []
	for body: RigidBody2D in _parts:
		var frame: Transform2D = pose(body)
		var speed: Vector2 = velocity(body)
		rows.append({"position": [frame.origin.x, frame.origin.y], "angle": frame.get_rotation(),
			"velocity": [speed.x, speed.y], "omega": omega(body), "mass": body.mass})
	return {"version": VERSION, "kind": _kind, "target": _target,
		"released": _released, "bodies": rows, "external_attachment_policy": "release",
		"rail": [float(_spec.get("minimum", 0.0)), float(_spec.get("maximum", 0.0)),
			Vector2(_spec.get("mount", Vector2.ZERO)).x, Vector2(_spec.get("mount", Vector2.ZERO)).y],
		"angles": [float(_spec.get("lower_angle", 0.0)), float(_spec.get("upper_angle", 0.0))]}


func can_restore_state(value: Dictionary, chassis_frame: Variant = null) -> bool:
	# A host may preflight a fresh owner's saved chassis pose without moving it.
	if chassis_frame != null and (not chassis_frame is Transform2D or not chassis_frame.is_finite()): return false
	if not configured or _closing or not _integer(value.get("version"), VERSION, VERSION) or value.get("kind") != _kind: return false
	if value.get("external_attachment_policy") != "release" or not value.get("released") is bool: return false
	if bool(value.released) and _kind != "ballast": return false
	if _released and not bool(value.released): return false
	var expected: Dictionary = capture_state()
	if value.get("rail") != expected.rail or value.get("angles") != expected.angles: return false
	if not _number(value.get("target")): return false
	var low: float = float(_spec.minimum) if _slider() else float(_spec.lower_angle)
	var high: float = float(_spec.maximum) if _slider() else float(_spec.upper_angle)
	if float(value.target) < low or float(value.target) > high: return false
	if not value.get("bodies") is Array or value.bodies.size() != _parts.size(): return false
	for index: int in range(_parts.size()):
		var row: Variant = value.bodies[index]
		if not row is Dictionary or not _number(row.get("mass")) or not is_equal_approx(float(row.mass), _parts[index].mass): return false
		for key: String in ["position", "velocity"]:
			if not row.get(key) is Array or row[key].size() != 2: return false
			var cap: float = 1000000.0 if key == "position" else 10000.0
			for component: Variant in row[key]:
				if not _number(component) or absf(float(component)) > cap: return false
		if not _number(row.get("angle")) or absf(float(row.angle)) > 10000.0 or not _number(row.get("omega")) or absf(float(row.omega)) > 1000.0: return false
		# The host restores the chassis first. Reject a finite disconnected pose
		# rather than asking the solver to repair an impossible linkage.
		if not bool(value.released):
			var frame: Transform2D = pose(_chassis) if chassis_frame == null else chassis_frame
			var restored := Transform2D(float(row.angle), Vector2(float(row.position[0]), float(row.position[1])))
			var relative_angle: float = wrapf(float(row.angle) - frame.get_rotation(), -PI, PI)
			if _slider():
				var local: Vector2 = frame.affine_inverse() * restored.origin - Vector2(_spec.mount)
				if absf(local.y) > 0.5 or absf(relative_angle) > 0.12 or local.x < float(_spec.minimum) - 0.5 or local.x > float(_spec.maximum) + 0.5: return false
			else:
				if (frame * Vector2(_spec.mount)).distance_to(restored * Vector2(-10.0, 0.0)) > 0.5: return false
				if relative_angle < float(_spec.lower_angle) - 0.12 or relative_angle > float(_spec.upper_angle) + 0.12: return false
	return true


func restore_state(value: Dictionary) -> bool:
	if not can_restore_state(value): return false
	detach_tool("reconstruction_policy")
	if bool(value.released) and not _released: drop_weight()
	for index: int in range(_parts.size()):
		var row: Dictionary = value.bodies[index]
		var body: RigidBody2D = _parts[index]
		var frame := Transform2D(float(row.angle), Vector2(float(row.position[0]), float(row.position[1])))
		body.global_transform = frame
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, frame)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(float(row.velocity[0]), float(row.velocity[1])))
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, float(row.omega))
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	_target = float(value.target)
	clear_actions()
	return true


func clear_actions() -> void:
	_previous.clear()
	_pump_remaining = 0.0
	_pulse_cooldown = 0.0
	_pump_cooldown = 0.0
	_effort = 0.0
	_last_impulse = 0.0


func shutdown() -> void:
	if _closing: return
	_closing = true
	clear_actions()
	detach_tool("owner_shutdown")
	var joints: Array[Joint2D] = []
	joints.assign(_joints)
	for joint: Joint2D in joints: _retire_joint(joint)
	for body: RigidBody2D in _parts:
		if is_instance_valid(body):
			if is_instance_valid(_chassis): _chassis.remove_collision_exception_with(body)
			body.queue_free()
	_parts.clear()
	_sizes.clear()
	configured = false


func _exit_tree() -> void:
	shutdown()


func _draw() -> void:
	if not configured or not is_instance_valid(_chassis) or _parts.is_empty(): return
	var frame: Transform2D = pose(_chassis)
	var body: RigidBody2D = _parts[0]
	if _slider() and not _released:
		var a: Vector2 = frame * (Vector2(_spec.mount) + Vector2(float(_spec.minimum), 0.0))
		var b: Vector2 = frame * (Vector2(_spec.mount) + Vector2(float(_spec.maximum), 0.0))
		draw_line(to_local(a), to_local(b), Color("#768795"), 3.0)
	var half: Vector2 = _sizes[0] * 0.5
	var points := PackedVector2Array()
	for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		points.append(to_local(pose(body) * corner))
	draw_colored_polygon(points, Color("#d9ab4b") if _kind == "ballast" else Color("#49bfc3"))
	draw_circle(to_local(socket_point()), 1.8, Color.WHITE)
