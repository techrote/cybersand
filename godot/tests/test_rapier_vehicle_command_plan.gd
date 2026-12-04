extends SceneTree

# Actual-engine continuation of the previously unexecuted #869 scout witness.
# Uses synthetic intents, not donor controllers or native material state.
const Owner = preload("res://scripts/rapier_owned_session.gd")
const Planner = preload("res://qualification/vehicle_physics_scout/vehicle_command_plan.gd")
const EPS: float = 0.003
var failures: Array[String] = []
var checks: int = 0
var measurements: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("Vehicle command plan: " + label)

func _world() -> Dictionary:
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.disable_3d = true
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var bodies: Array[RigidBody2D] = []
	for i: int in range(2):
		var body := RigidBody2D.new()
		body.position = Vector2(100, 200) if i == 0 else Vector2(105, 197)
		body.rotation = 0.35 if i == 0 else -0.2
		body.mass = 2.0 if i == 0 else 4.0
		body.gravity_scale = 0.0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		body.can_sleep = false
		body.collision_layer = 0
		body.collision_mask = 0
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8, 6)
		collision.shape = shape
		body.add_child(collision)
		view.add_child(body)
		# Same post-attachment property setup as production delivery fixture.
		body.inertia = 20.0 if i == 0 else 40.0
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector2(1, 2) if i == 0 else Vector2(-1, 0)
		bodies.append(body)
	return {"view": view, "bodies": bodies}

