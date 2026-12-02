extends SceneTree

# Independent replacement witnesses: actual momentum and native scene/lease
# counts complement the helper's own resource ledger and success receipts.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const AllocationFault = preload("res://tests/fixtures/rapier_semantic_fault_candidate.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var receipts: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures.append(name)


func body(id: int, x: float) -> Dictionary:
	return {"id":id, "rest_pose":Transform2D(0.0, Vector2(x, 0)), "pose":Transform2D(0.0, Vector2(x, 0)),
		"velocity":Vector2.ZERO, "omega":0.0, "sleeping":false, "can_sleep":true, "static":false,
		"mass":2.0, "inertia":20.0, "com":Vector2.ZERO, "gravity":0.0, "linear_damp":0.0,
		"angular_damp":0.0, "friction":0.0, "bounce":0.0, "layer":0, "mask":0, "ccd":0,
		"shapes":[{"kind":"rectangle", "data":Vector2(4, 4), "pose":Transform2D.IDENTITY, "disabled":false}]}


func fixture(articulated: bool = false) -> Dictionary:
	var bodies: Array = [body(11, 0)]
	var joints: Array = []
	if articulated:
		bodies.append(body(22, 10))
		bodies.append(body(33, 20))
		for index: int in range(2):
			joints.append({"id":101 + index, "kind":"pin", "a":11 * (index + 1), "b":11 * (index + 2),
				"anchor_a":Vector2(5, 0), "anchor_b":Vector2(-5, 0), "collisions_disabled":true,
				"parameters":{"softness":0.0, "lower":-1.0, "upper":1.0, "motor_velocity":0.0, "limit_enabled":false, "motor_enabled":false}})
	return {"schema":1, "source_generation":0, "source_step":0, "fixed_delta":1.0 / 60.0, "bodies":bodies, "joints":joints}


func boundary(candidate) -> Dictionary:
	return {"generation":candidate.generation(), "physics_step":candidate.observe().step, "native_tick":0,
		"native_pending":false, "response_pending":false, "material_pending":false, "replacing":false}


func velocity(candidate) -> Vector2:
	return PhysicsServer2D.body_get_state(candidate._bodies[11].get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)


func command(generation: int, sequence: int, step: int) -> Dictionary:
	return {"generation":generation, "sequence":sequence, "target_step":step,
		"commands":[{"kind":"impulse", "body_id":11, "impulse":Vector2(6, -4), "torque":0.0}]}


