class_name CyberPixelTanksEquipment
extends Node2D

# Main-thread equipment owner. The shared Rapier bridge owns stepping.
# Native material edits are queued as bounded copied requests for the host.
# Supported pin/groove constraints own geometry. Equal/opposite actuator
# impulses supply bounded power; transforms are assigned only during restore.
const VERSION: int = 1
const TOOL_INTERVAL: float = 0.12
const CELL_PAYLOAD_MASS: float = 0.025
const MAX_TETHER_LENGTH: float = 192.0
const MIN_TETHER_LENGTH: float = 8.0
const KINDS: Array[String] = ["none", "blade", "excavator", "crane"]

var configured: bool = false
var fault: String = ""
var _chassis: RigidBody2D
var _space: RID
var _spec: Dictionary = {}
var _parts: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _part_names: Array[String] = []
var _base_masses: Array[float] = []
var _constraints: Array[Joint2D] = []
var _rotary: Array[Dictionary] = []
var _legs: Array[Dictionary] = []
var _excluded: Array[RID] = []
var _collision_peers: Array[WeakRef] = []
var _requests: Array[Dictionary] = []
var _last_receipt: Dictionary = {}
var _bucket_id: int = 1
var _bucket_index: int = -1
var _bucket_count: int = 0
var _bucket_mass: float = 0.0
var _request_serial: int = 0
var _receipt_serial: int = -1
var _tool_clock: float = 0.0
var _previous: Dictionary = {}
var _outriggers_deployed: bool = false
var _tether: Dictionary = {}
var _grapple: Dictionary = {}
var _grapple_targets_restricted: bool = false
var _grapple_targets: Dictionary = {}
var _last_tether_reason: String = "not_deployed"
var _gravity: float = 156.0
var _half_width: float = 12.0
var _carrier_dry_mass: float = 1.0
var _cargo_draw_color := Color("#deae4c")
var _shutting_down: bool = false


static func default_spec(kind: String = "none") -> Dictionary:
	return {"version": VERSION, "kind": kind, "outriggers": kind in ["excavator", "crane"],
		"max_torque": 60000.0 if kind == "crane" else 24000.0,
		"actuator_stiffness": 70.0, "actuator_damping": 16.0, "gravity_compensation": true,
		"actuator_speed": 1.2, "tool_enabled": true, "tether_max_force": 12000.0,
		"tether_break_force": 18000.0, "gravity": 156.0, "outrigger_mount_outset": 8.0,
		"support_friction": 0.85}


static func validate_spec(specification: Dictionary) -> String:
	if not _finite_integer(specification.get("version", VERSION), VERSION, VERSION):
		return "Unsupported equipment version."
	if str(specification.get("kind", "none")) not in KINDS:
		return "Unknown equipment kind."
	for key: String in ["outriggers", "tool_enabled", "gravity_compensation"]:
		if specification.has(key) and not specification[key] is bool:
			return key + " must be a boolean."
	var bounds: Dictionary = {
		"max_torque": Vector2(1.0, 100000.0), "actuator_stiffness": Vector2(1.0, 200.0),
		"actuator_damping": Vector2(0.1, 50.0), "actuator_speed": Vector2(0.1, 3.0),
		"tether_max_force": Vector2(1.0, 50000.0), "tether_break_force": Vector2(1.0, 100000.0),
		"gravity": Vector2(0.0, 500.0), "outrigger_mount_outset": Vector2(-2.0, 20.0),
		"carrier_dry_mass": Vector2(0.1,100.0), "support_friction": Vector2(0.0,1.0)}
	for key: String in bounds:
		if specification.has(key):
			var value: Variant = specification[key]
			if not _finite_number(value) or float(value) < bounds[key].x or float(value) > bounds[key].y:
				return "Invalid bounded equipment parameter: " + key
	# Geometry is admitted only for its actual implement, not silently ignored.
	var kind: String = str(specification.get("kind","none"))
	var geometry: Dictionary = {"boom_length":Vector2(10,26),"stick_length":Vector2(8,22),
		"bucket_width":Vector2(6,12),"bucket_height":Vector2(5,9),
		"blade_width":Vector2(3,5),"blade_height":Vector2(10,18)}
	for key: String in geometry:
		if not specification.has(key): continue
		if kind != ("blade" if key.begins_with("blade_") else "excavator"):
			return "Geometry is not supported by this implement: " + key
		var value: Variant = specification[key]
		if not _finite_number(value) or float(value)<geometry[key].x or float(value)>geometry[key].y:
			return "Invalid implement geometry: " + key
	for key: String in ["tool_radius","tool_limit"]:
		if not specification.has(key): continue
		if kind not in ["blade","excavator"] or not _finite_integer(specification[key],1,6 if key=="tool_radius" else 24):
			return "Invalid bounded material transfer: " + key
	if float(specification.get("tether_break_force", 18000.0)) < float(specification.get("tether_max_force", 12000.0)):
		return "Tether break force must cover its applied-force limit."
	return ""


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _finite_integer(value: Variant, low: int, high: int) -> bool:
	return _finite_number(value) and float(value) == floorf(float(value)) and float(value) >= float(low) and float(value) <= float(high)


func configure(chassis: RigidBody2D, specification: Dictionary, space: RID = RID(), bucket_id: int = 1) -> Error:
	if configured:
		return ERR_ALREADY_IN_USE
	if _shutting_down:
		return ERR_UNAVAILABLE
	if not is_inside_tree() or not is_instance_valid(chassis) or not chassis.is_inside_tree() or bucket_id < 1 or bucket_id > 7:
		return ERR_INVALID_PARAMETER
	fault = validate_spec(specification)
	if not fault.is_empty():
		return ERR_INVALID_DATA
	_chassis = chassis
	_space = space if space.is_valid() else chassis.get_world_2d().space
	if not _space.is_valid():
		return ERR_INVALID_PARAMETER
	_spec = default_spec(str(specification.get("kind", "none")))
	_spec.merge(specification, true)
	_bucket_id = bucket_id
	_gravity = float(_spec.gravity)
	_half_width = _chassis_half_extent()
	# Fixed equipment geometry uses its authored carrier rating. Constructor
	# ballast changes the physical chassis; it must not grow a heavier boom.
	_carrier_dry_mass = float(_spec.get("carrier_dry_mass",chassis.mass))
	_excluded.append(chassis.get_rid())
	var origin: Transform2D = _pose(chassis)
	match str(_spec.kind):
		"blade":
			var pivot: Vector2 = origin * Vector2(_half_width - 2.0, 1.0)
			var angle: float = origin.get_rotation()
			var blade: RigidBody2D = _make_part("blade", pivot + Vector2(8.0, 3.0).rotated(angle),
				angle, Vector2(float(_spec.get("blade_width",3.0)),float(_spec.get("blade_height",14.0))), maxf(0.25, _carrier_dry_mass * 0.14))
			_make_pin("blade", chassis, blade, pivot, Vector2(-1.0, 0.5), 0.0)
		"excavator", "crane":
			_build_arm(origin, str(_spec.kind) == "crane")
	if bool(_spec.outriggers):
		_build_outriggers(origin)
	_cache_actuator_subtrees()
	for part: RigidBody2D in _parts:
		chassis.add_collision_exception_with(part)
		part.add_collision_exception_with(chassis)
		for other: RigidBody2D in _parts:
			if part != other:
				part.add_collision_exception_with(other)
	configured = true
	queue_redraw()
	return OK


