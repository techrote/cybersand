extends SceneTree

const Session = preload("res://scripts/rapier_owned_session.gd")
const FaultSession = preload("res://qualification/rapier_production/delivery_control.gd")
const MASS: float = 2.0
const INERTIA: float = 20.0
const EPS: float = 0.002
var failures: Array[String] = []
var checks: int = 0
var receipts: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("Production delivery: " + label)


func _world() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.disable_3d = true
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	PhysicsServer2D.space_set_active(viewport.world_2d.space, false)
	var bodies: Array[RigidBody2D] = []
	for index: int in 2:
		var body := RigidBody2D.new()
		body.position = Vector2(index * 32 + 10, 20)
		body.rotation = 0.35
		body.mass = MASS
		body.gravity_scale = 0.0
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.can_sleep = false
		body.collision_layer = 0
		body.collision_mask = 0
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8, 6)
		collision.shape = shape
		body.add_child(collision)
		viewport.add_child(body)
		# Independently established after-attachment contrast isolates delivery
		# from the retained #854 cold authored-property backend defect.
		body.inertia = INERTIA
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector2(1, 2)
		bodies.append(body)
	return {"viewport": viewport, "bodies": bodies, "space": viewport.world_2d.space}


func _state(body: RigidBody2D) -> Dictionary:
	var rid: RID = body.get_rid()
	var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": transform.origin, "angle": transform.get_rotation(),
		"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))}


func _json_state(state: Dictionary) -> Dictionary:
	return {"position": [state.position.x, state.position.y], "angle": state.angle,
		"linear": [state.linear.x, state.linear.y], "angular": state.angular,
		"sleeping": state.sleeping}


func _submit(session: RefCounted, sequence: int, commands: Array) -> Dictionary:
	return session.submit_commands({"generation": session.generation(), "sequence": sequence,
		"target_step": session.next_step(), "commands": commands})


func _expected(command: Dictionary, before: Dictionary, dt: float) -> Dictionary:
	var linear := Vector2.ZERO
	var angular: float = 0.0
	var com: Vector2 = Vector2(1, 2).rotated(float(before.angle))
	match command.kind:
		"impulse":
			linear = command.impulse / MASS
			angular = float(command.torque) / INERTIA
		"impulse_at":
			linear = command.impulse / MASS
			angular = (Vector2(command.offset) - com).cross(Vector2(command.impulse)) / INERTIA
		"force":
			linear = command.force * dt / MASS
			angular = float(command.torque) * dt / INERTIA
		"force_at":
			linear = command.force * dt / MASS
			angular = (Vector2(command.offset) - com).cross(Vector2(command.force)) * dt / INERTIA
		"torque":
			angular = float(command.torque) * dt / INERTIA
	return {"linear": before.linear + linear, "angular": float(before.angular) + angular}


func _motion_matches(after: Dictionary, expected: Dictionary) -> bool:
	return Vector2(after.linear).distance_to(expected.linear) <= EPS and absf(float(after.angular) - float(expected.angular)) <= EPS


func _publication_matches(session: RefCounted, states: Array, step: int) -> bool:
	var observed: Dictionary = session.observe()
	var values: PackedFloat64Array = observed.get("states", PackedFloat64Array())
	if int(observed.get("step", -1)) != step or values.size() != 20:
		return false
	for index: int in 2:
		var state: Dictionary = states[index]
		var offset: int = index * 10
		if Vector2(values[offset], values[offset + 1]).distance_to(state.position) > EPS:
			return false
		if absf(values[offset + 2] - float(state.angle)) > EPS:
			return false
		if Vector2(values[offset + 3], values[offset + 4]).distance_to(state.linear) > EPS:
			return false
		if absf(values[offset + 5] - float(state.angular)) > EPS:
			return false
	return true


