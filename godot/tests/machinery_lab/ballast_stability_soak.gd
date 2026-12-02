extends SceneTree
const Tools = preload("res://scripts/machinery_lab/crane_tools.gd")
const Fixture = preload("res://scripts/machinery_lab/crane_fixture.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "Selected Rapier backend required")
	if failures.is_empty():
		var counterbalanced: Dictionary = await _stability(-1.0)
		var destabilized: Dictionary = await _stability(1.0)
		if not counterbalanced.is_empty() and not destabilized.is_empty():
			_check(float(counterbalanced.peak_tilt) < 0.15, "Inward counterweight holds loaded platform close to level")
			_check(float(destabilized.peak_tilt) > 0.35, "Matched outward trim actually tips the loaded platform")
			_check(float(counterbalanced.peak_tilt) < float(destabilized.peak_tilt) * 0.45, "Physical trim materially improves actual stability")
		var cold_loaded: Dictionary = await _stability(-1.0, false)
		if not cold_loaded.is_empty():
			_check(not bool(cold_loaded.peak_tilt_acceptance), "Cold-loaded inward trim retains its failed unchanged 0.15-radian peak criterion")
			_check(float(cold_loaded.mean_late_tilt) < 0.02, "Cold-loaded counterweight recovers after its rejected initial transient")
		await _impulse_balance()
		await _soak("telescope")
		await _soak("turret_elevation")
	_finish(started)

func _assembly_com(fixture: RefCounted) -> Vector2:
	var mass_value: float = 0.0
	var weighted := Vector2.ZERO
	for body: RigidBody2D in fixture._bodies:
		mass_value += body.mass
		weighted += (Tools.pose(body) * Tools.local_com(body)) * body.mass
	return weighted / mass_value

func _stability(direction: float, prepared: bool = true) -> Dictionary:
	var fixture = Fixture.new()
	var label: String = "counterweight inward" if direction < 0.0 else "counterweight outward"
	if not prepared: label += " cold-loaded negative reference"
	var admitted: Error = fixture.setup(root, "ballast", {"fixed_base": false, "gravity": 156.0,
		"pedestal_width": 24.0, "outboard_load": true, "payload_mass": 0.0 if prepared else 4.0, "floor": true})
	_check(admitted == OK, label + ": identical loaded physical fixture admitted")
	if admitted != OK:
		fixture.shutdown()
		await process_frame
		return {}
	var initial_com: Vector2 = _assembly_com(fixture)
	var initial_weight: Vector2 = Tools.pose(fixture.machine.bodies()[0]).origin
	# Actual support and counterweight are prepared before the common load.
	# The retained cold-loaded trial measured a 0.214-radian recovery transient
	# and failed the unchanged 0.15 peak bound despite recovering to level.
	var preload_tilt: float = 0.0
	if prepared:
		for tick: int in range(300):
			fixture.step({"trim": direction if tick < 120 else 0.0})
			if tick % 120 == 119: await process_frame
		preload_tilt = absf(Tools.pose(fixture.chassis).get_rotation())
		_check(preload_tilt < 0.02, label + ": platform settles before load admission")
		var socket: Vector2 = fixture.boom.socket_point()
		fixture.payload = fixture._body(socket + Vector2(0.0, 3.0), Vector2(6.0, 6.0), 4.0, 156.0, Vector2.ZERO, Color("#d3a666"))
		fixture._bodies.append(fixture.payload)
		fixture._sizes.append(Vector2(6.0, 6.0))
		# Explicit bare-apparatus topology boundary; no native World participates.
		fixture.bridge.shutdown()
		fixture.bridge = Bridge.new()
		var topology: Error = fixture.bridge.initialize(fixture.scene.get_world_2d().space, fixture._bodies, fixture._sizes)
		_check(topology == OK, label + ": physical load enters the existing space owner")
		if topology != OK:
			fixture.shutdown()
			await process_frame
			return {}
		fixture.bridge.step()
		_check(fixture.boom.attach_tool(fixture.payload, {"id": "stability-load", "socket": Vector2(0.0, -3.0)}, 1), label + ": actual independent load is attached")
	var finite: bool = true
	var peak_tilt: float = 0.0
	var sum_tilt: float = 0.0
	var support_ticks: int = 0
	var max_hook: float = 0.0
	var maximum_guide: float = 0.0
	var phase_com := Vector2.ZERO
	for tick: int in range(720):
		var observed: Dictionary = fixture.step({"trim": direction if not prepared and tick < 120 else 0.0})
		for body: RigidBody2D in fixture._bodies:
			finite = finite and Tools.pose(body).is_finite() and Tools.velocity(body).is_finite() and is_finite(Tools.omega(body))
		var tilt: float = absf(wrapf(Tools.pose(fixture.chassis).get_rotation(), -PI, PI))
		peak_tilt = maxf(peak_tilt, tilt)
		if tick >= 600: sum_tilt += tilt
		max_hook = maxf(max_hook, float(observed.outboard_boom.get("attachment_anchor_error", 1000.0)))
		maximum_guide = maxf(maximum_guide, float(observed.rail_lateral_error))
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(fixture.chassis.get_rid())
		var touches: bool = false
		if direct != null:
			for contact: int in range(direct.get_contact_count()):
				touches = touches or direct.get_contact_collider_object(contact) == fixture.support
		if touches: support_ticks += 1
		if tick == 119: phase_com = _assembly_com(fixture)
		if tick % 120 == 119: await process_frame
	var final: Dictionary = fixture.observation()
	_check(finite, label + ": all bodies remain finite")
	_check(absf(float(final.extension)) > 12.0 and signf(float(final.extension)) == direction, label + ": physical ballast reaches commanded side")
	_check(max_hook < 2.0, label + ": payload stays within unchanged two-cell hook bound")
	_check(support_ticks > 30, label + ": actual contact with prescribed pedestal")
	var result: Dictionary = {"case": "ballast_stability" if prepared else "cold_loaded_stability", "direction": direction,
		"protocol": "counterweight_prepared_before_load" if prepared else "load_present_before_counterweight_motion",
		"peak_tilt_bound_rad": 0.15, "peak_tilt_acceptance": peak_tilt < 0.15,
		"semantic_ticks": 1020 if prepared else 720, "loaded_ticks": 720, "preparation_ticks": 300 if prepared else 0,
		"preload_tilt": preload_tilt, "initial_com": [initial_com.x, initial_com.y],
		"initial_counterweight": [initial_weight.x, initial_weight.y],
		"phase_120_com": [phase_com.x, phase_com.y], "mean_late_tilt": sum_tilt / 120.0,
		"peak_tilt": peak_tilt, "pedestal_contact_ticks": support_ticks,
		"maximum_hook_error_cells": max_hook, "maximum_guide_lateral_error": maximum_guide,
		"model_mass": 17.75, "body_count": 4, "joint_count": 5, "finite": finite,
		"sole_difference": "sign of physical counterweight target motion", "final": final}
	rows.append(result)
	fixture.shutdown()
	await process_frame
	return result

func _momentum(fixture: RefCounted) -> Dictionary:
	var linear := Vector2.ZERO
	var angular: float = 0.0
	for body: RigidBody2D in fixture._bodies:
		var impulse: Vector2 = Tools.velocity(body) * body.mass
		linear += impulse
		angular += body.inertia * Tools.omega(body) + (Tools.pose(body) * Tools.local_com(body)).cross(impulse)
	return {"linear": linear, "angular": angular}

func _impulse_balance() -> void:
	var fixture = Fixture.new()
	_check(fixture.setup(root, "ballast", {"fixed_base": false, "gravity": 0.0, "floor": false}) == OK, "Impulse balance: free assembly admitted")
	var before: Dictionary = _momentum(fixture)
	fixture.machine.advance({"actuator": 1.0, "kick": true, "pump": true}, 1.0 / 60.0)
	var after: Dictionary = _momentum(fixture)
	var linear: float = Vector2(after.linear - before.linear).length()
	var angular: float = absf(float(after.angular) - float(before.angular))
	_check(linear < 0.0001, "Reciprocal actuator impulses preserve total linear momentum")
	_check(angular < 0.001, "Reciprocal actuator impulses preserve total angular momentum")
	rows.append({"case": "reciprocal_impulse", "linear_momentum_residual": linear,
		"angular_momentum_residual": angular, "frozen_frame": false})
	fixture.shutdown()
	await process_frame

func _soak(kind: String) -> void:
	var fixture = Fixture.new()
	var options: Dictionary = {"fixed_base": true, "gravity": 156.0, "floor": false,
		"payload_mass": 2.0, "chassis_size": Vector2(24.0, 8.0)}
	if kind == "turret_elevation": options["spec"] = {"mount": Vector2(0.0, -8.0)}
	_check(fixture.setup(root, kind, options) == OK, kind + ": loaded long-soak apparatus admitted")
	if not fixture.fault.is_empty():
		fixture.shutdown()
		await process_frame
		return
	var finite: bool = true
	var attached: bool = true
	var bounded: bool = true
	var max_hook: float = 0.0
	var max_limit: float = 0.0
	var max_effort: float = 0.0
	var max_contacts: int = 0
	var sleeping_ticks: int = 0
	var samples: Array[Dictionary] = []
	var memory_before: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	for tick: int in range(30000):
		var observed: Dictionary = fixture.step({"actuator": 1.0 if tick % 480 < 240 else -1.0,
			"pump": tick % 180 == 0, "kick": tick % 300 == 0})
		finite = finite and bool(observed.get("finite", false)) and Tools.pose(fixture.payload).is_finite() and Tools.velocity(fixture.payload).is_finite()
		attached = attached and bool(observed.attachment_active)
		bounded = bounded and absf(float(observed.applied_effort)) <= float(observed.effort_cap) + 0.001
		max_hook = maxf(max_hook, float(observed.get("attachment_anchor_error", 1000.0)))
		max_limit = maxf(max_limit, float(observed.limit_error))
		max_effort = maxf(max_effort, absf(float(observed.applied_effort)))
		max_contacts = maxi(max_contacts, int(observed.contacts))
		if bool(observed.sleeping): sleeping_ticks += 1
		if tick % 5000 == 4999:
			samples.append({"tick": tick + 1, "position": observed.position, "effort": observed.applied_effort,
				"hook_error": observed.get("attachment_anchor_error", -1.0),
				"godot_static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC)})
		# Preserve semantic step count/delta while flushing frame-owned resources.
		if tick % 120 == 119: await process_frame
	_check(finite, kind + ": 30,000 actual physical steps remain finite")
	_check(attached, kind + ": independent payload survives all reversals")
	_check(bounded, kind + ": measured actuator effort remains capped")
	_check(max_hook < 2.0, kind + ": loaded pin remains within unchanged two-cell limit")
	_check(max_limit < (1.0 if kind == "telescope" else 0.12), kind + ": actual limit impacts remain bounded")
	_check(fixture.timings.size() == 3600, kind + ": telemetry storage remains bounded")
	var final: Dictionary = fixture.observation()
	var payload: WeakRef = weakref(fixture.payload)
	var world: WeakRef = weakref(fixture.viewport)
	rows.append({"case": "loaded_long_soak", "kind": kind, "semantic_ticks": 30000, "fixed_delta": 1.0 / 60.0,
		"finite": finite, "attachment_retained": attached, "maximum_hook_error_cells": max_hook,
		"maximum_limit_error": max_limit, "maximum_effort": max_effort, "maximum_contacts": max_contacts,
		"sleeping_ticks": sleeping_ticks, "body_count": 3, "joint_count": int(final.total_joint_count),
		"godot_static_bytes_before": memory_before,
		"godot_static_bytes_after": Performance.get_monitor(Performance.MEMORY_STATIC),
		"memory_scope": "Godot allocation monitor only; not process RSS or native total",
		"checkpoints": samples, "final": final})
	fixture.shutdown()
	await process_frame
	_check(payload.get_ref() == null, kind + ": external payload owner retires after soak")
	_check(world.get_ref() == null, kind + ": private physics space owner retires after soak")

func _finish(started: int) -> void:
	_check(rows.size() == 6, "All six declared experiment rows must finish, including the cold-loaded negative reference")
	_check(checks >= 35, "Full stability and soak assertion corpus must execute")
	var result: Dictionary = {"suite": "machinery-ballast-stability-soak-v1", "checks": checks,
		"failures": failures, "rows": rows, "wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string,
		"physics_engine": ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"owner_physically_qualified": false}
	var encoded: String = JSON.stringify(result)
	print("MACHINERY_BALLAST_STABILITY_SOAK_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null: output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)

