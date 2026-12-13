extends RefCounted

# Finite value actuators, adapted from #858 and #885. These emit intentions;
# the sole mechanical owner integrates them. Work bounds concern the immediate
# commanded impulse, before contacts, passive constraint impulses and caps.
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const ROTARY_KEYS: Array = ["a", "b", "mode", "target", "kp", "kd", "speed_limit", "torque_limit", "power_limit"]
const AXIAL_KEYS: Array = ["a", "b", "point_a", "point_b", "rest_length", "stiffness", "damping", "force_limit", "power_limit", "tension_only"]

static func _bound(request: float, speed: float, inverse_mass: float, effort: float, power: float, delta: float) -> float:
	var budget: float = power * delta
	var denominator: float = absf(speed) + sqrt(speed * speed + 2.0 * inverse_mass * budget)
	var power_cap: float = 2.0 * budget / denominator if denominator > 0.0 else 0.0
	return clampf(request, -minf(effort * delta, power_cap), minf(effort * delta, power_cap))

static func _frame(sample: Dictionary, request: Dictionary, segment_delta: float) -> Dictionary:
	if not sample.get("snapshot") is Dictionary or not sample.get("status") is Dictionary or not sample.get("configuration") is Dictionary:
		return Commands.fail("sample")
	var checked: Dictionary = Commands.frame(sample.snapshot, sample.status, sample.configuration)
	if not checked.ok:
		return checked
	var boundary: Dictionary = sample.status.get("command_boundary", {})
	if int(boundary.get("native_instance_id", 0)) != 0 and boundary.get("phase") != "prepared":
		return Commands.fail("prepared_segment_required_for_finite_actuation")
	if segment_delta < 0.0:
		segment_delta = checked.segment_delta
	if not Commands.number(segment_delta, 0.000001, 1.0 / 30.0 + 0.00000001) or segment_delta != checked.segment_delta:
		return Commands.fail("segment_duration")
	if typeof(request.get("a")) != TYPE_INT or typeof(request.get("b")) != TYPE_INT or request.a == request.b or not checked.bodies.has(request.a) or not checked.bodies.has(request.b):
		return Commands.fail("endpoints")
	var a: Dictionary = checked.bodies[request.a]
	var b: Dictionary = checked.bodies[request.b]
	if a.static and b.static:
		return Commands.fail("fixed_pair")
	checked["a"] = a
	checked["b"] = b
	return checked

static func _rotary_scope(configuration: Dictionary, a_id: int, b_id: int, a: Dictionary, b: Dictionary) -> Dictionary:
	var pins: int = 0
	for joint: Dictionary in configuration.joints:
		if joint.a not in [a_id, b_id] and joint.b not in [a_id, b_id]:
			continue
		if joint.kind != "pin" or joint.a not in [a_id, b_id] or joint.b not in [a_id, b_id]:
			return Commands.fail("unsupported_rotary_constraint")
		if joint.parameters.motor_enabled or float(joint.parameters.softness) != 0.0:
			return Commands.fail("active_or_soft_rotary_constraint")
		var first: Dictionary = a if joint.a == a_id else b
		var second: Dictionary = b if joint.b == b_id else a
		if Vector2(joint.anchor_a) != Vector2(first.com) or Vector2(joint.anchor_b) != Vector2(second.com):
			return Commands.fail("off_com_rotary_constraint")
		var world_a: Vector2 = Transform2D(first.pose) * Vector2(joint.anchor_a)
		var world_b: Vector2 = Transform2D(second.pose) * Vector2(joint.anchor_b)
		if world_a.distance_to(world_b) > 0.05:
			return Commands.fail("separated_rotary_constraint")
		pins += 1
		if pins > 1:
			return Commands.fail("multiple_rotary_constraints")
	return {"ok": true, "kind": "passive_com_pin" if pins == 1 else "free_pair"}

static func _rotary_frame(sample: Dictionary, request: Dictionary, segment_delta: float) -> Dictionary:
	if not Commands.keys(request, ROTARY_KEYS) or request.mode not in ["position", "velocity", "torque", "brake", "free"]:
		return Commands.fail("request_schema")
	if not Commands.number(request.target) or not Commands.number(request.kp, 0.0, 1000.0) or not Commands.number(request.kd, 0.0, 100000.0) or not Commands.number(request.speed_limit, 0.0, 100.0) or not Commands.number(request.torque_limit, 0.0, 100000.0) or not Commands.number(request.power_limit, 0.0, 1000000.0):
		return Commands.fail("ratings")
	return _frame(sample, request, segment_delta)

static func rotary(sample: Dictionary, request: Dictionary, segment_delta: float = -1.0) -> Dictionary:
	var current: Dictionary = _rotary_frame(sample, request, segment_delta)
	if not current.ok:
		return current
	var constraint: Dictionary = _rotary_scope(sample.configuration, request.a, request.b, current.a, current.b)
	if not constraint.ok:
		return constraint
	return _rotary_plan(current, request, constraint.kind)

