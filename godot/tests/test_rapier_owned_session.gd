extends SceneTree

const Session = preload("res://scripts/rapier_owned_session.gd")
var failures: Array[String] = []
var assertions: int = 0
var worlds: Array[Dictionary] = []
var sessions: Array = []
var callback_results: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, detail: String) -> void:
	assertions += 1
	if not value:
		failures.append(detail)
		push_error("Owned Rapier session: " + detail)


func _world() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	viewport.disable_3d = true
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var body := RigidBody2D.new()
	body.position = Vector2(20.0, 20.0)
	body.mass = 2.0
	body.gravity_scale = 0.0
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.can_sleep = false
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8.0, 8.0)
	collision.shape = shape
	body.add_child(collision)
	viewport.add_child(body)
	var result: Dictionary = {"viewport": viewport, "body": body, "space": viewport.world_2d.space}
	worlds.append(result)
	return result


func _initialize_session(session: RefCounted, world: Dictionary, ids: PackedInt64Array = PackedInt64Array([101])) -> Error:
	var bodies: Array[RigidBody2D] = [world.body]
	return session.initialize_owned(world.space, bodies, PackedVector2Array([Vector2(8.0, 8.0)]), ids)


func _session(world: Dictionary) -> RefCounted:
	var session: RefCounted = Session.new()
	sessions.append(session)
	_check(_initialize_session(session, world) == OK, "valid owner initializes")
	return session


func _state(world: Dictionary) -> Array:
	var rid: RID = world.body.get_rid()
	return [PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)]


func _envelope(session: RefCounted, sequence: int, commands: Array) -> Dictionary:
	return {"generation": session.generation(), "sequence": sequence,
		"target_step": session.next_step(), "commands": commands}


func _velocity(value: Vector2) -> Dictionary:
	return {"kind": "velocity", "body_id": 101, "linear": value, "angular": 0.0}


func _impulse(value: Vector2) -> Dictionary:
	return {"kind": "impulse", "body_id": 101, "impulse": value, "torque": 0.0}


func _refuses_without_mutation(session: RefCounted, world: Dictionary, envelope: Dictionary, label: String) -> void:
	var state: Array = _state(world)
	var publication: Dictionary = session.observe()
	var result: Dictionary = session.submit_commands(envelope)
	_check(not result.get("accepted", false), label + " refused")
	_check(_state(world) == state and session.observe() == publication, label + " leaves physics/publication unchanged")


func _foreign_thread_requests(session: RefCounted, envelope: Dictionary) -> Dictionary:
	var result: Dictionary = {"submit": session.submit_commands(envelope),
		"advance": session.advance(), "observe": session.observe(), "generation": session.generation()}
	session.shutdown()
	return result


