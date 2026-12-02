class_name CyberMachineryRecovery
extends "res://scripts/pixeltanks/pixeltanks_equipment.gd"

# Opt-in derivative: existing equipment, supports and physics owner are reused.
# Only the endpoint tether controller changes. Terrain is never edited here.
const RECOVERY_VERSION: int = 1
const MAX_WINCH_TARGETS: int = 32
const MAX_CONTROL_DELTA: float = 1.0 / 30.0
const LINE_SEGMENTS: int = 8
const MAX_LINEAR_IMPULSE_PER_MASS: float = 32.0
const MAX_ANGULAR_IMPULSE_PER_INERTIA: float = 8.0

var _recovery_limits: Dictionary = default_recovery_limits()
var _world_generation: int = 1
var _winch_targets: Dictionary = {}
var _representation: String = "direct"
var _recovery_step: Dictionary = {}
var _recovery_fault: String = ""


static func default_recovery_limits() -> Dictionary:
	return {"version": RECOVERY_VERSION, "stiffness": 45.0, "damping": 8.0,
		"max_force": 12000.0, "break_force": 18000.0, "reel_speed": 16.0,
		"max_motor_power": 60000.0, "overload_steps": 3}


static func recovery_limits_error(value: Variant) -> String:
	if not value is Dictionary or value.size() != 8:
		return "Recovery limits require the complete versioned record."
	var bounds: Dictionary = {"stiffness": Vector2(1.0, 240.0),
		"damping": Vector2(0.0, 80.0), "max_force": Vector2(1.0, 50000.0),
		"break_force": Vector2(1.0, 100000.0), "reel_speed": Vector2(0.1, 32.0),
		"max_motor_power": Vector2(0.1, 1000000.0)}
	if not _finite_integer(value.get("version"), RECOVERY_VERSION, RECOVERY_VERSION) \
		or not _finite_integer(value.get("overload_steps"), 1, 30):
		return "Invalid recovery version or overload duration."
	for key: String in bounds:
		if not _finite_number(value.get(key)) or float(value[key]) < bounds[key].x \
			or float(value[key]) > bounds[key].y:
			return "Invalid recovery limit: " + key
	if float(value.break_force) < float(value.max_force):
		return "Break threshold must cover the rated force."
	return ""


func configure(chassis: RigidBody2D, specification: Dictionary,
		space: RID = RID(), bucket_id: int = 1) -> Error:
	var result: Error = super.configure(chassis, specification, space, bucket_id)
	if result == OK:
		_recovery_limits.max_force = float(_spec.tether_max_force)
		_recovery_limits.break_force = float(_spec.tether_break_force)
	return result


func set_recovery_limits(value: Dictionary) -> bool:
	var error: String = recovery_limits_error(value)
	if not error.is_empty():
		_recovery_fault = error
		return false
	_recovery_limits = value.duplicate(true)
	if configured:
		_spec.tether_max_force = float(value.max_force)
		_spec.tether_break_force = float(value.break_force)
	_recovery_fault = ""
	return true


func recovery_limits() -> Dictionary:
	return _recovery_limits.duplicate(true)


func set_world_generation(value: int) -> bool:
	if value < 1:
		return false
	if value != _world_generation:
		detach_tether("world_replaced")
		_winch_targets.clear()
		_world_generation = value
	return true


func set_winch_targets(targets: Array[RigidBody2D], generation: int = -1) -> bool:
	if not configured or targets.size() > MAX_WINCH_TARGETS \
		or (generation != -1 and generation != _world_generation):
		return false
	var replacement: Dictionary = {}
	for target: RigidBody2D in targets:
		if not is_instance_valid(target) or not target.is_inside_tree() \
			or target == _chassis or target in _parts \
			or PhysicsServer2D.body_get_space(target.get_rid()) != _space \
			or replacement.has(target.get_rid()):
			return false
		replacement[target.get_rid()] = weakref(target)
	_winch_targets = replacement
	if not _tether.is_empty() and _tether.target_ref != null:
		var target: Variant = _tether.target_ref.get_ref()
		if not _target_admitted(target):
			detach_tether("target_admission_withdrawn")
	return true


func set_cable_representation(value: String) -> bool:
	if value not in ["direct", "line"]:
		return false
	_representation = value
	queue_redraw()
	return true


func advance_in_world(input: Dictionary, delta: float, generation: int) -> bool:
	if not configured:
		return false
	if generation != _world_generation:
		detach_tether("stale_world_command")
		clear_actions()
		return false
	advance(input, delta)
	return _recovery_fault.is_empty()


