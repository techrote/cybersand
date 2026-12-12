extends SceneTree
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const ArticulatedVehicle = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const MechanicalBridge = preload("res://scripts/pixeltanks/pixeltanks_physics_bridge.gd")

class OnePart extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array[Dictionary]
	func bodies() -> Array[RigidBody2D]: return [body]
	func collision_rects(_index: int) -> Array[Dictionary]: return rectangles

const DT: float = 1.0 / 60.0
var failures: Array[String] = []
var checks: int = 0
var rows: Array[Dictionary] = []
var total_ticks: int = 0
var start_usec: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	start_usec = Time.get_ticks_usec()
	for id: String in Definitions.ids():
		for architecture: String in Definitions.ARCHITECTURES:
			var definition: Dictionary = Definitions.entry(id, architecture)
			check(Definitions.validate(definition).is_empty(), id + "/" + architecture + " catalogue validates")
			var wire: Variant = JSON.parse_string(JSON.stringify(Definitions.portable(definition)))
			check(wire is Dictionary and Definitions.from_portable(wire) == definition, id + " portable JSON roundtrip")
	var invalid: Dictionary = Definitions.entry("scout")
	invalid["chassis_mass"] = NAN
	check(not Definitions.validate(invalid).is_empty(), "nonfinite mass refused")
	invalid = Definitions.entry("scout")
	invalid["wheel_count"] = 32
	check(not Definitions.validate(invalid).is_empty(), "unbounded wheel population refused")
	invalid = Definitions.entry("centipede", "raycast_virtual")
	invalid["wheel_count"] = 4
	check(not Definitions.validate(invalid).is_empty(), "articulated raycast refuses more than six total contact stations")
	if not ClassDB.class_exists("RapierPhysicsServer2D"):
		check(false, "selected Rapier backend unavailable; no substitute physics qualification")
	else:
		for architecture: String in ["sampled", "suspended_wheels", "linked_tracks"]:
			await _mobility(architecture)
			await _obstacles(architecture, "stairs")
			await _obstacles(architecture, "slope")
		await _mass_and_lifecycle()
		await _coupling_geometry()
		await _drivetrain_budget()
		await _water_input_admission()
		await _dynamic_support_reaction()
		await _released_contact_characterization()
		for drop_height: float in [60.0, 120.0]:
			await _heavy_drop(drop_height)
		await _linked_track_lab()
		for architecture: String in Definitions.ARCHITECTURES:
			await _centipede(architecture)
	var report: Dictionary = {"schema_version": 1, "checks": checks, "failures": failures,
		"semantic_ticks": total_ticks, "wall_seconds": float(Time.get_ticks_usec() - start_usec) / 1000000.0,
		"architectures": rows, "backend": str(ProjectSettings.get_setting("physics/2d/physics_engine", "")),
		"godot": Engine.get_version_info(), "physical_owner_qualification": false}
	var destination: String = OS.get_environment("CYBERSAND_PIXELTANKS_TRACK_REPORT")
	if not destination.is_empty():
		var file: FileAccess = FileAccess.open(destination, FileAccess.WRITE)
		if file == null:
			check(false, "cannot write requested track report")
		else:
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("PIXELTANKS_TRACK_REPORT " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _new_fixture(architecture: String, origin: Vector2, rectangles: PackedInt32Array, model: String = "scout") -> Dictionary:
	var fixture := Node2D.new()
	root.add_child(fixture)
	var vehicle: Node2D = Vehicle.new()
	fixture.add_child(vehicle)
	var result: Error = vehicle.configure(Definitions.entry(model, architecture), origin, fixture.get_world_2d().space)
	check(result == OK, architecture + " configures real vehicle")
	var bridge: RefCounted = Bridge.new()
	if result == OK:
		result = bridge.initialize(fixture.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes())
		check(result == OK, architecture + " bridge initializes")
		if result == OK:
			check(bridge.rebuild_hard_surface_colliders_from_rectangles(rectangles) > 0, architecture + " actual terrain colliders")
	return {"fixture": fixture, "vehicle": vehicle, "bridge": bridge, "ready": result == OK}

func _step(fixture: Dictionary, input: Dictionary, count: int) -> Dictionary:
	var vehicle: Node2D = fixture.vehicle
	var bridge: RefCounted = fixture.bridge
	var last: Dictionary = {}
	for index: int in range(count):
		vehicle.advance(input, DT)
		bridge.step()
		last = vehicle.complete_step()
		total_ticks += 1
		if not Vector2(last.position).is_finite() or not Vector2(last.linear_velocity).is_finite() or not is_finite(float(last.angular_velocity)) or absf(float(last.angular_velocity)) > 200.0 or not str(last.fault).is_empty():
			check(false, "finite bounded mechanics at tick %d: %s" % [total_ticks, str(last.fault)])
			break
	return last

func _destroy(fixture: Dictionary) -> void:
	fixture.bridge.shutdown()
	fixture.vehicle.shutdown()
	check(fixture.vehicle.bodies().is_empty(), "shutdown releases all owned bodies")
	fixture.fixture.free()

func _mobility(architecture: String) -> void:
	var fixture: Dictionary = _new_fixture(architecture, Vector2(100, 130), PackedInt32Array([-2000, 180, 6000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var vehicle: Node2D = fixture.vehicle
	var started: int = Time.get_ticks_usec()
	var settled: Dictionary = _step(fixture, {}, 360)
	check(absf(float(settled.rotation)) < 0.35 and absf(Vector2(settled.linear_velocity).y) < 3.0, architecture + " settles without upright servo")
	check(float(settled.position.y) < 177.0 and float(settled.position.y) > 150.0, architecture + " supported above floor")
	var forward: Dictionary = _step(fixture, {"drive": 1.0}, 240)
	check(float(forward.position.x) - float(settled.position.x) > 12.0, architecture + " contact-driven forward traversal")
	var before_brake: float = absf(float(forward.chassis_speed))
	var stopped: Dictionary = _step(fixture, {"brake": true}, 180)
	check(absf(float(stopped.chassis_speed)) < maxf(2.0, before_brake * 0.5), architecture + " drivetrain braking")
	var reversed: Dictionary = _step(fixture, {"drive": -1.0}, 240)
	check(float(reversed.position.x) < float(stopped.position.x) - 10.0, architecture + " reverse propulsion")
	var neutral: Dictionary = _step(fixture, {"brake": true}, 180)
	var mass: float = float(neutral.mass)
	var loaded: Dictionary = _step(fixture, {"pump": true, "brake": true}, 180)
	check(is_equal_approx(float(loaded.mass), mass), architecture + " Pump keeps inertial mass")
	check(float(loaded.position.y) > float(neutral.position.y) + 0.2, architecture + " Pump compresses suspension")
	var unloaded: Dictionary = _step(fixture, {"unweight": true, "brake": true}, 240)
	check(is_equal_approx(float(unloaded.mass), mass), architecture + " Unweight keeps inertial mass")
	check(float(unloaded.position.y) < float(loaded.position.y) - 0.2, architecture + " Unweight extends suspension")
	_step(fixture, {"pump": true, "unweight": true}, 1)
	check(is_equal_approx(vehicle.effective_gravity_multiplier, 1.0), architecture + " simultaneous loading is neutral")
	vehicle.advance({"pump": true}, DT)
	vehicle.clear_actions()
	check(is_equal_approx(vehicle.effective_gravity_multiplier, 1.0), architecture + " focus/pause cancellation releases loading")
	var stress: Dictionary = _step(fixture, {"brake": true, "brace": true}, 3600)
	check(absf(float(stress.angular_velocity)) < 20.0, architecture + " sustained 3600-tick stability")
	check(vehicle.history().size() <= Vehicle.MAX_HISTORY, architecture + " bounded telemetry retention")
	var retained_acceleration: Vector2 = stress.acceleration_estimate
	var retained_history_count: int = vehicle.history().size()
	vehicle.refresh_observation()
	vehicle.refresh_observation()
	check(vehicle.observation().acceleration_estimate == retained_acceleration and vehicle.history().size() == retained_history_count, architecture + " UI reads preserve step observations")
	rows.append({"architecture": architecture, "fixture": "flat",
		"forward_distance": float(forward.position.x) - float(settled.position.x),
		"settled_x_drift": float(settled.position.x) - 100.0, "settled_angle": settled.rotation,
		"forward_speed": forward.chassis_speed, "braked_speed": stopped.chassis_speed,
		"reverse_distance": float(reversed.position.x) - float(stopped.position.x),
		"pump_sag": float(loaded.position.y) - float(neutral.position.y),
		"unweight_rise": float(loaded.position.y) - float(unloaded.position.y),
		"body_count": stress.body_count, "joint_count": stress.joint_count,
		"last_step_ms": fixture.bridge.last_step_time_ms(),
		"last_mechanics_usec": stress.mechanics_usec,
		"wall_seconds": float(Time.get_ticks_usec() - started) / 1000000.0})
	_destroy(fixture)
	await process_frame

func _obstacles(architecture: String, kind: String) -> void:
	var rectangles := PackedInt32Array([-1000, 180, 4000, 64])
	if kind == "stairs":
		for index: int in range(6):
			rectangles.append_array(PackedInt32Array([170 + index * 24, 180 - (index + 1) * 4, 24, (index + 1) * 4]))
		rectangles.append_array(PackedInt32Array([314, 156, 200, 24]))
	else:
		for index: int in range(40):
			rectangles.append_array(PackedInt32Array([160 + index * 5, 180 - index, 5, index + 1]))
		rectangles.append_array(PackedInt32Array([360, 140, 200, 40]))
	var fixture: Dictionary = _new_fixture(architecture, Vector2(100, 140), rectangles)
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var settled: Dictionary = _step(fixture, {}, 240)
	var final: Dictionary = _step(fixture, {"drive": 0.75}, 720)
	if architecture == "sampled":
		check(float(final.position.x) > 170.0, architecture + " " + kind + " enters obstacle")
	var cleared: bool = float(final.position.x) > (330.0 if kind == "stairs" else 375.0)
	# Production clearance is a strict gate. Experimental physical wheels retain
	# observed noncompletion as a mechanical limit, separately from solver faults.
	if architecture == "sampled":
		check(cleared, architecture + " " + kind + " clears fixture")
	else:
		check(float(final.position.x) > float(settled.position.x) + 10.0, architecture + " makes contact-driven obstacle approach")
	rows.append({"architecture": architecture, "fixture": kind, "cleared": cleared,
		"qualification_role": "production_clearance_gate" if architecture == "sampled" else "experimental_obstacle_characterization",
		"clearance_target_x": 330.0 if kind == "stairs" else 375.0,
		"distance": float(final.position.x) - float(settled.position.x),
		"final_x": final.position.x, "final_y": final.position.y,
		"final_angle": final.rotation, "body_count": final.body_count,
		"joint_count": final.joint_count, "slip": final.slip_ratio,
		"speed": final.chassis_speed, "motor_torque": final.motor_torque,
		"wheel_observations": fixture.vehicle.wheel_contacts(),
		"last_step_ms": fixture.bridge.last_step_time_ms()})
	_destroy(fixture)
	await process_frame

func _angular_momentum(body: RigidBody2D) -> float:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	return body.inertia * omega + (pose * body.center_of_mass).cross(velocity * body.mass)

func _mass_and_lifecycle() -> void:
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, 140), PackedInt32Array([-1000, 180, 4000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var vehicle: Node2D = fixture.vehicle
	var chassis: RigidBody2D = vehicle.chassis_body()
	var dry: float = chassis.mass
	check(vehicle.set_ballast(3.0), "actual ballast admitted")
	check(is_equal_approx(chassis.mass, dry + 3.0), "ballast changes actual inertial mass")
	check(vehicle.set_trim(0.7) and chassis.center_of_mass.x > 0.0, "trim changes COM")
	var mass_before: float = chassis.mass
	check(not vehicle.set_ballast(NAN) and not vehicle.set_trim(INF), "nonfinite live mass controls refused")
	check(is_equal_approx(chassis.mass, mass_before), "refused mass update leaves body unchanged")
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.2, Vector2(100, 120)))
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(12, -3))
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 1.2)
	var momentum_before: Vector2 = Vector2(12, -3) * chassis.mass
	var angular_before: float = _angular_momentum(chassis)
	check(vehicle.release_ballast(), "Drop Weight creates independent rigid body")
	var bodies: Array[RigidBody2D] = vehicle.bodies()
	var momentum_after := Vector2.ZERO
	var angular_after: float = 0.0
	for body: RigidBody2D in bodies:
		momentum_after += Vector2(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)) * body.mass
		angular_after += _angular_momentum(body)
	check(momentum_after.distance_to(momentum_before) < 0.01, "payload split preserves linear momentum")
	check(absf(angular_after - angular_before) < 0.5, "payload split preserves angular momentum")
	var released: RigidBody2D = bodies[-1]
	var ordinary_gravity: float = released.gravity_scale
	vehicle.advance({"pump": true}, DT)
	check(is_equal_approx(released.gravity_scale, ordinary_gravity), "Pump excludes detached payload")
	check(chassis.gravity_scale > released.gravity_scale, "Pump still affects retained chassis")
	var attached: Array[RigidBody2D] = [released]
	vehicle.register_equipment_bodies(attached)
	check(is_equal_approx(released.gravity_scale, chassis.gravity_scale), "lifting attached payload shares assembly loading")
	var no_equipment: Array[RigidBody2D] = []
	vehicle.register_equipment_bodies(no_equipment)
	check(is_equal_approx(released.gravity_scale, ordinary_gravity), "detaching during Pump restores payload gravity")
	_equipment_filter_ownership(vehicle, fixture.fixture, released)
	var saved: Dictionary = vehicle.capture_state()
	check(not saved.has("pump") and not saved.has("unweight"), "save excludes transient held controls")
	var roundtrip: Variant = JSON.parse_string(JSON.stringify(saved))
	check(roundtrip is Dictionary and vehicle.restore_state(roundtrip), "mechanical state JSON restores")
	check(is_equal_approx(vehicle.effective_gravity_multiplier, 1.0), "restore clears held gravity controls")
	var fresh: Node2D = Vehicle.new()
	fixture.fixture.add_child(fresh)
	check(fresh.configure(vehicle.definition, Vector2(100, 100), fixture.fixture.get_world_2d().space) == OK, "fresh payload restore owner configures")
	check(fresh.restore_state(roundtrip), "released payload reconstructs into fresh owner")
	check(fresh.bodies().size() == vehicle.bodies().size(), "fresh payload restore creates exact owned body population")
	if fresh.bodies().size() == vehicle.bodies().size():
		check(is_equal_approx(fresh.bodies()[-1].mass, released.mass), "fresh payload restores actual released mass")
	fresh.shutdown()
	check(fresh.bodies().is_empty(), "fresh payload restore shutdown releases every body")
	fresh.free()
	var bad: Dictionary = vehicle.capture_state()
	bad.parts[0].state[0] = INF
	var before: Transform2D = PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(not vehicle.restore_state(bad), "nonfinite persisted pose refused")
	check(PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM) == before, "invalid restore performs no partial mutation")
	var wrong_mass: Dictionary = vehicle.capture_state()
	wrong_mass.parts[0].mass = float(wrong_mass.parts[0].mass) + 1.0
	check(not vehicle.restore_state(wrong_mass), "persisted retained mass must agree with authored ballast properties")
	var wrong_owner: Dictionary = vehicle.capture_state()
	wrong_owner.parts[0].released = true
	check(not vehicle.restore_state(wrong_owner), "persisted part cannot change retained versus released ownership")
	var wrong_payload: Dictionary = vehicle.capture_state()
	wrong_payload.parts[-1].mass = float(wrong_payload.parts[-1].mass) + 0.5
	check(not vehicle.restore_state(wrong_payload), "in-place restore cannot silently change existing payload mass")
	var too_many: Dictionary = vehicle.capture_state()
	while too_many.parts.size() <= 1 + Vehicle.MAX_RELEASED_PAYLOADS:
		too_many.parts.append(too_many.parts[-1].duplicate(true))
	check(not vehicle.restore_state(too_many), "restoration enforces total four-payload bound across repeated calls")
	check(vehicle.bodies().size() == bodies.size(), "refused payload reconstruction leaves population unchanged")
	check(PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM) == before, "all malformed ownership/mass restores are atomic")
	_maximum_authored_mass_restore(fixture.fixture)
	_destroy(fixture)
	await process_frame
	for cycle: int in range(8):
		var repeated: Dictionary = _new_fixture("suspended_wheels" if cycle % 2 else "sampled", Vector2(100, 140), PackedInt32Array([-1000, 180, 4000, 32]))
		if repeated.ready:
			_step(repeated, {}, 60)
			check(repeated.vehicle.bodies().size() == (5 if cycle % 2 else 1), "repeat lifecycle exact body count")
		_destroy(repeated)
		await process_frame

