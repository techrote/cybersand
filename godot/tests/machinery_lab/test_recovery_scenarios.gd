extends SceneTree

# Matched, scripted rigid-body recovery apparatus. Ditch/slope geometry is real
# collision; the two resistance cases are declared force proxies, not soil laws.
const Recovery = preload("res://scripts/machinery_lab/recovery.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
const CASES: Array[String] = ["ditch", "steep_slope", "stuck_proxy", "partial_rollover", "mud_like_resistance_proxy"]
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MACHINERY_RECOVERY_SCENARIOS: " + label)


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "selected Rapier backend required")
	if failures.is_empty():
		var recovered_count: int = 0
		for scenario: String in CASES:
			var control: Dictionary = await _trial(scenario, false)
			var powered: Dictionary = await _trial(scenario, true)
			var comparison: Dictionary = _compare(scenario, control, powered)
			rows.append(comparison)
			recovered_count += 1 if bool(comparison.recovered) else 0
			_check(Vector2(control.start).distance_to(Vector2(powered.start)) < 0.001,
				scenario + ": matched post-settle initial placement")
		# No gate pretends every recovery strategy must succeed. The scenario
		# objectives are recorded before execution and failures stay EXPERIMENTAL.
		_check(recovered_count >= 2, "at least two declared mechanical recovery objectives demonstrated")
	_finish(started)


func _ground(owner: Node2D, position_value: Vector2, size: Vector2, angle: float = 0.0) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = position_value
	body.rotation = angle
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	var material := PhysicsMaterial.new()
	material.friction = 0.65
	material.bounce = 0.0
	body.physics_material_override = material
	owner.add_child(body)
	return body


func _fixture(scenario: String) -> Dictionary:
	var owner := Node2D.new()
	root.add_child(owner)
	var position_value := Vector2(80, 166)
	var angle: float = 0.0
	var aim_point := Vector2(212, 150)
	var drag: float = 0.0
	match scenario:
		"ditch":
			_ground(owner, Vector2(80, 180), Vector2(200, 8))
			_ground(owner, Vector2(260, 158), Vector2(160, 52))
			_ground(owner, Vector2(220, 70), Vector2(8, 150))
			aim_point = Vector2(220, 55)
		"steep_slope":
			_ground(owner, Vector2(140, 170), Vector2(240, 10), -0.65)
			_ground(owner, Vector2(140, 300), Vector2(600, 8))
			_ground(owner, Vector2(-140, 180), Vector2(8, 240))
			_ground(owner, Vector2(188, 70), Vector2(8, 130))
			position_value = Vector2(80, 195)
			angle = -0.65
			aim_point = Vector2(188, 70)
		"partial_rollover":
			_ground(owner, Vector2(150, 190), Vector2(500, 8))
			_ground(owner, Vector2(208, 85), Vector2(8, 205))
			position_value = Vector2(80, 164)
			angle = 2.2
			aim_point = Vector2(208, 70)
		"stuck_proxy", "mud_like_resistance_proxy":
			_ground(owner, Vector2(150, 180), Vector2(500, 8))
			_ground(owner, Vector2(212, 150), Vector2(8, 60))
			drag = 80.0 if scenario == "stuck_proxy" else 240.0
	var body := RigidBody2D.new()
	body.position = position_value
	body.rotation = angle
	body.mass = 8.0
	body.inertia = 8.0 * Vector2(24, 8).length_squared() / 12.0
	body.gravity_scale = 156.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.02
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24, 8)
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	if scenario == "partial_rollover":
		# An actual asymmetric upper cab makes inverted resting orientation
		# mechanically distinct. Its mass remains part of the same eight units.
		var cab := CollisionShape2D.new()
		var cab_shape := RectangleShape2D.new()
		cab_shape.size = Vector2(10, 6)
		cab.shape = cab_shape
		cab.position = Vector2(0, -7)
		body.add_child(cab)
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector2(0, -5.0 / 3.0)
		var base_mass: float = 8.0 * 192.0 / 252.0
		var cab_mass: float = 8.0 * 60.0 / 252.0
		body.inertia = base_mass * (640.0 / 12.0 + pow(5.0 / 3.0, 2.0)) \
			+ cab_mass * (136.0 / 12.0 + pow(16.0 / 3.0, 2.0))
	var material := PhysicsMaterial.new()
	material.friction = 0.65
	material.bounce = 0.0
	body.physics_material_override = material
	owner.add_child(body)
	var equipment = Recovery.new()
	owner.add_child(equipment)
	_check(equipment.configure(body, {"kind": "none", "gravity": 156.0}, owner.get_world_2d().space, 1) == OK,
		scenario + ": same reusable recovery module admitted")
	equipment.set_world_generation(51)
	var bridge = Bridge.new()
	var bodies: Array[RigidBody2D] = [body]
	_check(bridge.initialize(owner.get_world_2d().space, bodies, PackedVector2Array([Vector2(24, 8)])) == OK,
		scenario + ": actual physics admitted")
	bridge.step()
	return {"owner": owner, "body": body, "equipment": equipment, "bridge": bridge,
		"aim_point": aim_point, "drag": drag}


