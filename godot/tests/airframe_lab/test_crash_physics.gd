extends SceneTree

## Actual selected-backend witnesses: CCD success requires solved trajectory and
## contact evidence, not merely an enabled property. Extremes remain observations.
## Semantically recovered after executor loss; previous passes are not receipts
## for these bytes. CI must execute this complete workload again.
const Gear = preload("res://scripts/airframe_lab/gear_fixture.gd")
const SERVER: StringName = &"RapierPhysicsServer2D"
const DT: float = 1.0 / 60.0
const PROMISED_SPEED: float = 8000.0
var _assertions: int = 0
var _failures: Array[String] = []
var _owner: Node2D
var _space: RID
var _ccd: Array = []
var _gear_rows: Array = []
var _crashes: Array = []
var _ditching: Array = []
var _step_times: Array[int] = []
var _teardown_cycles: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(label)
		push_error("AIRFRAME_CRASH: " + label)


func _run() -> void:
	var configured: String = str(ProjectSettings.get_setting("physics/2d/physics_engine", ""))
	var actual: String = PhysicsServer2D.get_class()
	_expect(configured == "Rapier2D", "project selects Rapier2D")
	_expect(ClassDB.class_exists(SERVER), "Rapier server class is registered")
	_expect(actual == "RapierPhysicsServer2D", "active physics server is actually Rapier")
	if not _failures.is_empty():
		_finish(configured, actual)
		return
	_owner = Node2D.new()
	root.add_child(_owner)
	_space = _owner.get_world_2d().space
	PhysicsServer2D.space_set_active(_space, false)
	_run_ccd()
	_run_gear()
	_run_crashes()
	_run_ditching()
	_run_teardown()
	PhysicsServer2D.space_set_active(_space, true)
	_owner.free()
	_owner = null
	_finish(configured, actual)


func _finish(configured: String, actual: String) -> void:
	_step_times.sort()
	var costs: Dictionary = {}
	if not _step_times.is_empty():
		costs = {"samples": _step_times.size(), "p50_us": _step_times[_step_times.size() / 2],
			"p95_us": _step_times[mini(_step_times.size() - 1, int(_step_times.size() * 0.95))], "max_us": _step_times.back()}
	print("AIRFRAME_CRASH_PHYSICS_RESULT=" + JSON.stringify({"schema": "cybersand-airframe-crash-physics-v1",
		"engine": Engine.get_version_info(), "configured_backend": configured, "actual_server": actual,
		"physics_dt": DT, "promised_translational_ccd_speed": PROMISED_SPEED,
		"assertions": _assertions, "failures": _failures, "passed": _failures.is_empty(),
		"ccd": _ccd, "gear": _gear_rows, "ground_impacts": _crashes, "ditching": _ditching,
		"teardown_cycles": _teardown_cycles, "solve_and_flush_cost": costs,
		"qualification": "cloud Rapier workloads; neutral water-plane proxy; no native-World ditching or owner flight-feel acceptance"}))
	quit(0 if _failures.is_empty() else 1)


func _step(gear: Node2D = null, incarnation: int = 0) -> void:
	if gear != null:
		gear.before_step(incarnation)
	var started: int = Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", _space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", _space)
	_step_times.append(Time.get_ticks_usec() - started)
	if gear != null:
		gear.after_step(incarnation)


func _box(position: Vector2, size: Vector2, dynamic: bool = true, mass: float = 1.0,
		angle: float = 0.0, ccd: int = RigidBody2D.CCD_MODE_CAST_SHAPE) -> PhysicsBody2D:
	var body: PhysicsBody2D = RigidBody2D.new() if dynamic else StaticBody2D.new()
	body.position = position
	body.rotation = angle
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collider.shape = rectangle
	body.add_child(collider)
	var material := PhysicsMaterial.new()
	material.friction = 0.0
	material.bounce = 0.0
	if dynamic:
		var rigid: RigidBody2D = body
		rigid.mass = mass
		rigid.inertia = mass * size.length_squared() / 12.0
		rigid.gravity_scale = 0.0
		rigid.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		rigid.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		rigid.linear_damp = 0.0
		rigid.angular_damp = 0.0
		rigid.can_sleep = false
		rigid.max_contacts_reported = 16
		rigid.contact_monitor = true
		rigid.continuous_cd = ccd
		rigid.physics_material_override = material
	else:
		var fixed: StaticBody2D = body
		fixed.physics_material_override = material
	_owner.add_child(body)
	return body