func advance(input: Dictionary, delta: float) -> void:
	if not configured:
		return
	if not is_instance_valid(_chassis) or not _chassis.is_inside_tree():
		_recovery_fault = "Chassis owner retired the machinery endpoint."
		shutdown()
		_last_tether_reason = "chassis_retired"
		return
	if PhysicsServer2D.body_get_space(_chassis.get_rid()) != _space:
		_recovery_fault = "Chassis endpoint departed the configured physics space."
		shutdown()
		_last_tether_reason = "chassis_space_changed"
		return
	if not is_finite(delta) or delta <= 0.0 or delta > MAX_CONTROL_DELTA \
		or not _valid_recovery_input(input):
		_recovery_fault = "Invalid finite machinery control or step duration."
		detach_tether("invalid_control")
		clear_actions()
		return
	_recovery_fault = ""
	if input.get("release", false) == true:
		detach_tether("operator")
		var released: Dictionary = input.duplicate()
		released["winch"] = false
		released["anchor"] = false
		released["reel"] = 0.0
		super.advance(released, delta)
	else:
		super.advance(input, delta)


static func _valid_recovery_input(input: Dictionary) -> bool:
	for key: String in ["reel", "drive", "throttle"]:
		if input.has(key) and not _finite_number(input[key]):
			return false
	if input.has("aim") and (not input.aim is Vector2 or not input.aim.is_finite()):
		return false
	if input.has("equipment_axis") and (not input.equipment_axis is Vector3 or not input.equipment_axis.is_finite()):
		return false
	for key: String in ["anchor", "winch", "outriggers", "tool", "dump", "release"]:
		if input.has(key) and not input[key] is bool:
			return false
	return true


func attach_tether(direction: Vector2, winch: bool = false) -> bool:
	if not configured or not is_instance_valid(_chassis) or not _chassis.is_inside_tree() \
		or PhysicsServer2D.body_get_space(_chassis.get_rid()) != _space \
		or not _tether.is_empty() or not direction.is_finite():
		return false
	# Normalize after rescaling so huge finite inputs cannot overflow.
	var scale: float = maxf(absf(direction.x), absf(direction.y))
	if scale < 0.000001:
		return false
	if not super.attach_tether((direction / scale).normalized(), winch):
		return false
	if _tether.target_ref != null:
		if not _target_admitted(_tether.target_ref.get_ref()):
			detach_tether("target_not_admitted")
			return false
	elif _support_hit().is_empty():
		detach_tether("invalid_static_support")
		return false
	_tether["generation"] = _world_generation
	_recovery_step.clear()
	return true


func detach_tether(reason: String = "operator") -> void:
	super.detach_tether(reason)
	if not _recovery_step.is_empty():
		_recovery_step.applied_tension = 0.0
		_recovery_step.motor_power = 0.0
		_recovery_step["released"] = reason


func _target_admitted(value: Variant) -> bool:
	return is_instance_valid(value) and value is RigidBody2D and value.is_inside_tree() \
		and PhysicsServer2D.body_get_space(value.get_rid()) == _space \
		and _winch_targets.has(value.get_rid()) \
		and _winch_targets[value.get_rid()].get_ref() == value


func _support_hit() -> Dictionary:
	if _tether.is_empty():
		return {}
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	var point: Vector2 = _tether.point
	var normal: Vector2 = _tether.normal
	if direct == null or not point.is_finite() or not normal.is_finite() or normal.length_squared() < 0.5:
		return {}
	var query := PhysicsRayQueryParameters2D.create(point + normal * 1.5,
		point - normal * 1.5, 1, _excluded)
	var hit: Dictionary = direct.intersect_ray(query)
	if hit.is_empty() or not Vector2(hit.position).is_finite() \
		or Vector2(hit.position).distance_to(point) > 0.75:
		return {}
	var rid: RID = hit.get("rid", RID())
	if not rid.is_valid() or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_STATIC:
		return {}
	return hit


static func implicit_tension(distance: float, length: float, separation_speed: float,
		inverse_effective_mass: float, delta: float, limits: Dictionary) -> float:
	if not is_finite(distance) or not is_finite(length) or not is_finite(separation_speed) \
		or not is_finite(inverse_effective_mass) or inverse_effective_mass <= 0.0 \
		or not is_finite(delta) or delta <= 0.0 or distance <= length:
		return 0.0
	var mass_value: float = 1.0 / inverse_effective_mass
	var stiffness: float = mass_value * float(limits.stiffness)
	var damping: float = mass_value * float(limits.damping)
	var denominator: float = 1.0 + inverse_effective_mass * delta * (damping + stiffness * delta)
	# Backward Euler in the cable axis, including angular endpoint inertia.
	# Slack remains unilateral: this controller never pushes.
	return maxf(0.0, (stiffness * (distance - length + separation_speed * delta)
		+ damping * separation_speed) / denominator)


