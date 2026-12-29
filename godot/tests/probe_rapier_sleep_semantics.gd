extends SceneTree

# OBJECTSHARD-SUPPORTED-REST-001: selected-backend sleep semantics in a manual
# space (independent probe). One dynamic box in free fall per variant; after
# 3 steps it is set to sleep in different orders, then stepped and read back.
const SERVER: StringName = &"RapierPhysicsServer2D"


func _body(space: RID, origin: Vector2) -> RID:
	var body: RID = PhysicsServer2D.body_create()
	PhysicsServer2D.body_set_mode(body, PhysicsServer2D.BODY_MODE_RIGID)
	var shape: RID = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(shape, Vector2(1.5, 1.5))
	PhysicsServer2D.body_add_shape(body, shape)
	PhysicsServer2D.body_set_space(body, space)
	PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, origin))
	return body


func _step(space: RID) -> void:
	ClassDB.class_call_static(SERVER, &"space_step", space, 1.0 / 240.0)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)


func _initialize() -> void:
	var out: Dictionary = {"server": str(PhysicsServer2D.get_class()), "has_server": ClassDB.class_exists(SERVER)}
	# The project's default world space (its gravity), stepped manually as the
	# mechanical session does.
	var space: RID = root.get_world_2d().space
	PhysicsServer2D.space_set_active(space, false)
	var variants: Array[String] = ["sleep_only", "transform_then_sleep", "velocity_transform_sleep", "sleep_then_transform", "can_sleep_param",
		"moved_transform_then_sleep", "moved_transform_velocity_sleep", "velocity_then_sleep",
		"sleep_then_moved_transform", "velocity_sleep_moved_transform_sleep"]
	for v: int in range(variants.size()):
		var body: RID = _body(space, Vector2(10.0 * v, 0.0))
		for i: int in range(3):
			_step(space)
		var t: Transform2D = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)
		match variants[v]:
			"sleep_only":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"transform_then_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, t)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"velocity_transform_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, t)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"sleep_then_transform":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, t)
			"moved_transform_then_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, t.origin - Vector2(0, 0.5)))
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"moved_transform_velocity_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, t.origin - Vector2(0, 0.5)))
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"sleep_then_moved_transform":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, t.origin - Vector2(0, 0.5)))
			"velocity_sleep_moved_transform_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, t.origin - Vector2(0, 0.5)))
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"velocity_then_sleep":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			"can_sleep_param":
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_CAN_SLEEP, true)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
				PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		var asleep_set: bool = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING)
		var before: Vector2 = Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin
		var trace: Array = []
		for i: int in range(4):
			_step(space)
			trace.append([bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING)),
				snappedf(Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin.y - before.y, 0.0001)])
		out[variants[v]] = {"asleep_after_set": asleep_set, "after_steps": trace}
	# RigidBody2D nodes in the tree, as material bodies are (gravity_scale set).
	for variant: String in ["node_sleep", "node_gravity_scale_sleep", "node_property_sleeping", "node_ccd_cast_shape_sleep",
			"node_ccd_cast_ray_sleep"]:
		var node := RigidBody2D.new()
		var collision := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(3, 3)
		collision.shape = rect
		node.add_child(collision)
		node.position = Vector2(100.0 + out.size() * 10.0, 0.0)
		if variant == "node_gravity_scale_sleep":
			node.gravity_scale = 0.16
		if variant == "node_ccd_cast_shape_sleep":
			node.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
		if variant == "node_ccd_cast_ray_sleep":
			node.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
		root.add_child(node)
		var rid: RID = node.get_rid()
		for i: int in range(3):
			_step(space)
		if variant == "node_property_sleeping":
			node.sleeping = true
		else:
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		var asleep_set: bool = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
		var before: Vector2 = Transform2D(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin
		var trace: Array = []
		for i: int in range(4):
			_step(space)
			trace.append([bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
				snappedf(Transform2D(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin.y - before.y, 0.0001)])
		out[variant] = {"asleep_after_set": asleep_set, "after_steps": trace}
	# Two-phase rest: rewind (moved transform) weightless for one step, then
	# sleep and restore gravity scale without a transform change.
	for variant: String in ["arm_then_seal", "arm_then_seal_restore_before_sleep"]:
		var body: RID = _body(space, Vector2(300.0 + out.size() * 10.0, 0.0))
		for i: int in range(3):
			_step(space)
		var t: Transform2D = PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)
		PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, t.origin - Vector2(0, 0.5)))
		PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		var armed: Vector2 = Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin
		_step(space)
		var drift: float = Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin.y - armed.y
		if variant == "arm_then_seal":
			PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
			PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
			PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 1.0)
		else:
			PhysicsServer2D.body_set_param(body, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE, 1.0)
			PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
			PhysicsServer2D.body_set_state(body, PhysicsServer2D.BODY_STATE_SLEEPING, true)
		var trace: Array = []
		for i: int in range(4):
			_step(space)
			trace.append([bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING)),
				snappedf(Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin.y - armed.y, 0.0001)])
		# Impulse on the sealed body must wake it and move it.
		PhysicsServer2D.body_apply_central_impulse(body, Vector2(0, -20))
		_step(space)
		trace.append(["impulse", bool(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_SLEEPING)),
			snappedf(Transform2D(PhysicsServer2D.body_get_state(body, PhysicsServer2D.BODY_STATE_TRANSFORM)).origin.y - armed.y, 0.0001)])
		out[variant] = {"arming_drift": drift, "after_steps": trace}
	print("RAPIER_SLEEP_SEMANTICS ", JSON.stringify(out))
	quit(0)
