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
		push_error("MECHANICAL_FINITE_ACTUATORS: " + label)

func _request(mode: String = "velocity", target: float = 2.0) -> Dictionary:
	return {"a": 101, "b": 202, "mode": mode, "target": target,
		"kp": 4.0, "kd": 20.0, "speed_limit": 3.0, "torque_limit": 6.0, "power_limit": 2.0}

func _rotary_case(name: String, fixed_a: bool, pin: bool, limits: bool) -> void:
	var fixture: RefCounted = Fixture.new()
	var a: Dictionary = Fixture.body(101, Vector2(100, 100), 10.0, fixed_a)
	var b: Dictionary = Fixture.body(202, Vector2(100 if pin else 140, 100), 20.0)
	var joints: Array = []
	if pin:
		var joint: Dictionary = Fixture.pin(101, 202, a.com, b.com)
		joint.parameters.limit_enabled = limits
		joints.append(joint)
	_check(fixture.setup(self, Fixture.description([a, b], joints)).ok, name + " admitted")
	var largest_angle: float = 0.0
	var largest_work: float = 0.0
	var largest_momentum_error: float = 0.0
	var largest_anchor_error: float = 0.0
	var moving_steps: int = 0
	for step: int in range(300):
		var sample: Dictionary = fixture.adapter.sample()
		_check(sample.get("ok", false), name + " captured frontier")
		if not sample.get("ok", false):
			break
		var request: Dictionary = _request("velocity", 2.0 if step < 200 else -2.0)
		var plan: Dictionary = Actuator.rotary(sample, request)
		_check(plan.get("ok", false), name + " bounded actuation plan")
		if not plan.get("ok", false):
			break
		_check(plan.constraint_scope == ("passive_com_pin" if pin else "free_pair"), name + " constraint classification")
		var before_a: Dictionary = fixture.state(101)
		var before_b: Dictionary = fixture.state(202)
		var j: float = plan.law.impulse
		var inverse: float = (0.0 if fixed_a else 0.1) + 0.05
		var bound: float = absf(j * (float(before_b.angular) - float(before_a.angular))) + 0.5 * inverse * j * j
		_check(absf(j) <= 6.0 * Fixture.DT + 0.00000001, name + " finite effort")
		_check(bound <= 2.0 * Fixture.DT + 0.00000001, name + " independent absolute work bound")
		largest_work = maxf(largest_work, bound)
		_check(fixture.deliver(sample, plan.intents).ok, name + " actual owner advance")
		actual_steps += 1
		var after_a: Dictionary = fixture.state(101)
		var after_b: Dictionary = fixture.state(202)
		if not limits:
			_check(absf(float(after_a.angular) - (float(before_a.angular) - (0.0 if fixed_a else j / 10.0))) < 0.00003,
				name + " measured first endpoint torque response")
			_check(absf(float(after_b.angular) - (float(before_b.angular) + j / 20.0)) < 0.00003,
				name + " measured second endpoint torque response")
		if absf(after_b.angular) > 0.001:
			moving_steps += 1
		var angle: float = wrapf(Transform2D(after_b.pose).get_rotation() - Transform2D(after_a.pose).get_rotation(), -PI, PI)
		largest_angle = maxf(largest_angle, absf(angle))
		if limits:
			_check(absf(angle) <= 0.55, name + " actual passive angular limit")
		if not fixed_a:
			var momentum: float = 10.0 * float(after_a.angular) + 20.0 * float(after_b.angular)
			largest_momentum_error = maxf(largest_momentum_error, absf(momentum))
			_check(absf(momentum) < 0.0001, name + " measured reciprocal low-rate angular momentum")
		else:
			_check(float(after_a.angular) == 0.0 and plan.law.external_angular_impulse == -j, name + " explicit fixed reaction")
		if pin:
			var error: float = (Transform2D(after_a.pose) * Vector2(a.com)).distance_to(Transform2D(after_b.pose) * Vector2(b.com))
			largest_anchor_error = maxf(largest_anchor_error, error)
			_check(error < 0.05, name + " actual shared COM anchor")
	_check(moving_steps > 100, name + " actuator has measured sustained motion")
	rows.append({"case": name, "executed_steps": fixture.candidate._owner.manual_step_count(),
		"moving_steps": moving_steps, "maximum_angle": largest_angle, "maximum_command_work_bound": largest_work,
		"maximum_angular_momentum_error": largest_momentum_error, "maximum_anchor_error": largest_anchor_error,
		"fixed_reaction": fixed_a, "passive_pin": pin, "limits": limits})
	_check((await fixture.retire()).get("complete", false), name + " complete retirement")