func _command_and_generation_tests() -> void:
	var world: Dictionary = _world()
	var session: RefCounted = _session(world)
	var rival: RefCounted = Session.new()
	sessions.append(rival)
	_check(_initialize_session(rival, world) == ERR_ALREADY_IN_USE, "duplicate space owner refused")
	var observation: Dictionary = session.observe()
	_check(observation.body_ids == PackedInt64Array([101]) and observation.stride == 10
		and observation.states.size() == 10 and observation.step == 0, "initial detached value publication")
	var malformed: Array = [_impulse(Vector2(200.0, 0.0)),
		{"kind": "impulse", "body_id": 999, "impulse": Vector2.ONE, "torque": 0.0}]
	_refuses_without_mutation(session, world, _envelope(session, 1, malformed), "whole malformed batch")
	var invalid_cases: Array[Dictionary] = [
		{"kind": "impulse", "body_id": 101, "impulse": Vector2(NAN, 0.0), "torque": 0.0},
		{"kind": "velocity", "body_id": 101, "linear": Vector2.ZERO, "angular": INF},
		{"kind": "sleep", "body_id": 101, "sleeping": 1},
		{"kind": "unknown", "body_id": 101},
		{"kind": "velocity", "body_id": 101.0, "linear": Vector2.ZERO, "angular": 0.0},
		{"kind": "impulse", "body_id": 101, "impulse": Vector2(1000001.0, 0.0), "torque": 0.0},
		{"kind": "velocity", "body_id": 101, "linear": Vector2.ZERO, "angular": 0.0, "extra": true},
	]
	for index: int in invalid_cases.size():
		_refuses_without_mutation(session, world, _envelope(session, 1, [invalid_cases[index]]),
			"invalid command %d" % index)
	var wrong_type: Dictionary = _envelope(session, 1, [_velocity(Vector2.ONE)])
	wrong_type.generation = float(wrong_type.generation)
	_refuses_without_mutation(session, world, wrong_type, "noninteger generation")
	var wrong_step: Dictionary = _envelope(session, 1, [_velocity(Vector2.ONE)])
	wrong_step.target_step += 1
	_refuses_without_mutation(session, world, wrong_step, "future target step")
	_refuses_without_mutation(session, world, _envelope(session, 2, [_velocity(Vector2.ONE)]), "sequence gap")
	_refuses_without_mutation(session, world, _envelope(session, 1, []), "empty batch")
	var command: Dictionary = _envelope(session, 1, [_velocity(Vector2(12.0, 0.0)), _impulse(Vector2(2.0, 0.0))])
	var before: Array = _state(world)
	_check(session.submit_commands(command).accepted, "valid ordered batch admitted")
	_check(_state(world) == before and session.observe() == observation, "admission does not mutate physics before step")
	command.commands[0].linear = Vector2(-1000.0, 0.0)
	command.commands[1].impulse = Vector2(-1000.0, 0.0)
	_refuses_without_mutation(session, world, _envelope(session, 1, [_velocity(Vector2.ZERO)]), "duplicate sequence")
	_refuses_without_mutation(session, world, _envelope(session, 2, [_velocity(Vector2.ZERO)]), "bounded one-batch queue")
	var result: Dictionary = session.advance()
	_check(result.accepted and result.step == 1 and result.command_count == 2 and result.applied_sequence == 1,
		"one explicit step consumes one admitted batch")
	var velocity: Vector2 = _state(world)[1]
	_check(absf(velocity.x - 13.0) < 0.0001 and absf(velocity.y) < 0.0001,
		"ordered copied commands reach actual server body")
	observation = session.observe()
	var detached: Dictionary = session.observe()
	detached.states[0] = -999999.0
	detached.body_ids[0] = 777
	detached.step = -1
	_check(session.observe() == observation, "mutating returned arrays cannot alter owner publication")
	for _read: int in 8:
		session.observe()
	_check(session.observe() == observation and session.manual_step_count() == 1,
		"observations do not step or spend publication identity")
	var late: Dictionary = _envelope(session, 2, [_velocity(Vector2.ZERO)])
	late.target_step = 1
	_refuses_without_mutation(session, world, late, "late target step")
	var thread := Thread.new()
	_check(thread.start(_foreign_thread_requests.bind(session,
		_envelope(session, 2, [_velocity(Vector2(-100.0, 0.0))]))) == OK, "foreign-thread probe starts")
	var foreign: Dictionary = thread.wait_to_finish()
	_check(not foreign.submit.accepted and foreign.submit.reason == "owner_thread"
		and not foreign.advance.accepted and foreign.advance.reason == "owner_thread"
		and foreign.observe.is_empty() and foreign.generation == 0, "foreign-thread API refuses before state access")
	_check(session.is_initialized() and session.observe() == observation and _state(world)[1] == velocity,
		"foreign-thread retirement cannot mutate main owner")
	var generation: int = session.generation()
	_check(session.submit_commands(_envelope(session, 2, [_velocity(Vector2(-999.0, 0.0))])).accepted,
		"queued cancellation witness admitted")
	session.shutdown()
	session.shutdown()
	_check(session.observe().retired and session.observe().states.is_empty(), "retirement empties publication and is idempotent")
	_check(not session.advance().accepted, "retired owner cannot step")
	_check(_initialize_session(session, world) == OK and session.generation() > generation and session.next_step() == 1,
		"recreated owner has fresh generation and step frontier")
	var stale: Dictionary = _envelope(session, 1, [_velocity(Vector2(-999.0, 0.0))])
	stale.generation = generation
	_refuses_without_mutation(session, world, stale, "retired generation")
	_check(session.advance().accepted and absf((_state(world)[1] as Vector2).x - 13.0) < 0.0001,
		"retirement never replays old queued work")
	session.shutdown()
	_check(_initialize_session(rival, world) == OK, "retired lease permits a new owner")
	rival.shutdown()


func _independent_worlds_tests() -> void:
	var left: Dictionary = _world()
	var right: Dictionary = _world()
	var a: RefCounted = _session(left)
	var b: RefCounted = _session(right)
	_check(left.space != right.space and a.generation() != b.generation(), "independent Worlds have distinct space/generation authority")
	var before: Array = _state(right)
	_check(a.submit_commands(_envelope(a, 1, [_velocity(Vector2(5.0, 0.0))])).accepted, "left command admitted")
	_check(b.submit_commands(_envelope(b, 1, [_velocity(Vector2(-7.0, 0.0))])).accepted, "right command admitted")
	a.advance()
	_check(_state(right) == before and b.observe().step == 0, "stepping one World does not step the other")
	b.advance()
	_check(absf((_state(left)[1] as Vector2).x - 5.0) < 0.0001
		and absf((_state(right)[1] as Vector2).x + 7.0) < 0.0001, "independent World commands remain separated")
	a.shutdown()
	_check(b.advance().accepted, "one World retirement does not retire another")
	b.shutdown()


func _retired_body_test() -> void:
	var world: Dictionary = _world()
	var session: RefCounted = _session(world)
	world.body.free()
	var result: Dictionary = session.advance()
	_check(not result.accepted and result.reason == "retired_body" and session.observe().retired,
		"removed body retires its owner before backend stepping")


