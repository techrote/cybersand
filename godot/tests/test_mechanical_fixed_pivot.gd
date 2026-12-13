extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Actuator = preload("res://scripts/mechanical_finite_actuator.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var actual_steps: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_FIXED_PIVOT: " + label)

func _description(radius: float, mass: float, inertia: float, angle: float = 0.0) -> Dictionary:
	var pivot := Vector2(120, 120)
	var fixed: Dictionary = Fixture.body(101, pivot, 1.0, true, Vector2.ZERO)
	fixed.pose = Transform2D(angle, pivot)
	fixed.rest_pose = fixed.pose
	var com := Vector2(1.25, -0.75)
	var local_pin: Vector2 = com - Vector2(radius, 0)
	var moving: Dictionary = Fixture.body(202, pivot - local_pin.rotated(angle), inertia, false, com)
	moving.mass = mass
	moving.pose = Transform2D(angle, moving.pose.origin)
	moving.rest_pose = moving.pose
	return Fixture.description([fixed, moving], [Fixture.pin(101, 202, Vector2.ZERO, local_pin)])

func _request(mode: String, target: float, reverse: bool = false) -> Dictionary:
	return {"a": 202 if reverse else 101, "b": 101 if reverse else 202,
		"mode": mode, "target": target, "kp": 4.0, "kd": 2500.0,
		"speed_limit": 1.5, "torque_limit": 500.0, "power_limit": 120.0}

func _first_response(radius: float, mass: float, inertia: float, angle: float, reverse: bool) -> void:
	var fixture: RefCounted = Fixture.new()
	var description: Dictionary = _description(radius, mass, inertia, angle)
	var name: String = "first_r%s_m%s_i%s_a%s_reverse%s" % [radius, mass, inertia, angle, reverse]
	var admitted: Dictionary = fixture.setup(self, description)
	_check(admitted.get("ok", false), name + " real assembly admission")
	if not admitted.get("ok", false):
		await fixture.retire()
		return
	var sample: Dictionary = fixture.adapter.sample()
	var request: Dictionary = _request("torque", 30.0, reverse)
	request.power_limit = 1000000.0
	var plan: Dictionary = Actuator.fixed_pivot(sample, request)
	_check(plan.get("ok", false), name + " bounded fixed pin plan")
	if not plan.get("ok", false):
		await fixture.retire()
		return
	_check(plan.constraint_scope == "single_fixed_passive_pin", name + " explicit constraint scope")
	var signed_impulse: float = float(plan.law.impulse) * (-1.0 if reverse else 1.0)
	var effective: float = inertia + mass * radius * radius
	_check(absf(float(plan.pivot.effective_inertia) - effective) < 0.00001, name + " actual parallel axis properties")
	_check(float(plan.law.inverse_inertia) == 1.0 / inertia, name + " intrinsic work inertia retained")
	_check(float(plan.law.external_angular_impulse) == -signed_impulse, name + " fixed motor reaction sign")
	if radius > 0.0:
		_check(not Actuator.rotary(sample, request).get("ok", true), name + " generic rotary refusal preserved")
	_check(fixture.deliver(sample, plan.intents).get("ok", false), name + " actual first advancement")
	actual_steps += 1
	var actual: Dictionary = fixture.state(202)
	var predicted: float = signed_impulse / effective
	var lever: Vector2 = Vector2(radius, 0).rotated(angle)
	var predicted_linear: Vector2 = Vector2(-lever.y, lever.x) * predicted
	var angular_error: float = absf(float(actual.angular) - predicted)
	var linear_error: float = Vector2(actual.linear).distance_to(predicted_linear)
	_check(angular_error < 0.000002, name + " actual constrained angular response")
	_check(linear_error < 0.00002, name + " actual COM velocity response")
	var intrinsic_error: float = absf(float(actual.angular) - signed_impulse / inertia)
	if radius >= 12.0:
		_check(intrinsic_error > 0.0001, name + " unconstrained response is a meaningful negative oracle")
	var first_energy: float = 0.5 * mass * Vector2(actual.linear).length_squared() + 0.5 * inertia * pow(float(actual.angular), 2.0)
	var largest_anchor_error: float = 0.0
	var largest_omega_error: float = 0.0
	for _step: int in range(120):
		_check(fixture.candidate.advance().get("accepted", false), name + " passive continuation")
		actual_steps += 1
		actual = fixture.state(202)
		var anchor_error: float = (Transform2D(actual.pose) * Vector2(description.joints[0].anchor_b)).distance_to(Vector2(120, 120))
		largest_anchor_error = maxf(largest_anchor_error, anchor_error)
		largest_omega_error = maxf(largest_omega_error, absf(float(actual.angular) - predicted))
	_check(largest_anchor_error < 0.001, name + " retained pin closure")
	_check(largest_omega_error < 0.000002, name + " passive continuation angular response")
	rows.append({"case": name, "radius": radius, "mass": mass, "intrinsic_inertia": inertia,
		"effective_inertia": effective, "angle": angle, "reverse_endpoints": reverse,
		"body_torque_impulse": signed_impulse, "predicted_first_omega": predicted,
		"first_angular_error": angular_error, "first_linear_error": linear_error,
		"unconstrained_oracle_error": intrinsic_error, "maximum_anchor_error": largest_anchor_error,
		"maximum_continuation_omega_error": largest_omega_error, "first_energy": first_energy,
		"final_energy": 0.5 * mass * Vector2(actual.linear).length_squared() + 0.5 * inertia * pow(float(actual.angular), 2.0),
		"executed_steps": fixture.candidate._owner.manual_step_count()})
	_check((await fixture.retire()).get("complete", false), name + " complete retirement")

