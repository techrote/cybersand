extends SceneTree

# Lease identity must describe the actual registered bodies, in both routes.
# These are real scene/space moves, not mock membership answers.
const Session = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var witnesses: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)


func world() -> SubViewport:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	return view


func body(view: SubViewport, point: Vector2) -> RigidBody2D:
	var result := RigidBody2D.new()
	result.position = point
	result.gravity_scale = 0.0
	result.can_sleep = false
	result.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	result.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	result.linear_damp = 0.0
	result.angular_damp = 0.0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(4, 4)
	collision.shape = shape
	result.add_child(collision)
	view.add_child(result)
	return result


func admit(owner: RefCounted, compatibility: bool, space: RID, bodies: Array[RigidBody2D]) -> Error:
	var sizes := PackedVector2Array()
	for _index: int in range(bodies.size()):
		sizes.append(Vector2(4, 4))
	return owner.initialize_compatibility(space, bodies, sizes) if compatibility else owner.initialize(space, bodies, sizes)


func step(owner: RefCounted, compatibility: bool) -> Dictionary:
	return owner.step_compatibility() if compatibility else owner.advance()


func wrong_world(compatibility: bool, mixed: bool) -> void:
	var label := "%s/%s" % ["compatibility" if compatibility else "owned", "mixed" if mixed else "foreign"]
	var left: SubViewport = world()
	var right: SubViewport = world()
	var local: RigidBody2D = body(left, Vector2(10, 10))
	var foreign: RigidBody2D = body(right, Vector2(30, 10))
	var rid: RID = foreign.get_rid()
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION, 0.23)
	PhysicsServer2D.body_set_continuous_collision_detection_mode(rid, PhysicsServer2D.CCD_MODE_DISABLED)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(3, -2))
	var before: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var generation_before: int = int(get_meta(Session.GENERATION_META, 0))
	var owner: RefCounted = Session.new()
	var bodies: Array[RigidBody2D] = []
	if mixed:
		bodies.append(local)
	bodies.append(foreign)
	var error: int = admit(owner, compatibility, left.world_2d.space, bodies)
	check(error == ERR_INVALID_DATA, label + ":foreign membership refuses before acquisition")
	check(not owner.is_initialized() and owner.manual_step_count() == 0, label + ":refusal grants no stepping authority")
	check((get_meta(Session.LEASES_META, {}) as Dictionary).is_empty()
		and int(get_meta(Session.GENERATION_META, 0)) == generation_before, label + ":refusal spends no lease/generation")
	check(PhysicsServer2D.body_get_space(rid) == right.world_2d.space
		and PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM) == before
		and PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY) == Vector2(3, -2),
		label + ":foreign body remains owned by its real World")
	check(is_equal_approx(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION), 0.23)
		and PhysicsServer2D.body_get_continuous_collision_detection_mode(rid) == PhysicsServer2D.CCD_MODE_DISABLED,
		label + ":invalid registration cannot mutate foreign material or CCD")
	owner.shutdown()
	check(admit(owner, compatibility, right.world_2d.space, [foreign]) == OK,
		label + ":same adapter can admit actual World after refusal")
	var result: Dictionary = step(owner, compatibility)
	var after: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(result.get("accepted", false) and owner.manual_step_count() == 1
		and after.origin.distance_to(before.origin + Vector2(3, -2) * owner.fixed_delta()) < 0.00001,
		label + ":valid retry delivers exactly one real step")
	witnesses.append({"case":label,"initial_error":error,"retry":result})
	owner.shutdown()
	left.free()
	right.free()


func moved_member(compatibility: bool) -> void:
	var label: String = "moved/" + ("compatibility" if compatibility else "owned")
	var left: SubViewport = world()
	var right: SubViewport = world()
	var member: RigidBody2D = body(left, Vector2(10, 10))
	var owner: RefCounted = Session.new()
	check(admit(owner, compatibility, left.world_2d.space, [member]) == OK, label + ":initial admission")
	member.reparent(right)
	PhysicsServer2D.body_set_state(member.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(3, -2))
	var before: Transform2D = PhysicsServer2D.body_get_state(member.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	check(PhysicsServer2D.body_get_space(member.get_rid()) == right.world_2d.space, label + ":actual membership moved")
	var refused: Dictionary = step(owner, compatibility)
	check(not refused.get("accepted", false) and refused.get("reason") == "retired_body"
		and not owner.is_initialized() and owner.manual_step_count() == 0,
		label + ":membership loss retires before integration")
	check(PhysicsServer2D.body_get_state(member.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM) == before,
		label + ":membership refusal performs no hidden physical step")
	var next: RefCounted = Session.new()
	check(admit(next, false, right.world_2d.space, [member]) == OK, label + ":actual World can acquire moved body")
	var leases: Dictionary = (get_meta(Session.LEASES_META, {}) as Dictionary).duplicate(true)
	owner.shutdown()
	check((get_meta(Session.LEASES_META, {}) as Dictionary).get(right.world_2d.space.get_id())
		== leases.get(right.world_2d.space.get_id()), label + ":old cleanup cannot remove new authority")
	check(next.advance().get("accepted", false), label + ":new owner remains usable")
	witnesses.append({"case":label,"refused":refused,"next_step":next.manual_step_count()})
	next.shutdown()
	left.free()
	right.free()


func run() -> void:
	for compatibility: bool in [false, true]:
		for mixed: bool in [false, true]:
			wrong_world(compatibility, mixed)
		moved_member(compatibility)
	check((get_meta(Session.LEASES_META, {}) as Dictionary).is_empty(), "all membership leases retire")
	print("RAPIER_PRODUCTION_MEMBERSHIP ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"witnesses":witnesses}))
	quit(0 if failures.is_empty() else 1)
