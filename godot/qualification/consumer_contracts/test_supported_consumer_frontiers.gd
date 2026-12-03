extends SceneTree

# Representative existing mechanical contracts. This fixture reads backend
# queries at a checked completed owner boundary; it does not add a public query
# API, in-place mass mutation, cargo transfer or a second mechanical authority.
const Candidate = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const EPS: float = 0.00002
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("SUPPORTED_CONSUMER_FRONTIERS: " + label)


func _spec() -> Dictionary:
	return {"schema": 1, "source_generation": 0, "source_step": 0, "fixed_delta": 1.0 / 60.0,
		"bodies": [{"id": 101, "rest_pose": Transform2D(0.35, Vector2(40, 50)),
			"pose": Transform2D(0.35, Vector2(40, 50)), "velocity": Vector2.ZERO, "omega": 0.0,
			"sleeping": false, "can_sleep": false, "static": false, "mass": 2.0, "inertia": 20.0,
			"com": Vector2(1, 2), "gravity": 0.0, "linear_damp": 0.0, "angular_damp": 0.0,
			"friction": 0.2, "bounce": 0.0, "layer": 1, "mask": 0, "ccd": 2,
			"shapes": [{"kind": "rectangle", "data": Vector2(8, 6),
				"pose": Transform2D.IDENTITY, "disabled": false}]}], "joints": []}


func _state(candidate: RefCounted) -> Dictionary:
	var rid: RID = candidate._bodies[101].get_rid()
	return {"pose": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
		"linear": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"mass": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS),
		"inertia": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA),
		"com": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
		"gravity_scale": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)}


func _query(candidate: RefCounted, label: String) -> Dictionary:
	var captured: Dictionary = candidate.capture()
	_check(captured.get("ok", false), label + ": checked completed mechanical frontier")
	var observation: Dictionary = candidate.observe()
	var physical: Dictionary = _state(candidate)
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(candidate._view.world_2d.space)
	var query := PhysicsRayQueryParameters2D.create(physical.pose.origin - Vector2(0, 20),
		physical.pose.origin + Vector2(0, 20), 1)
	var hit: Dictionary = space.intersect_ray(query)
	_check(not hit.is_empty() and hit.get("rid") == candidate._bodies[101].get_rid(),
		label + ": actual backend ray reaches the current physical member")
	var outside := PhysicsRayQueryParameters2D.create(physical.pose.origin + Vector2(20, -20),
		physical.pose.origin + Vector2(20, 20), 1)
	_check(space.intersect_ray(outside).is_empty(), label + ": off-body ray remains empty")
	var point := PhysicsPointQueryParameters2D.new()
	point.position = physical.pose.origin
	point.collision_mask = 1
	var body: RigidBody2D = candidate._bodies[101]
	var initial_pickable: bool = body.input_pickable
	var initial_point_count: int = space.intersect_point(point, 4).size()
	# Selected addon 0.35.2 deliberately applies the pickable filter to script
	# point queries as well as mouse picking. The initial unqualified assumption
	# that every physics body is point-query visible was false and is retained
	# in attempt 001. Exercise both actual flag states without global changes.
	body.input_pickable = false
	_check(space.intersect_point(point, 4).is_empty(),
		label + ": selected backend point query honors non-pickable body")
	body.input_pickable = true
	var point_hits: Array[Dictionary] = space.intersect_point(point, 4)
	_check(point_hits.size() == 1 and point_hits[0].rid == candidate._bodies[101].get_rid(),
		label + ": explicit pickable body is visible to actual point query")
	body.input_pickable = initial_pickable
	_check(space.intersect_point(point, 4).size() == initial_point_count,
		label + ": restoring query visibility restores original point result")
	_check(candidate.observe() == observation and _state(candidate) == physical,
		label + ": queries do not advance or mutate mechanical state")
	var result: Dictionary = {"case": label, "generation": observation.generation,
		"completed_step": observation.step, "body_id": 101,
		"hit_position": [hit.position.x, hit.position.y] if not hit.is_empty() else [],
		"hit_normal": [hit.normal.x, hit.normal.y] if not hit.is_empty() else [],
		"initial_input_pickable": initial_pickable, "initial_point_count": initial_point_count,
		"explicit_pickable_point_count": point_hits.size(),
		"scope": "fixture-side backend read at a checked owner frontier; no new public query contract"}
	rows.append(result)
	return result