func _sustained(name: String, reverse: bool, limits: bool) -> void:
	var fixture: RefCounted = Fixture.new()
	var spec: Dictionary = _description(32.0, 2.0, 820.0)
	spec.joints[0].parameters.limit_enabled = limits
	spec.joints[0].parameters.lower = -0.65
	spec.joints[0].parameters.upper = 0.65
	_check(fixture.setup(self, spec).get("ok", false), name + " actual boom admission")
	var largest_work: float = 0.0
	var largest_anchor: float = 0.0
	var largest_angle: float = 0.0
	var largest_response_error: float = 0.0
	var phase_speeds: Array[float] = []
	var phase_angles: Array[float] = []
	var positive_steps: int = 0
	var negative_steps: int = 0
	for step: int in range(840):
		var sample: Dictionary = fixture.adapter.sample()
		_check(sample.get("ok", false), name + " completed state sample")
		if not sample.get("ok", false):
			break
		var mode: String = "velocity" if step < 240 or (step >= 360 and step < 600) else ("brake" if step < 360 else ("position" if step < 720 else "free"))
		var target: float = 0.8 if step < 240 else (-0.8 if step < 600 else 0.25)
		var request: Dictionary = _request(mode, target, reverse)
		var plan: Dictionary = Actuator.fixed_pivot(sample, request)
		_check(plan.get("ok", false), name + " finite mode " + mode)
		if not plan.get("ok", false):
			break
		var before: Dictionary = fixture.state(202)
		var body_impulse: float = float(plan.law.impulse) * (-1.0 if reverse else 1.0)
		var independent_work: float = absf(body_impulse * float(before.angular)) + 0.5 * body_impulse * body_impulse / 820.0
		largest_work = maxf(largest_work, independent_work)
		_check(absf(body_impulse) <= 500.0 * Fixture.DT + 0.000001, name + " effort bound")
		_check(independent_work <= 120.0 * Fixture.DT + 0.000001, name + " independent immediate work bound")
		_check(float(plan.law.external_angular_impulse) == -body_impulse, name + " motor reaction receipt")
		if mode == "free":
			_check(body_impulse == 0.0 and plan.intents.is_empty(), name + " free mode emits no drive")
		_check(fixture.deliver(sample, plan.intents).get("ok", false), name + " sole owner advancement")
		actual_steps += 1
		var actual: Dictionary = fixture.state(202)
		var angle: float = wrapf(Transform2D(actual.pose).get_rotation(), -PI, PI)
		var anchor_error: float = (Transform2D(actual.pose) * Vector2(spec.joints[0].anchor_b)).distance_to(Vector2(120, 120))
		largest_anchor = maxf(largest_anchor, anchor_error)
		largest_angle = maxf(largest_angle, absf(angle))
		_check(anchor_error < 0.01, name + " actual pin remains closed")
		if limits:
			_check(absf(angle) <= 0.66, name + " actual passive angular limit")
		else:
			var response_error: float = absf(float(actual.angular) - float(before.angular) - body_impulse / 2868.0)
			largest_response_error = maxf(largest_response_error, response_error)
			_check(response_error < 0.0001, name + " measured constrained rate increment")
		if float(actual.angular) > 0.02: positive_steps += 1
		if float(actual.angular) < -0.02: negative_steps += 1
		if step in [239, 359, 599, 719, 839]:
			phase_speeds.append(float(actual.angular) * (-1.0 if reverse else 1.0))
			phase_angles.append(angle * (-1.0 if reverse else 1.0))
	_check(positive_steps > 80 and negative_steps > 80, name + " actual reversible sustained motion")
	if phase_angles.size() == 5:
		_check(absf(wrapf(phase_angles[3] - 0.25, -PI, PI)) < absf(wrapf(phase_angles[2] - 0.25, -PI, PI)),
			name + " position control reduces actual target error")
	if phase_speeds.size() == 5 and not limits:
		_check(absf(phase_speeds[1]) < absf(phase_speeds[0]), name + " actual brake reduces rate")
		_check(phase_speeds[2] < -0.05, name + " reverse target has actual response")
	rows.append({"case": name, "limits": limits, "reverse_endpoints": reverse,
		"executed_steps": fixture.candidate._owner.manual_step_count(), "positive_steps": positive_steps,
		"negative_steps": negative_steps, "phase_relative_speeds": phase_speeds, "phase_relative_angles": phase_angles,
		"maximum_anchor_error": largest_anchor, "maximum_absolute_angle": largest_angle,
		"maximum_work_bound": largest_work, "maximum_unlimited_rate_increment_error": largest_response_error,
		"free_mode_relative_speed_drift": phase_speeds[4] - phase_speeds[3] if phase_speeds.size() == 5 else null,
		"free_mode_scope": "zero actuator impulse; passive solver drift remains measured separately"})
	_check((await fixture.retire()).get("complete", false), name + " ordinary retirement")

