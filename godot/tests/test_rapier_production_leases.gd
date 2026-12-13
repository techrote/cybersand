extends SceneTree

# Independent cross-route exclusion: a refused adapter must not acquire the
# live space, change its body, step it or release another adapter's lease.
const Session = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var witnesses: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(value: bool, name: String) -> void:
	checks += 1
	if not value:
		failures.append(name)


func admit(owner, compatibility: bool, space: RID, body: RigidBody2D) -> Error:
	var bodies: Array[RigidBody2D] = [body]
	return owner.initialize_compatibility(space, bodies, PackedVector2Array([Vector2(4, 4)])) if compatibility else owner.initialize(space, bodies, PackedVector2Array([Vector2(4, 4)]))


func retire(owner, compatibility: bool) -> void:
	if compatibility:
		owner.shutdown_compatibility()
	else:
		owner.shutdown()


func run_pair(first_compatibility: bool, second_compatibility: bool, repetition: int) -> void:
	var label := "%s_then_%s_%d" % ["compatibility" if first_compatibility else "owned", "compatibility" if second_compatibility else "owned", repetition]
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var space: RID = view.world_2d.space
	PhysicsServer2D.space_set_active(space, false)
	var body := RigidBody2D.new()
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 4)
	collision.shape = shape
	body.add_child(collision)
	view.add_child(body)
	var first = Session.new()
	var second = Session.new()
	check(admit(first, first_compatibility, space, body) == OK, label + ":first_admitted")
	var lease_before: Dictionary = (get_meta(Session.LEASES_META, {}) as Dictionary).duplicate(true)
	check(lease_before.has(space.get_id()), label + ":first_reserves_space")
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(3, -2))
	var second_error: Error = admit(second, second_compatibility, space, body)
	check(second_error == ERR_ALREADY_IN_USE, label + ":second_refused")
	check(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY) == Vector2(3, -2), label + ":refusal_preserves_velocity")
	check(get_meta(Session.LEASES_META, {}) == lease_before, label + ":refusal_preserves_lease")
	retire(second, second_compatibility)
	check(get_meta(Session.LEASES_META, {}) == lease_before, label + ":unadmitted_retirement_preserves_first")
	var before: int = first.manual_step_count()
	var response: Dictionary = first.step_compatibility() if first_compatibility else first.advance()
	check(response.get("accepted", false) and first.manual_step_count() == before + 1, label + ":first_remains_usable")
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(pose.origin.distance_to(Vector2(3, -2) * first.fixed_delta()) < 0.0001, label + ":actual_single_step_motion")
	retire(first, first_compatibility)
	retire(first, first_compatibility)
	check(not (get_meta(Session.LEASES_META, {}) as Dictionary).has(space.get_id()), label + ":idempotent_retirement_releases_space")
	var replacement = Session.new()
	check(admit(replacement, false, space, body) == OK, label + ":replacement_can_admit")
	retire(replacement, false)
	witnesses.append({"pair":label, "second_error":second_error, "first_step":response, "position":pose.origin})
	view.free()


func run() -> void:
	for repetition: int in range(4):
		for first_compatibility: bool in [false, true]:
			for second_compatibility: bool in [false, true]:
				run_pair(first_compatibility, second_compatibility, repetition)
	check((get_meta(Session.LEASES_META, {}) as Dictionary).is_empty(), "all_space_leases_retired")
	print("RAPIER_PRODUCTION_LEASE_TEST ", JSON.stringify({"ok":failures.is_empty(), "checks":checks, "failures":failures, "witnesses":witnesses}))
	quit(0 if failures.is_empty() else 1)