func _chassis_half_extent() -> float:
	var half_extent: float = 0.0
	for child: Node in _chassis.get_children():
		if not child is CollisionShape2D or child.disabled: continue
		var points := PackedVector2Array()
		if child.shape is RectangleShape2D:
			var half: Vector2 = child.shape.size * 0.5
			points = PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),
				Vector2(half.x,half.y),Vector2(-half.x,half.y)])
		elif child.shape is ConvexPolygonShape2D:
			points = child.shape.points
		for point: Vector2 in points:
			half_extent = maxf(half_extent,absf((child.transform*point).x))
	# Equipment mounts follow the real hull, including the selected beveled
	# raycast chassis. Unknown collision representations retain the donor fallback.
	return clampf(half_extent,4.0,48.0) if half_extent>0.0 else 12.0


func _make_part(part_name: String, centre: Vector2, angle: float, size: Vector2, mass_value: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = "PixelTanks_" + part_name
	body.position = to_local(centre)
	body.rotation = angle - global_rotation
	body.mass = mass_value
	body.inertia = maxf(0.01, mass_value * size.length_squared() / 12.0)
	body.gravity_scale = _gravity / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.05
	body.angular_damp = 0.08
	body.collision_layer = 1
	body.collision_mask = 1
	body.max_contacts_reported = 8
	body.contact_monitor = true
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var material := PhysicsMaterial.new()
	material.friction = 0.85
	material.bounce = 0.0
	body.physics_material_override = material
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collider.shape = rectangle
	body.add_child(collider)
	add_child(body)
	_parts.append(body)
	_sizes.append(size)
	_part_names.append(part_name)
	_base_masses.append(mass_value)
	_excluded.append(body.get_rid())
	return body


func _build_arm(origin: Transform2D, crane: bool) -> void:
	var pivot: Vector2 = origin * Vector2(_half_width - 3.0, -4.0)
	var chassis_angle: float = origin.get_rotation()
	var boom_angle: float = chassis_angle - 0.65
	var boom_length: float = 24.0 if crane else float(_spec.get("boom_length",20.0))
	var boom_end: Vector2 = pivot + Vector2.RIGHT.rotated(boom_angle) * boom_length
	var boom: RigidBody2D = _make_part("boom", (pivot + boom_end) * 0.5, boom_angle,
		Vector2(boom_length, 4.0), maxf(0.3, _carrier_dry_mass * 0.16))
	_make_pin("boom", _chassis, boom, pivot, Vector2(-1.55, 0.25), -0.65)
	var stick_angle: float = chassis_angle + 0.65
	var stick_length: float = 20.0 if crane else float(_spec.get("stick_length",18.0))
	var stick_end: Vector2 = boom_end + Vector2.RIGHT.rotated(stick_angle) * stick_length
	var stick: RigidBody2D = _make_part("jib" if crane else "stick", (boom_end + stick_end) * 0.5,
		stick_angle, Vector2(stick_length, 3.0), maxf(0.25, _carrier_dry_mass * 0.12))
	_make_pin("jib" if crane else "stick", boom, stick, boom_end, Vector2(-0.1, 2.5), 1.3)
	var bucket_angle: float = chassis_angle + 0.2
	var bucket_size: Vector2 = Vector2(5.0,6.0) if crane else Vector2(float(_spec.get("bucket_width",9.0)),float(_spec.get("bucket_height",7.0)))
	var mount_offset: Vector2 = Vector2(3.0,2.0) if crane else bucket_size*0.5-Vector2(1.5,1.5)
	var bucket: RigidBody2D = _make_part("hook" if crane else "bucket",
		stick_end + mount_offset.rotated(bucket_angle), bucket_angle,
		bucket_size, maxf(0.2, _carrier_dry_mass * 0.10))
	_make_pin("hook" if crane else "bucket", stick, bucket, stick_end, Vector2(-1.8, 1.4), -0.45)
	_bucket_index = _parts.size() - 1


func _make_pin(joint_name: String, a: RigidBody2D, b: RigidBody2D,
		pivot: Vector2, limits: Vector2, target: float) -> void:
	var pin := PinJoint2D.new()
	pin.name = "Actuator_" + joint_name
	pin.position = to_local(pivot)
	pin.softness = 0.0
	pin.angular_limit_enabled = true
	# Selected Rapier revolute limits are absolute body-angle differences.
	pin.angular_limit_lower = limits.x
	pin.angular_limit_upper = limits.y
	pin.motor_enabled = false
	_attach_constraint(pin, a, b)
	_rotary.append({"name": joint_name, "a": a, "b": b, "node": pin,
		"anchor_a": _pose(a).affine_inverse() * pivot,
		"anchor_b": _pose(b).affine_inverse() * pivot,
		"limits": limits, "target": target, "torque": 0.0, "error": 0.0,
		"gravity_torque": 0.0, "saturated": false, "subtree": []})



func _cache_actuator_subtrees() -> void:
	# A bounded three-link tree; no discovery or topology allocation per step.
	for joint: Dictionary in _rotary:
		var downstream: Array[RigidBody2D] = [joint.b]
		for _pass: int in range(_rotary.size()):
			for child: Dictionary in _rotary:
				if child.a in downstream and child.b not in downstream:
					downstream.append(child.b)
		joint.subtree = downstream


func _attach_constraint(node: Joint2D, a: RigidBody2D, b: RigidBody2D) -> void:
	node.disable_collision = true
	add_child(node)
	node.node_a = node.get_path_to(a)
	node.node_b = node.get_path_to(b)
	_constraints.append(node)


func _build_outriggers(origin: Transform2D) -> void:
	var retraction: float = maxf(0.0,-_outrigger_target_bounds().x)
	for side: float in [-1.0, 1.0]:
		var local_mount := Vector2(side * (_half_width + float(_spec.outrigger_mount_outset)), 6.0)
		var pivot: Vector2 = origin * local_mount
		var foot: RigidBody2D = _make_part("left_foot" if side < 0.0 else "right_foot", pivot,
			origin.get_rotation(), Vector2(7.0, 2.0), maxf(0.15, _carrier_dry_mass * 0.06))
		foot.physics_material_override.friction = float(_spec.support_friction)
		for spacing: float in [-1.0, 1.0]:
			var groove := GrooveJoint2D.new()
			groove.position = to_local(pivot + Vector2(spacing, -2.0-retraction).rotated(origin.get_rotation()))
			groove.rotation = origin.get_rotation() - global_rotation
			groove.length = 18.0+retraction
			groove.initial_offset = 2.0+retraction
			_attach_constraint(groove, _chassis, foot)
		_legs.append({"body": foot, "mount": local_mount, "target": 0.0,
			"extension": 0.0, "force": 0.0})

func set_support_friction(value: float) -> bool:
	if not configured or not is_finite(value) or value < 0.0 or value > 1.0: return false
	# Main-thread material change between complete coupled turns; no native cells,
	# collision shapes, mass, custody or finite actuator ratings are changed.
	_spec["support_friction"] = value
	for leg: Dictionary in _legs:
		var foot: RigidBody2D = leg.body
		foot.physics_material_override.friction = value
		PhysicsServer2D.body_set_state(foot.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	if is_instance_valid(_chassis):
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	return true

func _outrigger_target_bounds() -> Vector2:
	return Vector2(0.0,14.0)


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


func exclude_assembly_bodies(assembly: Array[RigidBody2D]) -> void:
	# Replacement semantics: a released load must become a valid target again.
	var current: Array[RigidBody2D] = []
	if is_instance_valid(_chassis):
		current.append(_chassis)
	for body: RigidBody2D in _parts + assembly:
		if is_instance_valid(body) and body not in current:
			current.append(body)
	var next_rids: Array[RID] = []
	for body: RigidBody2D in current:
		next_rids.append(body.get_rid())
	if next_rids == _excluded and not _collision_peers.is_empty():
		return
	for reference: WeakRef in _collision_peers:
		var previous: Variant = reference.get_ref()
		if not is_instance_valid(previous) or not previous is RigidBody2D or previous in current:
			continue
		for part: RigidBody2D in _parts:
			if is_instance_valid(part) and part != previous:
				part.remove_collision_exception_with(previous)
				previous.remove_collision_exception_with(part)
	_excluded = next_rids
	_collision_peers.clear()
	for body: RigidBody2D in current:
		_collision_peers.append(weakref(body))
		for part: RigidBody2D in _parts:
			if body != part:
				body.add_collision_exception_with(part)
				part.add_collision_exception_with(body)


func advance(input: Dictionary, delta: float) -> void:
	if not configured or not is_instance_valid(_chassis) or not fault.is_empty():
		return
	if not is_finite(delta) or delta <= 0.0 or delta > 1.0 / 30.0 + 0.000001:
		fault = "Equipment requires a finite, bounded semantic step."
		clear_actions()
		return
	for body: RigidBody2D in [_chassis] + _parts:
		if not _pose(body).is_finite() or not _velocity(body).is_finite() or not is_finite(_omega(body)):
			fault = "Nonfinite equipment assembly state."
			clear_actions()
			return
	var axes: Variant = input.get("equipment_axis", Vector3.ZERO)
	if not axes is Vector3 or not axes.is_finite():
		axes = Vector3.ZERO
	var command: Vector3 = Vector3(axes).clamp(Vector3(-1.0, -1.0, -1.0), Vector3.ONE)
	for index: int in range(_rotary.size()):
		var joint: Dictionary = _rotary[index]
		var drive: float = command[index] if index < 3 else 0.0
		joint.target = clampf(float(joint.target) + drive * float(_spec.actuator_speed) * delta,
			float(joint.limits.x), float(joint.limits.y))
		_drive_rotary(joint, delta)
	if _pressed(input, "outriggers"):
		_outriggers_deployed = not _outriggers_deployed
	_drive_legs(delta)
	# Every rotary controller samples before any rotary impulse is applied.
	# Otherwise an upstream torque becomes a false same-step velocity error
	# for the next actuator in the chain.
	for joint: Dictionary in _rotary:
		var impulse: float = float(joint.torque) * delta
		PhysicsServer2D.body_apply_torque_impulse(joint.a.get_rid(), -impulse)
		PhysicsServer2D.body_apply_torque_impulse(joint.b.get_rid(), impulse)
	var aim: Vector2 = _input_aim(input)
	if _pressed(input, "anchor"):
		if not _tether.is_empty():
			detach_tether("operator")
		else:
			attach_tether(aim, false)
	if _pressed(input, "winch"):
		if not _tether.is_empty():
			detach_tether("operator")
		else:
			attach_tether(aim, true)
	var reel: float = 0.0
	if _finite_number(input.get("reel", 0.0)):
		reel = clampf(float(input.get("reel", 0.0)), -1.0, 1.0)
	_drive_tether(reel, delta)
	if str(_spec.kind) == "crane":
		if _pressed(input, "tool"):
			if _grapple.is_empty():
				attach_grapple()
			else:
				detach_grapple()
		if input.get("dump", false) == true:
			detach_grapple()
		if not _grapple.is_empty():
			var payload: Variant = _grapple.target.get_ref()
			if not is_instance_valid(payload) or not payload is RigidBody2D or not payload.is_inside_tree():
				detach_grapple()
	_tool_clock += delta
	if _tool_clock >= TOOL_INTERVAL:
		_tool_clock = fmod(_tool_clock, TOOL_INTERVAL)
		_queue_tool(input)
	_previous = {"anchor": bool(input.get("anchor", false)),
		"winch": bool(input.get("winch", false)), "outriggers": bool(input.get("outriggers", false)),
		"tool": bool(input.get("tool", false))}
	queue_redraw()


func _pressed(input: Dictionary, key: String) -> bool:
	return input.get(key, false) == true and not bool(_previous.get(key, false))


func _drive_rotary(joint: Dictionary, _delta: float) -> void:
	var a: RigidBody2D = joint.a
	var b: RigidBody2D = joint.b
	var angle: float = wrapf(_pose(b).get_rotation() - _pose(a).get_rotation(), -PI, PI)
	var error: float = wrapf(float(joint.target) - angle, -PI, PI)
	var relative_speed: float = _omega(b) - _omega(a)
	var ia: float = a.inertia + a.mass * (Vector2(joint.anchor_a) - _local_com(a)).length_squared()
	var ib: float = b.inertia + b.mass * (Vector2(joint.anchor_b) - _local_com(b)).length_squared()
	var reduced_inertia: float = 1.0 / (1.0 / maxf(ia, 0.01) + 1.0 / maxf(ib, 0.01))
	var torque: float = reduced_inertia * (float(_spec.actuator_stiffness) * error -
		float(_spec.actuator_damping) * relative_speed)
	var gravity_torque: float = _actuator_gravity_torque(joint) if bool(_spec.gravity_compensation) else 0.0
	torque += gravity_torque
	joint.gravity_torque = gravity_torque
	joint.saturated = absf(torque) > float(_spec.max_torque)
	torque = clampf(torque, -float(_spec.max_torque), float(_spec.max_torque))
	joint.torque = torque
	joint.error = error



func _actuator_gravity_torque(joint: Dictionary) -> float:
	# Static inverse dynamics for the downstream tree, including native cargo
	# through actual bucket mass and an attached external payload when present.
	# This remains an internal capped actuator effort, never a gravity override.
	var pivot: Vector2 = _pose(joint.a) * Vector2(joint.anchor_a)
	var project_gravity: float = float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	var direction: Vector2 = ProjectSettings.get_setting("physics/2d/default_gravity_vector", Vector2.DOWN)
	var acceleration: Vector2 = direction.normalized() * project_gravity
	var torque: float = 0.0
	for body: RigidBody2D in joint.subtree:
		var centre: Vector2 = _pose(body) * _local_com(body)
		torque -= (centre - pivot).cross(acceleration * body.mass * body.gravity_scale)
	if not _grapple.is_empty() and _bucket_index >= 0 and _parts[_bucket_index] in joint.subtree:
		var payload: Variant = _grapple.target.get_ref()
		if is_instance_valid(payload) and payload is RigidBody2D and payload.is_inside_tree():
			var centre: Vector2 = _pose(payload) * _local_com(payload)
			torque -= (centre - pivot).cross(acceleration * payload.mass * payload.gravity_scale)
	return torque


static func _local_com(body: RigidBody2D) -> Vector2:
	if body.center_of_mass_mode == RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM:
		return body.center_of_mass
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if direct != null and direct.center_of_mass_local.is_finite():
		return direct.center_of_mass_local
	return body.center_of_mass


func _drive_legs(delta: float) -> void:
	var chassis_pose: Transform2D = _pose(_chassis)
	var axis: Vector2 = chassis_pose.y.normalized()
	for leg: Dictionary in _legs:
		var foot: RigidBody2D = leg.body
		var mount: Vector2 = chassis_pose * Vector2(leg.mount)
		var foot_position: Vector2 = _pose(foot).origin
		var extension: float = (foot_position - mount).dot(axis)
		leg.target = move_toward(float(leg.target), 14.0 if _outriggers_deployed else 0.0, 14.0 * delta)
		var reduced_mass: float = 1.0 / (1.0 / _chassis.mass + 1.0 / foot.mass)
		var stiffness: float = minf(maxf(40.0, _chassis.mass * _gravity * 0.65),
			0.35 * reduced_mass / (delta * delta))
		var damping: float = 1.6 * sqrt(stiffness * reduced_mass)
		var relative_speed: float = (_velocity_at(foot, foot_position) - _velocity_at(_chassis, mount)).dot(axis)
		var force: float = stiffness * (float(leg.target) - extension) - damping * relative_speed
		var limit: float = maxf(100.0, _chassis.mass * _gravity * 2.0)
		force = clampf(force, -limit, limit)
		leg.extension = extension
		leg.force = force
	# Sample both support-leg controllers before applying either reaction.
	for leg: Dictionary in _legs:
		var foot: RigidBody2D = leg.body
		var mount: Vector2 = chassis_pose * Vector2(leg.mount)
		var impulse: Vector2 = axis * float(leg.force) * delta
		PhysicsServer2D.body_apply_central_impulse(foot.get_rid(), impulse)
		PhysicsServer2D.body_apply_impulse(_chassis.get_rid(), -impulse, mount - chassis_pose.origin)


func _input_aim(input: Dictionary) -> Vector2:
	var value: Variant = input.get("aim", Vector2.ZERO)
	if value is Vector2 and value.is_finite() and value.length_squared() > 0.001:
		return value.normalized()
	return Vector2(1.0, 0.65).rotated(_pose(_chassis).get_rotation()).normalized()


var soft_line: bool = false


func attach_tether(direction: Vector2, winch: bool = false) -> bool:
	if not configured or not direction.is_finite() or direction.length_squared() < 0.001:
		return false
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if direct == null:
		return false
	var origin: Vector2 = _tether_origin()
	var query := PhysicsRayQueryParameters2D.create(origin, origin + direction.normalized() * MAX_TETHER_LENGTH, 1, _excluded)
	var hit: Dictionary = direct.intersect_ray(query)
	if hit.is_empty():
		_last_tether_reason = "no_attachment_in_reach"
		return false
	var point: Vector2 = hit.position
	var length: float = origin.distance_to(point)
	if length < MIN_TETHER_LENGTH:
		_last_tether_reason = "attachment_too_close"
		return false
	var target: Variant = hit.get("collider")
	var target_ref: Variant = null
	var local_point: Vector2 = point
	if target is RigidBody2D:
		if not winch:
			_last_tether_reason = "ground_anchor_requires_static_support"
			return false
		target_ref = weakref(target)
		local_point = _pose(target).affine_inverse() * point
	_tether = {"mode": "winch" if winch else "anchor", "point": point,
		"normal": Vector2(hit.get("normal", Vector2.UP)), "local_point": local_point,
		"target_ref": target_ref, "length": length, "tension": 0.0,
		"raw_tension": 0.0, "overload_ticks": 0}
	_last_tether_reason = ""
	return true


func detach_tether(reason: String = "operator") -> void:
	_tether.clear()
	_last_tether_reason = reason


func _drive_tether(reel: float, delta: float) -> void:
	if _tether.is_empty():
		return
	var target: RigidBody2D = null
	if _tether.target_ref != null:
		var object: Variant = _tether.target_ref.get_ref()
		if not is_instance_valid(object) or not object is RigidBody2D or not object.is_inside_tree():
			detach_tether("attachment_destroyed")
			return
		target = object
		_tether.point = _pose(target) * Vector2(_tether.local_point)
	elif not _attachment_has_support():
		detach_tether("terrain_support_removed")
		return
	if str(_tether.mode) == "winch":
		_tether.length = clampf(float(_tether.length) - reel * 16.0 * delta, MIN_TETHER_LENGTH, MAX_TETHER_LENGTH)
	var start: Vector2 = _tether_origin()
	var end: Vector2 = _tether.point
	var offset: Vector2 = end - start
	var distance: float = offset.length()
	if distance <= 0.0001:
		_tether.tension = 0.0
		return
	var direction: Vector2 = offset / distance
	var target_velocity: Vector2 = _velocity_at(target, end) if target != null else Vector2.ZERO
	var separation_speed: float = (target_velocity - _velocity_at(_chassis, start)).dot(direction)
	# An overpowered hull can outweigh its load many times over. Its line is then
	# as stiff as the load needs, or one step would throw a light load about.
	var line_mass: float = minf(_chassis.mass, target.mass * 4.0) if soft_line and target != null else _chassis.mass
	var stiffness: float = line_mass * 45.0
	var damping: float = line_mass * 8.0
	var raw: float = maxf(0.0, (distance - float(_tether.length)) * stiffness + separation_speed * damping) if distance > float(_tether.length) else 0.0
	_tether.raw_tension = raw
	_tether.overload_ticks = int(_tether.overload_ticks) + 1 if raw > float(_spec.tether_break_force) else 0
	if int(_tether.overload_ticks) >= 3:
		detach_tether("overload")
		return
	var force: float = minf(raw, float(_spec.tether_max_force))
	_tether.tension = force
	var impulse: Vector2 = direction * force * delta
	PhysicsServer2D.body_apply_impulse(_chassis.get_rid(), impulse, start - _pose(_chassis).origin)
	if target != null:
		PhysicsServer2D.body_apply_impulse(target.get_rid(), -impulse, end - _pose(target).origin)



func set_grapple_targets(targets: Array[RigidBody2D]) -> void:
	var unchanged: bool = _grapple_targets_restricted and targets.size() == _grapple_targets.size()
	if unchanged:
		for target: RigidBody2D in targets:
			if not is_instance_valid(target) or not target.is_inside_tree() or not _grapple_targets.has(target.get_rid()) or _grapple_targets[target.get_rid()].get_ref() != target:
				unchanged = false
				break
	if unchanged:
		return
	# Explicit root ownership admission. Empty means no target is admissible.
	# Weak references preserve the external owner's lifetime authority.
	_grapple_targets_restricted = true
	_grapple_targets.clear()
	for target: RigidBody2D in targets:
		if is_instance_valid(target) and target.is_inside_tree():
			_grapple_targets[target.get_rid()] = weakref(target)
	if not _grapple.is_empty():
		var target: Variant = _grapple.target.get_ref()
		if not is_instance_valid(target) or not _grapple_targets.has(target.get_rid()):
			detach_grapple()


func clear_grapple_target_filter() -> void:
	_grapple_targets_restricted = false
	_grapple_targets.clear()


func attach_grapple() -> bool:
	if not configured or str(_spec.kind) != "crane" or _bucket_index < 0 or not _grapple.is_empty():
		return false
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if direct == null:
		return false
	var hook: RigidBody2D = _parts[_bucket_index]
	var origin: Vector2 = _pose(hook).origin
	var query := PhysicsRayQueryParameters2D.create(origin, origin + Vector2.DOWN * 14.0, 1, _excluded)
	var hit: Dictionary = direct.intersect_ray(query)
	if hit.is_empty() or not hit.get("collider") is RigidBody2D:
		return false
	var target: RigidBody2D = hit.collider
	if _grapple_targets_restricted and (not _grapple_targets.has(target.get_rid()) or _grapple_targets[target.get_rid()].get_ref() != target):
		return false
	var pin := PinJoint2D.new()
	pin.name = "LiftingHook"
	pin.position = to_local(Vector2(hit.position))
	pin.softness = 0.0
	_attach_constraint(pin, hook, target)
	_grapple = {"node": pin, "target": weakref(target),
		"anchor_hook": _pose(hook).affine_inverse() * Vector2(hit.position),
		"anchor_target": _pose(target).affine_inverse() * Vector2(hit.position)}
	return true


func detach_grapple() -> void:
	if _grapple.is_empty():
		return
	var pin: PinJoint2D = _grapple.node
	if is_instance_valid(pin):
		PhysicsServer2D.joint_clear(pin.get_rid())
		_constraints.erase(pin)
		pin.queue_free()
	_grapple.clear()



func _grapple_anchor_error() -> float:
	if _grapple.is_empty() or _bucket_index < 0:
		return -1.0
	var target: Variant = _grapple.target.get_ref()
	if not is_instance_valid(target) or not target is RigidBody2D or not target.is_inside_tree():
		return -1.0
	var a: Vector2 = _pose(_parts[_bucket_index]) * Vector2(_grapple.anchor_hook)
	var b: Vector2 = _pose(target) * Vector2(_grapple.anchor_target)
	return a.distance_to(b)


func attached_payload_bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	if not _grapple.is_empty():
		var target: Variant = _grapple.target.get_ref()
		if is_instance_valid(target) and target is RigidBody2D and target.is_inside_tree():
			result.append(target)
	return result


func _attachment_has_support() -> bool:
	if _tether.is_empty():
		return false
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if direct == null:
		return false
	var point: Vector2 = _tether.point
	var normal: Vector2 = _tether.normal
	if not normal.is_finite() or normal.length_squared() < 0.5:
		return false
	# Validate the same local surface used for attachment. Rapier's selected
	# backend returned no point-containment hits inside a live rectangular
	# support in the four 6a31959 fixtures; its surface ray is independently
	# exercised by attachment. A fresh RID is allowed after terrain rechunking.
	var query := PhysicsRayQueryParameters2D.create(
		point + normal * 1.5, point - normal * 1.5, 1, _excluded)
	var hit: Dictionary = direct.intersect_ray(query)
	if hit.is_empty() or Vector2(hit.position).distance_to(point) > 0.75:
		return false
	var support: RID = hit.get("rid", RID())
	return support.is_valid() and PhysicsServer2D.body_get_mode(support) == PhysicsServer2D.BODY_MODE_STATIC


# Both the operator focus point and native transfer origin use these same
# actual geometry dimensions. Original catalogue offsets remain identical.
func _bucket_mouth_local() -> Vector2:
	return Vector2(float(_spec.get("bucket_width",9.0))*0.5-1.5,float(_spec.get("bucket_height",7.0))*0.5+1.5)

func _blade_tip_local(drive: float) -> Vector2:
	var side: float = -1.0 if drive<0.0 else 1.0
	return Vector2(side*(float(_spec.get("blade_width",3.0))*0.5+1.0),float(_spec.get("blade_height",14.0))*0.5-2.0)

func implement_geometry() -> Dictionary:
	var result: Dictionary = {}
	for index: int in range(_part_names.size()):
		result[_part_names[index]] = _sizes[index]
	return result

func _queue_tool(input: Dictionary) -> void:
	if not bool(_spec.tool_enabled) or _requests.size() >= 4:
		return
	var kind: String = str(_spec.kind)
	var operation: String = ""
	var point := Vector2.ZERO
	var direction := Vector2i.RIGHT
	var radius: int = 4
	var limit: int = 16
	if kind == "blade" and not _parts.is_empty():
		var raw_drive: Variant = input.get("drive", input.get("throttle", 0.0))
		var drive: float = clampf(float(raw_drive), -1.0, 1.0) if _finite_number(raw_drive) else 0.0
		if absf(drive) < 0.05 and input.get("tool", false) != true:
			return
		var pose: Transform2D = _pose(_parts[0])
		point = pose * _blade_tip_local(drive)
		direction = Vector2i(-1 if drive < 0.0 else 1, -1)
		operation = "push"
		radius = int(_spec.get("tool_radius",6))
		limit = int(_spec.get("tool_limit",24))
	elif kind == "excavator" and _bucket_index >= 0:
		var pose: Transform2D = _pose(_parts[_bucket_index])
		point = pose * _bucket_mouth_local()
		radius = int(_spec.get("tool_radius",4))
		limit = int(_spec.get("tool_limit",16))
		if input.get("dump", false) == true:
			operation = "release"
		elif input.get("tool", false) == true:
			operation = "collect"
		else:
			return
	else:
		return
	if not point.is_finite() or absf(point.x) > 1000000.0 or absf(point.y) > 1000000.0:
		return
	_request_serial += 1
	_requests.append({"kind": operation, "origin": Vector2i(floori(point.x), floori(point.y)),
		"radius": radius, "direction": direction, "max_cells": limit,
		"bucket_id": _bucket_id, "request_id": _request_serial})


func material_requests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for request: Dictionary in _requests:
		result.append(request.duplicate(true))
	_requests.clear()
	return result


func accept_material_receipt(receipt: Dictionary) -> bool:
	if not configured or not _finite_integer(receipt.get("bucket_id"), _bucket_id, _bucket_id):
		return false
	var identity: Variant = receipt.get("equipment_request_id", receipt.get("request_id"))
	if not _finite_integer(identity, 1, _request_serial):
		return false
	var serial: int = int(identity)
	if serial <= _receipt_serial or serial > _request_serial:
		return false
	if receipt.has("remaining"):
		if str(_spec.kind) != "excavator" and receipt.get("remaining", 0) != 0:
			return false
		if not _finite_integer(receipt.remaining, 0, 4096) or not _finite_number(receipt.get("carried_mass")):
			return false
		var cargo_mass: float = float(receipt.carried_mass)
		if cargo_mass < 0.0 or cargo_mass > 10000.0 or (int(receipt.remaining) == 0 and cargo_mass != 0.0) or (int(receipt.remaining) > 0 and cargo_mass <= 0.0):
			return false
	_receipt_serial = serial
	_last_receipt = receipt.duplicate(true)
	if receipt.has("remaining"):
		_bucket_count = int(receipt.remaining)
		_bucket_mass = float(receipt.carried_mass)
		_update_bucket_mass()
	return true


func _update_bucket_mass() -> void:
	if _bucket_index < 0 or _bucket_index >= _parts.size():
		return
	var body: RigidBody2D = _parts[_bucket_index]
	var old_mass: float = body.mass
	var old_inertia: float = body.inertia
	var new_mass: float = _base_masses[_bucket_index] + _bucket_mass
	var new_inertia: float = new_mass * _sizes[_bucket_index].length_squared() / 12.0
	# Inelastic loading approximation: collected native grains do not have a
	# rigid velocity state. Addition preserves the preceding bucket momentum.
	# Release leaves retained-part velocity unchanged; cellular powder cannot
	# carry equivalent continuous momentum. This limitation is exposed in docs.
	if new_mass > old_mass:
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, _velocity(body) * old_mass / new_mass)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, _omega(body) * old_inertia / new_inertia)
	body.mass = new_mass
	body.inertia = maxf(0.01, new_inertia)


