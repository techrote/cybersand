extends SceneTree

# Differential measurement, not an acceptance test or a solver correction.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const DT: float = 1.0 / 60.0
var rows: Array[Dictionary] = []
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _description(id: int, x: float, inertia: float, com: Vector2) -> Dictionary:
	return {"id": id, "rest_pose": Transform2D(0.0, Vector2(x, 40)), "pose": Transform2D(0.0, Vector2(x, 40)),
		"velocity": Vector2.ZERO, "omega": 0.0, "sleeping": false, "can_sleep": false, "static": false,
		"mass": 2.0, "inertia": inertia, "com": com, "gravity": 0.0,
		"linear_damp": 0.0, "angular_damp": 0.0, "friction": 0.2, "bounce": 0.0,
		"layer": 0, "mask": 0, "ccd": 0,
		"shapes": [{"kind": "rectangle", "data": Vector2(4, 6), "pose": Transform2D.IDENTITY, "disabled": false}]}


func _values(bodies: Array[RigidBody2D]) -> Array:
	var values: Array = []
	for body: RigidBody2D in bodies:
		values.append({"omega": float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			"inverse_inertia": PhysicsServer2D.body_get_direct_state(body.get_rid()).inverse_inertia,
			"reported_inertia": PhysicsServer2D.body_get_param(body.get_rid(), PhysicsServer2D.BODY_PARAM_INERTIA)})
	return values


func _step(space: RID) -> void:
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_step", space, DT)
	ClassDB.class_call_static(&"RapierPhysicsServer2D", &"space_flush_queries", space)


func _case(impulse: float, com: Vector2, warm: bool, owned: bool) -> void:
	var bodies: Array[RigidBody2D] = []
	var candidate: RefCounted = null
	var view: SubViewport
	if owned:
		candidate = Candidate.new()
		var spec: Dictionary = {"schema": 1, "source_generation": 0, "source_step": 0,
			"fixed_delta": DT, "bodies": [_description(101, 30, 10.0, com), _description(202, 60, 20.0, com)], "joints": []}
		if not candidate.stage(self, spec).ok or not candidate.activate().ok:
			failures.append("owned fixture admission")
			return
		view = candidate._view
		bodies = [candidate._bodies[101], candidate._bodies[202]]
	else:
		view = SubViewport.new()
		view.world_2d = World2D.new()
		root.add_child(view)
		PhysicsServer2D.space_set_active(view.world_2d.space, false)
		for index: int in 2:
			var body := RigidBody2D.new()
			body.position = Vector2(30 + index * 30, 40)
			body.mass = 2.0
			body.inertia = 10.0 + index * 10.0
			body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
			body.center_of_mass = com
			body.gravity_scale = 0.0
			body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			body.linear_damp = 0.0
			body.angular_damp = 0.0
			body.can_sleep = false
			body.collision_layer = 0
			body.collision_mask = 0
			var shape := RectangleShape2D.new()
			shape.size = Vector2(4, 6)
			var collision := CollisionShape2D.new()
			collision.shape = shape
			body.add_child(collision)
			view.add_child(body)
			bodies.append(body)
	if warm:
		if owned:
			candidate.advance()
		else:
			_step(view.world_2d.space)
	var before: Array = _values(bodies)
	if owned:
		var outcome: Dictionary = candidate.submit_commands({"generation": candidate.generation(),
			"sequence": 1, "target_step": int(candidate.observe().step) + 1, "commands": [
				{"kind": "impulse", "body_id": 101, "impulse": Vector2.ZERO, "torque": -impulse},
				{"kind": "impulse", "body_id": 202, "impulse": Vector2.ZERO, "torque": impulse}]})
		if not outcome.accepted:
			failures.append("owned command admission")
	else:
		PhysicsServer2D.body_apply_torque_impulse(bodies[0].get_rid(), -impulse)
		PhysicsServer2D.body_apply_torque_impulse(bodies[1].get_rid(), impulse)
	var dispatched: Array = _values(bodies)
	if owned:
		candidate.advance()
	else:
		_step(view.world_2d.space)
	var after: Array = _values(bodies)
	rows.append({"impulse": impulse, "com": [com.x, com.y], "warm": warm, "owned": owned,
		"before": before, "after_queue_or_direct_dispatch": dispatched, "after_solver": after,
		"expected_relative": impulse * 0.15,
		"actual_relative": float(after[1].omega) - float(after[0].omega)})
	if owned:
		candidate.retire()
	else:
		view.free()


func _run() -> void:
	for impulse: float in [1.0, 4.71404520791032, 10.0, 100.0, 471.404520791032]:
		for com: Vector2 in [Vector2.ZERO, Vector2(0.25, -0.5)]:
			for warm: bool in [false, true]:
				for owned: bool in [false, true]:
					_case(impulse, com, warm, owned)
	await process_frame
	await process_frame
	if not (get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty():
		failures.append("lease retirement")
	print("RAPIER_ROTARY_IMPULSE_PRECISION ", JSON.stringify({"ok": failures.is_empty(), "failures": failures,
		"rows": rows, "scope": "differential observed values only; not numerical acceptance",
		"engine": Engine.get_version_info(),
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/probe_rotary_impulse_precision.gd")}))
	quit(0 if failures.is_empty() else 1)