static func _inverse_axial_mass(body: RigidBody2D, point: Vector2, direction: Vector2) -> float:
	if body == null or body.freeze:
		return 0.0
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if state == null:
		return 0.0
	var arm: Vector2 = point - _pose(body) * _local_com(body)
	var lever: float = arm.cross(direction)
	return float(state.inverse_mass) + lever * lever * float(state.inverse_inertia)


static func _impulse_bound(body: RigidBody2D, point: Vector2, direction: Vector2) -> float:
	if body == null or body.freeze:
		return INF
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	if state == null or float(state.inverse_mass) <= 0.0:
		return 0.0
	var limit: float = MAX_LINEAR_IMPULSE_PER_MASS / float(state.inverse_mass)
	var lever: float = absf((point - _pose(body) * _local_com(body)).cross(direction))
	if lever > 0.000001 and float(state.inverse_inertia) > 0.0:
		limit = minf(limit, MAX_ANGULAR_IMPULSE_PER_INERTIA / (lever * float(state.inverse_inertia)))
	return limit


func _drive_tether(reel: float, delta: float) -> void:
	if _tether.is_empty():
		return
	if int(_tether.get("generation", -1)) != _world_generation:
		detach_tether("world_replaced")
		return
	var target: RigidBody2D = null
	if _tether.target_ref != null:
		var object: Variant = _tether.target_ref.get_ref()
		if not is_instance_valid(object) or not object is RigidBody2D or not object.is_inside_tree():
			detach_tether("attachment_destroyed")
			return
		if not _target_admitted(object):
			detach_tether("target_admission_withdrawn")
			return
		target = object
		_tether.point = _pose(target) * Vector2(_tether.local_point)
	elif _support_hit().is_empty():
		detach_tether("terrain_support_removed")
		return
	var start: Vector2 = _tether_origin()
	var end: Vector2 = _tether.point
	var source_velocity: Vector2 = _velocity_at(_chassis, start)
	var target_velocity: Vector2 = _velocity_at(target, end) if target != null else Vector2.ZERO
	if not start.is_finite() or not end.is_finite() or not source_velocity.is_finite() or not target_velocity.is_finite():
		detach_tether("nonfinite_endpoint")
		return
	var distance: float = start.distance_to(end)
	if not is_finite(distance) or distance > MAX_TETHER_LENGTH * 1.6:
		detach_tether("reach_exceeded")
		return
	if distance < 0.000001:
		_tether.tension = 0.0
		_tether.raw_tension = 0.0
		return
	var direction: Vector2 = (end - start) / distance
	var inverse_mass: float = _inverse_axial_mass(_chassis, start, direction) + _inverse_axial_mass(target, end, direction)
	if inverse_mass <= 0.0 or not is_finite(inverse_mass):
		detach_tether("no_dynamic_endpoint")
		return
	var separation_speed: float = (target_velocity - source_velocity).dot(direction)
	var old_length: float = float(_tether.length)
	var requested_speed: float = clampf(reel, -1.0, 1.0) * float(_recovery_limits.reel_speed) if str(_tether.mode) == "winch" else 0.0
	var proposed_length: float = clampf(old_length - requested_speed * delta, MIN_TETHER_LENGTH, MAX_TETHER_LENGTH)
	var proposed_force: float = implicit_tension(distance, proposed_length, separation_speed, inverse_mass, delta, _recovery_limits)
	var speed: float = (old_length - proposed_length) / delta
	var power_limited: bool = false
	# Retraction is powered; payout is passive controlled braking. Recompute
	# after reducing reel speed, bounding this step's positive motor work.
	if speed > 0.0 and proposed_force * speed > float(_recovery_limits.max_motor_power):
		speed = float(_recovery_limits.max_motor_power) / proposed_force
		proposed_length = clampf(old_length - speed * delta, MIN_TETHER_LENGTH, MAX_TETHER_LENGTH)
		power_limited = true
	var raw: float = implicit_tension(distance, proposed_length, separation_speed, inverse_mass, delta, _recovery_limits)
	if not is_finite(raw):
		detach_tether("nonfinite_request")
		return
	_tether.length = proposed_length
	_tether.raw_tension = raw
	_tether.overload_ticks = int(_tether.overload_ticks) + 1 if raw > float(_recovery_limits.break_force) else 0
	_recovery_step = {"requested_tension": raw, "applied_tension": 0.0,
		"requested_reel_speed": requested_speed, "reel_speed": speed,
		"motor_power": 0.0, "power_limited": power_limited,
		"force_limited": raw > float(_recovery_limits.max_force),
		"impulse_limited": false, "overload_steps": int(_tether.overload_ticks),
		"inverse_effective_mass": inverse_mass, "slack": maxf(0.0, proposed_length - distance)}
	if int(_tether.overload_ticks) >= int(_recovery_limits.overload_steps):
		detach_tether("overload")
		return
	var requested_impulse: float = minf(raw, float(_recovery_limits.max_force)) * delta
	var impulse_size: float = minf(requested_impulse, minf(_impulse_bound(_chassis, start, direction),
		_impulse_bound(target, end, direction)))
	var force: float = impulse_size / delta
	_tether.tension = force
	_recovery_step.applied_tension = force
	_recovery_step.motor_power = force * speed
	_recovery_step.impulse_limited = impulse_size < requested_impulse - 0.000001
	if impulse_size > 0.0:
		var impulse: Vector2 = direction * impulse_size
		PhysicsServer2D.body_apply_impulse(_chassis.get_rid(), impulse, start - _pose(_chassis).origin)
		if target != null:
			PhysicsServer2D.body_apply_impulse(target.get_rid(), -impulse, end - _pose(target).origin)