func _motion(body: PhysicsBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	return {"position": pose.origin, "angle": pose.get_rotation(), "velocity": velocity, "omega": omega,
		"finite": pose.origin.is_finite() and velocity.is_finite() and is_finite(omega) and is_finite(pose.get_rotation())}


func _contacts(body: PhysicsBody2D) -> Dictionary:
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	var impulse: float = 0.0
	var count: int = 0
	if state != null:
		count = state.get_contact_count()
		for contact: int in range(count):
			impulse += state.get_contact_impulse(contact).length()
	return {"count": count, "impulse": impulse}


func _vector(value: Vector2) -> Array:
	return [value.x, value.y]


func _run_ccd() -> void:
	for specimen: String in ["thin_wall_airframe", "one_cell_terrain", "detached_fragment"]:
		for speed: float in [240.0, 2000.0, 8000.0, 32000.0]:
			for mode: int in [RigidBody2D.CCD_MODE_DISABLED, RigidBody2D.CCD_MODE_CAST_SHAPE]:
				var row: Dictionary = _ccd_case(specimen, speed, mode)
				_ccd.append(row)
				_expect(bool(row.finite), "finite CCD trajectory " + str([specimen, speed, mode]))
				if mode == RigidBody2D.CCD_MODE_CAST_SHAPE and speed <= PROMISED_SPEED:
					_expect(not bool(row.tunnelled), "promised CCD envelope blocks crossing " + str([specimen, speed]))
					_expect(bool(row.impact_observed), "promised CCD envelope solves impact " + str([specimen, speed]))
	for spin: float in [8.0, 60.0, 240.0]:
		var row: Dictionary = _ccd_case("rotating_thin_section", 8000.0, RigidBody2D.CCD_MODE_CAST_SHAPE, spin)
		_ccd.append(row)
		_expect(bool(row.finite), "finite rotational CCD trajectory " + str(spin))


func _ccd_case(specimen: String, speed: float, mode: int, spin: float = 0.0) -> Dictionary:
	var vertical: bool = specimen == "one_cell_terrain"
	var size := Vector2(8.0, 4.0)
	if specimen == "detached_fragment":
		size = Vector2(2.0, 2.0)
	elif specimen == "rotating_thin_section":
		size = Vector2(36.0, 2.0)
	var normal: Vector2 = Vector2.DOWN if vertical else Vector2.RIGHT
	var obstacle_size: Vector2 = Vector2(240.0, 1.0) if vertical else Vector2(1.0, 240.0)
	var obstacle: PhysicsBody2D = _box(normal * 80.0, obstacle_size, false)
	var body: RigidBody2D = _box(Vector2.ZERO, size, true, 1.0, 0.0, mode)
	var effective_mode: int = PhysicsServer2D.body_get_continuous_collision_detection_mode(body.get_rid())
	_expect((effective_mode != 0) == (mode != 0), "server CCD enable readback " + str([specimen, speed, mode]))
	body.linear_velocity = normal * speed
	body.angular_velocity = spin
	var steps: int = maxi(4, int(ceil(110.0 / (speed * DT))) + 3)
	var maximum_normal: float = 0.0
	var contact_steps: int = 0
	var peak_impulse: float = 0.0
	var finite: bool = true
	for index: int in range(steps):
		_step()
		var motion: Dictionary = _motion(body)
		finite = finite and bool(motion.finite)
		maximum_normal = maxf(maximum_normal, Vector2(motion.position).dot(normal))
		var contacts: Dictionary = _contacts(body)
		contact_steps += int(int(contacts.count) > 0)
		peak_impulse = maxf(peak_impulse, float(contacts.impulse))
	var final: Dictionary = _motion(body)
	var half_extent: float = (size.y if vertical else size.x) * 0.5
	var row := {"specimen": specimen, "speed": speed, "requested_mode": mode, "effective_mode": effective_mode,
		"angular_velocity": spin, "steps": steps, "maximum_normal_position": maximum_normal,
		"final_position": _vector(final.position), "final_velocity": _vector(final.velocity),
		"contact_steps": contact_steps, "peak_impulse": peak_impulse,
		"impact_observed": contact_steps > 0 and peak_impulse > 0.000001,
		"tunnelled": maximum_normal > 80.5 + half_extent + 1.0, "finite": finite,
		"disposition": "CANDIDATE_ENVELOPE" if speed <= PROMISED_SPEED and spin == 0.0 else "LAB_EXTREME"}
	body.free()
	obstacle.free()
	return row


func _run_gear() -> void:
	var chassis: RigidBody2D = _box(Vector2.ZERO, Vector2(52.0, 8.0), true, 8.0)
	chassis.freeze = true
	var gear := Gear.new()
	_owner.add_child(gear)
	var generation: int = 12
	var configured: bool = gear.configure(chassis, generation, {"collapse_impulse": 1000000.0})
	_expect(configured, "articulated gear configures on actual chassis")
	if not configured:
		gear.free()
		chassis.free()
		return
	_expect(gear.wheels().size() == 2 and int(gear.snapshot().live_joints) == 4, "two wheels bind through four real joints")
	_expect(not gear.request_extension(0.0, generation + 1), "stale generation cannot retract gear")
	_expect(not gear.request_collapse(0, generation + 1), "stale generation cannot detach gear")
	_expect(not gear.request_extension(NAN, generation), "nonfinite extension refuses")
	for index: int in range(180):
		_step(gear, generation)
	var extended_y: float = Vector2(_motion(gear.wheels()[0]).position).y
	_expect(gear.request_extension(0.0, generation), "bounded retraction command admitted")
	for index: int in range(360):
		_step(gear, generation)
	var retracted_y: float = Vector2(_motion(gear.wheels()[0]).position).y
	var stroke: float = extended_y - retracted_y
	_expect(absf(stroke - 12.0) < 0.15, "real spring/groove retraction achieves twelve-unit stroke")
	gear.wheels()[0].apply_central_impulse(Vector2(3.0, 0.0))
	for index: int in range(30):
		_step(gear, generation)
	var lateral_error: float = absf(Vector2(_motion(gear.wheels()[0]).position).x - Gear.MOUNTS[0].x)
	_expect(lateral_error < 0.03, "real groove constrains lateral wheel motion")
	var before_release: Vector2 = _motion(gear.wheels()[0]).position
	_expect(gear.request_collapse(0, generation), "one-sided structural collapse command admitted")
	_step(gear, generation)
	_expect(gear.snapshot().collapsed == [true, false] and int(gear.snapshot().live_joints) == 2,
		"one-sided collapse retires only that wheel's joints")
	gear.wheels()[0].apply_central_impulse(Vector2(1.25, 0.0))
	for index: int in range(30):
		_step(gear, generation)
	var detached_motion: float = Vector2(_motion(gear.wheels()[0]).position).x - before_release.x
	_expect(detached_motion > 1.0 and gear.wheels().size() == 2, "collapsed wheel remains a freely moving rigid body")
	var saved: Dictionary = gear.export_state()
	var retired: Array[int] = []
	for wheel: RigidBody2D in gear.wheels():
		retired.append(wheel.get_instance_id())
	gear.close()
	_expect(not gear.request_extension(1.0, generation), "retired fixture rejects queued requests")
	gear.close()
	gear.free()
	for identifier: int in retired:
		_expect(not is_instance_id_valid(identifier), "teardown frees former wheel owner")
	var reopened := Gear.new()
	_owner.add_child(reopened)
	_expect(reopened.reconstruct(chassis, generation + 1, saved), "gear reconstructs from application values")
	var restored: Dictionary = reopened.export_state()
	var numeric_error: float = _gear_state_error(saved, restored)
	_expect(numeric_error < 0.00001 and restored.wheels[0].collapsed and not restored.wheels[1].collapsed,
		"gear reconstructs poses, velocities and asymmetric collapse within float precision")
	_expect(int(reopened.snapshot().live_joints) == 2, "reconstructed collapsed gear binds only surviving joints")
	var bad: Dictionary = saved.duplicate(true)
	bad.wheels[0].velocity = ["invalid", 0.0]
	var refused := Gear.new()
	_owner.add_child(refused)
	_expect(not refused.reconstruct(chassis, generation + 2, bad) and refused.wheels().is_empty(),
		"malformed gear state allocates no partial owner")
	refused.close()
	refused.free()
	_gear_rows.append({"case": "extension_collapse_reconstruction", "stroke": stroke, "lateral_error": lateral_error,
		"detached_wheel_displacement": detached_motion, "reconstruction_max_error": numeric_error,
		"wheel_count": reopened.wheels().size(), "live_joints": reopened.snapshot().live_joints})
	reopened.close()
	reopened.free()
	chassis.free()
	for values: Array in [[6.0, 9.8], [350.0, 98.0]]:
		_gear_rows.append(_landing(float(values[0]), float(values[1])))


func _gear_state_error(a: Dictionary, b: Dictionary) -> float:
	if a.wheels.size() != b.wheels.size():
		return INF
	var error: float = maxf(absf(float(a.extension) - float(b.extension)),
		absf(float(a.collapse_impulse) - float(b.collapse_impulse)))
	for side: int in range(a.wheels.size()):
		for field: String in ["position", "velocity"]:
			for axis: int in range(2):
				error = maxf(error, absf(float(a.wheels[side][field][axis]) - float(b.wheels[side][field][axis])))
		for field: String in ["angle", "angular_velocity"]:
			error = maxf(error, absf(float(a.wheels[side][field]) - float(b.wheels[side][field])))
	return error


func _landing(speed: float, gravity: float) -> Dictionary:
	var ground: PhysicsBody2D = _box(Vector2(0.0, 80.0), Vector2(240.0, 6.0), false)
	var chassis: RigidBody2D = _box(Vector2(0.0, 48.9), Vector2(52.0, 8.0), true, 8.0)
	chassis.linear_velocity = Vector2(0.0, speed)
	var gear := Gear.new()
	_owner.add_child(gear)
	var generation: int = 30 if speed < 100.0 else 31
	_expect(gear.configure(chassis, generation, {"collapse_impulse": 80.0}), "ground-contact gear fixture configures")
	var finite: bool = true
	for index: int in range(180):
		chassis.apply_central_force(Vector2(0.0, chassis.mass * gravity))
		for wheel: RigidBody2D in gear.wheels():
			wheel.apply_central_force(Vector2(0.0, wheel.mass * gravity))
		_step(gear, generation)
		finite = finite and bool(_motion(chassis).finite) and bool(gear.snapshot().finite)
	var observed: Dictionary = gear.snapshot()
	var collapsed: int = int(observed.collapsed[0]) + int(observed.collapsed[1])
	_expect(finite, "landing trajectory remains finite " + str(speed))
	_expect(int(observed.contact_steps[0]) > 0 and int(observed.contact_steps[1]) > 0, "both real wheels solve ground contacts " + str(speed))
	_expect(collapsed == (0 if speed < 100.0 else 2), "impact-dependent gear collapse " + str(speed))
	_expect(int(observed.live_joints) == (4 if speed < 100.0 else 0) and gear.wheels().size() == 2,
		"collapse removes joints while retaining wheel matter fixture bodies")
	var row := {"case": "gentle_landing" if speed < 100.0 else "hard_landing", "initial_speed": speed,
		"gravity": gravity, "collapsed_count": collapsed, "live_joints": observed.live_joints,
		"peak_impulses": observed.peak_impulses, "contact_steps": observed.contact_steps,
		"finite": finite, "auxiliary_wheel_mass": 2.0 * Gear.WHEEL_MASS}
	gear.close()
	gear.free()
	chassis.free()
	ground.free()
	return row


func _run_crashes() -> void:
	var cases: Array = [
		{"name": "belly_landing", "angle": 0.0, "spin": 0.0, "velocity": Vector2(35.0, 150.0)},
		{"name": "nose_impact", "angle": PI * 0.5, "spin": 0.0, "velocity": Vector2(10.0, 220.0)},
		{"name": "wingtip_strike", "angle": 0.65, "spin": 0.0, "velocity": Vector2(45.0, 180.0)},
		{"name": "cartwheel", "angle": 1.0, "spin": 5.0, "velocity": Vector2(65.0, 180.0)},
		{"name": "high_speed_crash", "angle": 0.4, "spin": 0.0, "velocity": Vector2(200.0, 5000.0)}]
	for specimen: Dictionary in cases:
		var ground: PhysicsBody2D = _box(Vector2(0.0, 100.0), Vector2(400.0, 1.0), false)
		var body: RigidBody2D = _box(Vector2(0.0, 20.0), Vector2(28.0, 8.0), true, 8.0, float(specimen.angle))
		body.linear_velocity = specimen.velocity
		body.angular_velocity = float(specimen.spin)
		var peak_impulse: float = 0.0
		var contact_steps: int = 0
		var max_y: float = 20.0
		var finite: bool = true
		for index: int in range(20 if specimen.name == "high_speed_crash" else 90):
			_step()
			var motion: Dictionary = _motion(body)
			var contact: Dictionary = _contacts(body)
			finite = finite and bool(motion.finite)
			max_y = maxf(max_y, Vector2(motion.position).y)
			contact_steps += int(int(contact.count) > 0)
			peak_impulse = maxf(peak_impulse, float(contact.impulse))
		_expect(finite, "ground impact remains finite " + str(specimen.name))
		_expect(contact_steps > 0 and peak_impulse > 0.001, "ground impact solves contact impulse " + str(specimen.name))
		_expect(max_y < 120.0, "ground impact does not cross thin terrain " + str(specimen.name))
		var final: Dictionary = _motion(body)
		_crashes.append({"case": specimen.name, "initial_velocity": _vector(specimen.velocity),
			"initial_angle": specimen.angle, "initial_spin": specimen.spin,
			"contact_steps": contact_steps, "peak_impulse": peak_impulse, "maximum_y": max_y,
			"final_velocity": _vector(final.velocity), "final_spin": final.omega, "finite": finite})
		body.free()
		ground.free()


func _run_ditching() -> void:
	# A neutral force hook, deliberately separate from the cellular Water owner.
	# Rectangular submerged area provides a transparent proxy, not fluid simulation.
	var cases: Array = [
		{"name": "coherent_entry", "mass": 8.0, "size": Vector2(40.0, 8.0), "floats": true},
		{"name": "light_fragment", "mass": 1.0, "size": Vector2(10.0, 4.0), "floats": true},
		{"name": "dense_fragment_negative", "mass": 20.0, "size": Vector2(10.0, 4.0), "floats": false}]
	var surface_y: float = 60.0
	var gravity: float = 9.8
	var fluid_mass_per_area: float = 0.05
	for specimen: Dictionary in cases:
		var size: Vector2 = specimen.size
		var body: RigidBody2D = _box(Vector2(0.0, 45.0), size, true, float(specimen.mass))
		body.linear_velocity = Vector2(0.0, 20.0)
		var finite: bool = true
		var peak_submerged: float = 0.0
		var entry_speed: float = 0.0
		for index: int in range(360):
			var motion: Dictionary = _motion(body)
			var submerged: float = clampf((Vector2(motion.position).y + size.y * 0.5 - surface_y) / size.y, 0.0, 1.0)
			if submerged > 0.0 and peak_submerged == 0.0:
				entry_speed = Vector2(motion.velocity).length()
			peak_submerged = maxf(peak_submerged, submerged)
			var displaced_mass: float = size.x * size.y * fluid_mass_per_area * submerged
			var force := Vector2(0.0, (body.mass - displaced_mass) * gravity)
			force -= Vector2(motion.velocity) * body.mass * submerged * 2.0
			body.apply_central_force(force)
			_step()
			finite = finite and bool(_motion(body).finite)
		var final: Dictionary = _motion(body)
		var y: float = Vector2(final.position).y
		var speed: float = Vector2(final.velocity).length()
		_expect(finite and peak_submerged > 0.0, "neutral ditching reaches water with finite motion " + str(specimen.name))
		if bool(specimen.floats):
			_expect(absf(y - surface_y) < size.y + 2.0 and speed < 3.0, "neutral buoyancy retains floating specimen " + str(specimen.name))
		else:
			_expect(y > surface_y + 12.0 and Vector2(final.velocity).y > 0.5, "dense fragment preserves sinking negative case")
		_ditching.append({"case": specimen.name, "mass": body.mass, "area": size.x * size.y,
			"entry_speed": entry_speed, "peak_submerged_fraction": peak_submerged, "final_y": y,
			"final_speed": speed, "expected_float": specimen.floats, "finite": finite,
			"scope": "analytic water-plane force hook; no native cellular-water claim"})
		body.free()


func _run_teardown() -> void:
	for cycle: int in range(64):
		var generation: int = 1000 + cycle
		var chassis: RigidBody2D = _box(Vector2.ZERO, Vector2(52.0, 8.0), true, 8.0)
		chassis.freeze = true
		var gear := Gear.new()
		_owner.add_child(gear)
		_expect(gear.configure(chassis, generation), "repeated gear owner configures")
		gear.request_extension(float(cycle % 2), generation)
		if cycle % 3 == 0:
			gear.request_collapse(cycle % 2, generation)
		for index: int in range(3):
			_step(gear, generation)
		_expect(bool(gear.snapshot().finite), "repeated gear owner has finite state")
		var retired: Array[int] = []
		for wheel: RigidBody2D in gear.wheels():
			retired.append(wheel.get_instance_id())
		for joint: Joint2D in gear._grooves:
			if is_instance_valid(joint):
				retired.append(joint.get_instance_id())
		for joint: Joint2D in gear._springs:
			if is_instance_valid(joint):
				retired.append(joint.get_instance_id())
		gear.request_extension(1.0, generation)
		gear.close()
		_expect(not gear.before_step(generation) and not gear.request_collapse(0, generation),
			"retired incarnation cannot admit delayed commands")
		gear.close()
		gear.free()
		chassis.free()
		for identifier: int in retired:
			_expect(not is_instance_id_valid(identifier), "repeated teardown frees joints before referenced bodies")
		_teardown_cycles += 1