func _wrench(candidate: RefCounted, label: String, expected_mass: float, expected_inertia: float,
		expected_com: Vector2) -> void:
	var initial: Dictionary = _state(candidate)
	_check(absf(float(initial.mass) - expected_mass) < EPS
		and absf(float(initial.inertia) - expected_inertia) < EPS
		and Vector2(initial.com).distance_to(expected_com) < EPS,
		label + ": actual authored mass, inertia and COM are ready before first step")
	var impulse := Vector2(3, 4)
	var offset := Vector2(5, -2)
	var expected_linear: Vector2 = initial.linear + impulse / expected_mass
	var expected_angular: float = float(initial.angular) \
		+ (offset - initial.pose.basis_xform(expected_com)).cross(impulse) / expected_inertia
	var sequence: int = int(candidate._owner.command_status().accepted_sequence) + 1
	_check(candidate.submit_commands({"generation": candidate.generation(), "sequence": sequence,
		"target_step": int(candidate.observe().step) + 1,
		"commands": [{"kind": "impulse_at", "body_id": 101, "impulse": impulse, "offset": offset}]}).accepted,
		label + ": application-point impulse admitted through the sole owner")
	_check(_state(candidate) == initial, label + ": queue admission does not fabricate delivery")
	_check(candidate.advance().accepted, label + ": one actual mechanical step completes")
	var after: Dictionary = _state(candidate)
	_check(Vector2(after.linear).distance_to(expected_linear) < EPS
		and absf(float(after.angular) - expected_angular) < EPS,
		label + ": measured linear/angular response matches independent mass and COM oracle")
	rows.append({"case": label, "mass": after.mass, "inertia": after.inertia,
		"com": [after.com.x, after.com.y], "gravity_scale": after.gravity_scale,
		"expected_linear": [expected_linear.x, expected_linear.y],
		"actual_linear": [after.linear.x, after.linear.y], "expected_angular": expected_angular,
		"actual_angular": after.angular, "completed_step": candidate.observe().step})


func _replacement(state: Dictionary) -> Dictionary:
	var value: Dictionary = state.duplicate(true)
	value.bodies[0].mass = 5.0
	value.bodies[0].inertia = 70.0
	value.bodies[0].com = Vector2(-0.5, 0.75)
	value.bodies[0].shapes[0].data = Vector2(12, 4)
	return value


func _drain(candidate: RefCounted, label: String) -> void:
	candidate.retire()
	await process_frame
	await process_frame
	var resources: Dictionary = candidate.resources()
	_check(resources.retirement_complete and resources.body_nodes == 0 and resources.joint_rids == 0
		and resources.terrain_rids == 0 and resources.viewport == 0 and resources.retained_worlds == 0,
		label + ": physical resources actually retire")


func _run() -> void:
	var original: RefCounted = Candidate.new()
	_check(original.stage(self, _spec()).ok and original.activate().ok, "original assembly admitted")
	_wrench(original, "original_cold_mass", 2.0, 20.0, Vector2(1, 2))
	var old_query: Dictionary = _query(original, "original_completed_query")
	var captured: Dictionary = original.capture()
	var retained: Dictionary = _state(original)
	var stale: RefCounted = Candidate.new()
	_check(stale.stage_transaction(self, captured.state, _replacement(captured.state)).ok,
		"replacement stages actual changed mass and geometry privately")
	_check(_state(original) == retained and original.resources().active,
		"candidate preparation preserves the active source exactly")
	_check(not stale.submit_commands({}).accepted and not stale.advance().accepted,
		"unactivated replacement has no command or stepping authority")
	_check(original.advance().accepted, "live source progresses while private candidate exists")
	var stale_result: Dictionary = stale.activate(original)
	_check(not stale_result.ok and stale_result.reason == "stale_replacement",
		"completed source progression refuses stale candidate activation")
	_check(original.resources().active, "stale activation preserves old live authority")
	await _drain(stale, "stale_candidate")
	var latest: Dictionary = original.capture()
	var replacement: RefCounted = Candidate.new()
	_check(replacement.stage_transaction(self, latest.state, _replacement(latest.state)).ok,
		"fresh current source stages supported authored mass replacement")
	var old_generation: int = original.generation()
	var before: Dictionary = _state(original)
	var activated: Dictionary = replacement.activate(original)
	_check(activated.ok and activated.previous_retired and replacement.generation() != old_generation,
		"activation replaces whole assembly and generation fences reused logical identity")
	_check(not original.submit_commands({}).accepted and not original.advance().accepted,
		"retired source cannot resume delivery")
	_check(not replacement.submit_commands({"generation": old_generation, "sequence": 1,
		"target_step": 1, "commands": [{"kind": "impulse", "body_id": 101,
			"impulse": Vector2(99, 0), "torque": 0.0}]}).accepted,
		"old generation cannot target reused logical body ID")
	var after: Dictionary = _state(replacement)
	_check(Vector2(after.linear).distance_to(before.linear) < EPS
		and absf(float(after.angular) - float(before.angular)) < EPS,
		"explicit replacement retains authored motion; no momentum conservation claim")
	_check(after.gravity_scale == before.gravity_scale and after.mass != before.mass,
		"ballast-style replacement changes actual mass separately from gravity scale")
	_check(old_query.generation != replacement.generation(),
		"retained old query value carries a retired generation")
	_wrench(replacement, "replacement_cold_mass", 5.0, 70.0, Vector2(-0.5, 0.75))
	_query(replacement, "replacement_completed_query")
	rows.append({"case": "whole_assembly_replacement", "original_generation": old_generation,
		"replacement_generation": replacement.generation(), "activation": activated,
		"unsupported": ["in_place_mass_mutation", "native_cargo_custody", "public_generation_fenced_query_api"]})
	await _drain(original, "original")
	await _drain(replacement, "replacement")
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all owner leases actually retire")
	print("RAPIER_SUPPORTED_CONSUMER_FRONTIERS ", JSON.stringify({"ok": failures.is_empty(),
		"checks": checks, "failures": failures, "rows": rows, "actual_native_operations": 0,
		"scope": "existing mechanical replacement and backend query witnesses; full consumer integration HOLD",
		"engine": Engine.get_version_info(),
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/test_supported_consumer_frontiers.gd")}))
	quit(0 if failures.is_empty() else 1)
