extends SceneTree

const Owned = preload("res://scripts/rapier_owned_session.gd")
var checks := 0
var failures: Array[String] = []
var bodies: Array[RigidBody2D] = []
var session: RefCounted

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("OBSERVATION_DEMAND: " + label)

func server_values() -> PackedFloat64Array:
	var values := PackedFloat64Array()
	for body: RigidBody2D in bodies:
		var rid: RID = body.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		values.append_array(PackedFloat64Array([pose.origin.x, pose.origin.y, pose.get_rotation(),
			velocity.x, velocity.y, float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS)), 8, 6,
			1.0 if PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING) else 0.0]))
	return values

func matches(actual: PackedFloat64Array, expected: PackedFloat64Array) -> bool:
	if actual.size() != expected.size(): return false
	for index: int in range(actual.size()):
		if absf(actual[index] - expected[index]) > 0.000001: return false
	return true

func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	for index: int in range(3):
		var body := RigidBody2D.new()
		body.position = Vector2(40 + index * 40, 80)
		body.mass = 2 + index
		body.gravity_scale = 0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0
		body.angular_damp = 0
		var shape := RectangleShape2D.new()
		shape.size = Vector2(8, 6)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		body.add_child(collider)
		view.add_child(body)
		bodies.append(body)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, index == 2)
	session = Owned.new()
	var ids := PackedInt64Array([11, 22, 33])
	var sizes := PackedVector2Array([Vector2(8, 6), Vector2(8, 6), Vector2(8, 6)])
	check(session.initialize_owned(view.world_2d.space, bodies, sizes, ids) == OK, "initialization")
	var initial := server_values()
	var initial_generation: int = session.generation()
	check(session.observation_statistics().flattened_reads == 0, "initial completed values need no flattened read")
	# Public owner-side edits update both backend state and bridge caches before
	# the very first observe(). Delayed packing must still return the old frontier.
	session.reset_body(0, Vector2(220, 80), 0.25)
	check(session.apply_trial_impulses(1, Vector2(6, -2), 3), "pending physical input")
	session.refresh_all_states()
	var first: Dictionary = session.observe()
	check(first.step == 0 and matches(first.states, initial), "first delayed read preserves initialization frontier after cache mutation")
	check(first.body_ids == ids and first.generation == initial_generation, "first detached identity")
	var saved: Dictionary = first.duplicate(true)
	for tick: int in range(90):
		var status: Dictionary = session.advance()
		check(status.accepted and status.step == tick + 1, "unobserved turn advances exactly once")
		check(session.capture_frontier().ok and session.command_status().published_step == tick + 1,
			"unobserved completed frontier remains available")
	check(session.observation_statistics().flattened_reads == 1, "ninety unobserved turns do not flatten body records")
	check(first == saved, "previous detached observation survives unobserved turns")
	var completed := server_values()
	# Sleeping and active state edits after the completed turn must not be read
	# back by materialization, even when all caches have subsequently refreshed.
	session.reset_body(2, Vector2(370, 150), 1.25)
	PhysicsServer2D.body_set_state(bodies[2].get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	PhysicsServer2D.body_set_state(bodies[0].get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(25, -4))
	session.refresh_all_states()
	var delayed: Dictionary = session.observe()
	check(delayed.step == 90 and matches(delayed.states, completed), "delayed observation reads completed values after active and sleeping edits")
	check(session.observation_statistics().flattened_reads == 2, "one materialization for newest requested frontier")
	var changed: Dictionary = session.observe()
	changed.states[0] = -9000
	changed.body_ids[0] = -1
	changed.step = -1
	check(session.observe() == delayed, "returned dictionary and packed arrays stay detached")
	for repeat: int in range(32):
		check(session.observe() == delayed, "repeated read is stable and observational")
	check(session.observation_statistics().flattened_reads == 2 and session.manual_step_count() == 90,
		"repeated reads neither repack nor integrate")
	check(session.submit_commands({"generation": initial_generation, "sequence": 1, "target_step": 91,
		"commands": [{"kind": "impulse", "body_id": 11, "impulse": Vector2(2, 0), "torque": 0.0}]}).accepted,
		"value command admitted after observation gap")
	check(session.advance().accepted, "commanded turn completes")
	var commanded := server_values()
	check(session.command_status().published_sequence == 1 and session.command_status().published_step == 91,
		"completed dispatch is published before a flattened read")
	check(matches(session.observe().states, commanded), "commanded motion remains observable")
	check(delayed.step == 90 and matches(delayed.states, completed), "older returned observation retains its frontier")
	check(session.advance().accepted, "final unobserved turn")
	session.shutdown()
	var retired: Dictionary = session.observe()
	check(retired.retired and retired.states.is_empty() and retired.body_ids.is_empty(),
		"retirement discards an unmaterialized snapshot")
	check(not session.observation_statistics().flattening_pending, "retirement retains no pending flattened snapshot")
	check(session.manual_step_count() == 92, "observation and retirement add no hidden step")
	var replacement := Owned.new()
	check(replacement.initialize_owned(view.world_2d.space, bodies, sizes, ids) == OK,
		"same logical roster admits after completed retirement")
	check(replacement.generation() != initial_generation, "replacement receives fresh generation")
	check(not replacement.submit_commands({"generation": initial_generation, "sequence": 1, "target_step": 1,
		"commands": [{"kind": "sleep", "body_id": 11, "sleeping": true}]}).accepted,
		"stale command remains refused after lazy snapshot retirement")
	check(first == saved and session.observe() == retired, "replacement does not rewrite old observations")
	replacement.shutdown()
	view.free()
	print("RAPIER_OBSERVATION_DEMAND ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "scope": "completed snapshots, delayed observation, cache mutation, dispatch and generation retirement"}))
	quit(0 if failures.is_empty() else 1)
