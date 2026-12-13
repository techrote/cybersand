extends SceneTree

const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")

class PoseTrace extends "res://scripts/rapier_semantic_reconstruction.gd":
	var pose_differences: Array[Dictionary] = []
	func _verify_prepared_motion() -> String:
		var result: String = super._verify_prepared_motion()
		if result == "prepared_pose_drift":
			for body: Dictionary in _spec.bodies:
				var actual: Transform2D = PhysicsServer2D.body_get_state(_bodies[body.id].get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
				var wanted: Transform2D = body.pose
				pose_differences.append({"id":body.id, "actual_origin":[actual.origin.x, actual.origin.y],
					"expected_origin":[wanted.origin.x, wanted.origin.y],
					"actual_basis":[actual.x.x, actual.x.y, actual.y.x, actual.y.y],
					"expected_basis":[wanted.x.x, wanted.x.y, wanted.y.x, wanted.y.y],
					"actual_angle":actual.get_rotation(), "expected_angle":wanted.get_rotation(),
					"max_basis_error":maxf(actual.x.distance_to(wanted.x), actual.y.distance_to(wanted.y))})
		return result

class ExitHost extends Node:
	var candidate: RefCounted
	var receipts: Array[Dictionary]
	func _exit_tree() -> void:
		receipts.append(candidate.retire())

var assertions := 0
var failures: Array[String] = []
var differences: Array[Dictionary] = []

func _init() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	assertions += 1
	if not ok:
		failures.append(detail)
		push_error(detail)

func body(id: int, point: Vector2, fixed: bool) -> Dictionary:
	return {"id":id,"rest_pose":Transform2D(0,point),"pose":Transform2D(0,point),"velocity":Vector2.ZERO,
		"omega":0.0,"sleeping":false,"can_sleep":true,"static":fixed,"mass":2.0,"inertia":693.333333333,
		"com":Vector2.ZERO,"gravity":0.0,"linear_damp":0.0,"angular_damp":0.0,"friction":0.2,"bounce":0.0,
		"layer":1,"mask":0,"ccd":2,
		"shapes":[{"kind":"rectangle","data":Vector2(8,64),"pose":Transform2D.IDENTITY,"disabled":false}]}

func specimen() -> Dictionary:
	var anchor: Dictionary = body(101, Vector2(512, 120), true)
	anchor.shapes[0].data = Vector2(10, 10)
	return {"schema":1,"source_generation":0,"source_step":0,"fixed_delta":1.0/60.0,
		"bodies":[anchor, body(102, Vector2(512, 157), false)],
		"joints":[{"id":501,"kind":"pin","a":101,"b":102,"anchor_a":Vector2(0,5),"anchor_b":Vector2(0,-32),
			"collisions_disabled":true,"parameters":{"softness":0.0,"lower":-0.9,"upper":0.9,
				"motor_velocity":0.75,"limit_enabled":false,"motor_enabled":true}}]}

func run() -> void:
	var source: RefCounted = Candidate.new()
	check(source.stage(self, specimen()).ok and source.activate().ok, "motor source initializes")
	for _index: int in range(90):
		check(source.advance().accepted, "motor source integrates")
	check(source.submit_commands({"generation":source.generation(),"sequence":1,"target_step":91,
		"commands":[{"kind":"impulse_at","body_id":102,"impulse":Vector2(18,-8),"offset":Vector2(0,24)}]}).accepted,
		"motor retains actual application-point input")
	check(source.advance().accepted, "motor input completes")
	var captured: Dictionary = source.capture()
	check(captured.ok, "motor capture is completed")
	var candidate := PoseTrace.new()
	var staged: Dictionary = candidate.stage(self, captured.state)
	differences.assign(candidate.pose_differences)
	check(staged.ok, "motor snapshot survives actual backend transform roundtrip")
	if staged.ok:
		check(candidate.activate(source).ok, "same completed motor snapshot replaces transactionally")
		var current: Dictionary = candidate.capture().state
		var old: RefCounted = Candidate.new()
		check(old.stage(self, current).ok, "fresh replacement witness stages before physical edit")
		var rid: RID = candidate._bodies[102].get_rid()
		var before: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var moved := Transform2D(before.get_rotation() + 0.0001, before.origin)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, moved)
		# Re-preparation accepts its own captured representation, but a changed
		# live pose still differs from the original full capture witness.
		check(old.activate(candidate).reason == "stale_replacement",
			"meaningful same-step rotation remains refused")
		old.retire()
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, before)
	else:
		candidate.retire()
		candidate = null
	if OS.get_environment("CYBERSAND_FRONTIER_POSE_ONLY") != "1":
		var retiring: RefCounted = Candidate.new()
		check(retiring.stage(self, specimen()).ok and retiring.activate().ok, "exit fixture initializes")
		var host := ExitHost.new()
		host.candidate = retiring
		var receipts: Array[Dictionary] = []
		host.receipts = receipts
		root.add_child(host)
		host.free()
		check(receipts.size() == 1 and not receipts[0].get("complete", true), "busy-parent exit reports pending node retirement")
		var pending: Dictionary = retiring.resources()
		check(pending.body_nodes == 2 and pending.viewport == 1 and pending.joint_rids == 0
			and not pending.owner_initialized and not pending.active, "pending node counts remain exact while physics authority is closed")
		check(not retiring.advance().accepted and not retiring.capture().ok, "retirement cannot regain mechanical authority")
		await process_frame
		await process_frame
		var completed: Dictionary = retiring.retire()
		check(completed.get("complete", false) and completed.after.body_nodes == 0
			and completed.after.viewport == 0 and completed.after.joint_rids == 0, "deferred exit closes actual final resource accounting")
		check(retiring.retire() == completed, "completed retirement remains idempotent")
	if candidate != null: candidate.retire()
	source.retire()
	var terrain: RefCounted = Candidate.new()
	check(terrain.stage(self,specimen()).ok and terrain.activate().ok,"unsupported terrain fixture initializes")
	check(terrain._owner.queue_hard_surface_chunk_snapshot(PackedInt32Array([1,3,7,0,50,16,2]))
		and terrain._owner.process_hard_surface_collider_budget(1,0) == 1,"out-of-schema terrain is actually installed")
	check(terrain.capture().reason == "unsupported_terrain","completed bridge terrain cannot disappear from a semantic capture")
	terrain.retire()
	await process_frame
	await process_frame
	check(terrain.retire().complete,"unsupported installed terrain retires with the private assembly")
	check((get_meta(Candidate.Owner.LEASES_META, {}) as Dictionary).is_empty(), "frontier fixtures release all leases")
	print("RAPIER_RECONSTRUCTION_FRONTIERS ", JSON.stringify({"ok":failures.is_empty(),"assertions":assertions,
		"failures":failures,"pose_differences":differences,"engine":Engine.get_version_info(),
		"source_sha256":FileAccess.get_sha256("res://scripts/rapier_semantic_reconstruction.gd")}))
	quit(0 if failures.is_empty() else 1)
