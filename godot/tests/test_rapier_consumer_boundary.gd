extends SceneTree
# Negative capability witness continued from #865 for the current #863 owner.
# Capability boundary witness, not a migrated consumer or production API.
const Owner = preload("res://scripts/rapier_owned_session.gd")
var failures: Array[String] = []
var assertions: int = 0

func _init() -> void:
	call_deferred("_run")

func check(value: bool, detail: String) -> void:
	assertions += 1
	if not value:
		failures.append(detail)
		push_error(detail)

func _run() -> void:
	var version: Dictionary = Engine.get_version_info()
	if int(version.get("major", 0)) != 4 or int(version.get("minor", 0)) != 7 or PhysicsServer2D.get_class() != "RapierPhysicsServer2D":
		print("OBJECTSHARD_RAPIER_SCOUT_PROBE ", JSON.stringify({"classification":"CONTROL_INVALID","reason":"wrong_engine_or_backend","engine":version,"server":PhysicsServer2D.get_class()}))
		quit(2)
		return
	var view := SubViewport.new()
	view.size = Vector2i(100, 100)
	view.world_2d = World2D.new()
	root.add_child(view)
	var space: RID = view.world_2d.space
	var empty: Array[RigidBody2D] = []
	var empty_owner = Owner.new()
	var empty_result: Error = empty_owner.initialize_owned(space, empty, PackedVector2Array(), PackedInt64Array())
	check(empty_result == ERR_INVALID_PARAMETER, "current owned interface refuses empty actor roster")
	empty_owner.shutdown()
	var body := RigidBody2D.new()
	body.position = Vector2(20, 20)
	body.mass = 2.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	var collider := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 8)
	collider.shape = rect
	body.add_child(collider)
	view.add_child(body)
	var owner = Owner.new()
	var bodies: Array[RigidBody2D] = [body]
	var init: Error = owner.initialize_owned(space, bodies, PackedVector2Array([Vector2(8,8)]), PackedInt64Array([101]))
	check(init == OK, "nonempty registered scene-body control")
	if init != OK:
		owner.shutdown()
		view.queue_free()
		print("OBJECTSHARD_RAPIER_SCOUT_PROBE ", JSON.stringify({"classification":"CONTROL_INVALID","failures":failures,"initialize":init}))
		quit(2)
		return
	check(not owner.has_method("step_interval"), "pinned production interface lacks bounded variable-duration segment entry")
	var raw: RID = PhysicsServer2D.body_create()
	var raw_shape: RID = PhysicsServer2D.rectangle_shape_create()
	if not raw.is_valid() or not raw_shape.is_valid():
		if raw.is_valid(): PhysicsServer2D.free_rid(raw)
		if raw_shape.is_valid(): PhysicsServer2D.free_rid(raw_shape)
		owner.shutdown()
		view.queue_free()
		print("OBJECTSHARD_RAPIER_SCOUT_PROBE ", JSON.stringify({"classification":"CONTROL_INVALID","reason":"raw_allocation"}))
		quit(2)
		return
	PhysicsServer2D.shape_set_data(raw_shape, Vector2(3,3))
	PhysicsServer2D.body_set_mode(raw, PhysicsServer2D.BODY_MODE_RIGID)
	PhysicsServer2D.body_add_shape(raw, raw_shape)
	PhysicsServer2D.body_set_collision_layer(raw, 0)
	PhysicsServer2D.body_set_collision_mask(raw, 0)
	PhysicsServer2D.body_set_param(raw, PhysicsServer2D.BODY_PARAM_MASS, 2.0)
	PhysicsServer2D.body_set_param(raw, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
	PhysicsServer2D.body_set_param(raw, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP, 0.0)
	PhysicsServer2D.body_set_space(raw, space)
	PhysicsServer2D.body_set_state(raw, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0, Vector2(60,60)))
	PhysicsServer2D.body_set_state(raw, PhysicsServer2D.BODY_STATE_CAN_SLEEP, false)
	PhysicsServer2D.body_set_state(raw, PhysicsServer2D.BODY_STATE_SLEEPING, false)
	PhysicsServer2D.body_set_state(raw, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(12,0))
	var before: Transform2D = PhysicsServer2D.body_get_state(raw, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var before_publication: Dictionary = owner.observe()
	var advanced: Dictionary = owner.advance()
	var after: Transform2D = PhysicsServer2D.body_get_state(raw, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var publication: Dictionary = owner.observe()
	check(advanced.get("accepted",false) and owner.manual_step_count()==1, "one owner integration")
	check(after.origin.x > before.origin.x, "raw fixture body moved under same-space owner integration")
	check(before_publication.body_ids == PackedInt64Array([101]) and publication.body_ids == PackedInt64Array([101]) and publication.step == 1,
		"moving raw member has no registered detached observation")
	var refused: Dictionary = owner.submit_commands({"generation":owner.generation(),"sequence":1,"target_step":owner.next_step(),
		"commands":[{"kind":"impulse","body_id":202,"impulse":Vector2(2,0),"torque":0.0}]})
	check(not refused.get("accepted",true) and refused.get("reason","")=="body_identity", "unknown raw logical member command refuses")
	check(owner.manual_step_count()==1 and owner.observe()==publication, "refusal changes no completed step/publication")
	var frontier: Dictionary = owner.capture_frontier()
	check(frontier.get("ok",false) and frontier.get("scope","")=="physics_session_only", "capture explicitly covers registered owner only, not coupled material")
	# Dispose deliberately foreign fixture resources before the space owner.
	PhysicsServer2D.free_rid(raw)
	PhysicsServer2D.free_rid(raw_shape)
	owner.shutdown()
	view.queue_free()
	await process_frame
	await process_frame
	check((get_meta(Owner.LEASES_META,{}) as Dictionary).is_empty(), "fixture lease retired")
	print("OBJECTSHARD_RAPIER_SCOUT_PROBE ", JSON.stringify({"classification":"EXPECTED_GAP_REPRODUCED" if failures.is_empty() else "GAP_NOT_REPRODUCED_OR_CONTROL_FAILED",
		"ok":failures.is_empty(),"assertions":assertions,"failures":failures,"engine":version,"platform":OS.get_name(),"raw_dx":after.origin.x-before.origin.x,
		"registered_ids":publication.body_ids,"empty_result":empty_result,"unknown_command":refused,
		"owner_sha256":FileAccess.get_sha256("res://scripts/rapier_owned_session.gd"),
		"bridge_sha256":FileAccess.get_sha256("res://scripts/rapier_physics_bridge.gd"),
		"test_sha256":FileAccess.get_sha256("res://tests/test_rapier_consumer_boundary.gd")}))
	quit(0 if failures.is_empty() else 1)