func _linked_track_lab() -> void:
	var fixture: Dictionary = _new_fixture("linked_tracks", Vector2(100, 130), PackedInt32Array([-2000, 180, 6000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var initial: Dictionary = fixture.vehicle.refresh_observation()
	check(int(initial.body_count) == 29 and int(initial.joint_count) == 28, "linked belt has 24 physical links and 24 pin constraints")
	var maximum_error: float = 0.0
	var outside_seen: int = 0
	var completed: int = 0
	var final: Dictionary = initial
	var finite: bool = true
	var started: int = Time.get_ticks_usec()
	for index: int in range(2400):
		var input: Dictionary = {"drive": 0.35 if index >= 240 and index < 1500 else 0.0,
			"brake": index >= 1500, "pump": index >= 1800 and index < 1980,
			"unweight": index >= 2100 and index < 2280}
		final = _step(fixture, input, 1)
		completed += 1
		var lab: Dictionary = final.get("track_lab", {})
		maximum_error = maxf(maximum_error, float(lab.get("maximum_anchor_error", INF)))
		outside_seen = maxi(outside_seen, int(lab.get("wheel_outside_loop_count", 0)))
		for body: RigidBody2D in fixture.vehicle.bodies():
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			if not pose.is_finite() or not velocity.is_finite() or velocity.length() > 5000.0:
				finite = false
				break
		if not finite: break
	check(finite, "linked-track laboratory all body states finite and bounded")
	check(maximum_error < 4.0, "linked-track pin anchors retain bounded error")
	rows.append({"architecture": "linked_tracks", "fixture": "bounded_lab", "semantic_ticks": completed,
		"body_count": final.body_count, "joint_count": final.joint_count,
		"distance": float(final.position.x) - float(initial.position.x),
		"maximum_anchor_error": maximum_error, "wheel_outside_loop_count_peak": outside_seen,
		"finite": finite, "wall_seconds": float(Time.get_ticks_usec() - started)/1000000.0,
		"role": "experimental friction-driven belt; derailment is a retained mechanical outcome"})
	_destroy(fixture)
	await process_frame

func _coupling_geometry() -> void:
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, 100), PackedInt32Array([-1000, 180, 4000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	fixture.bridge.shutdown()
	var bridge: RefCounted = MechanicalBridge.new()
	fixture["bridge"] = bridge
	var vehicle: Node2D = fixture.vehicle
	var chassis: RigidBody2D = vehicle.chassis_body()
	var initialized: Error = bridge.initialize(fixture.fixture.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes())
	check(initialized == OK, "mechanical COM bridge initializes")
	if initialized != OK:
		_destroy(fixture)
		return
	var owner := OnePart.new()
	owner.body = chassis
	owner.rectangles = vehicle.collision_rects(0)
	check(bridge.configure_hydromechanics(0, {"density": 0.02, "drag": 1.0, "slam": 1.0}, Vector2(-18, 6)) == OK, "hydro profile admitted before response session")
	var admitted: Error = bridge.configure_instances(
		[{"instance_id": 901, "workbench_options": {"budget": 20.0, "response": "LA-SELECTIVE"}}],
		[owner], 7)
	check(admitted == OK, "mechanical bridge creates one response owner")
	check(bridge.configure_hydromechanics(0, {"density": 0.02, "drag": 1.0, "slam": 1.0}, Vector2.ZERO) != OK, "live hydro profile topology change refused")
	if admitted != OK:
		_destroy(fixture)
		return
	await process_frame
	var drives: Array[bool] = [false]
	check(vehicle.set_ballast(3.0) and vehicle.set_trim(0.7), "custom COM applied before preview")
	var pose := Transform2D(0.4, Vector2(100, 100))
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
	var preview: Dictionary = bridge.preview_sample(drives)
	check(not preview.is_empty(), "custom COM occupancy preview packs")
	if preview.is_empty():
		_destroy(fixture)
		return
	var serial: int = int(preview.states[10])
	check(bridge.sampled_pose(901, serial).is_empty(), "occupancy preview grants no response history")
	var again: Dictionary = bridge.preview_sample(drives)
	check(not again.is_empty() and int(again.states[10]) == serial, "repeated occupancy preview consumes no serial")
	check(vehicle.set_ballast(1.0), "tool-boundary dynamic mass admitted")
	var sample: Dictionary = bridge.pack_sample(drives)
	check(not sample.is_empty(), "post-tool dynamic mass final sample packs")
	if sample.is_empty():
		_destroy(fixture)
		return
	check(int(sample.states[10]) == serial and not bridge.sampled_pose(901, serial).is_empty(), "final sample alone consumes preview serial")
	check(is_equal_approx(float(sample.states[9]), chassis.mass) and not is_equal_approx(float(preview.states[9]), float(sample.states[9])), "final sample reads new actual inertial mass")
	var com := Vector2(float(sample.states[12]), float(sample.states[13]))
	var local_center := Vector2(float(sample.geometry[0]), float(sample.geometry[1]))
	var reconstructed: Vector2 = com + local_center.rotated(float(sample.states[3]))
	var shape_center := Vector2(float(sample.states[1]), float(sample.states[2]))
	check(reconstructed.distance_to(shape_center) < 0.0001, "native COM-relative geometry reconstructs world shape center")
	check(Vector2(sample.bodies[0].hydromechanical_probe) + Vector2(sample.bodies[0].hydromechanical_com_offset) == Vector2(-18, 6), "hydro probe stays at authored mount through COM changes")
	check(shape_center.distance_to(pose.origin) < 0.0001, "trim does not move authored collision geometry")
	check(com.distance_to(shape_center) > 0.1, "witness exercises nonzero physical COM offset")
	check(is_equal_approx(float(sample.states[11]), chassis.inertia), "final sample uses updated moment of inertia")
	var next_preview: Dictionary = bridge.preview_sample(drives)
	check(int(next_preview.states[10]) == serial + 1, "next occupancy preview advances only provisionally")
	check(not bridge.sampled_pose(901, serial).is_empty(), "preview preserves prior admitted history")
	var bad_drives: Array[bool] = []
	check(bridge.preview_sample(bad_drives).is_empty(), "invalid preview layout refused")
	var next_final: Dictionary = bridge.pack_sample(drives)
	check(int(next_final.states[10]) == serial + 1, "refused preview cannot consume serial")
	rows.append({"architecture": "sampled", "fixture": "dynamic_com_coupling", "preview_mass": preview.states[9],
		"final_mass": sample.states[9], "local_com_offset": [local_center.x, local_center.y],
		"reconstruction_error": reconstructed.distance_to(shape_center), "sample_serial": serial})
	_destroy(fixture)
	await process_frame

func _drivetrain_budget() -> void:
	var fixture: Dictionary = _new_fixture("suspended_wheels", Vector2(100, 140), PackedInt32Array([-1000, 180, 4000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	_step(fixture, {}, 240)
	var vehicle: Node2D = fixture.vehicle
	var bodies: Array[RigidBody2D] = vehicle.bodies()
	var target: float = float(vehicle.definition.target_speed) / float(vehicle.definition.wheel_radius)
	var chassis_omega: float = float(PhysicsServer2D.body_get_state(bodies[0].get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	# Controlled initial wheel speeds isolate torque sharing. Runtime propulsion
	# still uses only the actual motor torque impulses and contact forces.
	for index: int in range(1, bodies.size()):
		PhysicsServer2D.body_set_state(bodies[index].get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, chassis_omega + (0.0 if index == bodies.size()-1 else target))
	vehicle.advance({"drive": 1.0}, DT)
	var contacts: Array[Dictionary] = vehicle.wheel_contacts()
	var torque_sum: float = 0.0
	for row: Dictionary in contacts: torque_sum += absf(float(row.get("motor_torque", 0.0)))
	var limit: float = float(vehicle.definition.drive_torque)
	check(torque_sum <= limit + 0.001, "shared physical drivetrain respects total torque budget")
	check(float(contacts[-1].motor_torque) > limit / float(contacts.size()), "obstructed wheel can use unused drivetrain torque")
	fixture.bridge.step()
	vehicle.complete_step()
	total_ticks += 1
	var greatest_ratio: float = 0.0
	for index: int in range(180):
		var input: Dictionary = {"drive": 1.0 if index < 100 else 0.0,
			"kick": index < 20, "brake": index >= 100}
		var state: Dictionary = _step(fixture, input, 1)
		torque_sum = 0.0
		for row: Dictionary in vehicle.wheel_contacts(): torque_sum += absf(float(row.get("motor_torque", 0.0)))
		var cap: float = limit * (1.8 if bool(state.get("kick_active", false)) else 1.0) * (1.6 if index >= 100 else 1.0)
		greatest_ratio = maxf(greatest_ratio, torque_sum / cap)
	check(greatest_ratio <= 1.0001, "Kick and braking preserve bounded total torque")
	rows.append({"architecture": "suspended_wheels", "fixture": "shared_drivetrain",
		"maximum_budget_ratio": greatest_ratio, "ordinary_torque_limit": limit,
		"allocation": "speed-error demand, normalized absolute total"})
	_destroy(fixture)
	await process_frame

func _centipede(architecture: String) -> void:
	var ticks_before: int = total_ticks
	var fixture_node := Node2D.new()
	root.add_child(fixture_node)
	var vehicle: Node2D = ArticulatedVehicle.new()
	fixture_node.add_child(vehicle)
	var definition: Dictionary = Definitions.entry("centipede", architecture)
	var configured: Error = vehicle.configure(definition, Vector2(100, 140), fixture_node.get_world_2d().space)
	check(configured == OK, architecture + " articulated two-section vehicle configures")
	var bridge: RefCounted = Bridge.new()
	var admitted: Error = bridge.initialize(fixture_node.get_world_2d().space, vehicle.bodies(), vehicle.body_sizes()) if configured == OK else configured
	check(admitted == OK, architecture + " articulated flattened body map initializes")
	var fixture: Dictionary = {"fixture": fixture_node, "vehicle": vehicle, "bridge": bridge, "ready": admitted == OK}
	if not fixture.ready:
		_destroy(fixture)
		return
	check(bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-1000,200,4000,64,-1000,180,1160,20])) > 0, "articulated descent terrain installs")
	await process_frame
	var settled: Dictionary = _step(fixture, {}, 240)
	var expected_bodies: int = 2 if architecture in ["sampled", "raycast_virtual"] else 10 if architecture == "suspended_wheels" else 58
	var expected_joints: int = 1 if architecture in ["sampled", "raycast_virtual"] else 9 if architecture == "suspended_wheels" else 57
	check(vehicle.bodies().size() == expected_bodies and int(settled.joint_count) == expected_joints, architecture + " articulated exact bodies and constraints")
	var start_x: float = float(settled.position.x)
	var maximum_angle: float = 0.0
	var maximum_anchor_error: float = 0.0
	var all_finite: bool = true
	var final: Dictionary = settled
	var started: int = Time.get_ticks_usec()

	for tick: int in range(720):
		final = _step(fixture, {"drive": 0.7}, 1)
		var joint: Dictionary = vehicle.articulation_observation()
		maximum_angle = maxf(maximum_angle, absf(float(joint.angle)))
		maximum_anchor_error = maxf(maximum_anchor_error, float(joint.anchor_error))
		for body: RigidBody2D in vehicle.bodies():
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
			var speed: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			if not pose.is_finite() or not speed.is_finite() or speed.length() > 5000.0:
				all_finite = false
				break
		if not all_finite: break
	check(all_finite, architecture + " all articulated bodies remain finite")
	check(float(final.position.x) > start_x + 20.0, architecture + " two-section propulsion makes progress")
	check(maximum_anchor_error < 3.0, architecture + " articulation hinge retains bounded anchor error")
	check(maximum_angle <= float(definition.articulation_limit) + 0.20, architecture + " articulation respects finite angular limits")
	if architecture == "sampled": check(maximum_angle > 0.05, "production articulated chassis visibly conforms to descent")
	if architecture == "raycast_virtual":
		var contacts: Array[Dictionary] = vehicle.raycast_contact_rows()
		var station_ids: Dictionary = {}
		var contact_ids: Dictionary = {}
		var normal_sum: float = 0.0
		for row: Dictionary in contacts:
			station_ids[int(row.station)] = true
			contact_ids[int(row.contact_id)] = true
			normal_sum += float(row.normal_load)
		check(contacts.size() == 12 and station_ids.size() == 6 and contact_ids.size() == 12, "articulated raycast publishes exactly six uniquely identified paired stations")
		check(station_ids.has(0) and station_ids.has(5) and contact_ids.has(0) and contact_ids.has(11), "articulated contact IDs are contiguous within existing projection capacity")
		check(is_equal_approx(normal_sum, float(final.normal_load_estimate)), "paired row loads sum once across both physically supported sections")
		check(is_equal_approx(float(final.track_lab.section_local_mass[0]) + float(final.track_lab.section_local_mass[1]), float(final.mass)), "grade and actuator budgets count each section's real mass once")
	var mass_before: float = float(final.mass)
	var loaded: Dictionary = _step(fixture, {"pump": true, "brake": true, "brace": true}, 180)
	var loading_shared: bool = true
	for body: RigidBody2D in vehicle.assembly_bodies():
		loading_shared = loading_shared and is_equal_approx(body.gravity_scale, vehicle.chassis_body().gravity_scale)
	check(loading_shared and is_equal_approx(float(loaded.mass), mass_before), architecture + " Pump loads complete articulated assembly without inertial mass change")
	_step(fixture, {"unweight": true, "brake": true}, 120)
	var neutral: Dictionary = _step(fixture, {"pump": true, "unweight": true, "brake": true}, 60)
	check(is_equal_approx(float(neutral.effective_gravity_multiplier), 1.0), architecture + " articulated simultaneous loading neutral")

	check(vehicle.set_ballast(1.0) and vehicle.set_trim(0.5), architecture + " articulated lead ballast and trim admitted")
	check(vehicle.release_ballast(), architecture + " articulated payload releases as independent body")
	check(vehicle.bodies().size() == expected_bodies + 1, architecture + " articulation retains exact released payload ownership")
	var saved: Variant = JSON.parse_string(JSON.stringify(vehicle.capture_state()))
	var fresh: Node2D = ArticulatedVehicle.new()
	fixture_node.add_child(fresh)
	check(fresh.configure(definition, Vector2(100, 140), fixture_node.get_world_2d().space) == OK, architecture + " fresh articulated restore owner configures")
	check(saved is Dictionary and fresh.restore_state(saved), architecture + " complete articulated assembly JSON restores")
	check(fresh.bodies().size() == expected_bodies + 1, architecture + " restored articulation includes released payload")
	var before: Transform2D = PhysicsServer2D.body_get_state(fresh.chassis_body().get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var invalid: Dictionary = fresh.capture_state()
	invalid.rear_section.parts[0].state[0] = NAN
	check(not fresh.restore_state(invalid), "invalid rear section refuses complete restore")
	check(PhysicsServer2D.body_get_state(fresh.chassis_body().get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM) == before, "invalid rear section cannot partially mutate lead chassis")
	fresh.shutdown()
	check(fresh.bodies().is_empty(), architecture + " restored two-section shutdown retires all bodies")
	fresh.free()
	rows.append({"architecture": architecture, "fixture": "centipede_descent",
		"body_count": expected_bodies, "joint_count": expected_joints,
		"distance": float(final.position.x) - start_x, "max_articulation_angle": maximum_angle,
		"maximum_anchor_error": maximum_anchor_error, "all_bodies_finite": all_finite,
		"wall_seconds": float(Time.get_ticks_usec() - started)/1000000.0,
		"ballast_scope": "lead section", "semantic_ticks": total_ticks - ticks_before})
	_destroy(fixture)
	await process_frame

func _water_input_admission() -> void:
	# Protocol guard witness only. Native Water forces and material conservation
	# are exercised separately by test_amphibian.gd against the actual World.
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, 100), PackedInt32Array([-1000, 400, 4000, 32]), "amphibian")
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var vehicle: Node2D = fixture.vehicle
	var chassis: RigidBody2D = vehicle.chassis_body()
	var before: Vector2 = PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var dry := {"accepted": true, "sample": 1, "session": 99, "propulsor_wetness": 0.0, "mean_flow": Vector2.ZERO}
	check(vehicle.apply_water_drive({"drive": 1.0}, DT, dry), "accepted dry fluid receipt is inspectable")
	check(PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY) == before, "dry propulsor applies no impulse")
	var duplicate: Dictionary = dry.duplicate()
	duplicate["propulsor_wetness"] = 1.0
	check(not vehicle.apply_water_drive({"drive": 1.0}, DT, duplicate), "same native sample cannot apply water drive twice")
	var malformed: Dictionary = duplicate.duplicate()
	malformed["sample"] = 2
	malformed["propulsor_wetness"] = NAN
	check(not vehicle.apply_water_drive({"drive": 1.0}, DT, malformed), "nonfinite fluid receipt refused")
	var wet: Dictionary = duplicate.duplicate()
	wet["sample"] = 2
	check(vehicle.apply_water_drive({"drive": 1.0}, DT, wet), "new accepted wet receipt drives actual body")
	var after: Vector2 = PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	check(after.x > before.x and after.is_finite(), "wet propulsion uses finite actual impulse")
	var force: float = float(vehicle.refresh_observation().water.thrust_force)
	check(absf(force) <= float(vehicle.definition.water_propulsor.maximum_force), "water drive respects force limit")
	var partial: Dictionary = wet.duplicate()
	partial["sample"] = 3
	partial["propulsor_wetness"] = 0.25
	check(vehicle.apply_water_drive({"drive": 1.0}, DT, partial), "partial wet footprint admitted")
	check(absf(float(vehicle.refresh_observation().water.thrust_force)) <= float(vehicle.definition.water_propulsor.maximum_force) * 0.25 + 0.0001, "partial wetness scales available thrust")
	vehicle.clear_actions()
	check(not bool(vehicle.refresh_observation().water.control_active), "pause/action clear retires water control display")
	rows.append({"architecture": "sampled", "fixture": "water_input_admission",
		"scope": "synthetic receipt guards; actual native land-water-land is separate",
		"dry_impulse": 0.0, "wet_velocity_increment": after.x - before.x, "wet_thrust_force": force})
	_destroy(fixture)
	await process_frame

func _dynamic_support_reaction() -> void:
	# Real movable support, no native terrain and no scripted replacement force.
	# Compare immediately before/after one command, before gravity/solver step.
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, 160), PackedInt32Array([-1000, 400, 4000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	var platform := RigidBody2D.new()
	platform.position = Vector2(110, 175)
	platform.mass = 8.0
	platform.gravity_scale = 156.0 / 980.0
	platform.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	platform.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	platform.linear_damp = 0.0
	platform.angular_damp = 0.0
	platform.collision_layer = 1
	platform.collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(120, 10)
	var collider := CollisionShape2D.new()
	collider.position = Vector2(7, 0)
	collider.shape = shape
	platform.add_child(collider)
	fixture.fixture.add_child(platform)
	await process_frame
	fixture.bridge.step()
	total_ticks += 1
	fixture.vehicle.advance({"drive": 1.0}, DT)
	fixture.bridge.step()
	fixture.vehicle.complete_step()
	total_ticks += 1
	var bodies: Array[RigidBody2D] = [fixture.vehicle.chassis_body(), platform]
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(platform.get_rid())
	check(direct != null and absf(direct.center_of_mass_local.x - 7.0) < 0.001, "dynamic support uses actual automatic offset COM")
	var before: Dictionary = _pair_momentum(bodies, Vector2(100, 175))
	var platform_before: Vector2 = PhysicsServer2D.body_get_state(platform.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	fixture.vehicle.advance({"drive": 1.0}, DT)
	var after: Dictionary = _pair_momentum(bodies, Vector2(100, 175))
	var platform_after: Vector2 = PhysicsServer2D.body_get_state(platform.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var linear_error: float = Vector2(after.linear - before.linear).length()
	var angular_error: float = absf(float(after.angular) - float(before.angular))
	var state: Dictionary = fixture.vehicle.refresh_observation()
	var dynamic_contacts: int = 0
	for row: Dictionary in state.wheels:
		if bool(row.get("dynamic_support", false)) and bool(row.contact): dynamic_contacts += 1
	check(dynamic_contacts >= 2, "sampled suspension actually contacts independent dynamic support")
	check(platform_after.y > platform_before.y, "vehicle loading pushes independent support downward")
	check(platform_after.x < platform_before.x, "traction gives support the opposite horizontal impulse")
	check(linear_error < 0.0005, "paired dynamic support conserves linear momentum before integration")
	check(angular_error < 0.02, "paired same-point impulses conserve angular momentum before integration")
	fixture.bridge.step()
	fixture.vehicle.complete_step()
	total_ticks += 1
	rows.append({"architecture": "sampled", "fixture": "dynamic_support_reaction",
		"dynamic_contacts": dynamic_contacts, "linear_momentum_error": linear_error,
		"angular_momentum_error": angular_error,
		"platform_velocity_change": platform_after - platform_before,
		"scope": "actual Rapier movable support with offset automatic COM; one pre-integration command"})
	_destroy(fixture)
	await process_frame

func _pair_momentum(parts: Array[RigidBody2D], origin: Vector2) -> Dictionary:
	var linear := Vector2.ZERO
	var angular: float = 0.0
	for body: RigidBody2D in parts:
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var mass: float = body.mass
		# A newly added body can have zero cached inverse inertia before its
		# first server integration. Explicit authored inertia is authoritative;
		# AUTO shapes use the already initialized direct-state measurement.
		var inertia: float = body.inertia if body.inertia > 0.0 else 1.0 / direct.inverse_inertia
		var momentum: Vector2 = velocity * mass
		linear += momentum
		angular += inertia * omega + (pose * direct.center_of_mass_local - origin).cross(momentum)
	return {"linear": linear, "angular": angular}

func _maximum_authored_mass_restore(owner: Node2D) -> void:
	# Configuration and persistence witness, not a claim that every spring
	# configuration supports the maximum allowed mass during traversal.
	var definition: Dictionary = Definitions.entry("scout")
	definition.chassis_mass = float(Definitions.BOUNDS.chassis_mass.y)
	definition.ballast_capacity = float(Definitions.BOUNDS.ballast_capacity.y)
	var heavy: Node2D = Vehicle.new()
	owner.add_child(heavy)
	check(heavy.configure(definition, Vector2(200, 100), owner.get_world_2d().space) == OK, "maximum authored dry mass configures")
	check(heavy.set_ballast(float(definition.ballast_capacity)), "maximum allowed ballast changes actual mass")
	var saved: Variant = JSON.parse_string(JSON.stringify(heavy.capture_state()))
	var restored: Node2D = Vehicle.new()
	owner.add_child(restored)
	check(restored.configure(definition, Vector2(200, 100), owner.get_world_2d().space) == OK, "fresh maximum-mass owner configures")
	check(saved is Dictionary and restored.restore_state(saved), "valid maximum dry plus ballast mass roundtrips")
	var expected: float = float(definition.chassis_mass) + float(definition.ballast_capacity)
	check(is_equal_approx(restored.chassis_body().mass, expected) and is_finite(restored.chassis_body().inertia), "restored actual mass and inertia retain maximum authored configuration")
	rows.append({"architecture": "sampled", "fixture": "maximum_mass_persistence",
		"dry_mass": definition.chassis_mass, "ballast": definition.ballast_capacity,
		"restored_mass": restored.chassis_body().mass, "expected_mass": expected,
		"scope": "actual Rapier mass properties and fresh JSON restoration; no traversal stability claim"})
	heavy.shutdown()
	restored.shutdown()
	check(heavy.bodies().is_empty() and restored.bodies().is_empty(), "maximum-mass owners fully destroy")
	heavy.free()
	restored.free()

func _released_contact_characterization() -> void:
	# Remove external gravity and drive to isolate the production mass split's
	# first contact transition. This measures solver overlap correction; it is
	# not a new force or a surrogate implementation of Drop Weight.
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, 100), PackedInt32Array([-1000, 400, 4000, 32]))
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var vehicle: Node2D = fixture.vehicle
	check(vehicle.set_ballast(3.0) and vehicle.set_trim(0.7) and vehicle.release_ballast(), "release-contact fixture uses actual ballast split")
	var parts: Array[RigidBody2D] = vehicle.bodies()
	if parts.size() != 2:
		check(false, "release-contact fixture owns exactly retained chassis and payload")
		_destroy(fixture)
		return
	for body: RigidBody2D in parts:
		body.gravity_scale = 0.0
		body.linear_damp = 0.0
		body.angular_damp = 0.0
	var initial_poses: Array[Transform2D] = []
	for body: RigidBody2D in parts:
		initial_poses.append(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM))
	var momentum_before: Dictionary = _pair_momentum(parts, Vector2(100, 100))
	var initial_overlap: float = _release_overlap_area(parts, vehicle.body_sizes())
	var maximum_speed: float = 0.0
	var peak_energy: float = 0.0
	var finite: bool = true
	var trace: Array = []
	for tick_index: int in range(30):
		fixture.bridge.step()
		vehicle.complete_step()
		total_ticks += 1
		var energy: float = 0.0
		for body: RigidBody2D in parts:
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			var omega: float = float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
			finite = finite and pose.is_finite() and velocity.is_finite() and is_finite(omega)
			maximum_speed = maxf(maximum_speed, velocity.length())
			energy += 0.5 * body.mass * velocity.length_squared() + 0.5 * body.inertia * omega * omega
		peak_energy = maxf(peak_energy, energy)
		if tick_index % 5 == 0:
			trace.append({"tick": tick_index + 1, "overlap_aabb_area": _release_overlap_area(parts, vehicle.body_sizes()), "kinetic_energy": energy})
	var final_chassis: Transform2D = PhysicsServer2D.body_get_state(parts[0].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var final_payload: Transform2D = PhysicsServer2D.body_get_state(parts[1].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var momentum_after: Dictionary = _pair_momentum(parts, Vector2(100, 100))
	check(finite, "actual post-release contact remains finite")
	var linear_error: float = Vector2(momentum_after.linear - momentum_before.linear).length()
	var angular_error: float = absf(float(momentum_after.angular) - float(momentum_before.angular))
	check(is_finite(linear_error) and is_finite(angular_error) and linear_error < 0.0005 and angular_error < 0.02, "post-release momentum observer is finite and conserved")
	check(initial_overlap == 0.0 and _release_overlap_area(parts, vehicle.body_sizes()) == 0.0, "roof-mounted ballast releases with a physical hull gap")
	check(maximum_speed < 0.00001 and peak_energy < 0.00000001, "zero-gravity release adds no overlap-correction launch energy")
	rows.append({"architecture": "sampled", "fixture": "released_contact_characterization",
		"semantic_ticks": 30, "scope": "actual zero-gravity post-split Rapier contact; roof-mounted mass split",
		"initial_overlap_aabb_area": initial_overlap,
		"final_overlap_aabb_area": _release_overlap_area(parts, vehicle.body_sizes()),
		"chassis_displacement": final_chassis.origin - initial_poses[0].origin,
		"payload_displacement": final_payload.origin - initial_poses[1].origin,
		"maximum_linear_speed": maximum_speed, "peak_kinetic_energy": peak_energy,
		"linear_momentum_error": linear_error,
		"angular_momentum_error": angular_error,
		"trace": trace})
	_destroy(fixture)
	await process_frame

func _release_overlap_area(parts: Array[RigidBody2D], sizes: PackedVector2Array) -> float:
	var bounds: Array[Rect2] = []
	for index: int in range(2):
		var pose: Transform2D = PhysicsServer2D.body_get_state(parts[index].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var half: Vector2 = sizes[index] * 0.5
		var extent := Vector2(absf(pose.x.x) * half.x + absf(pose.y.x) * half.y,
			absf(pose.x.y) * half.x + absf(pose.y.y) * half.y)
		bounds.append(Rect2(pose.origin - extent, extent * 2.0))
	return bounds[0].intersection(bounds[1]).get_area() if bounds[0].intersects(bounds[1]) else 0.0

func _heavy_drop(drop_height: float) -> void:
	var floor_y: float = 300.0
	var fixture: Dictionary = _new_fixture("sampled", Vector2(100, floor_y - drop_height),
		PackedInt32Array([-1000, int(floor_y), 4000, 32]), "mammoth")
	if not fixture.ready:
		_destroy(fixture)
		return
	await process_frame
	var maximum_speed: float = 0.0
	var maximum_compression: float = 0.0
	var hull_contact_ticks: int = 0
	var supported_tail_ticks: int = 0
	var tail_load_sum: float = 0.0
	var tail_vertical_speed_peak: float = 0.0
	var first_support: int = -1
	var first_hull_contact: int = -1
	var at_180: Dictionary = {}
	var trace: Array = []
	var final: Dictionary = {}
	var finite: bool = true
	var executed_ticks: int = 0
	var tail_samples: int = 0
	for index: int in range(600):
		fixture.vehicle.advance({}, DT)
		fixture.bridge.step()
		final = fixture.vehicle.complete_step()
		total_ticks += 1
		executed_ticks += 1
		var velocity: Vector2 = final.linear_velocity
		finite = finite and Vector2(final.position).is_finite() and velocity.is_finite() and is_finite(float(final.angular_velocity)) and str(final.fault).is_empty()
		if not finite: break
		maximum_speed = maxf(maximum_speed, velocity.length())
		for wheel: Dictionary in final.wheels:
			maximum_compression = maxf(maximum_compression, float(wheel.compression))
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(fixture.vehicle.chassis_body().get_rid())
		var hull_contacts: int = direct.get_contact_count()
		if hull_contacts > 0:
			hull_contact_ticks += 1
			if first_hull_contact < 0: first_hull_contact = index + 1
		if int(final.contact_count) > 0 and first_support < 0: first_support = index + 1
		if index == 179:
			at_180 = {"position": final.position, "velocity": final.linear_velocity,
				"support_count": final.contact_count, "hull_contact_points": hull_contacts,
				"normal_load_estimate": final.normal_load_estimate, "wheels": final.wheels}
		if index >= 480:
			tail_samples += 1
			if int(final.contact_count) > 0: supported_tail_ticks += 1
			tail_load_sum += float(final.normal_load_estimate)
			tail_vertical_speed_peak = maxf(tail_vertical_speed_peak, absf(velocity.y))
		if index % 30 == 0:
			trace.append({"tick": index + 1, "y": final.position.y, "vy": velocity.y,
				"wheel_supports": final.contact_count, "hull_contacts": hull_contacts,
				"normal_load_estimate": final.normal_load_estimate})
	check(finite and not final.is_empty(), "bare heavy-drop states remain finite at height " + str(drop_height))
	rows.append({"architecture": "sampled", "fixture": "heavy_drop",
		"domain": "bare Rapier hard floor; no native material probe", "model": "mammoth",
		"initial_chassis_height_above_floor": drop_height, "floor_y": floor_y,
		"semantic_ticks": executed_ticks, "mass": fixture.vehicle.chassis_body().mass,
		"first_support_tick": first_support, "first_hull_contact_tick": first_hull_contact,
		"hull_contact_ticks": hull_contact_ticks, "maximum_linear_speed": maximum_speed,
		"maximum_compression": maximum_compression, "at_180": at_180,
		"tail_supported_ticks_of_120": supported_tail_ticks, "tail_samples": tail_samples,
		"tail_mean_normal_load": tail_load_sum / float(maxi(1, tail_samples)),
		"tail_peak_vertical_speed": tail_vertical_speed_peak,
		"final_position": final.get("position"), "final_velocity": final.get("linear_velocity"),
		"trace": trace, "qualification_role": "impact and recovery characterization"})
	_destroy(fixture)
	await process_frame

func _equipment_filter_ownership(vehicle: Node2D, owner: Node2D, released: RigidBody2D) -> void:
	# Actual Rapier filter state across changing assembly membership.
	var borrowed: Array[RigidBody2D] = []
	for index: int in range(2):
		var part := RigidBody2D.new()
		part.position = Vector2(300 + index * 12, 40)
		part.gravity_scale = 0.5 + float(index) * 0.25
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(4, 4)
		collider.shape = shape
		part.add_child(collider)
		owner.add_child(part)
		borrowed.append(part)
	var apparatus: RigidBody2D = borrowed[0]
	var external: RigidBody2D = borrowed[1]
	var chassis: RigidBody2D = vehicle.chassis_body()
	var only_apparatus: Array[RigidBody2D] = [apparatus]
	vehicle.register_equipment_bodies(only_apparatus)
	var free_before: bool = released not in apparatus.get_collision_exceptions() and apparatus not in released.get_collision_exceptions()
	check(free_before, "new apparatus still collides with already released independent ballast")
	check(chassis in apparatus.get_collision_exceptions(), "apparatus excludes retained chassis")
	var with_released: Array[RigidBody2D] = [apparatus, released]
	vehicle.register_equipment_bodies(with_released)
	var attached_filtered: bool = released in apparatus.get_collision_exceptions() and apparatus in released.get_collision_exceptions()
	check(attached_filtered and chassis in released.get_collision_exceptions(), "actually attached ballast receives assembly collision filtering")
	vehicle.register_equipment_bodies(only_apparatus)
	var free_after: bool = released not in apparatus.get_collision_exceptions() and apparatus not in released.get_collision_exceptions() and chassis not in released.get_collision_exceptions()
	check(free_after, "detached ballast regains apparatus and chassis contacts")
	var with_external: Array[RigidBody2D] = [apparatus, external]
	vehicle.register_equipment_bodies(with_external)
	var free_during_other_lift: bool = released not in apparatus.get_collision_exceptions() and released not in external.get_collision_exceptions()
	check(free_during_other_lift, "lifting another object does not suppress independent payload collisions")
	vehicle.register_equipment_bodies(only_apparatus)
	check(is_equal_approx(external.gravity_scale, 0.75) and chassis not in external.get_collision_exceptions(), "borrowed external body regains original gravity and contacts")
	var none: Array[RigidBody2D] = []
	vehicle.register_equipment_bodies(none)
	check(is_equal_approx(apparatus.gravity_scale, 0.5) and chassis not in apparatus.get_collision_exceptions(), "apparatus detachment restores borrowed gravity and contacts")
	check(vehicle.bodies().size() == 2 and is_instance_valid(external), "borrowed collision-filter lifecycle does not adopt or destroy external objects")
	rows.append({"fixture": "equipment_collision_ownership", "scope": "actual Rapier exception membership; no solver ticks",
		"free_before": free_before, "attached_filtered": attached_filtered,
		"free_after": free_after, "free_during_other_lift": free_during_other_lift})
	for part: RigidBody2D in borrowed: part.free()
