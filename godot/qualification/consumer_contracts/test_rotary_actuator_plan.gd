extends SceneTree

const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const Actuator = preload("res://qualification/consumer_contracts/rotary_actuator_plan.gd")
const DT: float = 1.0 / 60.0
const EPS: float = 0.00002
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var candidates: Array[RefCounted] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("ROTARY_ACTUATOR_PLAN: " + label)


func _body(id: int, x: float, inertia: float, omega: float, fixed: bool) -> Dictionary:
	return {"id": id, "rest_pose": Transform2D(0.0, Vector2(x, 40)), "pose": Transform2D(0.0, Vector2(x, 40)),
		"velocity": Vector2.ZERO, "omega": omega, "sleeping": false, "can_sleep": false, "static": fixed,
		"mass": 2.0, "inertia": inertia, "com": Vector2(0.25, -0.5), "gravity": 0.0,
		"linear_damp": 0.0, "angular_damp": 0.0, "friction": 0.2, "bounce": 0.0,
		"layer": 0, "mask": 0, "ccd": 0,
		"shapes": [{"kind": "rectangle", "data": Vector2(4, 6), "pose": Transform2D.IDENTITY, "disabled": false}]}


func _fixture(omega_a: float = 0.0, omega_b: float = 0.0, fixed_a: bool = false, jointed: bool = false) -> RefCounted:
	var candidate: RefCounted = Candidate.new()
	candidates.append(candidate)
	var joints: Array = []
	if jointed:
		joints.append({"id": 501, "kind": "pin", "a": 101, "b": 202,
			"anchor_a": Vector2(15, 0), "anchor_b": Vector2(-15, 0), "collisions_disabled": true,
			"parameters": {"softness": 0.0, "lower": -1.0, "upper": 1.0, "motor_velocity": 0.0,
				"limit_enabled": false, "motor_enabled": false}})
	var spec: Dictionary = {"schema": 1, "source_generation": 0, "source_step": 0, "fixed_delta": DT,
		"bodies": [_body(101, 30, 10.0, omega_a, fixed_a), _body(202, 60, 20.0, omega_b, false)], "joints": joints}
	_check(candidate.stage(self, spec).ok and candidate.activate().ok, "actual reciprocal assembly admitted")
	return candidate


func _movement(candidate: RefCounted) -> Dictionary:
	var state: Dictionary = {}
	for id: int in [101, 202]:
		var rid: RID = candidate._bodies[id].get_rid()
		state[id] = {"angular": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)}
	return state


func _request(mode: String, target: float) -> Dictionary:
	return {"a": 101, "b": 202, "mode": mode, "target": target, "kp": 4.0, "kd": 20.0,
		"speed_limit": 3.0, "torque_limit": 6.0, "power_limit": 2.0}


func _plan(candidate: RefCounted, request: Dictionary) -> Dictionary:
	var captured: Dictionary = candidate.capture()
	_check(captured.get("ok", false), "host authenticates completed physical configuration")
	if not captured.get("ok", false):
		return {"ok": false}
	var observation: Dictionary = candidate.observe()
	var frontier: Dictionary = {"generation": candidate.generation(), "step": observation.step,
		"revision": candidate.generation(), "current_revision": candidate.generation()}
	return Actuator.build(observation, candidate._owner.command_status(), frontier, captured.state, request)


