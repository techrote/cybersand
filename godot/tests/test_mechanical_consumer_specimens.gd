extends SceneTree

const Specimen = preload("res://scripts/mechanical_consumer_specimen.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _maximum_difference(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	if a.size() != b.size():
		return INF
	var difference: float = 0.0
	for index: int in range(a.size()):
		difference = maxf(difference, absf(a[index] - b[index]))
	return difference

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_CONSUMER_SPECIMENS: " + label)
	return value

func _retire(value: RefCounted) -> void:
	var receipt: Dictionary = value.retire()
	for _frame: int in range(4):
		if receipt.get("complete", false):
			break
		await process_frame
		receipt = value.retire()
	_check(receipt.get("complete", false), "natural complete specimen retirement")

func _water(workers: int, wet: bool) -> void:
	var value: RefCounted = Specimen.new()
	var setup: Dictionary = value.initialize(self, "water", workers, wet)
	if not _check(setup.get("ok", false), "native vessel constructs " + str(setup)):
		await _retire(value)
		return
	var initial: Dictionary = value.native.water_experiment_observation(Vector2i.ZERO, Specimen.EXTENT)
	var initial_quantity: int = int(initial.water_integer)
	var positive_wetness: int = 0
	var native_responses: int = 0
	var nonzero_thrust: int = 0
	var max_force_error: float = 0.0
	var max_torque_error: float = 0.0
	var start: Dictionary = value.snapshot()
	for step: int in range(120):
		var before: Dictionary = value.adapter.sample()
		if not _check(before.get("ok", false), "native completed sample"):
			break
		var motion: Dictionary = before.bodies[101]
		var result: Dictionary = value.turn({"drive": 0.2, "steer": 0.0})
		if not _check(result.get("ok", false), "actual native vessel turn " + str(result.get("reason", ""))):
			break
		_check(result.mechanical_steps == step + 1 and result.native_tick == step + 1 \
			and result.native_tick_before == step and result.segment_count == 1,
			"distinct native/mechanical counters advance exactly once")
		var plan: Dictionary = result.plan
		positive_wetness += int(plan.wetness > 0.0)
		nonzero_thrust += int(Vector2(plan.control_force).length() > 0.0)
		native_responses += result.native_applied
		_check((plan.wetness > 0.0) == (plan.wetness_material == 3), "thrust wetness is actual native Water")
		if plan.wetness == 0.0:
			_check(Vector2(plan.control_force) == Vector2.ZERO, "dry propulsor cannot create thrust")
		var action: Dictionary = result.native_action.bodies[0]
		if not action.has("refusal") and Vector2(action.correction) == Vector2.ZERO:
			var after: Dictionary = value.adapter.sample()
			if _check(after.get("ok", false), "native response completion publishes current properties"):
				var expected: Vector2 = Vector2(motion.velocity) + Vector2(action.impulse) / float(motion.mass) \
					+ Vector2(plan.control_force) * Specimen.DT / float(motion.mass)
				var expected_omega: float = float(motion.omega) + float(action.torque) / float(motion.inertia) \
					+ float(plan.control_torque) * Specimen.DT / float(motion.inertia)
				var linear_error: float = expected.distance_to(after.bodies[101].velocity)
				var angular_error: float = absf(expected_omega - float(after.bodies[101].omega))
				max_force_error = maxf(max_force_error, linear_error)
				max_torque_error = maxf(max_torque_error, angular_error)
				_check(linear_error < 0.0002 and angular_error < 0.00003, "actual native impulse plus original point thrust")
		var water: Dictionary = value.native.water_experiment_observation(Vector2i.ZERO, Specimen.EXTENT)
		_check(int(water.water_integer) == initial_quantity, "exact Water quantity continues across displacement and native evolution")
	_check(positive_wetness > 0 and nonzero_thrust > 0 and native_responses > 0 if wet else positive_wetness == 0 and nonzero_thrust == 0,
		"wet positive and dry negative controls")
	_check(not value.capture_state().get("ok", false), "native material capture is not invented by mechanical reconstruction")
	rows.append({"family": "native_vessel", "workers": workers, "wet": wet,
		"mechanical_steps": value.snapshot().step, "native_ticks": value.native.get_tick_index(),
		"quantity": initial_quantity, "wet_turns": positive_wetness, "thrust_turns": nonzero_thrust,
		"native_responses": native_responses, "linear_error_max": max_force_error,
		"angular_error_max": max_torque_error, "start": Array(start.states), "finish": Array(value.snapshot().states)})
	await _retire(value)

func _mechanical(family: String) -> void:
	var value: RefCounted = Specimen.new()
	if not _check(value.initialize(self, family).get("ok", false), family + " public host creates"):
		await _retire(value)
		return
	var original: Dictionary = value.snapshot()
	for step: int in range(180):
		var result: Dictionary = value.turn({"drive": 0.35 if step < 120 else -0.2, "steer": 0.02})
		if not _check(result.get("ok", false), family + " common consumer turn: " + str(result.get("reason", ""))):
			break
		_check(result.native_tick == -1 and result.mechanical_steps == step + 1, family + " one sole owner advancement")
	var captured: Dictionary = value.capture_state()
	var reconstruction_error: float = INF
	if _check(captured.get("ok", false), family + " supported semantic capture"):
		var before: Dictionary = value.snapshot()
		var retained: Dictionary = captured.state.duplicate(true)
		var old_adapter: RefCounted = value.adapter
		var old_sample: Dictionary = old_adapter.sample()
		var result: Dictionary = value.reconstruct(retained)
		if _check(result.get("ok", false), family + " supported reconstruction: " + str(result)):
			reconstruction_error = _maximum_difference(value.snapshot().states, before.states)
			_check(value.snapshot().generation != before.generation and reconstruction_error < 0.00003,
				family + " new generation retains mechanical public state")
			_check(not old_adapter.prepare(old_sample.ticket, []).get("ok", false), family + " old consumer ticket cannot cross replacement")
			if family == "flight":
				_check(value.controller.continuation_state() == retained.controller, "original flight actuator state reconstructs without held input")
			_check(value.turn({"drive": 0.25}).get("ok", false), family + " actual continued evolution")
	rows.append({"family": family, "original_generation": original.generation,
		"final_generation": value.snapshot().generation, "elapsed": value.elapsed,
		"reconstruction_max_field_error": reconstruction_error,
		"final_state": Array(value.snapshot().states)})
	await _retire(value)

func _run() -> void:
	for workers: int in [1, 2, 4, 6]:
		await _water(workers, true)
	await _water(1, false)
	for family: String in ["traction", "flight", "rotary"]:
		await _mechanical(family)
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all specimen owners release leases")
	print("MECHANICAL_CONSUMER_SPECIMENS ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(), "scope": "shared public specimen hosts including real native Water; complete vehicle applications remain unmigrated"}))
	quit(0 if failures.is_empty() else 1)