func _power_control() -> void:
	var fixture: RefCounted = Fixture.new()
	_check(fixture.setup(self, _description(32.0, 5.0, 80.0)).get("ok", false), "power control assembly")
	var sample: Dictionary = fixture.adapter.sample()
	var request: Dictionary = _request("torque", 100000.0)
	request.torque_limit = 1000.0
	request.power_limit = 0.15
	var plan: Dictionary = Actuator.fixed_pivot(sample, request)
	_check(plan.get("ok", false), "power control finite plan")
	var budget: float = 0.15 * Fixture.DT
	var intrinsic_cap: float = sqrt(2.0 * 80.0 * budget)
	var incorrect_pivot_cap: float = sqrt(2.0 * 5200.0 * budget)
	_check(absf(float(plan.law.impulse) - intrinsic_cap) < 0.0000001, "intrinsic inertia sets immediate power cap")
	_check(0.5 * incorrect_pivot_cap * incorrect_pivot_cap / 80.0 > 60.0 * budget, "pivot-only power oracle violates immediate budget")
	_check(fixture.deliver(sample, plan.intents).get("ok", false), "power limited actual motion")
	actual_steps += 1
	_check(absf(float(fixture.state(202).angular) - intrinsic_cap / 5200.0) < 0.000002, "power limited constrained response")
	rows.append({"case": "intrinsic_power_control", "power_budget": budget, "accepted_impulse": plan.law.impulse,
		"intrinsic_cap": intrinsic_cap, "incorrect_pivot_cap": incorrect_pivot_cap,
		"actual_omega": fixture.state(202).angular})
	_check((await fixture.retire()).get("complete", false), "power control retirement")

func _refusals() -> void:
	for kind: String in ["free_pair", "missing_pin", "motor", "soft", "spring", "third_body", "multiple", "separated"]:
		var fixture: RefCounted = Fixture.new()
		var spec: Dictionary = _description(12.0, 2.0, 80.0)
		match kind:
			"free_pair": spec.bodies[0].static = false
			"missing_pin": spec.joints.clear()
			"motor": spec.joints[0].parameters.motor_enabled = true
			"soft": spec.joints[0].parameters.softness = 0.1
			"spring":
				spec.joints[0].kind = "spring"
				spec.joints[0].parameters = {"rest_length": 12.0, "stiffness": 10.0, "damping": 2.0}
			"third_body":
				spec.bodies.append(Fixture.body(303, Vector2(160, 120), 80.0))
				var extra: Dictionary = Fixture.pin(202, 303, Vector2.ZERO,
					Transform2D(spec.bodies[1].rest_pose).origin - Transform2D(spec.bodies[2].rest_pose).origin)
				extra.id = 502
				spec.joints.append(extra)
			"multiple":
				var extra: Dictionary = spec.joints[0].duplicate(true)
				extra.id = 502
				spec.joints.append(extra)
			"separated":
				spec.bodies[1].pose.origin.x += 0.2
		var setup: Dictionary = fixture.setup(self, spec)
		_check(setup.get("ok", false), kind + " actual negative control assembly")
		if not setup.get("ok", false):
			await fixture.retire()
			continue
		var sample: Dictionary = fixture.adapter.sample()
		var before: Dictionary = fixture.state(202)
		var result: Dictionary = Actuator.fixed_pivot(sample, _request("velocity", 0.8))
		_check(not result.get("ok", true), kind + " explicit refusal")
		_check(fixture.candidate._owner.manual_step_count() == 0 and fixture.state(202) == before,
			kind + " refusal preserves mechanics")
		rows.append({"case": "refusal_" + kind, "reason": result.get("reason", ""), "executed_steps": 0})
		_check((await fixture.retire()).get("complete", false), kind + " ordinary retirement")

func _run() -> void:
	var index: int = 0
	for radius: float in [0.0, 4.0, 12.0, 32.0, 64.0]:
		for mass: float in [1.0, 5.0]:
			for inertia: float in [80.0, 240.0]:
				for angle: float in [0.0, 0.7, -1.1]:
					await _first_response(radius, mass, inertia, angle, index % 2 == 1)
					index += 1
	await _sustained("fixed_boom", false, false)
	await _sustained("reversed_fixed_boom", true, false)
	await _sustained("limited_fixed_boom", false, true)
	await _power_control()
	await _refusals()
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all fixed pivot owners retired")
	print("MECHANICAL_FIXED_PIVOT ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "actual_steps": actual_steps, "measurements": rows,
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scope": "single fixed passive pin only; real constrained response and intrinsic command work bound; no arbitrary multibody or contact energy conservation claim"}))
	quit(0 if failures.is_empty() else 1)