func refresh_observation() -> Dictionary:
	var actuators: Array[Dictionary] = []
	for joint: Dictionary in _rotary:
		var angle: float = wrapf(_pose(joint.b).get_rotation() - _pose(joint.a).get_rotation(), -PI, PI)
		actuators.append({"name": joint.name, "angle": angle, "target": float(joint.target),
			"error": wrapf(float(joint.target) - angle, -PI, PI), "applied_torque": float(joint.torque),
			"max_torque": float(_spec.get("max_torque", 0.0)),
			"gravity_feedforward_torque": float(joint.gravity_torque), "saturated": bool(joint.saturated),
			"relative_angular_velocity": _omega(joint.b) - _omega(joint.a)})
	var legs: Array[Dictionary] = []
	var chassis_pose: Transform2D = _pose(_chassis) if is_instance_valid(_chassis) else Transform2D.IDENTITY
	for leg: Dictionary in _legs:
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(leg.body.get_rid())
		var mount: Vector2 = chassis_pose * Vector2(leg.mount)
		var foot_position: Vector2 = _pose(leg.body).origin
		# Observation must also be correct immediately after paused reopen.
		# The controller cache has not advanced on a freshly restored assembly.
		var extension: float = (foot_position-mount).dot(chassis_pose.y.normalized())
		legs.append({"extension": extension, "target": float(leg.target), "applied_force": float(leg.force),
			"mount": mount, "foot_position": foot_position,
			"contact_count": direct.get_contact_count() if direct != null else 0})
	var tether: Dictionary = {"active": not _tether.is_empty(), "reason": _last_tether_reason}
	if not _tether.is_empty():
		tether.merge({"mode": str(_tether.mode), "length": float(_tether.length),
			"tension": float(_tether.tension), "requested_tension": float(_tether.raw_tension),
			"point": Vector2(_tether.point), "normal": Vector2(_tether.normal), "mount": _tether_origin(), "overload_ticks": int(_tether.overload_ticks)})
	return {"version": VERSION, "configured": configured, "fault": fault,
		"kind": str(_spec.get("kind", "none")), "body_count": _parts.size(),
		"joint_count": _constraints.size(), "actuators": actuators,
		"outriggers_deployed": _outriggers_deployed, "outriggers": legs, "tether": tether,
		"outrigger_mount_outset": float(_spec.get("outrigger_mount_outset", 8.0)),
		"support_friction": float(_spec.get("support_friction", 0.85)),
		"grapple_attached": not _grapple.is_empty(),
		"grapple_anchor_error_cells": _grapple_anchor_error(),
		"bucket_id": _bucket_id, "bucket_cells": _bucket_count,
		"bucket_mass_estimate": _bucket_mass,
		"bucket_mass_units": "native density-model mass; not SI",
		"force_units": "model mass * cells / second squared",
		"joint_load_semantics": "applied actuator torque; solver reaction load unavailable",
		"pending_material_requests": _requests.size(), "last_material_receipt": _last_receipt.duplicate(true)}


