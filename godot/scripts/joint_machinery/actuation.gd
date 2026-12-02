extends RefCounted
## Experimental component laws. The caller owns the space, bodies and clock.
## All quantities use authored mass, cells, seconds and radians.
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
const MAX_DT: float = 1.0 / 30.0

static func _number(x: Variant, lo: float, hi: float) -> bool:
	return Body._number(x) and float(x) >= lo and float(x) <= hi

static func _pair(a: RigidBody2D, b: RigidBody2D, dt: float) -> bool:
	if not is_instance_valid(a) or not is_instance_valid(b) or a == b:
		return false
	if not a.is_inside_tree() or not b.is_inside_tree() or a.is_queued_for_deletion() or b.is_queued_for_deletion():
		return false
	var space: RID = PhysicsServer2D.body_get_space(a.get_rid())
	if not space.is_valid() or space != PhysicsServer2D.body_get_space(b.get_rid()):
		return false
	# Explicit inertia and COM are required; do not guess effective mass.
	for part: RigidBody2D in [a, b]:
		if not _number(part.mass, 0.01, 1000.0) or not _number(part.inertia, 0.01, 1000000.0):
			return false
		if part.center_of_mass_mode != RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM or not part.center_of_mass.is_finite():
			return false
		if not Body.pose(part).is_finite() or not Body.velocity(part).is_finite() or not is_finite(Body.omega(part)):
			return false
	return not (a.freeze and b.freeze) and _number(dt, 0.000001, MAX_DT + 0.00000001)

static func _inverse_i(b: RigidBody2D) -> float:
	return 0.0 if b.freeze else 1.0 / b.inertia

static func _inverse_m(b: RigidBody2D) -> float:
	return 0.0 if b.freeze else 1.0 / b.mass

static func bounded_impulse(request: float, velocity: float, inverse_effective_mass: float, effort: float, power: float, dt: float) -> float:
	# Conservative bound on absolute instantaneous kinetic-work change:
	# |J v| + 0.5 M_eff^-1 J^2 <= P dt. No cancellation or zero-speed loophole.
	if not _number(request, -1.0e12, 1.0e12) or not _number(velocity, -1.0e6, 1.0e6):
		return 0.0
	if not _number(inverse_effective_mass, 0.000000001, 1.0e8) or not _number(effort, 0.0, 1.0e6) or not _number(power, 0.0, 1.0e8) or not _number(dt, 0.000001, MAX_DT + 0.00000001):
		return 0.0
	var budget: float = power * dt
	var speed: float = absf(velocity)
	var denominator: float = speed + sqrt(speed * speed + 2.0 * inverse_effective_mass * budget)
	var power_cap: float = 2.0 * budget / denominator if denominator > 0.0 else 0.0
	var limit: float = minf(effort * dt, power_cap)
	return clampf(request, -limit, limit)

static func _refusal(reason: String) -> Dictionary:
	return {"admitted": false, "reason": reason, "impulse": 0.0, "effort": 0.0}

static func _receipt(request: float, j: float, v: float, inverse_mass: float, dt: float) -> Dictionary:
	return {"admitted": true, "reason": "", "requested_impulse": request, "impulse": j,
		"effort": j / dt, "saturated": absf(request - j) > 0.000001,
		"relative_speed": v, "instantaneous_work_estimate": j * v + 0.5 * inverse_mass * j * j,
		"absolute_work_bound": absf(j * v) + 0.5 * inverse_mass * j * j}

static func _wake(b: RigidBody2D) -> void:
	PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)

static func rotary(a: RigidBody2D, b: RigidBody2D, mode: String, target: float, kp: float, kd: float, speed_limit: float, torque_limit: float, power_limit: float, dt: float) -> Dictionary:
	if not _pair(a, b, dt):
		return _refusal("invalid_pair_or_timestep")
	if mode not in ["position", "velocity", "torque", "brake", "free"] or not _number(target, -1000000.0, 1000000.0):
		return _refusal("invalid_mode_or_target")
	if not _number(kp, 0.0, 1000.0) or not _number(kd, 0.0, 100000.0) or not _number(speed_limit, 0.0, 100.0) or not _number(torque_limit, 0.0, 100000.0) or not _number(power_limit, 0.0, 1000000.0):
		return _refusal("invalid_ratings")
	var angle: float = wrapf(Body.pose(b).get_rotation() - Body.pose(a).get_rotation(), -PI, PI)
	var speed: float = Body.omega(b) - Body.omega(a)
	var inv: float = _inverse_i(a) + _inverse_i(b)
	var desired: float = 0.0
	match mode:
		"position":
			var rate: float = clampf(kp * wrapf(target - angle, -PI, PI), -speed_limit, speed_limit)
			desired = kd * (rate - speed)
		"velocity":
			desired = kd * (clampf(target, -speed_limit, speed_limit) - speed)
		"torque":
			desired = target
			# A drive cannot continue accelerating in its own direction above the target speed.
			if absf(speed) >= speed_limit and desired * speed > 0.0:
				desired = 0.0
		"brake":
			desired = clampf(-kd * speed, -absf(speed) / (inv * dt), absf(speed) / (inv * dt))
		"free":
			pass
	var request: float = desired * dt
	var j: float = bounded_impulse(request, speed, inv, torque_limit, power_limit, dt)
	if j != 0.0:
		if not a.freeze:
			PhysicsServer2D.body_apply_torque_impulse(a.get_rid(), -j)
			_wake(a)
		if not b.freeze:
			PhysicsServer2D.body_apply_torque_impulse(b.get_rid(), j)
			_wake(b)
	var result: Dictionary = _receipt(request, j, speed, inv, dt)
	result["angle"] = angle
	result["mode"] = mode
	result["fixed_reaction"] = a.freeze or b.freeze
	return result