func _delivery_case(command: Dictionary, treatment: String = "reference") -> void:
	var world: Dictionary = _world()
	var session: RefCounted = Session.new() if treatment == "reference" else FaultSession.new()
	if treatment != "reference":
		session.set("treatment", treatment)
	var initialized: int = session.initialize_owned(world.space, world.bodies,
		PackedVector2Array([Vector2(8, 6), Vector2(8, 6)]), PackedInt64Array([101, 202]))
	_check(initialized == OK, "initialize " + treatment)
	if initialized != OK:
		world.viewport.free()
		return
	var before: Array = [_state(world.bodies[0]), _state(world.bodies[1])]
	var sentinel := {"kind": "impulse", "body_id": 202, "impulse": Vector2(-4, 6), "torque": -20.0}
	var dt: float = session.fixed_delta()
	var expected: Array = [_expected(command, before[0], dt), _expected(sentinel, before[1], dt)]
	var observation: Dictionary = session.observe()
	var admitted: Dictionary = _submit(session, 1, [command, sentinel])
	_check(admitted.get("accepted", false), "admission " + command.kind + "/" + treatment)
	_check(_state(world.bodies[0]) == before[0] and _state(world.bodies[1]) == before[1] and session.observe() == observation,
		"admission cannot mutate physical state")
	var result: Dictionary = session.advance()
	_check(result.get("accepted", false) and session.manual_step_count() == 1, "exactly one real integration")
	var after: Array = [_state(world.bodies[0]), _state(world.bodies[1])]
	var primary: bool = _motion_matches(after[0], expected[0])
	var sentinel_ok: bool = _motion_matches(after[1], expected[1])
	var publication: bool = _publication_matches(session, after, 1)
	var detected: bool = not primary or not sentinel_ok or not publication
	_check(not detected if treatment == "reference" else detected, "analytical independent witness " + command.kind + "/" + treatment)
	if treatment == "linear_lost":
		_check(absf(float(after[0].angular) - float(expected[0].angular)) <= EPS and sentinel_ok, "linear-loss keeps angular/sentinel")
	if treatment == "angular_lost":
		_check(Vector2(after[0].linear).distance_to(expected[0].linear) <= EPS and sentinel_ok, "angular-loss keeps linear/sentinel")
	if treatment == "stale_publication":
		_check(primary and sentinel_ok and not publication, "publication control isolates stale observation")
	# Empty next turn must not replay force, torque, or any consumed command.
	var next_result: Dictionary = session.advance()
	var second: Array = [_state(world.bodies[0]), _state(world.bodies[1])]
	_check(next_result.get("accepted", false) and session.manual_step_count() == 2, "second explicit integration")
	_check(_motion_matches(second[0], after[0]) and _motion_matches(second[1], after[1]), "no command replay on empty turn")
	var recovery := {"kind": "impulse", "body_id": 101, "impulse": Vector2(-2, 4), "torque": -10.0}
	var recovery_expected: Dictionary = _expected(recovery, second[0], dt)
	_check(_submit(session, 2, [recovery]).get("accepted", false), "distinct recovery batch admitted")
	session.advance()
	_check(_motion_matches(_state(world.bodies[0]), recovery_expected), "subsequent delivery recovers without replay")
	receipts.append({"kind": command.kind, "treatment": treatment, "before": [_json_state(before[0]), _json_state(before[1])],
		"after": [_json_state(after[0]), _json_state(after[1])], "empty_turn": [_json_state(second[0]), _json_state(second[1])],
		"primary_motion": primary, "sentinel_motion": sentinel_ok, "fresh_publication": publication,
		"control_detected": detected if treatment != "reference" else false, "steps": session.manual_step_count()})
	session.shutdown()
	session.shutdown()
	_check(session.observe().get("retired", false), "idempotent session retirement")
	world.viewport.free()


func _run() -> void:
	var commands: Array = [
		{"kind": "impulse", "body_id": 101, "impulse": Vector2(12, -8), "torque": 40.0},
		{"kind": "impulse_at", "body_id": 101, "impulse": Vector2(12, -8), "offset": Vector2(4, -3)},
		{"kind": "force", "body_id": 101, "force": Vector2(720, -480), "torque": 2400.0},
		{"kind": "force_at", "body_id": 101, "force": Vector2(720, -480), "offset": Vector2(4, -3)},
		{"kind": "torque", "body_id": 101, "torque": 2400.0},
	]
	for command: Dictionary in commands:
		_delivery_case(command)
	for treatment: String in ["omit", "wrong_body", "duplicate", "linear_lost", "angular_lost", "stale_publication"]:
		_delivery_case(commands[0], treatment)
	var report := {"schema": "cybersand.rapier-production.delivery.v1", "ok": failures.is_empty(), "checks": checks, "failures": failures,
		"cases": receipts, "owner_physical_acceptance": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--receipt="):
			var file := FileAccess.open(arg.trim_prefix("--receipt="), FileAccess.WRITE)
			if file == null:
				_check(false, "receipt write failed")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("PRODUCTION_DELIVERY ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