func export_state() -> Dictionary:
	var targets: Array[float] = []
	for joint: Dictionary in _rotary:
		targets.append(float(joint.target))
	var leg_targets: Array[float] = []
	for leg: Dictionary in _legs:
		leg_targets.append(float(leg.target))
	var parts: Array[Dictionary] = []
	for body: RigidBody2D in _parts:
		var pose: Transform2D = _pose(body)
		var velocity: Vector2 = _velocity(body)
		parts.append({"position": [pose.origin.x, pose.origin.y], "angle": pose.get_rotation(),
			"velocity": [velocity.x, velocity.y], "angular_velocity": _omega(body)})
	return {"version": VERSION, "kind": str(_spec.get("kind", "none")), "parts": parts,
		"chassis_mount_half_extent": _half_width,
		"carrier_dry_mass": _carrier_dry_mass,
		"targets": targets, "leg_targets": leg_targets, "outriggers_deployed": _outriggers_deployed,
		"outrigger_mount_outset": float(_spec.get("outrigger_mount_outset", 8.0)),
		"support_friction": float(_spec.get("support_friction", 0.85)),
		"bucket_id": _bucket_id, "bucket_cells": _bucket_count, "bucket_mass": _bucket_mass,
		"tether_restore": "released", "grapple_restore": "released", "held_controls": "cleared"}


