extends SceneTree

const Session = preload("res://scripts/rapier_owned_session.gd")
const Fault = preload("res://tests/fixtures/rapier_owned_fault_session.gd")
const Legacy = preload("res://scripts/rapier_physics_bridge.gd")
var failures: Array[String] = []
var assertions: int = 0
var worlds: Array[Dictionary] = []
var owners: Array[RefCounted] = []

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	assertions += 1
	if not ok:
		failures.append(detail)
		push_error(detail)

func world(sleeping: bool = false) -> Dictionary:
	var view := SubViewport.new()
	view.size = Vector2i(80, 80)
	view.world_2d = World2D.new()
	root.add_child(view)
	var body := RigidBody2D.new()
	body.position = Vector2(20, 20)
	body.mass = 2.0
	body.gravity_scale = 0.0
	body.can_sleep = true
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 8)
	collider.shape = shape
	body.add_child(collider)
	view.add_child(body)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, sleeping)
	var value: Dictionary = {"view": view, "body": body, "space": view.world_2d.space}
	worlds.append(value)
	return value

func initialize(owner: RefCounted, w: Dictionary, compatibility: bool = false) -> int:
	owners.append(owner)
	var bodies: Array[RigidBody2D] = [w.body]
	var sizes := PackedVector2Array([Vector2(8, 8)])
	return owner.initialize_compatibility(w.space, bodies, sizes) if compatibility else owner.initialize(w.space, bodies, sizes)

func state(w: Dictionary) -> Array:
	var rid: RID = w.body.get_rid()
	return [PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)]

func envelope(owner: RefCounted) -> Dictionary:
	return {"generation": owner.generation(), "sequence": 1, "target_step": owner.next_step(),
		"commands": [{"kind": "impulse", "body_id": 1, "impulse": Vector2(2, 0), "torque": 0.0}]}

func host(owner: RefCounted) -> Dictionary:
	return {"generation": owner.generation(), "physics_step": owner.manual_step_count(),
		"native_tick": 0, "native_pending": false, "response_pending": false,
		"material_pending": false, "replacing": false}

func sleep_and_compatibility() -> void:
	for kind: String in ["legacy", "owned", "compatibility"]:
		var w: Dictionary = world(true)
		var before: Array = state(w)
		var owner: RefCounted = Legacy.new() if kind == "legacy" else Session.new()
		check(initialize(owner, w, kind == "compatibility") == OK, kind + " initializes")
		check(state(w) == before, kind + " acquisition preserves authoritative sleeping state and motion")
		check(owner.manual_step_count() == 0, kind + " acquisition does not integrate")
		if kind == "owned":
			check(not owner.step_compatibility().accepted, "owned owner rejects compatibility step")
			owner.shutdown_compatibility()
			check(owner.is_initialized(), "compatibility shutdown cannot retire owned owner")
			check(initialize(Session.new(), w, true) == ERR_ALREADY_IN_USE, "compatibility refuses live owned lease")
		elif kind == "compatibility":
			check(not owner.advance().accepted, "compatibility refuses owned step")
			check(not owner.submit_commands(envelope(owner)).accepted, "compatibility refuses owned commands")
			var stepped: Dictionary = owner.step_compatibility()
			check(stepped.accepted and stepped.step == 1 and owner.manual_step_count() == 1, "compatibility steps exactly once")
		owner.shutdown()
		owner.shutdown()
		var report: Dictionary = owner.terrain_resource_accounting()
		check(report.created_bodies == report.released_bodies and report.created_shapes == report.released_shapes
			and report.unreleased.is_empty(), kind + " raw terrain accounting closes")