# One fixed endpoint and one free body joined by one passive pin. This narrow
# admission is separate from rotary(): a free pair with displaced pivots still
# needs a coupled multibody response model and remains refused there.
static func fixed_pivot(sample: Dictionary, request: Dictionary, segment_delta: float = -1.0) -> Dictionary:
	var current: Dictionary = _rotary_frame(sample, request, segment_delta)
	if not current.ok:
		return current
	var a: Dictionary = current.a
	var b: Dictionary = current.b
	if bool(a.static) == bool(b.static):
		return Commands.fail("one_fixed_pivot_endpoint_required")
	var retained: Dictionary = {}
	for joint: Dictionary in sample.configuration.joints:
		if joint.a not in [request.a, request.b] and joint.b not in [request.a, request.b]:
			continue
		if joint.kind != "pin" or joint.a not in [request.a, request.b] or joint.b not in [request.a, request.b]:
			return Commands.fail("unsupported_fixed_pivot_constraint")
		if joint.parameters.motor_enabled or float(joint.parameters.softness) != 0.0:
			return Commands.fail("active_or_soft_fixed_pivot_constraint")
		if not retained.is_empty():
			return Commands.fail("multiple_fixed_pivot_constraints")
		retained = joint
	if retained.is_empty():
		return Commands.fail("passive_fixed_pin_required")
	var first: Dictionary = a if retained.a == request.a else b
	var second: Dictionary = b if retained.b == request.b else a
	var world_a: Vector2 = Transform2D(first.pose) * Vector2(retained.anchor_a)
	var world_b: Vector2 = Transform2D(second.pose) * Vector2(retained.anchor_b)
	var error: float = world_a.distance_to(world_b)
	if error > 0.05:
		return Commands.fail("separated_fixed_pivot_constraint")
	var moving: Dictionary = b if a.static else a
	var moving_id: int = request.b if a.static else request.a
	var fixed_id: int = request.a if a.static else request.b
	var local_anchor: Vector2 = retained.anchor_a if retained.a == moving_id else retained.anchor_b
	var local_lever: Vector2 = Vector2(moving.com) - local_anchor
	var world_pivot: Vector2 = world_a if first.static else world_b
	var world_com: Vector2 = Transform2D(moving.pose) * Vector2(moving.com)
	var inertia: float = float(moving.inertia) + float(moving.mass) * local_lever.length_squared()
	if not is_finite(inertia) or inertia <= 0.0:
		return Commands.fail("fixed_pivot_inertia")
	var result: Dictionary = _rotary_plan(current, request, "single_fixed_passive_pin")
	var body_impulse: float = float(result.law.impulse) * (1.0 if a.static else -1.0)
	var isolated_delta: float = body_impulse / inertia
	var lever: Vector2 = world_com - world_pivot
	result["pivot"] = {"joint_id": retained.id, "fixed_body_id": fixed_id, "moving_body_id": moving_id,
		"world_point": world_pivot, "world_com": world_com, "anchor_error": error,
		"intrinsic_inertia": moving.inertia, "effective_inertia": inertia,
		"isolated_from_rest_delta_omega": isolated_delta,
		"isolated_from_rest_delta_velocity": Vector2(-lever.y, lever.x) * isolated_delta}
	# The solver projects the instantaneous torque impulse onto the pin. Its
	# projected inertia must not be used to increase the preprojection work
	# budget. _rotary_plan deliberately retains the body's intrinsic 1/I bound.
	result["scope"] = "single fixed passive pin; intrinsic-inertia command work bound; pivot response prediction is isolated from rest; fixed motor reaction excludes passive-pin reaction"
	return result

static func _rotary_plan(current: Dictionary, request: Dictionary, constraint_kind: String) -> Dictionary:
	var a: Dictionary = current.a
	var b: Dictionary = current.b
	var angle: float = wrapf(Transform2D(b.pose).get_rotation() - Transform2D(a.pose).get_rotation(), -PI, PI)
	var speed: float = float(b.omega) - float(a.omega)
	var inverse_inertia: float = (0.0 if a.static else 1.0 / float(a.inertia)) + (0.0 if b.static else 1.0 / float(b.inertia))
	var delta: float = current.segment_delta
	var desired: float = 0.0
	match request.mode:
		"position":
			var rate: float = clampf(float(request.kp) * wrapf(float(request.target) - angle, -PI, PI), -float(request.speed_limit), float(request.speed_limit))
			desired = float(request.kd) * (rate - speed)
		"velocity":
			desired = float(request.kd) * (clampf(float(request.target), -float(request.speed_limit), float(request.speed_limit)) - speed)
		"torque":
			desired = float(request.target)
			if absf(speed) >= float(request.speed_limit) and desired * speed > 0.0:
				desired = 0.0
		"brake":
			desired = clampf(-float(request.kd) * speed, -absf(speed) / (inverse_inertia * delta), absf(speed) / (inverse_inertia * delta))
	var requested: float = desired * delta
	var impulse: float = _bound(requested, speed, inverse_inertia, float(request.torque_limit), float(request.power_limit), delta)
	var intents: Array[Dictionary] = []
	if impulse != 0.0:
		if not a.static:
			intents.append({"kind": "central_impulse", "body_id": request.a, "vector": Vector2.ZERO, "torque": -impulse})
		if not b.static:
			intents.append({"kind": "central_impulse", "body_id": request.b, "vector": Vector2.ZERO, "torque": impulse})
	return {"ok": true, "reason": "", "intents": intents, "dispatch_required": not intents.is_empty(), "constraint_scope": constraint_kind,
		"law": {"mode": request.mode, "angle": angle, "relative_speed": speed, "requested_impulse": requested,
			"impulse": impulse, "segment_delta": delta, "effort": impulse / delta, "inverse_inertia": inverse_inertia,
			"absolute_instantaneous_work_bound": absf(impulse * speed) + 0.5 * inverse_inertia * impulse * impulse,
			"saturated": absf(requested - impulse) > 0.000001,
			"external_angular_impulse": (-impulse if a.static else (impulse if b.static else 0.0)),
			"fixed_external_reaction": a.static or b.static},
		"scope": "commanded instantaneous effort/work; target cutoff is not a hard post-step speed bound"}