func restore_state(state: Dictionary) -> Error:
	if not configured or state.get("version") != VERSION or state.get("kind") != _spec.kind:
		return ERR_INVALID_DATA
	if state.has("carrier_dry_mass") and (not _finite_number(state.carrier_dry_mass)
		or not is_equal_approx(float(state.carrier_dry_mass),_carrier_dry_mass)):
		return ERR_INVALID_DATA
	if state.has("chassis_mount_half_extent") and (not _finite_number(state.chassis_mount_half_extent)
		or not is_equal_approx(float(state.chassis_mount_half_extent),_half_width)):
		return ERR_INVALID_DATA
	if not _legs.is_empty() and (not _finite_number(state.get("outrigger_mount_outset")) or not is_equal_approx(float(state.outrigger_mount_outset), float(_spec.outrigger_mount_outset))):
		return ERR_INVALID_DATA
	var support_friction: Variant = state.get("support_friction", _spec.get("support_friction", 0.85))
	if not _finite_number(support_friction) or float(support_friction)<0.0 or float(support_friction)>1.0: return ERR_INVALID_DATA
	var parts: Variant = state.get("parts")
	var targets: Variant = state.get("targets")
	var leg_targets: Variant = state.get("leg_targets")
	if not leg_targets is Array or leg_targets.size() != _legs.size():
		return ERR_INVALID_DATA
	var support_bounds: Vector2 = _outrigger_target_bounds()
	for value: Variant in leg_targets:
		if not _finite_number(value) or float(value) < support_bounds.x or float(value) > support_bounds.y:
			return ERR_INVALID_DATA
	if not parts is Array or parts.size() != _parts.size() or not targets is Array or targets.size() != _rotary.size():
		return ERR_INVALID_DATA
	for index: int in range(parts.size()):
		var row: Variant = parts[index]
		if not row is Dictionary:
			return ERR_INVALID_DATA
		for key: String in ["position", "velocity"]:
			if not row.get(key) is Array or row[key].size() != 2:
				return ERR_INVALID_DATA
			for value: Variant in row[key]:
				if not _finite_number(value) or absf(float(value)) > (1000000.0 if key == "position" else 5000.0):
					return ERR_INVALID_DATA
		for key: String in ["angle", "angular_velocity"]:
			if not _finite_number(row.get(key)) or absf(float(row[key])) > 1000.0:
				return ERR_INVALID_DATA
	for index: int in range(targets.size()):
		if not _finite_number(targets[index]) or float(targets[index]) < float(_rotary[index].limits.x) or float(targets[index]) > float(_rotary[index].limits.y):
			return ERR_INVALID_DATA
	if not state.get("outriggers_deployed", false) is bool or not _finite_integer(state.get("bucket_cells"), 0, 4096) or not _finite_integer(state.get("bucket_id"), _bucket_id, _bucket_id):
		return ERR_INVALID_DATA
	if not _finite_number(state.get("bucket_mass")) or float(state.bucket_mass) < 0.0 or float(state.bucket_mass) > 10000.0:
		return ERR_INVALID_DATA
	if str(_spec.kind) != "excavator" and int(state.bucket_cells) != 0:
		return ERR_INVALID_DATA
	if (int(state.bucket_cells) == 0 and float(state.bucket_mass) != 0.0) or (int(state.bucket_cells) > 0 and float(state.bucket_mass) <= 0.0):
		return ERR_INVALID_DATA
	# Validate first. The host must restore the native-owned bucket separately.
	for index: int in range(parts.size()):
		var row: Dictionary = parts[index]
		var rid: RID = _parts[index].get_rid()
		# The cumulative bridge preserves the backend sleep flag on admission.
		# Semantic continuation carries motion rather than opaque sleep caches;
		# wake a reconstructed moving part before that bridge can reacquire it.
		if float(row.velocity[0])!=0.0 or float(row.velocity[1])!=0.0 or float(row.angular_velocity)!=0.0:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM,
			Transform2D(float(row.angle), Vector2(float(row.position[0]), float(row.position[1]))))
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
			Vector2(float(row.velocity[0]), float(row.velocity[1])))
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, float(row.angular_velocity))
	for index: int in range(targets.size()):
		_rotary[index].target = float(targets[index])
	for index: int in range(leg_targets.size()):
		_legs[index].target = float(leg_targets[index])
	_outriggers_deployed = bool(state.get("outriggers_deployed", false))
	set_support_friction(float(support_friction))
	_bucket_count = int(state.get("bucket_cells", 0))
	_bucket_mass = float(state.bucket_mass)
	# Saved velocities already describe a loaded bucket. Avoid loading twice.
	if _bucket_index >= 0:
		_parts[_bucket_index].mass = _base_masses[_bucket_index] + _bucket_mass
		_parts[_bucket_index].inertia = maxf(0.01, _parts[_bucket_index].mass * _sizes[_bucket_index].length_squared() / 12.0)
	detach_tether("released_on_restore")
	detach_grapple()
	clear_actions()
	return OK