func lease_admission() -> void:
	for first_compatibility: bool in [false, true]:
		for second_compatibility: bool in [false, true]:
			var label: String = "%s then %s" % ["compatibility" if first_compatibility else "owned",
				"compatibility" if second_compatibility else "owned"]
			var w: Dictionary = world()
			var first: RefCounted = Session.new()
			var second: RefCounted = Session.new()
			check(initialize(first, w, first_compatibility) == OK, label + " first acquires")
			var old_generation: int = first.generation()
			var before: Array = state(w)
			check(initialize(second, w, second_compatibility) == ERR_ALREADY_IN_USE, label + " competing admission refuses")
			second.shutdown()
			check(first.is_initialized() and state(w) == before and first.manual_step_count() == 0,
				label + " refused claimant cannot mutate or retire the owner")
			check(int((get_meta(Session.LEASES_META, {}) as Dictionary).get(w.space.get_id(), 0)) == old_generation,
				label + " original scalar lease survives")
			first.shutdown()
			check(initialize(second, w, second_compatibility) == OK and second.generation() > old_generation,
				label + " completed retirement permits fresh generation")
			first.shutdown()
			check(int((get_meta(Session.LEASES_META, {}) as Dictionary).get(w.space.get_id(), 0)) == second.generation(),
				label + " repeated old shutdown cannot release successor lease")
			second.shutdown()
	var w: Dictionary = world()
	var first: RefCounted = Fault.new()
	check(initialize(first, w, true) == OK, "compatibility cleanup fixture acquires")
	check(first.queue_hard_surface_chunk_snapshot(PackedInt32Array([1, 3, 7, 0, 50, 16, 2]))
		and first.process_hard_surface_collider_budget(1, 0) == 1, "compatibility cleanup fixture owns terrain")
	first.refuse_release_count = 1
	first.shutdown()
	check(first.terrain_resource_accounting().unreleased.size() == 1, "compatibility cleanup refusal is retained")
	check(initialize(Session.new(), w, false) == ERR_ALREADY_IN_USE
		and initialize(Session.new(), w, true) == ERR_ALREADY_IN_USE,
		"unretired compatibility resources keep both routes excluded")
	first.shutdown()
	check(first.terrain_resource_accounting().unreleased.is_empty()
		and not (get_meta(Session.LEASES_META, {}) as Dictionary).has(w.space.get_id()),
		"retry closes independent cleanup and releases compatibility lease")
	var successor: RefCounted = Session.new()
	check(initialize(successor, w) == OK, "closed compatibility cleanup admits successor")
	successor.shutdown()


func frontiers() -> void:
	var w: Dictionary = world()
	var owner: RefCounted = Session.new()
	check(initialize(owner, w) == OK, "frontier owner initializes")
	var before: Array = state(w)
	var publication: Dictionary = owner.observe()
	for _index: int in range(8):
		check(owner.can_advance().accepted, "read-only preflight is ready")
	check(state(w) == before and owner.observe() == publication and owner.manual_step_count() == 0, "preflight is observational")
	check(owner.capture_frontier().ok and owner.capture_frontier().scope == "physics_session_only", "local frontier limits its authority")
	check(owner.capture_frontier(host(owner)).ok, "completed host attestation admits capture")
	for key: String in ["native_pending", "response_pending", "material_pending", "replacing"]:
		var boundary: Dictionary = host(owner)
		boundary[key] = true
		check(not owner.capture_frontier(boundary).ok and owner.capture_frontier(boundary).reason == key, "capture refuses " + key)
	check(owner.submit_commands(envelope(owner)).accepted, "nonzero command retained")
	var status: Dictionary = owner.command_status()
	check(status.accepted_sequence == 1 and status.retained_count == 1 and status.dispatched_sequence == 0
		and status.published_sequence == 0, "admission is distinct from dispatch/publication")
	check(not owner.capture_frontier(host(owner)).ok and owner.capture_frontier().reason == "commands_pending", "capture preserves pending command")
	check(owner.advance().accepted, "retained command steps")
	status = owner.command_status()
	check(status.retained_count == 0 and status.dispatched_sequence == 1 and status.published_sequence == 1
		and status.completed_step == 1 and status.published_step == 1, "completed step is freshly published")
	check(is_equal_approx((state(w)[1] as Vector2).x, 1.0), "capture refusal did not lose actual impulse")
	var stale: Dictionary = host(owner)
	stale.physics_step = 0
	check(owner.capture_frontier(stale).reason == "stale_host_boundary", "stale capture frontier refused")
	owner.shutdown()


