extends SceneTree

const Session = preload("res://scripts/physical_actor_session.gd")
class RefusedBridge extends "res://scripts/rapier_physics_bridge.gd":
	var refuse_retirement := true
	var refused_rid: int = 0
	func _release_terrain_resource(rid: RID, kind: String) -> bool:
		if refuse_retirement and kind == "body" and rid.get_id() == refused_rid: return false
		return super._release_terrain_resource(rid,kind)

var checks := 0
var failures: Array[String] = []

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("SHARED_SPACE_RETIREMENT: " + label)

func actual_position(body: RigidBody2D) -> Vector2:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	return pose.origin

func two_physical_frames() -> void:
	await physics_frame
	await physics_frame
	await process_frame

func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	var space: RID = view.world_2d.space
	var session := Session.new()
	var old_bridge := RefusedBridge.new()
	session.bridge = old_bridge
	view.add_child(session)
	check(session.configure([{"model":&"gyrocrate","producer":&"policy","position":Vector2(80,80)}],space,1),
		"direct physical session admits in common World")
	old_bridge.refused_rid = old_bridge._hard_surface_body.get_id()
	var manual_steps: int = old_bridge.manual_step_count()
	var sentinel := RigidBody2D.new()
	sentinel.position = Vector2(500,50)
	sentinel.gravity_scale = 0.0
	sentinel.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	sentinel.linear_damp = 0.0
	sentinel.can_sleep = false
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	sentinel.add_child(collision)
	view.add_child(sentinel)
	session.close()
	var custody: RefCounted = session.retirement_custody()
	var closed_id: int = session.get_instance_id()
	session.free()
	check(not is_instance_id_valid(closed_id) and not old_bridge.is_initialized(),"closed direct session nodes and authority retire independently")
	var pending: Dictionary = custody.rows()
	check(not pending.complete and pending.terrain_rids == 1 and pending.retained_worlds == 1,
		"one refused raw resource retains exact common World custody")
	check(PhysicsServer2D.body_get_space(sentinel.get_rid()) == space,
		"unrelated sentinel shares the retained World")
	# Ordinary automatic integration is the current owner of this common space.
	# A cleanup retry may retire its own raw RID, but cannot change that policy.
	PhysicsServer2D.space_set_active(space,true)
	PhysicsServer2D.body_set_state(sentinel.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,Vector2(60,0))
	var before: Vector2 = actual_position(sentinel)
	custody.retry()
	check(PhysicsServer2D.space_is_active(space),"refused cleanup preserves active common-space integration")
	await two_physical_frames()
	check(actual_position(sentinel).x > before.x + 0.1,"unrelated actual body continues moving after refused cleanup")
	# A paused common space is equally authoritative. Retrying an already closed
	# adapter cannot reactivate it either, including on successful final release.
	PhysicsServer2D.space_set_active(space,false)
	before = actual_position(sentinel)
	custody.retry()
	check(not PhysicsServer2D.space_is_active(space),"refused cleanup preserves paused common-space integration")
	await two_physical_frames()
	check(actual_position(sentinel) == before,"cleanup performs no hidden integration of paused common World")
	old_bridge.refuse_retirement = false
	var final: Dictionary = custody.retry()
	check(final.complete and final.terrain_rids == 0 and final.retained_worlds == 0,
		"successful retry closes exact dependent-resource custody")
	check(not PhysicsServer2D.space_is_active(space),"successful cleanup preserves current paused integration policy")
	check(final.terrain.created_bodies == final.terrain.released_bodies
		and final.terrain.created_shapes == final.terrain.released_shapes
		and final.terrain.registered_bodies == 0 and final.terrain.registered_shapes == 0
		and final.terrain.unreleased.is_empty(),"raw body and shape allocation ledger closes exactly")
	check(old_bridge.manual_step_count() == manual_steps,"all retirement retries leave manual step count unchanged")
	check(PhysicsServer2D.body_get_space(sentinel.get_rid()) == space,"independent live World and sentinel remain after old custody closes")
	PhysicsServer2D.space_set_active(space,true)
	before = actual_position(sentinel)
	custody.retry()
	check(PhysicsServer2D.space_is_active(space),"idempotent completed custody preserves later owner policy")
	await two_physical_frames()
	check(actual_position(sentinel).x > before.x + 0.1,"unrelated body resumes ordinary movement after final old retirement")
	view.free()
	print("RAPIER_SHARED_SPACE_RETIREMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"pending":pending,"final":final,
		"scope":"direct physical session cleanup in a live shared World, actual unrelated body motion"}))
	quit(0 if failures.is_empty() else 1)
