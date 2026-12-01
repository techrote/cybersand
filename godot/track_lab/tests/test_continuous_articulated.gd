extends SceneTree

const Continuous = preload("res://track_lab/models/continuous_track.gd")
const Articulated = preload("res://track_lab/models/articulated_track.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
var failures: Array[String] = []
var checks: int = 0
var records: Array[Dictionary] = []

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)

func _run() -> void:
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "selected Rapier backend is present")
	if failures.is_empty():
		for kind: String in ["continuous", "articulated"]:
			for terrain: String in ["flat", "step", "drop", "wall"]:
				await _case(kind, terrain)
	var result: Dictionary = {"schema": 1, "checks": checks, "failures": failures,
		"cases": records, "godot": Engine.get_version_info(),
		"backend": str(ProjectSettings.get_setting("physics/2d/physics_engine", "")),
		"physical_owner_qualification": false}
	var output: String = OS.get_environment("TRACKLAB_C_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		_check(file != null, "report destination writable")
		if file != null: file.store_string(JSON.stringify(_portable(result), "\t") + "\n")
	print("TRACK_LAB_C_REPORT " + JSON.stringify(_portable(result)))
	quit(0 if failures.is_empty() else 1)

func _box(host: Node2D, size: Vector2, at: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 6
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	var material := PhysicsMaterial.new()
	material.friction = 0.8
	body.physics_material_override = material
	host.add_child(body)

func _new_fixture(kind: String, terrain: String) -> Dictionary:
	var host := Node2D.new()
	root.add_child(host)
	var chassis := RigidBody2D.new()
	chassis.position = Vector2(100, 80 if terrain == "drop" else 140)
	chassis.mass = 6.0
	chassis.inertia = 850.0
	chassis.gravity_scale = 156.0 / 980.0
	chassis.collision_layer = 2
	chassis.collision_mask = 1
	chassis.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	chassis.linear_damp = 0.05
	chassis.angular_damp = 0.05
	chassis.max_contacts_reported = 8
	chassis.contact_monitor = true
	var hull_shape := RectangleShape2D.new()
	hull_shape.size = Vector2(40, 10)
	var hull_collision := CollisionShape2D.new()
	hull_collision.shape = hull_shape
	chassis.add_child(hull_collision)
	host.add_child(chassis)
	var model: RefCounted = Continuous.new() if kind == "continuous" else Articulated.new()
	model.configure(host, chassis, {})
	_box(host, Vector2(6000, 30), Vector2(1500, 195))
	if terrain == "step": _box(host, Vector2(100, 4), Vector2(260, 178))
	if terrain == "wall": _box(host, Vector2(12, 120), Vector2(210, 120))
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(model.bodies())
	var sizes := PackedVector2Array([Vector2(40, 10)])
	for body: RigidBody2D in model.bodies():
		var shape: Shape2D = body.get_child(0).shape
		sizes.append(Vector2.ONE * shape.radius * 2.0 if shape is CircleShape2D else shape.size)
	var bridge: RefCounted = Bridge.new()
	var result: Error = bridge.initialize(host.get_world_2d().space, bodies, sizes)
	_check(result == OK, kind + " bridge initialized")
	var mass: float = 0.0
	for body: RigidBody2D in bodies: mass += body.mass
	_check(absf(mass - 6.0) < 0.00001, kind + " equal assembly mass")
	_check(model.bodies().size() == (0 if kind == "continuous" else 36), kind + " bounded exact body census")
	_check(model.joints().size() == (0 if kind == "continuous" else 36), kind + " bounded exact joint census")
	return {"host": host, "model": model, "chassis": chassis, "bridge": bridge, "bodies": bodies, "ready": result == OK}

func _case(kind: String, terrain: String) -> void:
	var fixture: Dictionary = _new_fixture(kind, terrain)
	await process_frame
	var model: RefCounted = fixture.model
	var chassis: RigidBody2D = fixture.chassis
	var initial: Vector2 = _pose(chassis).origin
	var settled := Vector2.ZERO
	var driven := Vector2.ZERO
	var peak_speed: float = 0.0
	var peak_anchor_error: float = 0.0
	var maximum_outside: int = 0
	var contact_ticks: int = 0
	var impulse_load_peak: float = 0.0
	var solver_ms: float = 0.0
	var model_usec: int = 0
	var finite: bool = true
	var coulomb_violations: int = 0
	var rows: Array[Dictionary] = []
	var checkpoint_rows: Array[Dictionary] = []
	for tick: int in range(1080):
		var command: Dictionary = {}
		if tick >= 240 and tick < 720: command = {"left": 1.0, "right": 1.0}
		if tick >= 720 and tick < 900: command = {"brake": 1.0}
		if tick >= 900: command = {"left": -0.5, "right": -0.5}
		var started: int = Time.get_ticks_usec()
		rows = model.step(DT, command)
		model_usec += Time.get_ticks_usec() - started
		fixture.bridge.step()
		solver_ms += fixture.bridge.last_step_time_ms()
		var pose: Transform2D = _pose(chassis)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		finite = finite and pose.is_finite() and velocity.is_finite() and absf(float(PhysicsServer2D.body_get_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))) < 200.0
		peak_speed = maxf(peak_speed, velocity.length())
		if not rows.is_empty(): contact_ticks += 1
		var load_sum: float = 0.0
		for row: Dictionary in rows:
			load_sum += float(row.normal_load)
			if kind == "continuous":
				if absf(float(row.traction_applied)) > float(row.normal_load) * 0.8 + 0.001: coulomb_violations += 1
		impulse_load_peak = maxf(impulse_load_peak, load_sum)
		var diagnostic: Dictionary = model.diagnostics()
		peak_anchor_error = maxf(peak_anchor_error, float(diagnostic.get("maximum_anchor_error", 0.0)))
		maximum_outside = maxi(maximum_outside, int(diagnostic.get("wheel_outside_loop_count", 0)))
		if tick == 239: settled = pose.origin
		if tick == 719: driven = pose.origin
		if tick in [239, 719, 899, 1079]:
			checkpoint_rows.append({"tick": tick + 1, "position": pose.origin, "speed": velocity,
				"angle": pose.get_rotation(), "contacts": rows.size(), "normal_load": load_sum,
				"diagnostics": diagnostic})
		if not finite: break
	_check(finite, kind + "/" + terrain + " finite bounded solver states")
	_check(coulomb_violations == 0, kind + "/" + terrain + " Coulomb bound")
	if kind == "continuous" and terrain == "flat":
		_check(driven.x - settled.x > 100.0, "continuous flat contact-driven forward travel")
	if kind == "continuous" and terrain == "wall":
		_check(_pose(chassis).origin.y > 145.0, "continuous refuses adhesive vertical-wall climbing")
	var initial_joints: int = model.joints().size()
	model.damage("thrown_track")
	model.step(DT, {"left": 1.0, "right": 1.0})
	fixture.bridge.step()
	if kind == "articulated": _check(model.joints().size() == initial_joints - 1, "thrown belt actually removes one physical pin")
	var record: Dictionary = {"architecture": kind, "terrain": terrain, "initial": initial,
		"settled": settled, "driven": driven, "forward_distance": driven.x - settled.x,
		"peak_speed": peak_speed, "contact_ticks": contact_ticks, "peak_contact_load": impulse_load_peak,
		"peak_anchor_error": peak_anchor_error, "maximum_wheels_outside_loop": maximum_outside,
		"mean_solver_ms": solver_ms / 1080.0, "mean_model_usec": float(model_usec) / 1080.0,
		"checkpoints": checkpoint_rows, "physics_finite": finite}
	records.append(record)
	print("TRACK_LAB_C_CASE " + JSON.stringify(_portable(record)))
	fixture.bridge.shutdown()
	model.shutdown()
	_check(model.bodies().is_empty() and model.joints().is_empty(), kind + " releases owned objects")
	fixture.host.free()
	await process_frame

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _portable(value: Variant) -> Variant:
	if value is Vector2: return [value.x, value.y]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value: result[key] = _portable(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(_portable(item))
		return result
	return value
