extends SceneTree

const Owner = preload("res://scripts/rapier_owned_session.gd")
var failures: Array[String] = []
var checks: int = 0
var records: Array = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func body(view: SubViewport, position: Vector2, sleeping: bool = false) -> RigidBody2D:
	var node := RigidBody2D.new()
	node.position = position
	node.mass = 2.0
	node.inertia = 5.0
	node.gravity_scale = 0.0
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp = 0.0
	node.collision_layer = 0
	node.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 4)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	node.add_child(collision)
	view.add_child(node)
	PhysicsServer2D.body_set_state(node.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, sleeping)
	return node

func member(id: int, node: RigidBody2D, revision: int = 0, size: Vector2 = Vector2(4, 4)) -> Dictionary:
	return {"logical_id": id, "node": node, "size": size, "geometry_revision": revision}

func reconcile(owner: RefCounted, members: Array[Dictionary]) -> Dictionary:
	return owner.reconcile_members(owner.generation(), owner.roster_status().roster_revision, members)

func command(owner: RefCounted, id: int, impulse: Vector2) -> Dictionary:
	var status: Dictionary = owner.command_status()
	return {"generation": owner.generation(), "roster_revision": status.roster_revision,
		"sequence": status.accepted_sequence + 1, "target_step": owner.next_step(),
		"commands": [{"kind": "impulse", "body_id": id, "impulse": impulse, "torque": 0.0}]}

func run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.world_2d = World2D.new()
	root.add_child(view)
	var owner := Owner.new()
	var empty: Array[RigidBody2D] = []
	check(owner.initialize_cohort(view.world_2d.space, empty, PackedVector2Array(), PackedInt64Array()) == OK, "empty cohort owns its space")
	var generation: int = owner.generation()
	check(owner.observe().body_ids.is_empty() and owner.observe().roster_revision == 1, "empty detached frontier")
	var competing := Owner.new()
	check(competing.initialize_cohort(view.world_2d.space, empty, PackedVector2Array(), PackedInt64Array()) == ERR_ALREADY_IN_USE, "empty owner excludes a second owner")
	check(owner.advance().accepted and owner.manual_step_count() == 1, "empty population advances exactly once")
	var first_body: RigidBody2D = body(view, Vector2(20, 20), true)
	check(reconcile(owner, [member(101, first_body)]).accepted, "sleeping member admitted")
	var first: Dictionary = owner.observe()
	check(first.body_ids == PackedInt64Array([101]) and first.states[9] == 1.0, "admission preserves sleep")
	var revision: int = owner.roster_status().roster_revision
	check(reconcile(owner, [member(101, first_body)]).reason == "roster_unchanged", "unchanged membership preserves frontier")
	check(owner.submit_commands(command(owner, 101, Vector2(4, 0))).accepted, "scoped impulse queued")
	check(not reconcile(owner, []).accepted, "queued commands prevent slot reassignment")
	check(owner.advance().accepted and absf(owner.observe().states[3] - 2.0) < 0.00001, "actual impulse changes velocity")
	check(owner.observe().states[9] == 0.0 and first.states[3] == 0.0 and first.states[9] == 1.0, "wake and detached old snapshot")
	var stale: Dictionary = command(owner, 101, Vector2(200, 0))
	var shape: RectangleShape2D = (first_body.get_child(0) as CollisionShape2D).shape
	shape.size = Vector2(8, 4)
	check(not reconcile(owner, [member(101, first_body, 0, Vector2(8, 4))]).accepted, "actual shape change refuses stale geometry revision")
	check(not owner.advance().accepted and not owner.submit_commands(stale).accepted, "known unreconciled geometry blocks advancement and commands")
	var before: int = owner.manual_step_count()
	check(reconcile(owner, [member(101, first_body, 1, Vector2(8, 4))]).accepted, "fresh shape revision commits")
	check(owner.manual_step_count() == before and owner.observe().geometry_revisions[101] == 1, "geometry update consumes no solver time")
	check(not owner.submit_commands(stale).accepted, "old roster command refuses")
	check(owner.pack_body_states().is_empty(), "legacy unfenced sample refuses")
	check(not owner.pack_cohort_body_states(generation, revision).accepted, "old native sample frontier refuses")
	check(owner.pack_cohort_body_states(generation, owner.roster_status().roster_revision).accepted, "fresh native sample frontier works")
	var retained: Dictionary = owner.observe()
	check(not reconcile(owner, [member(101, first_body, 1, Vector2(8, 4)), member(102, first_body)]).accepted and owner.observe() == retained, "duplicate RID refuses without mutation")
	var old_rid: RID = first_body.get_rid()
	var old_pose: Transform2D = PhysicsServer2D.body_get_state(old_rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(reconcile(owner, []).accepted and not PhysicsServer2D.body_get_space(old_rid).is_valid(), "removed member detached physically")
	check(owner.advance().accepted and PhysicsServer2D.body_get_state(old_rid, PhysicsServer2D.BODY_STATE_TRANSFORM) == old_pose, "removed body stops advancing")
	first_body.queue_free()
	var prior: Array[RigidBody2D] = []
	for count: int in [0, 1, 2, 4, 6, 8, 12, 16, 32, 64, 128, 256, 0]:
		var members: Array[Dictionary] = []
		var current: Array[RigidBody2D] = []
		for index: int in range(count):
			var node: RigidBody2D = body(view, Vector2(index * 8, 32), index % 2 == 0)
			members.append(member(1000 + index, node, owner.roster_status().roster_revision))
			current.append(node)
		check(reconcile(owner, members).accepted, "population %d commits" % count)
		before = owner.manual_step_count()
		check(owner.advance().accepted and owner.manual_step_count() == before + 1, "population %d steps once" % count)
		var observation: Dictionary = owner.observe()
		check(observation.body_ids.size() == count and observation.states.size() == count * Owner.OBSERVATION_STRIDE, "population %d complete observation" % count)
		for node: RigidBody2D in prior:
			check(not PhysicsServer2D.body_get_space(node.get_rid()).is_valid(), "previous member detached")
			node.queue_free()
		prior = current
		records.append({"population": count, "step": observation.step, "revision": observation.roster_revision})
		await process_frame
	check(owner.generation() == generation, "all populations retain sole mechanical owner")
	owner.shutdown()
	view.queue_free()
	await process_frame
	await process_frame
	check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all leases retired")
	print("MECHANICAL_MEMBER_ROSTER ", JSON.stringify({"ok": failures.is_empty(), "checks": checks, "failures": failures, "records": records,
		"scope": "actual selected-backend roster transitions; native material qualification separate"}))
	quit(0 if failures.is_empty() else 1)
