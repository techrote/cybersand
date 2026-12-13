extends SceneTree

const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"

class RefusingOwner extends "res://scripts/rapier_owned_session.gd":
	var blocked_rid: int = 0
	func _release_terrain_resource(rid: RID, kind: String) -> bool:
		if rid.get_id() == blocked_rid: return false
		return super._release_terrain_resource(rid, kind)

var checks: int = 0
var failures: Array[String] = []
var receipts: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("EVALUATOR_RETIREMENT: " + label)

func scene_for(kind: String) -> Node:
	var path: String = "res://rapier_synthesis.tscn" if kind == "synthesis" else "res://rapier_continuity.tscn"
	var scene: Node = load(path).instantiate()
	scene._paused = true
	if kind == "synthesis": scene._count = 1
	root.add_child(scene)
	if kind == "continuity":
		check(scene.select_mode(0), "actual continuity free-body assembly admitted")
		scene.set_paused(true)
	return scene

func rows(scene: Node) -> Array:
	return scene.retirement_rows() if scene.has_method("retirement_rows") else []

func has_pending_raw(scene: Node) -> bool:
	for row: Dictionary in rows(scene):
		if not row.get("complete", true) and int(row.get("terrain_rids", 0)) == 1 \
				and int(row.get("retained_worlds", 0)) == 1:
			return true
	return false

func no_pending_raw(scene: Node) -> bool:
	for row: Dictionary in rows(scene):
		if int(row.get("terrain_rids", 0)) != 0 or int(row.get("retained_worlds", 0)) != 0: return false
	return true

func install_refusal(scene: Node, kind: String) -> Dictionary:
	var fault: RefCounted = RefusingOwner.new()
	var bodies: Array[RigidBody2D] = []
	var sizes := PackedVector2Array()
	var ids := PackedInt64Array()
	var view: SubViewport
	var candidate_weak: WeakRef
	if kind == "synthesis":
		view = scene._viewport
		bodies.assign(scene._bodies)
		sizes = scene._sizes.duplicate()
		for index: int in bodies.size(): ids.append(index + 1)
		scene._session.shutdown()
	else:
		var candidate: RefCounted = scene._candidate
		candidate_weak = weakref(candidate)
		view = candidate._view
		var sample: Dictionary = candidate.observe()
		ids = sample.body_ids.duplicate()
		for index: int in ids.size():
			bodies.append(candidate._bodies[ids[index]])
			sizes.append(Vector2(sample.states[index * 10 + 7], sample.states[index * 10 + 8]))
		candidate._owner.shutdown()
	check(fault.initialize_owned(view.world_2d.space, bodies, sizes, ids) == OK,
		kind + " actual body cohort admits the release-refusal owner")
	if kind == "synthesis":
		fault.rebuild_hard_surface_colliders_from_rectangles_chunked(scene._world.get_hard_surface_rectangles(), 1024, 512)
		scene._session = fault
		scene._publication = fault.observe()
	else:
		scene._candidate._owner = fault
		scene._observation = scene._candidate.observe()
	var blocked: RID = fault._hard_surface_body
	if not fault._hard_surface_chunk_bodies.is_empty(): blocked = fault._hard_surface_chunk_bodies[0]
	fault.blocked_rid = blocked.get_id()
	return {"fault":fault, "world":weakref(view.world_2d), "candidate":candidate_weak,
		"space":view.world_2d.space, "space_id":view.world_2d.space.get_id(), "blocked":blocked}

func pending_checks(scene: Node, witness: Dictionary, label: String) -> void:
	var fault: RefCounted = witness.fault
	var accounting: Dictionary = fault.terrain_resource_accounting()
	check(not fault.is_initialized(), label + " old stepping authority closes")
	check(accounting.registered_bodies == 0 and accounting.registered_shapes == 0 \
		and accounting.unreleased.size() == 1, label + " unrelated raw resources retire independently")
	check(witness.world.get_ref() != null, label + " exact old World2D survives the refused dependent RID")
	check(has_pending_raw(scene), label + " consumer exposes one pending raw RID and retained World")
	check((get_meta(LEASES_META, {}) as Dictionary).has(witness.space_id), label + " pending resource retains old lease")
	if witness.world.get_ref() != null:
		check(PhysicsServer2D.body_get_space(witness.blocked) == witness.space \
			and PhysicsServer2D.space_get_direct_state(witness.space) != null,
			label + " actual retained body remains in its live original space")
	if witness.candidate != null:
		check(witness.candidate.get_ref() != null, label + " retired semantic candidate retains custody")
		if witness.candidate.get_ref() != null:
			var resource_rows: Dictionary = witness.candidate.get_ref().resources()
			check(resource_rows.body_nodes == 0 and resource_rows.viewport == 0 \
				and resource_rows.joint_rids == 0, label + " unrelated semantic nodes and joints retire")
	receipts.append({"case":label, "rows":rows(scene), "terrain":accounting})