static func axial(sample: Dictionary, request: Dictionary, segment_delta: float = -1.0) -> Dictionary:
	if not Commands.keys(request, AXIAL_KEYS) or typeof(request.tension_only) != TYPE_BOOL:
		return Commands.fail("request_schema")
	if not Commands.vector(request.point_a) or not Commands.vector(request.point_b) or Vector2(request.point_a).length() > 4096.0 or Vector2(request.point_b).length() > 4096.0 or not Commands.number(request.rest_length, 0.01, 8192.0) or not Commands.number(request.stiffness, 0.0, 1000.0) or not Commands.number(request.damping, 0.0, 1000.0) or not Commands.number(request.force_limit, 0.0, 100000.0) or not Commands.number(request.power_limit, 0.0, 1000000.0):
		return Commands.fail("ratings")
	var current: Dictionary = _frame(sample, request, segment_delta)
	if not current.ok:
		return current
	for joint: Dictionary in sample.configuration.joints:
		if joint.a in [request.a, request.b] or joint.b in [request.a, request.b]:
			return Commands.fail("constrained_axial_scope")
	var a: Dictionary = current.a
	var b: Dictionary = current.b
	var pa: Vector2 = Transform2D(a.pose) * Vector2(request.point_a)
	var pb: Vector2 = Transform2D(b.pose) * Vector2(request.point_b)
	var length: float = pa.distance_to(pb)
	if not Commands.number(length, 0.0001, 100000.0):
		return Commands.fail("undefined_or_excessive_axis")
	var axis: Vector2 = (pb - pa) / length
	var ra: Vector2 = pa - Transform2D(a.pose) * Vector2(a.com)
	var rb: Vector2 = pb - Transform2D(b.pose) * Vector2(b.com)
	var inverse_mass: float = (0.0 if a.static else 1.0 / float(a.mass) + pow(ra.cross(axis), 2.0) / float(a.inertia)) + (0.0 if b.static else 1.0 / float(b.mass) + pow(rb.cross(axis), 2.0) / float(b.inertia))
	var speed: float = (Commands.point_velocity(b, pb) - Commands.point_velocity(a, pa)).dot(axis)
	var extension: float = length - float(request.rest_length)
	var delta: float = current.segment_delta
	var requested: float = (-float(request.stiffness) * extension - float(request.damping) * speed) * delta
	if request.tension_only:
		requested = minf(0.0, requested) if extension > 0.0 else 0.0
	var impulse: float = _bound(requested, speed, inverse_mass, float(request.force_limit), float(request.power_limit), delta)
	var intents: Array[Dictionary] = []
	if impulse != 0.0:
		if not a.static:
			intents.append({"kind": "point_impulse", "body_id": request.a, "vector": -axis * impulse, "point": pa})
		if not b.static:
			intents.append({"kind": "point_impulse", "body_id": request.b, "vector": axis * impulse, "point": pb})
	return {"ok": true, "reason": "", "intents": intents, "dispatch_required": not intents.is_empty(), "constraint_scope": "free_pair",
		"law": {"length": length, "extension": extension, "relative_speed": speed, "requested_impulse": requested,
			"impulse": impulse, "segment_delta": delta, "effort": impulse / delta, "inverse_effective_mass": inverse_mass,
			"absolute_instantaneous_work_bound": absf(impulse * speed) + 0.5 * inverse_mass * impulse * impulse,
			"saturated": absf(requested - impulse) > 0.000001, "slack": request.tension_only and extension <= 0.0,
			"external_impulse": (-axis * impulse if a.static else (axis * impulse if b.static else Vector2.ZERO)),
			"external_point": pa if a.static else pb, "fixed_external_reaction": a.static or b.static},
		"scope": "finite spring/tether impulse before solver; no native terrain material work claim"}