func _invalid_initialization_test() -> void:
	var world: Dictionary = _world()
	var session: RefCounted = Session.new()
	sessions.append(session)
	_check(_initialize_session(session, world, PackedInt64Array([0])) == ERR_INVALID_DATA, "zero logical identity refused")
	_check(_initialize_session(session, world, PackedInt64Array([9007199254740992])) == ERR_INVALID_DATA,
		"unrepresentable logical identity refused")
	_check(_initialize_session(session, world, PackedInt64Array()) == ERR_INVALID_PARAMETER, "missing identity refused")
	_check(_initialize_session(session, world) == OK, "failed preflight does not leak owner lease")
	session.shutdown()


func _retire_from_contact(_body: Node, session: RefCounted) -> void:
	callback_results["count"] = int(callback_results.get("count", 0)) + 1
	session.shutdown()
	callback_results["submit"] = session.submit_commands(_envelope(session, 1, [_velocity(Vector2.ZERO)]))
	callback_results["advance"] = session.advance()


func _callback_retirement_test() -> void:
	var world: Dictionary = _world()
	world.body.contact_monitor = true
	world.body.max_contacts_reported = 4
	var floor := StaticBody2D.new()
	floor.position = Vector2(20.0, 28.0)
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40.0, 8.0)
	collision.shape = shape
	floor.add_child(collision)
	world.viewport.add_child(floor)
	var session: RefCounted = _session(world)
	world.body.body_entered.connect(_retire_from_contact.bind(session))
	session.submit_commands(_envelope(session, 1, [_velocity(Vector2(0.0, 12.0))]))
	var result: Dictionary = {}
	for _step_index: int in 12:
		result = session.advance()
		if session.observe().get("retired", false):
			break
	_check(int(callback_results.get("count", 0)) > 0, "real query-flush contact callback occurred")
	_check(result.get("accepted", false) and result.get("reason", "") == "retired_after_step"
		and session.observe().retired, "callback teardown retires only after backend step returns")
	var submit: Dictionary = callback_results.get("submit", {})
	var advance: Dictionary = callback_results.get("advance", {})
	_check(submit.get("reason", "") == "step_in_progress"
		and advance.get("reason", "") == "step_in_progress", "reentrant command and step refused during flush")
	session.shutdown()


func _terrain_barrier_test() -> void:
	var world: Dictionary = _world()
	var session: RefCounted = _session(world)
	var packet := PackedInt32Array([2, 4, 8, 12, 0, 40, 32, 1, 32, 40, 32, 1])
	_check(session.queue_hard_surface_chunk_snapshot(packet), "bounded terrain update admitted")
	_check(session.submit_commands(_envelope(session, 1, [_velocity(Vector2(5.0, 0.0))])).accepted,
		"command waits behind terrain barrier")
	var before: Array = _state(world)
	var publication: Dictionary = session.observe()
	var result: Dictionary = session.advance()
	_check(not result.get("accepted", false) and result.get("reason", "") == "terrain_pending",
		"uninstalled terrain prevents physics step")
	_check(_state(world) == before and session.observe() == publication,
		"terrain refusal preserves command batch and physical publication")
	if result.get("accepted", false):
		session.shutdown()
		return
	session.process_hard_surface_collider_budget(1, 0)
	_check(session.pending_hard_surface_chunks() == 1, "partial terrain install retains one chunk")
	result = session.advance()
	_check(not result.get("accepted", false) and result.get("reason", "") == "terrain_pending",
		"partial terrain installation prevents physics step")
	_check(_state(world) == before and session.observe() == publication,
		"partial install still cannot consume command authority")
	session.process_hard_surface_collider_budget(1, 0)
	result = session.advance()
	_check(result.get("accepted", false) and result.get("applied_sequence", 0) == 1
		and absf((_state(world)[1] as Vector2).x - 5.0) < 0.0001,
		"completed terrain install releases original queued command")
	session.shutdown()


func _run() -> void:
	_command_and_generation_tests()
	_independent_worlds_tests()
	_retired_body_test()
	_invalid_initialization_test()
	_callback_retirement_test()
	_terrain_barrier_test()
	for session: RefCounted in sessions:
		session.shutdown()
	for world: Dictionary in worlds:
		if is_instance_valid(world.viewport):
			world.viewport.queue_free()
	await process_frame
	await process_frame
	var leases: Dictionary = get_meta(Session.LEASES_META, {})
	_check(leases.is_empty(), "all space leases retired on teardown")
	var report: Dictionary = {"ok": failures.is_empty(), "assertions": assertions, "failures": failures,
		"engine": Engine.get_version_info().get("string", ""), "platform": OS.get_name(),
		"source_sha256": FileAccess.get_sha256("res://scripts/rapier_owned_session.gd"),
		"test_sha256": FileAccess.get_sha256("res://tests/test_rapier_owned_session.gd")}
	print("RAPIER_OWNED_SESSION_TEST ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