func allocation_and_retirement() -> void:
	var w: Dictionary = world()
	var owner: RefCounted = Fault.new()
	check(initialize(owner, w) == OK, "allocation owner initializes")
	check(owner.queue_hard_surface_chunk_snapshot(PackedInt32Array([1, 3, 7, 0, 50, 16, 2])), "first terrain admitted")
	check(owner.process_hard_surface_collider_budget(1, 0) == 1, "first terrain installed")
	var old: Array[Dictionary] = owner.terrain_server_rows()
	var old_shapes: int = owner.hard_surface_shape_count()
	var replacement := PackedInt32Array([1, 3, 11, 2, 50, 12, 2, 20, 50, 8, 2])
	owner.refuse_shape_after = owner.shape_attempts + 1
	check(owner.queue_hard_surface_chunk_snapshot(replacement), "replacement admitted")
	check(owner.submit_commands(envelope(owner)).accepted, "impulse retained behind terrain")
	var before: Array = state(w)
	check(owner.process_hard_surface_collider_budget(1, 0) == 0, "second staged shape allocation refuses")
	check(owner.terrain_server_rows() == old and owner.hard_surface_shape_count() == old_shapes, "refused partial replacement preserves actual old geometry")
	check(owner.pending_hard_surface_chunks() == 1 and owner.hard_surface_install_failure() == "shape_allocation", "failed replacement retains pending installation")
	check(not owner.can_advance().accepted and not owner.advance().accepted and state(w) == before, "failed terrain does not spend physical authority")
	check(owner.command_status().retained_count == 1, "failed terrain retains admitted command")
	owner.refuse_shape_after = -1
	check(owner.process_hard_surface_collider_budget(1, 0) == 1 and owner.pending_hard_surface_chunks() == 0
		and owner.hard_surface_install_failure().is_empty(), "same pending replacement recovers")
	check(owner.hard_surface_shape_count() == 2 and owner.terrain_server_rows() != old, "successful replacement has exact new geometry")
	check(owner.advance().accepted and is_equal_approx((state(w)[1] as Vector2).x, 1.0), "recovered original impulse reaches actual body")
	check(owner.advance().accepted and is_equal_approx((state(w)[1] as Vector2).x, 1.0), "recovered impulse does not replay")
	owner.refuse_release_count = 1
	owner.shutdown()
	var first: Dictionary = owner.terrain_resource_accounting()
	check(first.unreleased.size() == 1 and first.release_failures == 1, "one release refusal remains visible")
	check(first.released_bodies + first.released_shapes == first.created_bodies + first.created_shapes - 1, "one release refusal does not block unrelated cleanup")
	check(initialize(owner, w) == ERR_ALREADY_IN_USE, "unretired resource prevents reuse")
	check(initialize(Session.new(), w) == ERR_ALREADY_IN_USE and initialize(Session.new(), w, true) == ERR_ALREADY_IN_USE,
		"unretired owned resource prevents competing ownership on both routes")
	owner.shutdown()
	var final: Dictionary = owner.terrain_resource_accounting()
	check(final.unreleased.is_empty() and final.registered_bodies == 0 and final.registered_shapes == 0
		and final.created_bodies == final.released_bodies and final.created_shapes == final.released_shapes, "repeat shutdown closes exact raw resource accounting")
	owner.shutdown()
	check(owner.terrain_resource_accounting() == final, "closed retirement is idempotent")

func terrain_admission() -> void:
	var w: Dictionary = world()
	var owner: RefCounted = Fault.new()
	check(initialize(owner, w) == OK, "terrain schema owner initializes")
	var before: Array[Dictionary] = owner.terrain_server_rows()
	check(not owner.queue_hard_surface_chunk_snapshot(PackedInt32Array([1, 3, 7, 0, 0, -1, 2])), "negative terrain extent refused")
	var oversized := PackedInt32Array([1, 3, 3 + 4 * 32769])
	for _index: int in range(32769):
		oversized.append_array(PackedInt32Array([0, 50, 1, 1]))
	check(not owner.queue_hard_surface_chunk_snapshot(oversized), "32768 rectangle cap preserved")
	check(owner.terrain_server_rows() == before and owner.pending_hard_surface_chunks() == 0, "invalid terrain admission is observational")
	owner.refuse_body = true
	check(owner.queue_hard_surface_chunk_snapshot(PackedInt32Array([1, 3, 7, 0, 50, 16, 2])), "body-refusal packet admitted")
	check(owner.process_hard_surface_collider_budget(1, 0) == 0 and owner.pending_hard_surface_chunks() == 1
		and owner.hard_surface_install_failure() == "body_allocation", "body allocation refuses without invalid registered handle")
	check(owner.terrain_server_rows() == before, "body refusal preserves actual old terrain")
	owner.refuse_body = false
	check(owner.process_hard_surface_collider_budget(1, 0) == 1 and owner.can_advance().accepted, "body allocation retry completes original packet")
	owner.shutdown()

func _run() -> void:
	sleep_and_compatibility()
	lease_admission()
	frontiers()
	allocation_and_retirement()
	terrain_admission()
	for owner: RefCounted in owners:
		owner.shutdown()
	for w: Dictionary in worlds:
		w.view.queue_free()
	await process_frame
	await process_frame
	check((get_meta(Session.LEASES_META, {}) as Dictionary).is_empty(), "all space leases retired")
	print("RAPIER_PRODUCTION_OWNERSHIP_TEST ", JSON.stringify({"ok": failures.is_empty(),
		"assertions": assertions, "failures": failures, "engine": Engine.get_version_info(),
		"platform": OS.get_name(), "owner_sha256": FileAccess.get_sha256("res://scripts/rapier_owned_session.gd"),
		"bridge_sha256": FileAccess.get_sha256("res://scripts/rapier_physics_bridge.gd"),
		"test_sha256": FileAccess.get_sha256("res://tests/test_rapier_production_ownership.gd")}))
	quit(0 if failures.is_empty() else 1)
