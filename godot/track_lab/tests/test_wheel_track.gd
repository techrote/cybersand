extends SceneTree
const Fixture = preload("res://track_lab/fixture.gd")
const DT: float = 1.0 / 60.0
var failures: Array[String] = []
var checks: int = 0
var evidence: Array[Dictionary] = []
const SOURCE_PATHS: Array[String] = ["res://track_lab/models/wheel_track.gd", "res://track_lab/models/bogie_track.gd", "res://track_lab/tests/test_wheel_track.gd", "res://track_lab/fixture.gd", "res://track_lab/terrain.gd", "res://scripts/rapier_physics_bridge.gd"]

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var source_sha256: Dictionary = {}
	for path: String in SOURCE_PATHS: source_sha256[path] = FileAccess.get_sha256(path)
	for architecture: String in ["wheels", "bogie"]:
		await _run_model(architecture)
	for path: String in SOURCE_PATHS:
		_check(FileAccess.get_sha256(path) == str(source_sha256[path]), "source unchanged during run: " + path)
	var result: Dictionary = {"schema":"track-lab-wheels-v1", "engine":Engine.get_version_info(),
		"checks":checks, "failures":failures, "rows":evidence, "source_sha256":source_sha256,
		"scope":"cloud Linux real Rapier2D; no owner physical judgment"}
	var output: String = "/tmp/track-lab-wheel-evidence.json"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output="): output = argument.trim_prefix("--output=")
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(result, "  "))
	print("TRACK_WHEEL_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func _run_model(architecture: String) -> void:
	var fixture: Node2D = Fixture.new()
	root.add_child(fixture)
	var configured: Error = fixture.configure(architecture, "flat")
	_check(configured == OK, architecture + " configures")
	if configured != OK:
		fixture.shutdown()
		fixture.free()
		return
	await process_frame
	_check(str(fixture.model.diagnostics().fault).is_empty(), architecture + " valid model")
	var identity: Dictionary = fixture.initial_assembly
	_check(absf(float(identity.mass) - 6.0) < 0.00001, architecture + " total mass normalized")
	_check(Vector2(identity.com_offset_from_spawn).length() < 0.00002, architecture + " initial COM normalized")
	_check(absf(float(identity.explicit_assembly_inertia) - 850.0) < 0.001, architecture + " initial inertia normalized")
	_check(fixture.assembly.size() == (7 if architecture == "bogie" else 5), architecture + " real body count")
	_check(fixture.model.joints().size() == (6 if architecture == "bogie" else 4), architecture + " real joint count")
	var maximum_power: float = 0.0
	var maximum_torque: float = 0.0
	var maximum_pitch: float = 0.0
	var maximum_body_speed: float = 0.0
	var saturated_ticks: int = 0
	var contact_ticks: int = 0
	var normal_load_sum: float = 0.0
	var settle_trace: Array[Dictionary] = []
	var settle_y_min: float = INF
	var settle_y_max: float = -INF
	var final: Dictionary = {}
	var start_us: int = Time.get_ticks_usec()
	for tick: int in range(240):
		final = fixture.advance({})
		maximum_pitch = maxf(maximum_pitch, absf(float(final.pitch)))
		maximum_body_speed = maxf(maximum_body_speed, float(final.max_body_speed))
		if tick >= 180:
			normal_load_sum += float(final.normal_load)
			settle_y_min = minf(settle_y_min, float(final.position.y))
			settle_y_max = maxf(settle_y_max, float(final.position.y))
		if tick % 20 == 0 or tick == 239:
			settle_trace.append({"tick":tick+1, "y":final.position.y, "vy":final.velocity.y, "sleeping":final.sleeping_bodies, "springs":final.diagnostics.spring_rows})
	var settled: Vector2 = final.position
	_check(str(final.fault).is_empty(), architecture + " settles finitely")
	_check(absf(float(final.pitch)) < 0.15, architecture + " settles level")
	# Explicit pre-step suspension kicks and Rapier's gravity integration phase
	# retain ~0.97 reported vy at a constant physical pose. Test actual motion,
	# preserve raw velocity, and retain the initial failed velocity-only gate.
	_check(settle_y_max - settle_y_min < 0.02, architecture + " settles actual pose motion")
	_check(absf(float(final.velocity.y)) < 2.0, architecture + " bounded residual readback velocity")
	var normalized_load: float = normal_load_sum / 60.0 / (6.0 * 156.0)
	_check(normalized_load > 0.7 and normalized_load < 1.3, architecture + " observed normal impulses balance weight")
	for tick: int in range(360):
		final = fixture.advance({"left":1.0,"right":1.0})
		maximum_pitch = maxf(maximum_pitch, absf(float(final.pitch)))
		maximum_body_speed = maxf(maximum_body_speed, float(final.max_body_speed))
		maximum_power = maxf(maximum_power, float(final.diagnostics.engine_power))
		maximum_torque = maxf(maximum_torque, float(final.diagnostics.absolute_motor_torque))
		contact_ticks += int(int(final.footprint_contacts) > 0)
		for row: Dictionary in final.diagnostics.spring_rows:
			if bool(row.get("saturation", false)):
				saturated_ticks += 1
				break
	var forward_distance: float = float(final.position.x) - settled.x
	var forward_speed: float = float(final.velocity.x)
	_check(str(final.fault).is_empty(), architecture + " drives finitely")
	_check(forward_distance > 40.0, architecture + " real drive displaces chassis")
	_check(maximum_power <= 8000.0001, architecture + " finite engine power budget")
	_check(maximum_torque <= 990.0001, architecture + " shared motor torque budget")
	for tick: int in range(180): final = fixture.advance({"brake":true})
	var stopped_speed: float = float(final.velocity.x)
	_check(absf(stopped_speed) < 2.0, architecture + " brake slows chassis")
	var reverse_start: float = float(final.position.x)
	for tick: int in range(240): final = fixture.advance({"left":-1.0,"right":-1.0})
	var reverse_distance: float = float(final.position.x) - reverse_start
	_check(reverse_distance < -40.0, architecture + " real reverse displacement")
	# Internal springs and motor reaction pairs cannot inject linear or angular
	# momentum before the subsequent solver step. External gravity is excluded.
	var before: Dictionary = _momentum(fixture.assembly)
	fixture.model.step(DT, {"left":0.7,"right":0.7})
	var after: Dictionary = _momentum(fixture.assembly)
	var linear_error: float = Vector2(after.linear - before.linear).length()
	var angular_error: float = absf(float(after.angular) - float(before.angular))
	_check(linear_error < 0.002, architecture + " paired forces conserve linear momentum")
	_check(angular_error < 0.15, architecture + " paired forces conserve angular momentum")
	# Existing physics owner can externally sleep and wake the live assembly.
	for body: RigidBody2D in fixture.assembly:
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	fixture.model.step(DT,{})
	var asleep: int = 0
	for body: RigidBody2D in fixture.assembly:
		asleep += int(bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)))
	_check(asleep == fixture.assembly.size(), architecture + " neutral sleep preserved")
	fixture.model.step(DT,{"left":1.0,"right":1.0})
	var awake: int = 0
	for body: RigidBody2D in fixture.assembly:
		awake += int(not bool(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)))
	_check(awake == fixture.assembly.size(), architecture + " drive wakes assembly")
	fixture.model.damage("thrown_track")
	fixture.model.step(DT,{"left":1.0,"right":1.0})
	_check(float(fixture.model.diagnostics().absolute_motor_torque) == 0.0, architecture + " thrown belt transmits no drive")
	var old_count: int = fixture.model.joints().size()
	fixture.model.damage("lost_wheel")
	_check(fixture.model.joints().size() == old_count - 1, architecture + " lost wheel retires its actual joint")
	_check(fixture.assembly.size() == (7 if architecture == "bogie" else 5), architecture + " lost wheel retains real loose mass")
	for tick: int in range(120): final = fixture.advance({})
	_check(str(final.fault).is_empty(), architecture + " damaged state finite")
	evidence.append({"architecture":architecture, "initial_assembly":identity,
		"semantic_ticks":fixture.tick_count, "wall_seconds":float(Time.get_ticks_usec()-start_us)/1000000.0,
		"settled_normal_load_over_weight":normalized_load,
		"settle_trace":settle_trace,
		"settled_y_excursion":settle_y_max-settle_y_min,
		"forward_distance_6s":forward_distance,"forward_speed":forward_speed,
		"brake_final_speed":stopped_speed,"reverse_distance_4s":reverse_distance,
		"contact_ticks_of_360":contact_ticks,"saturated_ticks":saturated_ticks,
		"max_pitch_rad":maximum_pitch,"max_body_speed":maximum_body_speed,
		"max_engine_power":maximum_power,"max_motor_torque":maximum_torque,
		"linear_momentum_residual":linear_error,"angular_momentum_residual":angular_error,
		"measured_friction_force_available":false})
	fixture.shutdown()
	_check(fixture.model.bodies().is_empty() and fixture.model.joints().is_empty(), architecture + " teardown complete")
	fixture.free()
	await process_frame

func _momentum(parts: Array[RigidBody2D]) -> Dictionary:
	var linear := Vector2.ZERO
	var angular: float = 0.0
	for body: RigidBody2D in parts:
		var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		var momentum: Vector2 = velocity * body.mass
		linear += momentum
		angular += body.inertia * omega + (transform * body.center_of_mass).cross(momentum)
	return {"linear":linear,"angular":angular}