func clear_actions() -> void:
	_previous.clear()
	_requests.clear()
	_tool_clock = 0.0


func shutdown() -> void:
	if _shutting_down:
		return
	_shutting_down = true
	clear_actions()
	detach_tether("shutdown")
	detach_grapple()
	for node: Joint2D in _constraints:
		if is_instance_valid(node):
			PhysicsServer2D.joint_clear(node.get_rid())
			node.queue_free()
	_constraints.clear()
	_rotary.clear()
	_legs.clear()
	for body: RigidBody2D in _parts:
		if is_instance_valid(body):
			body.queue_free()
	_parts.clear()
	_sizes.clear()
	_part_names.clear()
	_base_masses.clear()
	_excluded.clear()
	_collision_peers.clear()
	_grapple_targets.clear()
	_grapple_targets_restricted = false
	_chassis = null
	_space = RID()
	configured = false


func _exit_tree() -> void:
	shutdown()


static func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)


static func _velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)


static func _omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))


static func _velocity_at(body: RigidBody2D, point: Vector2) -> Vector2:
	var pose: Transform2D = _pose(body)
	var local_com: Vector2 = _local_com(body)
	var offset: Vector2 = point - pose * local_com
	return _velocity(body) + Vector2(-offset.y, offset.x) * _omega(body)