func final_checks(scene: Node, witness: Dictionary, label: String) -> void:
	var accounting: Dictionary = witness.fault.terrain_resource_accounting()
	check(accounting.registered_bodies == 0 and accounting.registered_shapes == 0 \
		and accounting.unreleased.is_empty(), label + " raw final rows reach exact zero")
	check(witness.world.get_ref() == null, label + " World retires only after its dependent RID")
	check(not (get_meta(LEASES_META, {}) as Dictionary).has(witness.space_id), label + " old lease finally releases")
	check(no_pending_raw(scene), label + " host reports exact final raw and World counts")

func drain_frames() -> void:
	await physics_frame
	await physics_frame
	await process_frame
	await process_frame

func replacement_case(kind: String, operation: String) -> void:
	var scene: Node = scene_for(kind)
	await drain_frames()
	var witness: Dictionary = install_refusal(scene, kind)
	var steps: int = scene._total_steps
	if kind == "synthesis":
		scene._replace_world()
	elif operation == "fresh":
		check(scene.select_mode(0), "fresh assembly replacement succeeds")
	elif operation == "reconstruct":
		check(scene.capture_state().ok and scene.reconstruct().ok, "captured semantic replacement succeeds")
	else:
		check(scene.structural_change("split").ok, "authored structural replacement succeeds")
	await drain_frames()
	pending_checks(scene, witness, kind + "/" + operation)
	check(scene._total_steps == steps, kind + " cleanup does not secretly integrate physics")
	witness.fault.blocked_rid = 0
	await drain_frames()
	# Pre-correction cleanup is only for safely ending this failing specimen;
	# it follows the unchanged assertions, never manufactures host retirement.
	var before_manual_cleanup: Dictionary = witness.fault.terrain_resource_accounting()
	check(before_manual_cleanup.unreleased.is_empty(), kind + " existing host callback retries admitted custody")
	if not before_manual_cleanup.unreleased.is_empty(): witness.fault.shutdown()
	final_checks(scene, witness, kind + "/" + operation)
	if kind == "synthesis":
		var before: int = scene._session.manual_step_count()
		scene._tick()
		check(scene._session.manual_step_count() == before + 1, "successor coupled World remains mechanically usable")
	else:
		check(scene.step_once().get("accepted", false), "successor semantic assembly remains mechanically usable")
	scene.free()
	await drain_frames()

func exit_handoff_case(kind: String) -> void:
	var scene: Node = scene_for(kind)
	await drain_frames()
	var witness: Dictionary = install_refusal(scene, kind)
	var old_scene: WeakRef = weakref(scene)
	scene.free()
	await drain_frames()
	check(old_scene.get_ref() == null, kind + " exiting scene itself retires")
	check(witness.world.get_ref() != null, kind + " exit retains unresolved raw resource World")
	check(get_meta(RETIREMENT_META, []).size() > 0, kind + " exit hands off explicit custody")
	var receiving: String = "continuity" if kind == "synthesis" else "synthesis"
	var receiver: Node = scene_for(receiving)
	await drain_frames()
	pending_checks(receiver, witness, kind + "/exit-to-" + receiving)
	var before: int = receiver._total_steps
	witness.fault.blocked_rid = 0
	await drain_frames()
	check(witness.fault.terrain_resource_accounting().unreleased.is_empty(), receiving + " independently retries inherited custody")
	if not witness.fault.terrain_resource_accounting().unreleased.is_empty(): witness.fault.shutdown()
	final_checks(receiver, witness, kind + "/exit-to-" + receiving)
	check(receiver._total_steps == before, receiving + " inherited cleanup performs no physical step")
	receiver.free()
	await drain_frames()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	await replacement_case("synthesis", "replace")
	for operation: String in ["fresh", "reconstruct", "split"]:
		await replacement_case("continuity", operation)
	await exit_handoff_case("synthesis")
	await exit_handoff_case("continuity")
	check((get_meta(LEASES_META, {}) as Dictionary).is_empty(), "all old and successor leases reach final zero")
	for custody: RefCounted in get_meta(RETIREMENT_META, []):
		check(custody.retry().get("complete", false), "exit handoff final rows close")
	remove_meta(RETIREMENT_META)
	print("RAPIER_EVALUATOR_RETIREMENT_TEST ", JSON.stringify({"ok":failures.is_empty(), "checks":checks,
		"failures":failures, "receipts":receipts,
		"scope":"Actual evaluator replacement and exit under one independently refused terrain RID; no physical-owner acceptance"}))
	quit(0 if failures.is_empty() else 1)