func _deliver(candidate: RefCounted, request: Dictionary, fixed_a: bool = false) -> Dictionary:
	var initial: Dictionary = _movement(candidate)
	var plan: Dictionary = _plan(candidate, request)
	_check(plan.get("ok", false), "bounded value actuator plan admitted")
	if not plan.get("ok", false):
		return {}
	_check(_movement(candidate) == initial, "planning delivers no physical impulse")
	var j: float = float(plan.law.impulse)
	var inv: float = (0.0 if fixed_a else 0.1) + 0.05
	var speed: float = float(initial[202].angular) - float(initial[101].angular)
	var bound: float = absf(j * speed) + 0.5 * inv * j * j
	_check(absf(j) <= float(request.torque_limit) * DT + 0.000000001,
		"actual planned angular impulse remains within effort rating")
	_check(bound <= float(request.power_limit) * DT + 0.000000001,
		"independent instantaneous unconstrained work bound holds")
	_check(bool(plan.law.fixed_external_reaction) == fixed_a, "fixed endpoint reaction scope is explicit")
	if plan.dispatch_required:
		_check(candidate.submit_commands(plan.envelope).accepted, "existing owner admits reciprocal impulse batch")
		_check(not candidate.submit_commands(plan.envelope).accepted, "same sequence cannot queue twice")
		_check(_movement(candidate) == initial, "queued actuator request still has no physical effect")
	else:
		_check(j == 0.0 and not plan.has("envelope"), "zero effort/free mode submits no wake-inducing commands")
	_check(candidate.advance().accepted, "one inherited owner solver step completes")
	var actual: Dictionary = _movement(candidate)
	var expected_a: float = float(initial[101].angular) - (0.0 if fixed_a else j / 10.0)
	var expected_b: float = float(initial[202].angular) + j / 20.0
	_check(absf(float(actual[101].angular) - expected_a) < EPS
		and absf(float(actual[202].angular) - expected_b) < EPS,
		"both actual angular velocities match reciprocal inertia prediction")
	_check(Vector2(actual[101].linear).length() < EPS and Vector2(actual[202].linear).length() < EPS,
		"pure rotary law introduces no linear impulse")
	if not fixed_a:
		var before_momentum: float = 10.0 * float(initial[101].angular) + 20.0 * float(initial[202].angular)
		var after_momentum: float = 10.0 * float(actual[101].angular) + 20.0 * float(actual[202].angular)
		_check(absf(after_momentum - before_momentum) < 0.0001, "free pair actual angular momentum remains reciprocal")
	var before_energy: float = 5.0 * pow(float(initial[101].angular), 2.0) + 10.0 * pow(float(initial[202].angular), 2.0)
	var after_energy: float = 5.0 * pow(float(actual[101].angular), 2.0) + 10.0 * pow(float(actual[202].angular), 2.0)
	_check(absf(after_energy - before_energy) <= bound + 0.0001,
		"actual free-body kinetic change lies within isolated impulse work bound")
	return {"law": plan.law, "omega_a": actual[101].angular, "omega_b": actual[202].angular,
		"actual_energy_change": after_energy - before_energy, "independent_work_bound": bound,
		"actual_completed_step": candidate.observe().step}


func _single_cases() -> void:
	for mode: String in ["torque", "velocity", "position", "brake", "free"]:
		for fixed: bool in [false, true]:
			var fixture: RefCounted = _fixture(0.0 if fixed else -0.4, 0.8, fixed)
			var request: Dictionary = _request(mode, 2.0)
			var result: Dictionary = _deliver(fixture, request, fixed)
			result["case"] = mode + ("/fixed" if fixed else "/free_pair")
			rows.append(result)
			var before: Dictionary = _movement(fixture)
			_check(fixture.advance().accepted and _movement(fixture) == before,
				"empty subsequent step never replays the actuator impulse")
			fixture.retire()
	for zero: String in ["torque_limit", "power_limit"]:
		var fixture: RefCounted = _fixture()
		var request: Dictionary = _request("velocity", 2.0)
		request[zero] = 0.0
		var result: Dictionary = _deliver(fixture, request)
		_check(result.law.impulse == 0.0 and result.omega_a == 0.0 and result.omega_b == 0.0,
			"zero rated budget cannot produce motion from rest")
		result["case"] = zero
		rows.append(result)
		fixture.retire()


func _regulated_pair() -> void:
	var fixture: RefCounted = _fixture()
	var request: Dictionary = _request("velocity", 1.0)
	request.torque_limit = 20.0
	request.power_limit = 5.0
	var phases: Array[Dictionary] = []
	for phase: String in ["forward", "reverse", "brake", "position"]:
		request.mode = phase if phase in ["brake", "position"] else "velocity"
		request.target = 0.5 if phase == "position" else (-1.0 if phase == "reverse" else 1.0)
		var last: Dictionary = {}
		for index: int in (480 if phase == "position" else 240):
			last = _deliver(fixture, request)
		var relative: float = float(last.omega_b) - float(last.omega_a)
		var observed: Dictionary = fixture.observe()
		var angle: float = wrapf(float(observed.states[Owner.OBSERVATION_STRIDE + 2]) - float(observed.states[2]), -PI, PI)
		if phase == "forward":
			_check(relative > 0.95 and relative < 1.0001, "actual relative speed approaches forward target")
		elif phase == "reverse":
			_check(relative < -0.95 and relative > -1.0001, "actual reciprocal drive reverses motion")
		elif phase == "brake":
			_check(absf(relative) < 0.001, "actual reciprocal brake dissipates relative motion")
		else:
			_check(absf(wrapf(angle - float(request.target), -PI, PI)) < 0.002 and absf(relative) < 0.005,
				"actual bounded position controller settles at requested relative angle")
		phases.append({"phase": phase, "relative_speed": relative, "relative_angle": angle, "steps": fixture.observe().step})
	rows.append({"case": "regulated_free_pair", "phases": phases, "actual_solver_steps": fixture.observe().step,
		"scope": "isolated collision-free reciprocal control; no constrained actuator or complete energy-system claim"})
	fixture.retire()


