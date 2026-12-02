extends SceneTree
## Real selected-Rapier control, moving-support and active-strut witnesses.
## The unchanged lab law is an explicit matched negative, never old evidence
## relabelled as qualification of the Mechanogenesis controller.
const Fixture = preload("res://track_lab/fixture.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
const GRAVITY: float = 156.0
var failures: Array[String] = []
var checks: int = 0
var ticks: int = 0
var evidence: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var selected: bool = ClassDB.class_exists("RapierPhysicsServer2D") and str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) == "Rapier2D"
	check(selected, "selected real Rapier is required")
	if selected:
		await _grade("legacy_endpoint", 6.0, 0.9, 220.0)
		await _grade("grade_transport", 12.0, 0.9, 220.0, false)
		for mass: float in [6.0, 12.0]:
			for friction: float in [0.9, 0.28]:
				await _grade("grade_transport", mass, friction, 440.0)
		await _conveyor_and_material_wake()
		await _offset_com_transport()
		await _active_suspension()
		await _airborne_control()
	var source_files: Dictionary = {}
	for path: String in ["track_lab/models/raycast_track.gd", "scripts/pixeltanks/pixeltanks_vehicle.gd", "tests/pixeltanks/test_mechanogenesis_locomotion.gd"]:
		source_files[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {"schema_version": 1, "specimen": "mechanogenesis_locomotion", "checks": checks, "failures": failures, "semantic_steps": ticks, "godot": Engine.get_version_info(), "source_files_sha256": source_files, "source_sha": OS.get_environment("MECHANOGENESIS_SOURCE_SHA"), "observations": evidence, "physical_owner_acceptance": false}
	var output: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_LOCOMOTION_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		check(file != null, "requested locomotion report opens")
		if file != null:
			report.checks = checks
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("MECHANOGENESIS_LOCOMOTION " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func _plane(host: Node2D, position: Vector2, angle: float, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.position = position
	body.rotation = angle
	body.collision_layer = 1
	body.collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	host.add_child(body)
	return body

func _lab(configuration: Dictionary = {}) -> Node2D:
	var fixture := Fixture.new()
	root.add_child(fixture)
	check(fixture.configure("raycast", "flat", "rock", configuration) == OK, "matched raycast fixture admits")
	for old: StaticBody2D in fixture.terrain_bodies: old.free()
	fixture.terrain_bodies.clear()
	return fixture

func _destroy_lab(fixture: Node2D) -> void:
	var identities: Array[int] = []
	for body: RigidBody2D in fixture.assembly: identities.append(body.get_instance_id())
	for body: StaticBody2D in fixture.terrain_bodies: identities.append(body.get_instance_id())
	fixture.shutdown()
	fixture.free()
	var remaining: int = 0
	for id: int in identities: remaining += int(is_instance_id_valid(id))
	check(remaining == 0, "actual lab bodies and terrain retire")

func _phase(fixture: Node2D, command: Dictionary, count: int, direction: Vector2) -> Dictionary:
	var start: Vector2 = _pose(fixture.chassis).origin
	var previous: Vector2 = start
	var tail_speed: float = 0.0
	var tail_absolute: float = 0.0
	var tail_count: int = 0
	var finite: bool = true
	var budget: bool = true
	var support: int = 0
	var peak_traction: float = 0.0
	var peak_power: float = 0.0
	var peak_brake_power: float = 0.0
	var peak_pitch: float = 0.0
	for index: int in range(count):
		var state: Dictionary = fixture.advance(command)
		ticks += 1
		var now: Transform2D = _pose(fixture.chassis)
		var velocity: Vector2 = (now.origin - previous) / DT
		var diagnostics: Dictionary = fixture.model.diagnostics()
		finite = finite and now.is_finite() and velocity.is_finite() and str(state.get("fault", "")).is_empty()
		peak_pitch = maxf(peak_pitch, absf(now.get_rotation()))
		peak_traction = maxf(peak_traction, float(diagnostics.traction_absolute))
		peak_power = maxf(peak_power, float(diagnostics.drive_power_bound_used))
		peak_brake_power = maxf(peak_brake_power, float(diagnostics.brake_power_bound_used))
		var force_limit: float = float(fixture.cfg.get("max_brake_force", fixture.cfg.max_force)) if float(command.get("brake", 0.0)) > 0.0 else float(fixture.cfg.max_force)
		budget = budget and float(diagnostics.traction_absolute) <= force_limit + 0.0001 and float(diagnostics.drive_power_bound_used) <= float(fixture.cfg.max_power) + 0.01 and float(diagnostics.brake_power_bound_used) <= float(diagnostics.maximum_brake_power) + 0.01
		support += int(int(diagnostics.contact_stations) > 0)
		for row: Dictionary in fixture.footprint:
			budget = budget and absf(float(row.traction_applied)) <= float(row.terrain_mu) * float(row.normal_load) + 0.0001
		if index >= count - 60:
			tail_count += 1
			tail_speed += velocity.dot(direction)
			tail_absolute += velocity.length()
		previous = now.origin
	return {"steps": count, "distance": (previous - start).dot(direction), "tail_speed": tail_speed / maxi(1, tail_count), "tail_absolute_speed": tail_absolute / maxi(1, tail_count), "finite": finite, "budgets": budget, "supported_steps": support, "peak_traction": peak_traction, "peak_power": peak_power, "peak_brake_power": peak_brake_power, "peak_pitch": peak_pitch}

func _grade(controller: String, mass: float, friction: float, brake_force: float, expect_settled_stop: bool = true) -> void:
	var f: Node2D = _lab({"spawn": Vector2(100, 140), "mass_total": mass, "spring_rate": 110.0 * mass / 6.0, "damping": 16.0 * mass / 6.0, "terrain_mu": friction, "drive_controller": controller, "drive_response": 10.0, "brake_response": 18.0 if controller == "grade_transport" else 12.0, "drive_slew": 92.0, "max_brake_force": brake_force})
	var plane: StaticBody2D = _plane(f, Vector2(100, 192), -atan(0.1), Vector2(3600, 24))
	f.terrain_bodies.append(plane)
	await process_frame
	var downhill: Vector2 = Vector2(-1, 0.1).normalized()
	var phases: Dictionary = {}
	phases.settle = _phase(f, {"brake": 1.0}, 360, downhill)
	phases.hold = _phase(f, {"brake": 1.0}, 120, downhill)
	phases.descent = _phase(f, {"left": -0.05, "right": -0.05}, 240, downhill)
	phases.stop = _phase(f, {"brake": 1.0}, 180, downhill)
	phases.release = _phase(f, {}, 120, downhill)
	phases.final_stop = _phase(f, {"brake": 1.0}, 180, downhill)
	var label: String = "%s mass %.0f friction %.2f brake %.0f" % [controller, mass, friction, brake_force]
	for name: String in phases:
		check(bool(phases[name].finite) and bool(phases[name].budgets), label + " " + name + " finite with force/friction/power budgets")
	check(absf(float(phases.hold.distance)) < 0.5 and float(phases.hold.tail_absolute_speed) < 0.05, label + " actual continuous grade hold")
	check(int(phases.descent.supported_steps) == 240, label + " controlled descent stays on the grade")
	check(float(phases.release.distance) > 0.5, label + " neutral permits physical gravity descent")
	if controller == "grade_transport":
		check(absf(float(phases.descent.tail_speed) - 2.3) <= 0.23, label + " descent within ten percent of requested 2.3 cells/s")
		check(float(phases.stop.tail_absolute_speed) < 0.05, label + " commanded descent reaches a settled stopping window")
		if expect_settled_stop:
			check(float(phases.final_stop.tail_absolute_speed) < 0.05, label + " neutral descent then finite braking settles")
		else:
			check(float(phases.final_stop.tail_absolute_speed) > 1.0, label + " retained under-rated brakes miss the stopping deadline honestly")
	else:
		check(absf(float(phases.descent.tail_speed) - 2.3) > 2.3 * 0.25, "retained original endpoint controller reproduces declared downhill miss")
	evidence.append({"case": "matched_full_grade", "controller": controller, "mass": mass, "friction": friction, "target_speed": 2.3, "brake_force_rating": brake_force, "stopping_expected": expect_settled_stop, "phases": phases})
	_destroy_lab(f)
	await process_frame

func _conveyor_and_material_wake() -> void:
	var f: Node2D = _lab({"spawn": Vector2(100, 150), "drive_controller": "grade_transport"})
	var plane: StaticBody2D = _plane(f, Vector2(100, 192), 0.0, Vector2(1200, 24))
	plane.set_meta("track_lab_mu", 0.8)
	f.terrain_bodies.append(plane)
	await process_frame
	_phase(f, {"brake": 1.0}, 600, Vector2.RIGHT)
	check(bool(PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)), "conveyor witness begins with actually sleeping chassis")
	var start: Vector2 = _pose(f.chassis).origin
	plane.constant_linear_velocity = Vector2(6, 0)
	_phase(f, {"brake": 1.0}, 1, Vector2.RIGHT)
	check(bool(f.model.diagnostics().wake_requested), "tangential conveyor velocity wakes unchanged ray geometry")
	var carried: Dictionary = _phase(f, {"brake": 1.0}, 120, Vector2.RIGHT)
	check(_pose(f.chassis).origin.x > start.x + 5.0 and bool(carried.finite), "moving support physically transports braked chassis")
	plane.constant_linear_velocity = Vector2.ZERO
	_phase(f, {"brake": 1.0}, 600, Vector2.RIGHT)
	check(bool(PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)), "material-change witness settles to actual sleep")
	plane.set_meta("track_lab_mu", 0.0)
	_phase(f, {"brake": 1.0}, 1, Vector2.RIGHT)
	check(bool(f.model.diagnostics().wake_requested), "friction change at unchanged geometry invalidates sleeping support")
	check(float(f.model.diagnostics().traction_absolute) == 0.0, "zero-friction replacement supplies no traction")
	evidence.append({"case": "conveyor_and_material_wake", "conveyor_speed": 6.0, "carried": carried, "displacement": _pose(f.chassis).origin.x - start.x})
	_destroy_lab(f)
	await process_frame

func _point_pose_velocity(current: Transform2D, previous: Transform2D, point: Vector2) -> Vector2:
	var angular: float = wrapf(current.get_rotation() - previous.get_rotation(), -PI, PI) / DT
	var lever: Vector2 = point - current.origin
	return (current.origin - previous.origin) / DT + Vector2(-lever.y, lever.x) * angular

func _offset_com_transport() -> void:
	var f: Node2D = _lab({"spawn": Vector2(100, 168), "spring_rate": 0.000001, "damping": 0.000001})
	f.chassis.gravity_scale = 0.0
	f.chassis.linear_damp = 0.0
	f.chassis.angular_damp = 0.0
	f.chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	f.chassis.center_of_mass = Vector2(-3, 0)
	var support := RigidBody2D.new()
	support.position = Vector2(100, 183)
	support.mass = 20.0
	support.inertia = 66666.0
	support.gravity_scale = 0.0
	support.linear_damp = 0.0
	support.angular_damp = 0.0
	support.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	support.center_of_mass = Vector2(4, 0)
	support.collision_layer = 1
	support.collision_mask = 2
	var shape := RectangleShape2D.new()
	shape.size = Vector2(200, 6)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	support.add_child(collision)
	f.add_child(support)
	await process_frame
	f.bridge.step()
	ticks += 1
	PhysicsServer2D.body_set_state(support.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.6)
	PhysicsServer2D.body_set_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, -0.4)
	var previous_support: Transform2D = _pose(support)
	var previous_chassis: Transform2D = _pose(f.chassis)
	f.advance({})
	ticks += 1
	var current_support: Transform2D = _pose(support)
	var current_chassis: Transform2D = _pose(f.chassis)
	var contacts: Array[Dictionary] = f.model.step(DT, {})
	var maximum_error: float = 0.0
	var sampled: int = 0
	for row: Dictionary in contacts:
		if not bool(row.geometric_contact): continue
		var point: Vector2 = row.position
		var expected: Vector2 = _point_pose_velocity(current_chassis, previous_chassis, point) - _point_pose_velocity(current_support, previous_support, point)
		maximum_error = maxf(maximum_error, absf(float(row.transport_relative_speed) - expected.dot(Vector2(row.tangent))))
		sampled += 1
	check(sampled == 8, "offset-COM witness has all actual platform ray intersections")
	check(maximum_error < 0.0001, "transport uses origin velocity with origin lever for rotating offset-COM chassis and support")
	evidence.append({"case": "offset_com_transport", "chassis_local_com": [-3, 0], "support_local_com": [4, 0], "support_angular_velocity": 0.6, "chassis_angular_velocity": -0.4, "observations": sampled, "maximum_tangent_velocity_error": maximum_error})
	var support_id: int = support.get_instance_id()
	_destroy_lab(f)
	check(not is_instance_id_valid(support_id), "independent dynamic support retires with fixture")
	await process_frame