func _state(body: RigidBody2D) -> Dictionary:
	var rid: RID = body.get_rid()
	return {
		"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))}

func _expected(before: Dictionary, body: RigidBody2D, id: int, rows: Array, dt: float) -> Dictionary:
	var linear: Vector2 = before.linear
	var angular: float = before.angular
	var com: Vector2 = before.pose * body.center_of_mass
	for row: Dictionary in rows:
		if row.body_id != id:
			continue
		match row.kind:
			"central_wrench":
				linear += Vector2(row.vector) * dt / body.mass
				angular += float(row.torque) * dt / body.inertia
			"central_impulse":
				linear += Vector2(row.vector) / body.mass
				angular += float(row.torque) / body.inertia
			"point_force":
				linear += Vector2(row.vector) * dt / body.mass
				angular += (Vector2(row.point) - com).cross(Vector2(row.vector)) * dt / body.inertia
			"point_impulse":
				linear += Vector2(row.vector) / body.mass
				angular += (Vector2(row.point) - com).cross(Vector2(row.vector)) / body.inertia
			"torque":
				angular += float(row.torque) * dt / body.inertia
	return {"linear": linear, "angular": angular}

func _motion_matches(after: Dictionary, expected: Dictionary) -> bool:
	return (Vector2(after.linear).distance_to(expected.linear) <= EPS
		and absf(float(after.angular) - float(expected.angular)) <= EPS)

func _case(family: String, rows: Array) -> void:
	var world: Dictionary = _world()
	var session: RefCounted = Owner.new()
	var bodies: Array[RigidBody2D] = world.bodies
	var error: Error = session.initialize_owned(world.view.world_2d.space, bodies,
		PackedVector2Array([Vector2(8, 6), Vector2(8, 6)]), PackedInt64Array([101, 202]))
	_check(error == OK, family + ": admit")
	if error != OK:
		world.view.free()
		return
	var snapshot: Dictionary = session.observe()
	var status: Dictionary = session.command_status()
	var frontier: Dictionary = {"generation": session.generation(), "step": 0, "revision": 1, "current_revision": 1}
	var wrong_revision: Dictionary = frontier.duplicate()
	wrong_revision.current_revision = 2
	_check(Planner.build(snapshot, status, wrong_revision, rows).get("reason") == "stale_frontier", family + ": stale revision")
	var wrong_generation: Dictionary = frontier.duplicate()
	wrong_generation.generation += 1
	_check(Planner.build(snapshot, status, wrong_generation, rows).get("reason") == "stale_frontier", family + ": stale generation")
	var invalid: Array = rows.duplicate(true)
	invalid.append({"kind": "mass", "body_id": 101})
	_check(Planner.build(snapshot, status, frontier, invalid).get("reason") == "unsupported_operation", family + ": no partial mass plan")
	var before: Array = [_state(bodies[0]), _state(bodies[1])]
	var dt: float = session.fixed_delta()
	var expected: Array = [_expected(before[0], bodies[0], 101, rows, dt),
		_expected(before[1], bodies[1], 202, rows, dt)]
	var planned: Dictionary = Planner.build(snapshot, status, frontier, rows)
	_check(planned.get("ok", false), family + ": translation")
	if planned.get("ok", false):
		_check(session.can_advance().get("accepted", false), family + ": preflight")
		var submitted: Dictionary = session.submit_commands(planned.envelope)
		_check(submitted.get("accepted", false), family + ": queue admitted")
		_check(_state(bodies[0]) == before[0] and _state(bodies[1]) == before[1], family + ": queue not physical effect")
		_check(not Planner.build(snapshot, session.command_status(), frontier, rows).get("ok", false), family + ": pending batch refused")
		var result: Dictionary = session.advance()
		_check(result.get("accepted", false) and session.manual_step_count() == 1, family + ": actual single step")
		var after: Array = [_state(bodies[0]), _state(bodies[1])]
		_check(_motion_matches(after[0], expected[0]), family + ": first body linear and angular response")
		_check(_motion_matches(after[1], expected[1]), family + ": second body linear and angular response")
		var measured_bodies: Array[Dictionary] = []
		for i: int in range(2):
			measured_bodies.append({"body_id": 101 if i == 0 else 202,
				"expected_linear": [expected[i].linear.x, expected[i].linear.y],
				"actual_linear": [after[i].linear.x, after[i].linear.y],
				"expected_angular": expected[i].angular, "actual_angular": after[i].angular})
		measurements.append({"family": family, "fixed_delta": dt,
			"actual_completed_steps": session.manual_step_count(), "bodies": measured_bodies})
		var completed: Dictionary = session.observe()
		var values: PackedFloat64Array = completed.get("states", PackedFloat64Array())
		_check(completed.get("step") == 1 and completed.get("applied_sequence") == 1 and values.size() == 20,
			family + ": completed observation identity")
		if values.size() == 20:
			for i: int in range(2):
				var k: int = i * 10
				_check(_motion_matches({"linear": Vector2(values[k + 3], values[k + 4]), "angular": values[k + 5]},
					after[i]), family + ": detached actual motion " + str(i))
		var next: Dictionary = session.advance()
		_check(next.get("accepted", false) and session.manual_step_count() == 2, family + ": empty second step")
		_check(_motion_matches(_state(bodies[0]), after[0]) and _motion_matches(_state(bodies[1]), after[1]),
			family + ": no command replay")
	session.shutdown()
	session.shutdown()
	_check(session.observe().get("retired", false), family + ": retired authority")
	world.view.free()

func _run() -> void:
	_case("boats", [
		{"kind": "central_wrench", "body_id": 101, "vector": Vector2(80, -10), "torque": 272.0},
		{"kind": "central_wrench", "body_id": 202, "vector": Vector2(0, 4), "torque": -2.0}])
	_case("tanks", [
		{"kind": "point_impulse", "body_id": 101, "vector": Vector2(3, -8), "point": Vector2(102, 204)},
		{"kind": "point_impulse", "body_id": 202, "vector": Vector2(-3, 8), "point": Vector2(102, 204)}])
	_case("flyers", [
		{"kind": "point_force", "body_id": 101, "vector": Vector2(2, -12), "point": Vector2(106, 200)},
		{"kind": "point_force", "body_id": 101, "vector": Vector2(-3, 8), "point": Vector2(96, 202)},
		{"kind": "torque", "body_id": 101, "torque": 7.0}])
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all owner leases retired")
	print("VEHICLE_PHYSICS_SCOUT ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": measurements, "tolerance": EPS,
		"owner_sha256": FileAccess.get_sha256("res://scripts/rapier_owned_session.gd"),
		"planner_sha256": FileAccess.get_sha256("res://qualification/vehicle_physics_scout/vehicle_command_plan.gd"),
		"fixture_sha256": FileAccess.get_sha256("res://tests/test_rapier_vehicle_command_plan.gd"),
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scope": "synthetic real-engine intent delivery; no actual vehicles or native World"}))
	quit(0 if failures.is_empty() else 1)