func _refusals() -> void:
	var fixture: RefCounted = _fixture()
	var initial: Dictionary = _movement(fixture)
	for treatment: String in ["same", "unknown", "nan", "negative_rating", "mode"]:
		var request: Dictionary = _request("velocity", 1.0)
		match treatment:
			"same": request.b = request.a
			"unknown": request.b = 999
			"nan": request.target = NAN
			"negative_rating": request.power_limit = -1.0
			"mode": request.mode = "teleport"
		_check(not _plan(fixture, request).ok, "malformed/unsupported actuator request refuses: " + treatment)
		_check(_movement(fixture) == initial and fixture.observe().step == 0,
			"refused actuator plan cannot consume mechanical authority")
	fixture.retire()
	var articulated: RefCounted = _fixture(0.0, 0.0, false, true)
	var before: Dictionary = _movement(articulated)
	_check(articulated.resources().joint_rids == 1
		and PhysicsServer2D.joint_get_type(articulated._joints[501]) == PhysicsServer2D.JOINT_TYPE_PIN,
		"scope control constructs an actual selected-backend constraint")
	var refused: Dictionary = _plan(articulated, _request("velocity", 1.0))
	_check(not refused.ok and refused.reason == "constrained_rotary_scope",
		"free-pair actuator model explicitly refuses a real constrained assembly")
	_check(_movement(articulated) == before and articulated.observe().step == 0,
		"constrained-scope refusal leaves actual articulated assembly unchanged")
	articulated.retire()


func _target_limit_boundary() -> void:
	# Independent review identified that effort/work bounds do not imply a hard
	# velocity clamp. Retain a measured high-gain counterexample to that claim.
	var fixture: RefCounted = _fixture()
	var request: Dictionary = _request("velocity", 1.0)
	request.speed_limit = 1.0
	request.kd = 100000.0
	request.torque_limit = 100000.0
	request.power_limit = 1000000.0
	var plan: Dictionary = _plan(fixture, request)
	_check(plan.ok and plan.dispatch_required, "high-gain bounded plan is admitted within its explicit ratings")
	var expected_impulse: float = sqrt(2.0 * float(request.power_limit) * DT / 0.15)
	_check(absf(float(plan.law.impulse) - expected_impulse) < 0.000001,
		"independent zero-speed work bound fixes the high-gain impulse")
	_check(fixture.submit_commands(plan.envelope).accepted and fixture.advance().accepted,
		"actual high-gain reciprocal impulse executes under owner")
	var actual: Dictionary = _movement(fixture)
	var relative: float = float(actual[202].angular) - float(actual[101].angular)
	# Rapier 0.35.1 caps full-step angular travel at PI/4 for ordinary bodies.
	# The direct-server differential confirms correct immediate J/I delivery,
	# followed by this solver cap. The original unclamped-oracle failure remains
	# evidence; no backend setting, dependency or numerical tolerance is changed.
	var angular_cap: float = PI / (4.0 * DT)
	var expected_a: float = -minf(expected_impulse / 10.0, angular_cap)
	var expected_b: float = minf(expected_impulse / 20.0, angular_cap)
	_check(absf(float(actual[101].angular) - expected_a) < EPS
		and absf(float(actual[202].angular) - expected_b) < EPS,
		"actual extreme response matches independently documented selected angular cap")
	var residual_momentum: float = 10.0 * float(actual[101].angular) + 20.0 * float(actual[202].angular)
	_check(absf(residual_momentum) > 0.1,
		"selected solver cap prevents a free-pair final momentum-conservation claim at this extreme")
	_check(relative > float(request.speed_limit) * 10.0,
		"measured target-speed overshoot disproves a hard post-step speed bound")
	rows.append({"case": "target_speed_is_not_hard_velocity_bound", "request": request,
		"law": plan.law, "expected_unclamped_relative_speed": expected_impulse * 0.15,
		"expected_selected_cap_relative_speed": expected_b - expected_a,
		"selected_angular_cap": angular_cap, "actual_relative_speed": relative,
		"actual_final_angular_momentum": residual_momentum,
		"classification": "TARGET_SPEED_OVERSHOOT_AND_SELECTED_ANGULAR_CAP_OBSERVED"})
	fixture.retire()


func _run() -> void:
	_single_cases()
	_regulated_pair()
	_refusals()
	_target_limit_boundary()
	await process_frame
	await process_frame
	for candidate: RefCounted in candidates:
		_check(candidate.retire().complete and candidate.resources().retirement_complete,
			"all experimental actuator assembly resources retire")
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all experimental actuator leases retire")
	print("RAPIER_ROTARY_ACTUATOR_PLAN ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "rows": rows, "actual_native_operations": 0, "consumer_admission": "HOLD",
		"engine": Engine.get_version_info(), "planner_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/rotary_actuator_plan.gd"),
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/test_rotary_actuator_plan.gd")}))
	quit(0 if failures.is_empty() else 1)