func _trial(scenario: String, powered: bool) -> Dictionary:
	var f: Dictionary = _fixture(scenario)
	var e = f.equipment
	for tick: int in range(90):
		e.advance({}, DT)
		f.bridge.step()
	var start: Vector2 = Recovery._pose(f.body).origin
	var start_angle: float = wrapf(Recovery._pose(f.body).get_rotation(), -PI, PI)
	var attached: bool = e.attach_tether(Vector2(f.aim_point) - e._tether_origin(), true) if powered else false
	if powered:
		_check(attached, scenario + ": powered arm validates a physical support in reach")
	var finite: bool = true
	var maximum_tension: float = 0.0
	var maximum_power: float = 0.0
	var motor_work: float = 0.0
	var contact_steps: int = 0
	var sleeping_steps: int = 0
	var timings: Array[float] = []
	var trace: Array[Dictionary] = []
	for tick: int in range(900):
		var velocity: Vector2 = Recovery._velocity(f.body)
		var resistance: Vector2 = (-velocity * float(f.drag)).limit_length(6000.0)
		if resistance.length_squared() > 0.0:
			PhysicsServer2D.body_apply_central_impulse(f.body.get_rid(), resistance * DT)
		e.advance_in_world({"reel": 1.0 if powered else 0.0}, DT, 51)
		var step_start: int = Time.get_ticks_usec()
		f.bridge.step()
		timings.append(float(Time.get_ticks_usec() - step_start))
		var pose: Transform2D = Recovery._pose(f.body)
		finite = finite and pose.is_finite() and Recovery._velocity(f.body).is_finite() and is_finite(Recovery._omega(f.body))
		var observed: Dictionary = e.refresh_observation()
		var tension: float = float(observed.recovery.step.get("applied_tension", 0.0))
		var power: float = maxf(0.0, float(observed.recovery.step.get("motor_power", 0.0)))
		maximum_tension = maxf(maximum_tension, tension)
		maximum_power = maxf(maximum_power, power)
		motor_work += power * DT
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(f.body.get_rid())
		if state != null:
			contact_steps += 1 if state.get_contact_count() > 0 else 0
			sleeping_steps += 1 if state.sleeping else 0
		if tick % 90 == 0 or tick == 899:
			trace.append({"tick": tick, "position": pose.origin,
				"angle": wrapf(pose.get_rotation(), -PI, PI), "tension": tension,
				"active": bool(observed.tether.active), "reason": observed.tether.reason})
	var end: Vector2 = Recovery._pose(f.body).origin
	var end_angle: float = wrapf(Recovery._pose(f.body).get_rotation(), -PI, PI)
	_check(finite, scenario + ": finite actual states in " + ("powered" if powered else "control") + " arm")
	_check(maximum_tension <= 12000.001 and maximum_power <= 60000.01,
		scenario + ": rated force/power respected throughout")
	var result: Dictionary = {"powered": powered, "start": start, "end": end,
		"start_angle": start_angle, "end_angle": end_angle, "displacement": end - start,
		"settle_ticks": 90, "operation_ticks": 900, "attached_initially": attached,
		"final_attachment": e.refresh_observation().tether, "maximum_tension": maximum_tension,
		"maximum_positive_motor_power": maximum_power, "motor_work": motor_work,
		"resistance_coefficient": f.drag, "resistance_cap": 6000.0,
		"contact_steps": contact_steps, "sleeping_steps": sleeping_steps,
		"body_count": 1, "joint_count": 0, "physics_step_us": _timings(timings), "trace": trace, "finite": finite}
	f.bridge.shutdown()
	e.shutdown()
	f.owner.queue_free()
	await process_frame
	return result


func _compare(scenario: String, control: Dictionary, powered: Dictionary) -> Dictionary:
	var displacement: Vector2 = powered.displacement
	var control_displacement: Vector2 = control.displacement
	var recovered: bool = false
	var objective: String = ""
	match scenario:
		"ditch":
			objective = "Move right at least 50 cells and rise at least 25 cells; exceed the unpowered horizontal progress by 25 cells."
			recovered = displacement.x >= 50.0 and displacement.y <= -25.0 and displacement.x > control_displacement.x + 25.0
		"steep_slope":
			objective = "Move uphill at least 50 cells and rise at least 25 cells; exceed unpowered horizontal progress by 25 cells."
			recovered = displacement.x >= 50.0 and displacement.y <= -25.0 and displacement.x > control_displacement.x + 25.0
		"partial_rollover":
			objective = "Finish within 0.7 radian of upright and improve absolute roll by at least 0.35 radian over the unpowered control."
			recovered = absf(float(powered.end_angle)) <= 0.7 and absf(float(powered.end_angle)) < absf(float(control.end_angle)) - 0.35
		"stuck_proxy", "mud_like_resistance_proxy":
			objective = "Move right at least 25 cells against the declared resistance and exceed unpowered horizontal progress by 20 cells."
			recovered = displacement.x >= 25.0 and displacement.x > control_displacement.x + 20.0
	return {"scenario": scenario, "objective": objective, "recovered": recovered,
		"disposition": "DEMONSTRATED" if recovered else "EXPERIMENTAL_UNSUCCESSFUL",
		"control": control, "powered": powered,
		"scope": "actual coherent-body and static-collider mechanics; no native soil, calibrated mud, or physical owner acceptance"}


func _timings(values: Array[float]) -> Dictionary:
	values.sort()
	return {"count": values.size(), "p50": values[int(ceil(0.50 * values.size())) - 1],
		"p95": values[int(ceil(0.95 * values.size())) - 1],
		"p99": values[int(ceil(0.99 * values.size())) - 1], "max": values.back()}


func _json_value(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[str(key)] = _json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(_json_value(item))
		return result
	return value


func _finish(started: int) -> void:
	var encoded: String = JSON.stringify(_json_value({"suite": "machinery-recovery-scenarios-v1",
		"checks": checks, "failures": failures, "rows": rows,
		"wall_ms": float(Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string,
		"physics_engine": ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"physical_owner_acceptance": false}))
	print("MACHINERY_RECOVERY_SCENARIOS_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null:
				output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)