func _vehicle_fixture(ground: bool = true, overrides: Dictionary = {}) -> Dictionary:
	var host := Node2D.new()
	root.add_child(host)
	var vehicle: Node2D = Vehicle.new()
	host.add_child(vehicle)
	var definition: Dictionary = Definitions.entry("scout", "raycast_virtual")
	definition.merge(overrides, true)
	check(vehicle.configure(definition, Vector2(100, 130), host.get_world_2d().space) == OK, "ordinary Mechanogenesis vehicle admits")
	var bridge: RefCounted = Bridge.new()
	check(bridge.initialize(host.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes()) == OK, "ordinary vehicle reuses one selected bridge")
	bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-2000, 180, 6000, 32]) if ground else PackedInt32Array())
	return {"host": host, "vehicle": vehicle, "bridge": bridge}

func _vehicle_steps(f: Dictionary, controls: Dictionary, count: int) -> Dictionary:
	var work: float = 0.0
	var absorbed: float = 0.0
	var peak_power: float = 0.0
	var minimum_y: float = INF
	var maximum_y: float = -INF
	var maximum_pitch: float = 0.0
	var gravity_ok: bool = true
	var finite: bool = true
	var last: Dictionary = {}
	var previous: Vector2 = _pose(f.vehicle.chassis_body()).origin
	var tail_speed_sum: float = 0.0
	var tail_count: int = 0
	for index: int in range(count):
		f.vehicle.advance(controls, DT)
		f.bridge.step()
		ticks += 1
		last = f.vehicle.complete_step()
		_observe_vehicle_tick(f, last)
		var current: Vector2 = _pose(f.vehicle.chassis_body()).origin
		if index >= count - 60:
			tail_speed_sum += current.distance_to(previous) / DT
			tail_count += 1
		previous = current
		var track: Dictionary = last.track_lab
		work += float(track.suspension_actuator_work)
		absorbed += float(track.suspension_absorbed_work)
		peak_power = maxf(peak_power, float(track.suspension_actuator_power))
		minimum_y = minf(minimum_y, float(last.position.y))
		maximum_y = maxf(maximum_y, float(last.position.y))
		maximum_pitch = maxf(maximum_pitch, absf(float(last.rotation)))
		gravity_ok = gravity_ok and is_equal_approx(float(last.effective_gravity_multiplier), 1.0)
		for body: RigidBody2D in f.vehicle.assembly_bodies():
			gravity_ok = gravity_ok and is_equal_approx(body.gravity_scale, GRAVITY / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
		finite = finite and Vector2(last.position).is_finite() and Vector2(last.linear_velocity).is_finite() and is_finite(float(last.angular_velocity)) and str(last.fault).is_empty()
	return {"work": work, "absorbed_work": absorbed, "peak_power": peak_power, "minimum_y": minimum_y, "maximum_y": maximum_y, "maximum_pitch": maximum_pitch, "constant_gravity": gravity_ok, "finite": finite, "pose_tail_mean_abs_speed": tail_speed_sum / maxi(1, tail_count), "last": last}

func _observe_vehicle_tick(_fixture: Dictionary, _observation: Dictionary) -> void:
	pass

func _destroy_vehicle(f: Dictionary) -> void:
	var ids: Array[int] = []
	for body: RigidBody2D in f.vehicle.bodies(): ids.append(body.get_instance_id())
	f.bridge.shutdown()
	f.vehicle.shutdown()
	f.host.free()
	var remaining: int = 0
	for id: int in ids: remaining += int(is_instance_id_valid(id))
	check(remaining == 0, "ordinary vehicle retires every owned body")

func _active_suspension() -> void:
	var f: Dictionary = _vehicle_fixture()
	await process_frame
	var settled: Dictionary = _vehicle_steps(f, {"brake": true}, 480)
	var initial_y: float = settled.last.position.y
	var crouched: Dictionary = _vehicle_steps(f, {"brake": true, "pump": true}, 180)
	check(float(crouched.last.position.y) > initial_y + 0.5, "Pump compresses actual suspension through bounded rest actuation")
	var saved: Dictionary = f.vehicle.capture_state()
	check(saved.has("raycast_actuation") and f.vehicle.can_restore_state(saved), "actual actuator rest lengths join semantic vehicle state")
	var invalid: Dictionary = saved.duplicate(true)
	invalid.raycast_actuation.rest_lengths[0] = 1000.0
	check(not f.vehicle.can_restore_state(invalid), "out-of-travel restored actuator refuses before mutation")
	var rebound: Dictionary = _vehicle_steps(f, {"brake": true}, 180)
	check(float(rebound.minimum_y) < float(crouched.last.position.y) - 0.5 and float(rebound.work) > 1.0, "Pump release does measured spring charging work and raises actual chassis")
	check(f.vehicle.restore_state(saved), "semantic vehicle restores validated rest actuation")
	check(f.vehicle.capture_state().raycast_actuation == saved.raycast_actuation, "restored rest-length and drive-target values equal saved values")
	var unweighted: Dictionary = _vehicle_steps(f, {"brake": true, "unweight": true}, 90)
	check(float(unweighted.work) > 1.0 and float(unweighted.minimum_y) < float(crouched.last.position.y) - 0.25, "Unweight performs powered extend/retract with actual support reaction")
	_vehicle_steps(f, {"brake": true}, 180)
	var kicked: Dictionary = _vehicle_steps(f, {"brake": true, "kick": true}, 90)
	check(float(kicked.work) > 1.0 and float(kicked.maximum_pitch) > 0.002, "Kick biases leading struts and creates physical pitch through support")
	var mass: float = f.vehicle.chassis_body().mass
	var ballast: Dictionary = _vehicle_steps(f, {"ballast": true, "brake": true}, 1)
	check(bool(ballast.last.ballast_refused) and is_equal_approx(f.vehicle.chassis_body().mass, mass), "ordinary ballast command cannot synthesize mass without custody")
	var maximum_power: float = 0.0
	for phase: Dictionary in [settled, crouched, rebound, unweighted, kicked]:
		check(bool(phase.constant_gravity) and bool(phase.finite), "active suspension preserves actual mass/gravity and finite motion")
		maximum_power = maxf(maximum_power, float(phase.peak_power))
	check(maximum_power <= mass * GRAVITY * 8.0 + 0.01, "all struts share finite charging and absorption power")
	f.vehicle.clear_actions()
	check(is_equal_approx(f.vehicle.effective_gravity_multiplier, 1.0), "pause/focus cancellation retains ordinary gravity")
	evidence.append({"case": "ordinary_active_suspension", "initial_y": initial_y, "crouched_y": crouched.last.position.y, "rebound_min_y": rebound.minimum_y, "unweight_min_y": unweighted.minimum_y, "kick_peak_pitch": kicked.maximum_pitch, "charged_work": float(rebound.work) + float(unweighted.work) + float(kicked.work), "maximum_power": maximum_power, "power_limit": mass * GRAVITY * 8.0, "saved_actuation": saved.raycast_actuation})
	_destroy_vehicle(f)
	await process_frame
	# A low hydraulic force rating stalls lifting instead of bypassing the cap.
	f = _vehicle_fixture(true, {"suspension_actuator_force": 10.0})
	await process_frame
	_vehicle_steps(f, {"brake": true}, 480)
	var before: Dictionary = f.vehicle.capture_state().raycast_actuation
	var overloaded: Dictionary = _vehicle_steps(f, {"unweight": true, "brake": true}, 1)
	check(int(overloaded.last.track_lab.suspension_actuator_stalled) > 0 and f.vehicle.capture_state().raycast_actuation.rest_lengths == before.rest_lengths, "under-rated active strut stalls against real static load")
	_destroy_vehicle(f)
	await process_frame

func _airborne_control() -> void:
	var final_states: Array[Dictionary] = []
	for active: bool in [false, true]:
		var f: Dictionary = _vehicle_fixture(false)
		await process_frame
		var phase: Dictionary = _vehicle_steps(f, {"drive": 1.0, "pump": active, "unweight": active, "kick": active}, 60)
		check(int(phase.last.contact_count) == 0 and float(phase.last.traction_force_model) == 0.0 and bool(phase.constant_gravity), "airborne drive/manoeuvres have no contact traction or gravity modifier")
		final_states.append({"position": phase.last.position, "velocity": phase.last.linear_velocity, "rotation": phase.last.rotation, "angular_velocity": phase.last.angular_velocity})
		_destroy_vehicle(f)
		await process_frame
	check(Vector2(final_states[0].position).distance_to(Vector2(final_states[1].position)) < 0.0001 and Vector2(final_states[0].velocity).distance_to(Vector2(final_states[1].velocity)) < 0.0001 and absf(float(final_states[0].rotation) - float(final_states[1].rotation)) < 0.0001, "matched unsupported manoeuvre and neutral chassis follow the same actual trajectory")
	evidence.append({"case": "airborne_no_bonus", "neutral": final_states[0], "active": final_states[1]})
