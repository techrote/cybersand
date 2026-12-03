extends RefCounted

# Experimental detached value planner, adapted narrowly from #858's bounded
# rotary law. No body handles, native operation, lease or solver invocation.
# The host must authenticate the captured configuration against live authority.
# speed_limit bounds the controller target / torque cutoff, not actual post-step
# velocity. High gains can overshoot that target while effort/work caps still hold.
const Wrenches = preload("res://qualification/vehicle_physics_scout/vehicle_command_plan.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const REQUEST_KEYS: Array = ["a", "b", "mode", "target", "kp", "kd", "speed_limit", "torque_limit", "power_limit"]


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "dispatch_required": false}


static func _number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) >= low and float(value) <= high


static func _bound(requested: float, speed: float, inverse_inertia: float,
		torque_limit: float, power_limit: float, delta: float) -> float:
	var budget: float = power_limit * delta
	var denominator: float = absf(speed) + sqrt(speed * speed + 2.0 * inverse_inertia * budget)
	var power_cap: float = 2.0 * budget / denominator if denominator > 0.0 else 0.0
	var cap: float = minf(torque_limit * delta, power_cap)
	return clampf(requested, -cap, cap)


static func build(snapshot: Dictionary, status: Dictionary, frontier: Dictionary,
		configuration: Dictionary, request: Dictionary) -> Dictionary:
	if not Wrenches._keys(request, REQUEST_KEYS) or request.mode not in ["position", "velocity", "torque", "brake", "free"]:
		return _fail("request_schema")
	if not Wrenches._id(request.a) or not Wrenches._id(request.b) or request.a <= 0 or request.b <= 0 or request.a == request.b:
		return _fail("endpoints")
	if not _number(request.target, -1000000.0, 1000000.0) or not _number(request.kp, 0.0, 1000.0) \
		or not _number(request.kd, 0.0, 100000.0) or not _number(request.speed_limit, 0.0, 100.0) \
		or not _number(request.torque_limit, 0.0, 100000.0) or not _number(request.power_limit, 0.0, 1000000.0):
		return _fail("ratings")
	if not configuration.get("bodies") is Array or configuration.bodies.is_empty() or configuration.bodies.size() > 256 \
		or not Wrenches._id(configuration.get("source_generation")) or not Wrenches._id(configuration.get("source_step")) \
		or configuration.get("source_generation") != snapshot.get("generation") \
		or configuration.get("source_step") != snapshot.get("step") \
		or not _number(configuration.get("fixed_delta"), 0.000001, 1.0 / 30.0 + 0.00000001) \
		or configuration.fixed_delta != snapshot.get("fixed_delta"):
		return _fail("configuration_frontier")
	if not configuration.get("joints") is Array or not configuration.joints.is_empty():
		return _fail("constrained_rotary_scope")
	var properties: Dictionary = {}
	for raw: Variant in configuration.bodies:
		if not raw is Dictionary or not Wrenches._id(raw.get("id")) or raw.id <= 0 or properties.has(raw.id) \
			or not _number(raw.get("inertia"), 0.01, 1000000.0) or typeof(raw.get("static")) != TYPE_BOOL:
			return _fail("configuration_body")
		properties[raw.id] = {"inertia": float(raw.inertia), "static": raw.static}
	if not properties.has(request.a) or not properties.has(request.b) \
		or properties[request.a].static and properties[request.b].static:
		return _fail("endpoints")
	# Reuse the already qualified value-frontier admission before indexing the
	# completed values. The zero intent is validation only and is never dispatched.
	var validation: Dictionary = Wrenches.build(snapshot, status, frontier,
		[{"kind": "central_impulse", "body_id": request.a, "vector": Vector2.ZERO, "torque": 0.0},
		 {"kind": "central_impulse", "body_id": request.b, "vector": Vector2.ZERO, "torque": 0.0}])
	if not validation.ok:
		return validation
	if properties.size() != snapshot.body_ids.size():
		return _fail("configuration_roster")
	for id: int in snapshot.body_ids:
		if not properties.has(id):
			return _fail("configuration_roster")
	var a: int = snapshot.body_ids.find(request.a) * Owner.OBSERVATION_STRIDE
	var b: int = snapshot.body_ids.find(request.b) * Owner.OBSERVATION_STRIDE
	var angle: float = wrapf(float(snapshot.states[b + 2]) - float(snapshot.states[a + 2]), -PI, PI)
	var speed: float = float(snapshot.states[b + 5]) - float(snapshot.states[a + 5])
	var inverse_inertia: float = (0.0 if properties[request.a].static else 1.0 / properties[request.a].inertia) \
		+ (0.0 if properties[request.b].static else 1.0 / properties[request.b].inertia)
	var delta: float = float(configuration.fixed_delta)
	var desired: float = 0.0
	match request.mode:
		"position":
			var rate: float = clampf(float(request.kp) * wrapf(float(request.target) - angle, -PI, PI),
				-float(request.speed_limit), float(request.speed_limit))
			desired = float(request.kd) * (rate - speed)
		"velocity":
			desired = float(request.kd) * (clampf(float(request.target), -float(request.speed_limit), float(request.speed_limit)) - speed)
		"torque":
			desired = float(request.target)
			if absf(speed) >= float(request.speed_limit) and desired * speed > 0.0:
				desired = 0.0
		"brake":
			desired = clampf(-float(request.kd) * speed, -absf(speed) / (inverse_inertia * delta),
				absf(speed) / (inverse_inertia * delta))
	var requested: float = desired * delta
	var impulse: float = _bound(requested, speed, inverse_inertia,
		float(request.torque_limit), float(request.power_limit), delta)
	var intents: Array = []
	if not properties[request.a].static:
		intents.append({"kind": "central_impulse", "body_id": request.a, "vector": Vector2.ZERO, "torque": -impulse})
	if not properties[request.b].static:
		intents.append({"kind": "central_impulse", "body_id": request.b, "vector": Vector2.ZERO, "torque": impulse})
	var output: Dictionary = Wrenches.build(snapshot, status, frontier, intents)
	if not output.ok:
		return output
	output["dispatch_required"] = impulse != 0.0
	if impulse == 0.0:
		# Free/zero-power states must not wake a body by submitting zero impulses.
		output.erase("envelope")
	output["law"] = {"mode": request.mode, "angle": angle, "relative_speed": speed,
		"requested_impulse": requested, "impulse": impulse, "delta": delta,
		"effort": impulse / delta, "inverse_inertia": inverse_inertia,
		"absolute_instantaneous_work_bound": absf(impulse * speed) + 0.5 * inverse_inertia * impulse * impulse,
		"saturated": absf(requested - impulse) > 0.000001,
		"fixed_external_reaction": properties[request.a].static or properties[request.b].static}
	output["scope"] = "instantaneous rotary impulse estimate before solver clamps; no completed-step energy, momentum or joint-reaction guarantee"
	return output