func _tether_origin() -> Vector2:
	return _pose(_chassis) * Vector2(_half_width * 0.6, -2.0)

func tether_mount_point() -> Vector2:
	return _tether_origin() if configured and is_instance_valid(_chassis) else Vector2.ZERO

func _cargo_visual_capacity() -> int:
	# Presentation fallback matches the existing native MechanicalTerrain bank.
	return 512

func _draw_bucket_cargo(pose: Transform2D, half: Vector2) -> void:
	var inner: Vector2 = (half-Vector2(0.9,0.9)).max(Vector2(0.5,0.5))
	var cavity := PackedVector2Array()
	for corner: Vector2 in [Vector2(-inner.x,-inner.y),Vector2(inner.x,-inner.y),inner,Vector2(-inner.x,inner.y)]:
		cavity.append(to_local(pose*corner))
	draw_colored_polygon(cavity,Color("#34444b"))
	if _bucket_count<=0: return
	# A subpixel minimum makes a small real payload visible. This is a copied
	# quantity indicator inside the physical bucket, never another cell owner.
	var fraction: float = clampf(float(_bucket_count)/maxi(1,_cargo_visual_capacity()),0.0,1.0)
	var top: float = inner.y-maxf(0.8,inner.y*2.0*fraction)
	var fill := PackedVector2Array()
	for corner: Vector2 in [Vector2(-inner.x,top),Vector2(inner.x,top),inner,Vector2(-inner.x,inner.y)]:
		fill.append(to_local(pose*corner))
	draw_colored_polygon(fill,_cargo_draw_color)
	draw_line(fill[0],fill[1],_cargo_draw_color.lightened(0.25),0.5)