func cable_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	if not configured or _tether.is_empty():
		return points
	var start: Vector2 = _tether_origin()
	var end: Vector2 = _tether.point
	if _representation == "direct":
		return PackedVector2Array([start, end])
	var distance: float = start.distance_to(end)
	var length: float = float(_tether.length)
	var sag: float = minf(48.0, sqrt(maxf(0.0, length * length - distance * distance)) * 0.25)
	for index: int in range(LINE_SEGMENTS + 1):
		var weight: float = float(index) / float(LINE_SEGMENTS)
		points.append(start.lerp(end, weight) + Vector2.DOWN * (4.0 * sag * weight * (1.0 - weight)))
	return points


func reference_attachment() -> Dictionary:
	# Setup-only main-thread handoff. Weak references never cross to cells or
	# persistence; anonymous native collider handles are not rope apparatus nodes.
	if not configured or not is_instance_valid(_chassis) or not _chassis.is_inside_tree() \
		or PhysicsServer2D.body_get_space(_chassis.get_rid()) != _space \
		or _tether.is_empty() or int(_tether.get("generation", -1)) != _world_generation:
		return {}
	var target: Variant
	if _tether.target_ref != null:
		target = _tether.target_ref.get_ref()
		if not _target_admitted(target):
			return {}
	else:
		var hit: Dictionary = _support_hit()
		target = hit.get("collider")
		if not is_instance_valid(target) or not target is StaticBody2D:
			return {}
	return {"source": weakref(_chassis), "target": weakref(target),
		"start": _tether_origin(), "end": Vector2(_tether.point),
		"normal": Vector2(_tether.normal), "length": float(_tether.length), "generation": _world_generation}


func refresh_observation() -> Dictionary:
	var result: Dictionary = super.refresh_observation()
	result["recovery"] = {"version": RECOVERY_VERSION, "world_generation": _world_generation,
		"representation": _representation, "admitted_dynamic_targets": _winch_targets.size(),
		"limits": recovery_limits(), "step": _recovery_step.duplicate(true), "fault": _recovery_fault,
		"line_points": cable_points().size(), "extra_bodies": 0, "extra_constraints": 0}
	return result


func export_state() -> Dictionary:
	var result: Dictionary = super.export_state()
	result["recovery_version"] = RECOVERY_VERSION
	result["recovery_limits"] = recovery_limits()
	result["cable_representation"] = _representation
	return result


func restore_state(state: Dictionary) -> Error:
	if not _finite_integer(state.get("recovery_version"), RECOVERY_VERSION, RECOVERY_VERSION) \
		or not recovery_limits_error(state.get("recovery_limits")).is_empty() \
		or state.get("cable_representation") not in ["direct", "line"]:
		return ERR_INVALID_DATA
	var result: Error = super.restore_state(state)
	if result != OK:
		return result
	set_recovery_limits(state.recovery_limits)
	set_cable_representation(str(state.cable_representation))
	_winch_targets.clear()
	_recovery_step.clear()
	return OK


func shutdown() -> void:
	_winch_targets.clear()
	_recovery_step.clear()
	super.shutdown()


func _draw() -> void:
	super._draw()
	if _representation != "line" or _tether.is_empty():
		return
	var points: PackedVector2Array = cable_points()
	for index: int in range(points.size()):
		points[index] = to_local(points[index])
	if points.size() > 1:
		# The inherited straight chord remains a diagnostic endpoint guide.
		draw_polyline(points, Color("#9ce8de"), 1.1)