static func axial(a: RigidBody2D, b: RigidBody2D, local_a: Vector2, local_b: Vector2, rest: float, stiffness: float, damping: float, force_limit: float, power_limit: float, tension_only: bool, dt: float) -> Dictionary:
	if not _pair(a, b, dt):
		return _refusal("invalid_pair_or_timestep")
	if not local_a.is_finite() or not local_b.is_finite() or local_a.length() > 256.0 or local_b.length() > 256.0:
		return _refusal("invalid_attachment")
	if not _number(rest, 0.01, 512.0) or not _number(stiffness, 0.0, 1000.0) or not _number(damping, 0.0, 1000.0) or not _number(force_limit, 0.0, 100000.0) or not _number(power_limit, 0.0, 1000000.0):
		return _refusal("invalid_ratings")
	var pa: Vector2 = Body.pose(a) * local_a
	var pb: Vector2 = Body.pose(b) * local_b
	var separation: Vector2 = pb - pa
	var length: float = separation.length()
	if length < 0.0001 or not _number(length, 0.0001, 100000.0):
		return _refusal("undefined_or_excessive_axis")
	var axis: Vector2 = separation / length
	var ra: Vector2 = pa - Body.pose(a) * a.center_of_mass
	var rb: Vector2 = pb - Body.pose(b) * b.center_of_mass
	var inv: float = _inverse_m(a) + _inverse_m(b) + pow(ra.cross(axis), 2.0) * _inverse_i(a) + pow(rb.cross(axis), 2.0) * _inverse_i(b)
	var speed: float = (Body.point_velocity(b, pb) - Body.point_velocity(a, pa)).dot(axis)
	var extension: float = length - rest
	var request: float = (-stiffness * extension - damping * speed) * dt
	if tension_only:
		request = minf(0.0, request) if extension > 0.0 else 0.0
	var j: float = bounded_impulse(request, speed, inv, force_limit, power_limit, dt)
	if j != 0.0:
		# Equal/opposite impulses along the line connecting the real attachments.
		if not a.freeze:
			PhysicsServer2D.body_apply_impulse(a.get_rid(), -axis * j, pa - Body.pose(a).origin)
			_wake(a)
		if not b.freeze:
			PhysicsServer2D.body_apply_impulse(b.get_rid(), axis * j, pb - Body.pose(b).origin)
			_wake(b)
	var result: Dictionary = _receipt(request, j, speed, inv, dt)
	result["length"] = length
	result["extension"] = extension
	result["slack"] = tension_only and extension <= 0.0
	result["fixed_reaction"] = a.freeze or b.freeze
	return result

# Bounded three-body velocity-ratio approximation, not a gear-tooth solver.
# Constraint coordinate: omega_out + ratio*omega_in - (1+ratio)*omega_frame.
# All reaction impulses are reciprocal, including the carrier/housing reaction.
static func transmission(frame: RigidBody2D, shaft_in: RigidBody2D, shaft_out: RigidBody2D, ratio: float, gain: float, torque_limit: float, power_limit: float, engaged: bool, dt: float) -> Dictionary:
	if not _pair(frame, shaft_in, dt) or not _pair(frame, shaft_out, dt) or shaft_in == shaft_out:
		return _refusal("invalid_transmission_endpoints")
	if not _number(ratio, 0.25, 4.0) or not _number(gain, 0.0, 100000.0) or not _number(torque_limit, 0.0, 100000.0) or not _number(power_limit, 0.0, 1000000.0):
		return _refusal("invalid_transmission_rating")
	var carrier: float = Body.omega(frame)
	var slip: float = (Body.omega(shaft_out) - carrier) + ratio * (Body.omega(shaft_in) - carrier)
	var inv: float = _inverse_i(shaft_out) + ratio * ratio * _inverse_i(shaft_in) + (1.0 + ratio) * (1.0 + ratio) * _inverse_i(frame)
	var request: float = -gain * slip * dt if engaged else 0.0
	# Do not overshoot zero slip through the passive constraint impulse.
	request = clampf(request, -absf(slip) / inv, absf(slip) / inv)
	# A rating on every shaft, not only the generalized coordinate.
	var j: float = bounded_impulse(request, slip, inv, torque_limit / (1.0 + ratio), power_limit, dt)
	if j != 0.0:
		var parts: Array[RigidBody2D] = [frame, shaft_in, shaft_out]
		var impulses: Array[float] = [-(1.0 + ratio) * j, ratio * j, j]
		for index: int in range(3):
			if not parts[index].freeze:
				PhysicsServer2D.body_apply_torque_impulse(parts[index].get_rid(), impulses[index])
				_wake(parts[index])
	var result: Dictionary = _receipt(request, j, slip, inv, dt)
	result["ratio"] = ratio
	result["engaged"] = engaged
	result["input_torque"] = ratio * j / dt
	result["output_torque"] = j / dt
	result["carrier_reaction_torque"] = -(1.0 + ratio) * j / dt
	result["fixed_reaction"] = frame.freeze
	return result