func _constraint_refusals() -> void:
	for kind: String in ["off_com", "motor", "soft", "spring"]:
		var fixture: RefCounted = Fixture.new()
		var a: Dictionary = Fixture.body(101, Vector2(80, 80), 10.0)
		var b: Dictionary = Fixture.body(202, Vector2(80, 80), 20.0)
		var joint: Dictionary = Fixture.pin(101, 202, a.com, b.com)
		if kind == "off_com":
			joint.anchor_a += Vector2(2, 0)
			joint.anchor_b += Vector2(2, 0)
		elif kind == "motor":
			joint.parameters.motor_enabled = true
			joint.parameters.motor_velocity = 1.0
		elif kind == "soft":
			joint.parameters.softness = 0.1
		elif kind == "spring":
			b.pose.origin.x += 20.0
			b.rest_pose = b.pose
			joint.kind = "spring"
			joint.parameters = {"rest_length": 20.0, "stiffness": 10.0, "damping": 2.0}
		_check(fixture.setup(self, Fixture.description([a, b], [joint])).ok, kind + " real constraint staged")
		var sample: Dictionary = fixture.adapter.sample()
		var before_a: Dictionary = fixture.state(101)
		var before_b: Dictionary = fixture.state(202)
		var refused: Dictionary = Actuator.rotary(sample, _request())
		_check(not refused.get("ok", true), kind + " unsupported coupled actuator refused")
		_check(fixture.candidate._owner.manual_step_count() == 0 and fixture.state(101) == before_a and fixture.state(202) == before_b,
			kind + " refusal changes no mechanics")
		rows.append({"case": "refusal_" + kind, "reason": refused.get("reason", ""), "executed_steps": 0})
		_check((await fixture.retire()).get("complete", false), kind + " resources retire")

func _tether() -> void:
	var fixture: RefCounted = Fixture.new()
	var a: Dictionary = Fixture.body(101, Vector2(100, 100), 20.0, true, Vector2.ZERO)
	var b: Dictionary = Fixture.body(202, Vector2(130, 100), 40.0, false, Vector2.ZERO)
	_check(fixture.setup(self, Fixture.description([a, b])).ok, "finite anchor assembly")
	var request: Dictionary = {"a": 101, "b": 202, "point_a": Vector2.ZERO, "point_b": Vector2.ZERO,
		"rest_length": 15.0, "stiffness": 4.0, "damping": 8.0, "force_limit": 30.0, "power_limit": 50.0, "tension_only": true}
	var maximum_work: float = 0.0
	var final_length: float = 30.0
	for _step: int in range(600):
		var sample: Dictionary = fixture.adapter.sample()
		var plan: Dictionary = Actuator.axial(sample, request)
		_check(plan.get("ok", false), "finite axial plan")
		if not plan.get("ok", false):
			break
		maximum_work = maxf(maximum_work, float(plan.law.absolute_instantaneous_work_bound))
		_check(absf(float(plan.law.impulse)) <= 30.0 * Fixture.DT + 0.00000001, "finite anchor force")
		_check(float(plan.law.absolute_instantaneous_work_bound) <= 50.0 * Fixture.DT + 0.00000001, "finite anchor work")
		_check(fixture.deliver(sample, plan.intents).ok, "actual anchor continuation")
		actual_steps += 1
		final_length = Transform2D(fixture.state(101).pose).origin.distance_to(Transform2D(fixture.state(202).pose).origin)
	_check(final_length < 20.0 and final_length > 10.0, "finite anchor produces bounded physical contraction")
	rows.append({"case": "finite_tether", "executed_steps": fixture.candidate._owner.manual_step_count(),
		"initial_length": 30.0, "final_length": final_length, "maximum_work_bound": maximum_work})
	_check((await fixture.retire()).get("complete", false), "finite anchor retirement")

func _run() -> void:
	await _rotary_case("free_pair", false, false, false)
	await _rotary_case("fixed_reaction", true, false, false)
	await _rotary_case("passive_com_pin", false, true, false)
	await _rotary_case("passive_limited_com_pin", true, true, true)
	await _constraint_refusals()
	await _tether()
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all actuator owners retire")
	print("MECHANICAL_FINITE_ACTUATORS ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "actual_steps": actual_steps, "measurements": rows,
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scope": "actual low-rate finite free/pin/tether mechanics; unsupported constraints remain explicit"}))
	quit(0 if failures.is_empty() else 1)