func run_cycle(index: int) -> void:
	var live = Candidate.new()
	check(live.stage(self, fixture()).ok and live.activate().ok, "live admitted %d" % index)
	var saved: Dictionary = live.capture(boundary(live)).state
	var initial_leases: Dictionary = (get_meta(Owner.LEASES_META, {}) as Dictionary).duplicate(true)
	var initial_children: int = root.get_child_count()
	for body_failure: int in range(3):
		var failing = AllocationFault.new()
		failing.fail_body_at = body_failure
		var result: Dictionary = failing.stage(self, fixture(true))
		check(not result.ok and result.reason == "body_allocation", "body allocation refusal %d/%d" % [index, body_failure])
		check(not failing.resources().active and not failing.resources().owner_initialized,
			"failed allocation immediately closes physical authority")
		await process_frame
		await process_frame
		check(failing.resources().body_nodes == 0 and failing.resources().joint_rids == 0 and failing.resources().viewport == 0
			and failing.resources().terrain_rids == 0 and failing.resources().retained_worlds == 0 and failing.resources().retirement_complete,
			"partial body resources retired %d/%d" % [index, body_failure])
		check(root.get_child_count() == initial_children and get_meta(Owner.LEASES_META, {}) == initial_leases,
			"independent scene and lease accounting %d/%d" % [index, body_failure])
		check(live.capture(boundary(live)).state == saved, "existing World unchanged after body refusal")
	for joint_failure: int in range(2):
		var failing = AllocationFault.new()
		failing.fail_joint_at = joint_failure
		var result: Dictionary = failing.stage(self, fixture(true))
		check(not result.ok and result.reason == "joint_allocation", "joint allocation refusal %d/%d" % [index, joint_failure])
		check(not failing.resources().active and not failing.resources().owner_initialized
			and failing.resources().joint_rids == 0, "joint refusal immediately closes authority and joint resources")
		await process_frame
		await process_frame
		check(failing.resources().body_nodes == 0 and failing.resources().joint_rids == 0 and failing.resources().viewport == 0
			and failing.resources().terrain_rids == 0 and failing.resources().retained_worlds == 0 and failing.resources().retirement_complete,
			"earlier allocated joint and all bodies retired")
		check(root.get_child_count() == initial_children and get_meta(Owner.LEASES_META, {}) == initial_leases,
			"independent partial joint accounting")
		check(live.capture(boundary(live)).state == saved, "existing World unchanged after joint refusal")
	var prepared = Candidate.new()
	check(prepared.stage(self, saved).ok and prepared.observe().step == 0, "replacement prepared with no integration")
	var old_generation: int = live.generation()
	check(live.submit_commands(command(old_generation, 1, 1)).accepted, "pending impulse admitted")
	var refused: Dictionary = prepared.activate(live, boundary(live))
	check(not refused.ok and refused.reason == "previous_capture_refused", "pending mechanical effect blocks activation")
	check(live.resources().active and velocity(live) == Vector2.ZERO, "refused activation neither retires nor spends pending impulse")
	check(live.advance().accepted, "original live World still advances")
	check(velocity(live).distance_to(Vector2(3, -2)) < 0.0001, "retained impulse physically delivered exactly once")
	refused = prepared.activate(live, boundary(live))
	check(not refused.ok and refused.reason == "stale_replacement" and live.resources().active, "completed step makes prepared snapshot stale")
	prepared.retire()
	var current: Dictionary = live.capture(boundary(live)).state
	var replacement = Candidate.new()
	check(replacement.stage(self, current).ok, "fresh replacement staged")
	check(replacement.activate(live, boundary(live)).ok, "fresh replacement activated")
	check(live.resources().retired and not live.resources().active and not live.resources().owner_initialized
		and live.resources().body_nodes == 1 and live.resources().viewport == 1 and not live.resources().retirement_complete,
		"old World truthfully reports queued scene resources with closed authority")
	check(not live.submit_commands(command(old_generation, 2, 2)).accepted,
		"retired World rejects old commands")
	check(replacement.generation() != old_generation and replacement.observe().step == 0, "replacement has new generation without hidden steps")
	check(not replacement.submit_commands(command(old_generation, 1, 1)).accepted, "new World refuses old generation")
	check(velocity(replacement).distance_to(Vector2(3, -2)) < 0.0001, "reconstructed momentum preserved")
	check(replacement.advance().accepted and velocity(replacement).distance_to(Vector2(3, -2)) < 0.0001,
		"refused stale command has no physical effect")
	receipts.append({"cycle":index, "previous_generation":old_generation, "replacement_generation":replacement.generation(),
		"actual_velocity":velocity(replacement), "old_resources":live.resources()})
	replacement.retire()
	replacement.retire()
	await process_frame
	await process_frame
	check(live.resources().body_nodes == 0 and live.resources().viewport == 0 and live.resources().joint_rids == 0
		and live.resources().terrain_rids == 0 and live.resources().retained_worlds == 0 and live.resources().retirement_complete
		and replacement.resources().body_nodes == 0 and replacement.resources().viewport == 0
		and replacement.resources().joint_rids == 0 and replacement.resources().terrain_rids == 0
		and replacement.resources().retained_worlds == 0 and replacement.resources().retirement_complete,
		"all old and replacement resources actually destroyed before final accounting")
	check(root.get_child_count() == initial_children - 1 and (get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "cycle ends with no owned resources or leases")


func run() -> void:
	for index: int in range(8):
		await run_cycle(index)
	print("RAPIER_PRODUCTION_CONTINUITY_TEST ", JSON.stringify({"ok":failures.is_empty(), "checks":checks, "failures":failures, "receipts":receipts}))
	quit(0 if failures.is_empty() else 1)