func _draw() -> void:
	if not configured:
		return
	for index: int in range(_parts.size()):
		var pose: Transform2D = _pose(_parts[index])
		if not pose.is_finite():
			continue
		var half: Vector2 = _sizes[index] * 0.5
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			points.append(to_local(pose * corner))
		var color := Color("#d6a545") if _part_names[index] not in ["bucket", "blade", "hook"] else Color("#9daab2")
		draw_colored_polygon(points, color)
		points.append(points[0])
		draw_polyline(points, Color("#202e35"), 1.0)
		if index==_bucket_index and str(_spec.kind)=="excavator":
			_draw_bucket_cargo(pose,half)
	for joint: Dictionary in _rotary:
		var point: Vector2 = _pose(joint.a) * Vector2(joint.anchor_a)
		draw_circle(to_local(point), 1.8, Color("#edf2c6"))
		draw_line(to_local(point), to_local(_pose(joint.b).origin), Color("#694d28"), 1.0)
	for leg: Dictionary in _legs:
		var local_mount: Vector2 = leg.mount
		var hull_edge := Vector2(signf(local_mount.x) * _half_width, local_mount.y)
		var mount: Vector2 = _pose(_chassis) * local_mount
		# Rigid mounting beam: its mass is lumped into chassis/foot bodies.
		# Only the foot has terrain collision; the guide does not lock chassis angle.
		draw_line(to_local(_pose(_chassis) * hull_edge), to_local(mount), Color("#677d86"), 3.0)
		draw_line(to_local(mount), to_local(_pose(leg.body).origin), Color("#afc4c7"), 2.0)
	if not _grapple.is_empty() and _bucket_index >= 0:
		var target: Variant = _grapple.target.get_ref()
		if is_instance_valid(target) and target is RigidBody2D and target.is_inside_tree():
			var attachment: Vector2 = _pose(target) * Vector2(_grapple.anchor_target)
			draw_line(to_local(_pose(_parts[_bucket_index]).origin), to_local(attachment), Color("#b8e8b4"), 1.2)
			draw_circle(to_local(attachment), 1.7, Color("#b8e8b4"))
	if not _tether.is_empty():
		var color := Color("#e87546") if float(_tether.tension) > float(_spec.tether_max_force) * 0.8 else Color("#d8deb5")
		draw_line(to_local(_tether_origin()), to_local(Vector2(_tether.point)), color, 0.8)
		draw_circle(to_local(Vector2(_tether.point)), 2.0, color)
