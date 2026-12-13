extends SceneTree

# Actual Rapier mechanics with explicitly SYNTHETIC host acknowledgements.
# This does not instantiate ObjectShard, consume a native receipt or transfer
# material. A successful result qualifies the experimental mechanical ledger
# only; it is never a native custody or full consumer admission receipt.
const Session = preload("res://qualification/consumer_contracts/segmented_owned_session.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const DT: float = 1.0 / 60.0
const EPS: float = 0.0001
const ACTOR_DIGEST: String = "1111111111111111111111111111111111111111111111111111111111111111"
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var reentrant_contact_callbacks: int = 0
var retirement_contact_callbacks: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("Segment consumer prototype: " + label)


func _fixture(use_owner: bool = true) -> Dictionary:
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var body := RigidBody2D.new()
	body.position = Vector2(40, 50)
	body.rotation = 0.35
	body.mass = 2.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	body.collision_layer = 0
	body.collision_mask = 0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(8, 6)
	collider.shape = shape
	body.add_child(collider)
	view.add_child(body)
	body.inertia = 20.0
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector2(1, 2)
	var owner: RefCounted = null
	if use_owner:
		owner = Session.new()
		var bodies: Array[RigidBody2D] = [body]
		_check(owner.initialize_owned(view.world_2d.space, bodies, PackedVector2Array([Vector2(8, 6)]),
			PackedInt64Array([101])) == OK, "fixture admits same exclusive owner")
	else:
		# Independent direct-server reference has no production-owner instance.
		# Match the existing bridge's authored contact policy explicitly.
		PhysicsServer2D.body_set_param(body.get_rid(), PhysicsServer2D.BODY_PARAM_FRICTION, 0.78)
		PhysicsServer2D.body_set_param(body.get_rid(), PhysicsServer2D.BODY_PARAM_BOUNCE, 0.0)
		PhysicsServer2D.body_set_continuous_collision_detection_mode(body.get_rid(), PhysicsServer2D.CCD_MODE_CAST_SHAPE)
	return {"view": view, "body": body, "owner": owner}


func _state(body: RigidBody2D) -> Dictionary:
	return {"pose": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM),
		"linear": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))}


func _permit(owner: RefCounted, count: int, native_tick: int = 0, lease: int = 1) -> Dictionary:
	return {"generation": owner.generation(), "physics_step": owner.manual_step_count(),
		"interval": int(owner.interval_status().completed_intervals) + 1,
		"native_generation": 7, "native_tick": native_tick, "native_lease": lease, "segments": count}


func _ack(segment: Dictionary) -> Dictionary:
	return {"identity": segment.receipt.identity.duplicate(true), "accepted": true}


func _completion(owner: RefCounted, native_tick: int = 0, lease: int = 1) -> Dictionary:
	return {"generation": owner.generation(), "interval": int(owner.interval_status().completed_intervals) + 1,
		"native_generation": 7, "native_tick": native_tick, "native_lease": lease,
		"actor_sample_sha256": ACTOR_DIGEST, "accepted": true}


func _tick(owner: RefCounted, native_tick: int = 1, lease: int = 1) -> Dictionary:
	var result: Dictionary = _completion(owner, native_tick, lease)
	result.erase("accepted")
	return result


func _close(fixture: Dictionary) -> void:
	fixture.owner.shutdown()
	fixture.owner.shutdown()
	_check(not fixture.owner.is_initialized(), "retirement closes mechanics")
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "exclusive lease retires")
	fixture.view.free()


func _physical_case(count: int, point_force: bool) -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	var before: Dictionary = _state(fixture.body)
	var commands: Array = [
		{"kind": "velocity", "body_id": 101, "linear": Vector2(2, -1), "angular": 0.25},
		{"kind": "impulse", "body_id": 101, "impulse": Vector2(3, 4), "torque": 2.0},
		{"kind": "force", "body_id": 101, "force": Vector2(60, -24), "torque": 6.0},
		{"kind": "torque", "body_id": 101, "torque": 12.0}]
	if point_force:
		commands.append({"kind": "force_at", "body_id": 101, "force": Vector2(4, 8), "offset": Vector2(5, -2)})
	_check(owner.submit_commands({"generation": owner.generation(), "sequence": 1,
		"target_step": 1, "commands": commands}).get("accepted", false), "queue actual wrench batch")
	_check(_state(fixture.body) == before, "queue admission is not mechanical delivery")
	var invalid: Dictionary = _permit(owner, 17)
	_check(not owner.begin_interval(invalid).get("accepted", false), "segment cap refuses before effects")
	invalid = _permit(owner, 0)
	_check(not owner.begin_interval(invalid).get("accepted", false), "empty duration partition refuses")
	invalid = _permit(owner, count)
	invalid.generation -= 1
	_check(not owner.begin_interval(invalid).get("accepted", false), "stale owner permit refuses")
	_check(owner.manual_step_count() == 0 and _state(fixture.body) == before, "refused permits consume no physics")
	_check(owner.begin_interval(_permit(owner, count)).get("accepted", false), "bounded interval admission")
	_check(_state(fixture.body) == before, "interval admission does not dispatch the queued batch")
	_check(not owner.capture_frontier().get("ok", false), "capture refuses admitted incomplete interval")
	_check(not owner.advance().get("accepted", false), "legacy advance cannot bypass segment gates")
	var rival: RefCounted = Owner.new()
	var bodies: Array[RigidBody2D] = [fixture.body]
	_check(rival.initialize_owned(fixture.view.world_2d.space, bodies,
		PackedVector2Array([Vector2(8, 6)]), PackedInt64Array([101])) == ERR_ALREADY_IN_USE,
		"no second step authority in segmented space")
	rival.shutdown()
	var expected_linear := Vector2(2, -1) + Vector2(3, 4) / 2.0
	var expected_angular: float = 0.25 + 2.0 / 20.0
	var final_observation: Dictionary = {}
	var summed_duration: float = 0.0
	for index: int in range(count):
		var request: Dictionary = owner.expected_segment()
		var wrong: Dictionary = request.duplicate()
		wrong.segment += 1
		_check(not owner.advance_segment(wrong).get("accepted", false), "future segment preflight refuses")
		_check(owner.manual_step_count() == index, "refused dispatch spends no solver time")
		var current: Dictionary = _state(fixture.body)
		var delta: float = DT / float(count)
		expected_linear += Vector2(60, -24) * delta / 2.0
		expected_angular += 18.0 * delta / 20.0
		if point_force:
			var rotated_com: Vector2 = current.pose.basis_xform(Vector2(1, 2))
			expected_linear += Vector2(4, 8) * delta / 2.0
			expected_angular += (Vector2(5, -2) - rotated_com).cross(Vector2(4, 8)) * delta / 20.0
		var segment: Dictionary = owner.advance_segment(request)
		_check(segment.get("accepted", false), "one actual segmented integration")
		if not segment.get("accepted", false):
			break
		var after: Dictionary = _state(fixture.body)
		_check(owner.manual_step_count() == index + 1, "actual solver step counter")
		_check(Vector2(after.linear).distance_to(expected_linear) <= EPS, "force duration and impulse/velocity once")
		_check(absf(after.angular - expected_angular) <= EPS, "actual angular wrench at each segment")
		_check(not segment.native_tick_completed and int(segment.completed_intervals) == 0,
			"solver completion does not complete a native transaction")
		_check(owner.observe_interval().is_empty(), "intermediate segment does not publish complete interval")
		_check(absf(float(segment.receipt.identity.delta) - delta) <= 0.000000000001,
			"actual segment duration matches admitted partition")
		summed_duration += float(segment.receipt.identity.delta)
		final_observation = segment.receipt.observation
		var states: PackedFloat64Array = final_observation.states
		_check(absf(states[3] - after.linear.x) < EPS and absf(states[4] - after.linear.y) < EPS
			and absf(states[5] - after.angular) < EPS, "detached intermediate observation is actual completed motion")
		var original_identity: Dictionary = owner.observe_segment().identity
		segment.receipt.observation.states[3] = 999.0
		_check(owner.observe_segment().observation.states[3] != 999.0, "returned segment values are detached")
		segment.receipt.identity = original_identity
		_check(not owner.advance_segment(request).get("accepted", false)
			and owner.manual_step_count() == index + 1, "next segment blocked until matching host ACK")
		_check(not owner.submit_commands({}).get("accepted", false), "new command batch blocked mid interval")
		_check(not owner.capture_frontier().get("ok", false), "pending segment capture refuses")
		var acknowledgement: Dictionary = _ack(segment)
		_check(owner.attest_segment(acknowledgement).get("accepted", false), "matching synthetic host segment attestation")
		_check(not owner.attest_segment(acknowledgement).get("accepted", false), "duplicate ACK does not advance")
		if index == 0 and count > 1:
			ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 120)
	ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 60)
	var status: Dictionary = owner.interval_status()
	_check(status.completed_segments == count and status.acknowledged_segments == count,
		"independent solver and acknowledged segment counts")
	_check(absf(summed_duration - DT) <= 0.000000000001
		and absf(float(status.completed_duration) - DT) <= 0.000000000001,
		"all segments total one admitted semantic duration")
	_check(status.completed_intervals == 0 and status.last_completed_native_tick == -1,
		"final segment ACK is not completed native tick")
	_check(not owner.capture_frontier().get("ok", false), "capture waits for native completion")
	_check(not owner.begin_interval(_permit(owner, count)).get("accepted", false), "next interval cannot overlap completion")
	_check(owner.attest_native_completion(_completion(owner)).get("accepted", false), "synthetic native completion attested")
	_check(not owner.capture_frontier().get("ok", false), "capture still waits for later native tick")
	_check(not owner.advance().get("accepted", false), "no legacy bypass while waiting for native tick")
	var completed: Dictionary = owner.attest_native_tick(_tick(owner))
	_check(completed.get("accepted", false) and completed.completed_intervals == 1,
		"later matching synthetic native tick closes the interval")
	var completed_publication: Dictionary = owner.observe_interval()
	_check(completed_publication.interval == 1 and completed_publication.physics_step == count
		and completed_publication.native_tick == 1, "distinct completed interval publication")
	completed_publication.observation.states[3] = 999.0
	_check(owner.observe_interval().observation.states[3] != 999.0, "completed interval observation detached")
	_check(owner.capture_frontier().get("ok", false), "physics-only capture available at completed interval")
	_check(owner.capture_frontier().get("scope", "") == "physics_session_only",
		"prototype cannot certify native material capture")
	_check(not owner.begin_interval(_permit(owner, count, 1, 1)).get("accepted", false), "native lease replay refuses")
	_check(not owner.begin_interval(_permit(owner, count, 0, 2)).get("accepted", false), "old native tick refuses")
	var actual: Dictionary = _state(fixture.body)
	rows.append({"segments": count, "point_force": point_force, "solver_steps": owner.manual_step_count(),
		"duration": summed_duration, "expected_linear": [expected_linear.x, expected_linear.y],
		"actual_linear": [actual.linear.x, actual.linear.y], "expected_angular": expected_angular,
		"actual_angular": actual.angular, "status": owner.interval_status(),
		"native_acknowledgements": "synthetic host attestations; no native operation"})
	# Fresh interval advances normally without replaying the preceding envelope.
	_check(owner.begin_interval(_permit(owner, 1, 1, 2)).get("accepted", false), "next interval with monotonic lease")
	var empty_step: Dictionary = owner.advance_segment(owner.expected_segment())
	_check(empty_step.get("accepted", false), "empty successor interval steps once")
	_check(owner.observe_interval().interval == 1 and owner.observe_interval().physics_step == count,
		"incomplete successor preserves prior completed interval publication")
	var empty_state: Dictionary = _state(fixture.body)
	_check(Vector2(empty_state.linear).distance_to(actual.linear) <= EPS
		and absf(float(empty_state.angular) - float(actual.angular)) <= EPS,
		"sustained loads retire at completed interval without replay")
	_close(fixture)


func _bad_ack_case(kind: String) -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	_check(owner.begin_interval(_permit(owner, 4)).get("accepted", false), "negative fixture interval")
	var segment: Dictionary = owner.advance_segment(owner.expected_segment())
	var receipt: Dictionary = _ack(segment)
	match kind:
		"generation": receipt.identity.generation -= 1
		"pose": receipt.identity.observation_sha256 = ACTOR_DIGEST
		"refusal": receipt.accepted = false
		"duration": receipt.identity.delta *= 2.0
	_check(not owner.attest_segment(receipt).get("accepted", false), "bad post-step attestation refuses: " + kind)
	_check(owner.interval_status().phase == "quarantined", "partial physical progress quarantines: " + kind)
	var before: Dictionary = _state(fixture.body)
	_check(not owner.advance().get("accepted", false)
		and not owner.advance_segment(owner.expected_segment()).get("accepted", false), "quarantine blocks every step route")
	_check(not owner.attest_segment(_ack(segment)).get("accepted", false), "later correct ACK cannot erase fault")
	_check(not owner.capture_frontier().get("ok", false), "partial interval cannot become capture")
	_check(_state(fixture.body) == before and owner.manual_step_count() == 1, "quarantine spends no further solver time")
	rows.append({"negative_case": kind, "status": owner.interval_status()})
	_close(fixture)


func _native_tick_failure() -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	_check(owner.begin_interval(_permit(owner, 1)).get("accepted", false), "native tick negative begin")
	var segment: Dictionary = owner.advance_segment(owner.expected_segment())
	_check(owner.attest_segment(_ack(segment)).get("accepted", false), "native tick negative segment ACK")
	_check(owner.attest_native_completion(_completion(owner)).get("accepted", false), "native tick negative completion")
	_check(not owner.attest_native_tick(_tick(owner, 2)).get("accepted", false), "wrong later native tick refuses")
	_check(owner.interval_status().phase == "quarantined" and owner.interval_status().completed_intervals == 0,
		"wrong native tick cannot complete transaction")
	_close(fixture)


func _membership_failure() -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	_check(owner.begin_interval(_permit(owner, 4)).get("accepted", false), "member mutation begin")
	var segment: Dictionary = owner.advance_segment(owner.expected_segment())
	_check(owner.attest_segment(_ack(segment)).get("accepted", false), "member mutation initial segment")
	var other := SubViewport.new()
	other.world_2d = World2D.new()
	root.add_child(other)
	PhysicsServer2D.space_set_active(other.world_2d.space, false)
	fixture.body.reparent(other)
	var before: Dictionary = _state(fixture.body)
	_check(not owner.advance_segment(owner.expected_segment()).get("accepted", false), "foreign roster preflight refuses")
	_check(owner.interval_status().phase == "quarantined" and owner.manual_step_count() == 1,
		"member loss after partial time quarantines before next solver step")
	_check(_state(fixture.body) == before, "foreign body has no new effects or time")
	_close(fixture)
	other.free()


func _ordinary_route() -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	_check(owner.advance().get("accepted", false) and owner.manual_step_count() == 1,
		"unselected derived instance preserves original one-step route")
	_check(owner.capture_frontier().get("ok", false), "ordinary capture still works")
	_close(fixture)


func _free_motion_time() -> void:
	var fixture: Dictionary = _fixture()
	var owner: RefCounted = fixture.owner
	_check(owner.submit_commands({"generation": owner.generation(), "sequence": 1,
		"target_step": 1, "commands": [{"kind": "velocity", "body_id": 101,
			"linear": Vector2(60, 0), "angular": 0.0}]}).get("accepted", false), "independent timer velocity")
	_check(owner.begin_interval(_permit(owner, 4)).get("accepted", false), "independent timer interval")
	var displacements: Array[float] = []
	for index: int in range(4):
		var before: Dictionary = _state(fixture.body)
		var segment: Dictionary = owner.advance_segment(owner.expected_segment())
		var after: Dictionary = _state(fixture.body)
		var dx: float = after.pose.origin.x - before.pose.origin.x
		displacements.append(dx)
		_check(absf(dx - 0.25) < EPS, "actual velocity displacement proves segment duration independently")
		_check(owner.attest_segment(_ack(segment)).get("accepted", false), "timer host attestation")
		ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 120)
	ProjectSettings.set_setting("physics/common/physics_ticks_per_second", 60)
	rows.append({"case": "independent_solver_clock", "velocity": 60.0,
		"expected_segment_displacement": 0.25, "actual_segment_displacements": displacements})
	_close(fixture)


func _contact_setup(fixture: Dictionary) -> void:
	fixture.body.rotation = 0.0
	fixture.body.position = Vector2(40, 54)
	fixture.body.center_of_mass = Vector2.ZERO
	fixture.body.gravity_scale = 1.0
	fixture.body.collision_layer = 1
	fixture.body.collision_mask = 1
	fixture.body.max_contacts_reported = 8
	fixture.body.contact_monitor = true
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(40, 59)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1000, 4)
	collider.shape = shape
	floor_body.add_child(collider)
	fixture.view.add_child(floor_body)
	# In a manually stepped inactive space, scene-node setters can remain
	# pending until a later engine frame. Author the initial server pose before
	# measuring first-step contact; scene intent alone is not a physical pose.
	PhysicsServer2D.body_set_state(fixture.body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(0.0, Vector2(40, 54)))


func _contact_comparison(count: int) -> void:
	var owned: Dictionary = _fixture()
	var reference: Dictionary = _fixture(false)
	_contact_setup(owned)
	_contact_setup(reference)
	var owner: RefCounted = owned.owner
	var callbacks_before: int = reentrant_contact_callbacks
	owned.body.body_entered.connect(_contact_reentry.bind(owner))
	var reference_contacts: int = 0
	var actual_contacts: int = 0
	var worst_pose_error: float = 0.0
	var worst_velocity_error: float = 0.0
	var worst_angular_error: float = 0.0
	var total_steps: int = 0
	for interval: int in range(1, 61):
		_check(owner.submit_commands({"generation": owner.generation(), "sequence": interval,
			"target_step": owner.manual_step_count() + 1, "commands": [
				{"kind": "force", "body_id": 101, "force": Vector2(12, 80), "torque": 3.0}]
		}).get("accepted", false), "contact interval wrench admitted")
		_check(owner.begin_interval(_permit(owner, count, interval - 1, interval)).get("accepted", false),
			"contact interval begins once")
		for index: int in range(count):
			# Independent explicit integration of this known authored load. No
			# owner command, conversion helper or receipt is used by the control.
			var delta: float = DT / float(count)
			PhysicsServer2D.body_apply_central_impulse(reference.body.get_rid(), Vector2(12, 80) * delta)
			PhysicsServer2D.body_apply_torque_impulse(reference.body.get_rid(), 3.0 * delta)
			ClassDB.class_call_static("RapierPhysicsServer2D", &"space_step", reference.view.world_2d.space, delta)
			ClassDB.class_call_static("RapierPhysicsServer2D", &"space_flush_queries", reference.view.world_2d.space)
			var segment: Dictionary = owner.advance_segment(owner.expected_segment())
			_check(segment.get("accepted", false), "contact owner completes one actual segment")
			var a: Dictionary = _state(owned.body)
			var b: Dictionary = _state(reference.body)
			var pose_error: float = a.pose.origin.distance_to(b.pose.origin)
			var velocity_error: float = Vector2(a.linear).distance_to(b.linear)
			var angular_error: float = absf(float(a.angular) - float(b.angular))
			worst_pose_error = maxf(worst_pose_error, pose_error)
			worst_velocity_error = maxf(worst_velocity_error, velocity_error)
			worst_angular_error = maxf(worst_angular_error, angular_error)
			_check(pose_error <= EPS and velocity_error <= EPS and angular_error <= EPS,
				"contact response matches independent same-partition mechanical control")
			var a_direct := PhysicsServer2D.body_get_direct_state(owned.body.get_rid())
			var b_direct := PhysicsServer2D.body_get_direct_state(reference.body.get_rid())
			if a_direct != null and a_direct.get_contact_count() > 0:
				actual_contacts += 1
			if b_direct != null and b_direct.get_contact_count() > 0:
				reference_contacts += 1
			_check(owner.attest_segment(_ack(segment)).get("accepted", false), "contact host segment attestation")
			total_steps += 1
		_check(owner.attest_native_completion(_completion(owner, interval - 1, interval)).get("accepted", false),
			"contact synthetic native completion")
		_check(owner.attest_native_tick(_tick(owner, interval, interval)).get("accepted", false),
			"contact synthetic native tick")
	_check(actual_contacts > 0 and reference_contacts > 0, "actual contact-rich control population executed")
	_check(reentrant_contact_callbacks > callbacks_before, "real query-flush callback exercised segment reentrancy")
	_check(owner.manual_step_count() == 60 * count and total_steps == 60 * count,
		"contact run complete solver census")
	rows.append({"case": "contact_same_partition_control", "segments": count,
		"intervals": 60, "actual_solver_steps": total_steps, "reference_solver_steps": total_steps,
		"actual_contact_steps": actual_contacts, "reference_contact_steps": reference_contacts,
		"query_flush_reentry_callbacks": reentrant_contact_callbacks - callbacks_before,
		"worst_pose_error": worst_pose_error, "worst_velocity_error": worst_velocity_error,
		"worst_angular_error": worst_angular_error,
		"scope": "same-partition contact control; not equivalence between different solver segment counts"})
	_close(owned)
	reference.view.free()


func _contact_reentry(_other: Node, owner: RefCounted) -> void:
	reentrant_contact_callbacks += 1
	var before: int = owner.manual_step_count()
	_check(not owner.advance_segment(owner.expected_segment()).get("accepted", false),
		"actual query-flush callback cannot dispatch another segment")
	_check(not owner.advance().get("accepted", false), "actual query-flush callback cannot use legacy step")
	_check(not owner.capture_frontier().get("ok", false), "actual query-flush callback cannot capture partial turn")
	_check(owner.manual_step_count() == before, "actual callback spends no extra solver time")


func _contact_retire(_other: Node, owner: RefCounted) -> void:
	retirement_contact_callbacks += 1
	owner.shutdown()


func _retirement_callback_case() -> void:
	var fixture: Dictionary = _fixture()
	_contact_setup(fixture)
	PhysicsServer2D.body_set_state(fixture.body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM,
		Transform2D(0.0, Vector2(40, 54.1)))
	var owner: RefCounted = fixture.owner
	fixture.body.body_entered.connect(_contact_retire.bind(owner))
	_check(owner.begin_interval(_permit(owner, 4)).get("accepted", false), "callback retirement interval admitted")
	var segment: Dictionary = owner.advance_segment(owner.expected_segment())
	_check(retirement_contact_callbacks == 1, "actual contact callback requests retirement")
	_check(not segment.get("accepted", false) and owner.interval_status().phase == "quarantined",
		"post-step retirement refuses unproved interval continuation")
	_check(owner.manual_step_count() == 1 and not owner.is_initialized(), "one completed solver step then authority retired")
	_check(owner.interval_status().completed_segments == 1 and owner.interval_status().acknowledged_segments == 0,
		"retirement preserves actual segment count independently from absent acknowledgement")
	_check(absf(float(owner.interval_status().completed_duration) - DT / 4.0) < 0.000000000001,
		"retirement preserves consumed physical duration")
	_check(not owner.capture_frontier().get("ok", false), "retired partial interval cannot become capture")
	rows.append({"case": "query_flush_retirement", "callbacks": retirement_contact_callbacks,
		"status": owner.interval_status(), "result": segment})
	_close(fixture)


func _run() -> void:
	_check(PhysicsServer2D.get_class() == "RapierPhysicsServer2D", "actual selected Rapier server")
	_ordinary_route()
	_free_motion_time()
	for count: int in [1, 3, 4, 7, 15, 16]:
		_physical_case(count, false)
		_physical_case(count, true)
	for kind: String in ["generation", "pose", "refusal", "duration"]:
		_bad_ack_case(kind)
	_native_tick_failure()
	_membership_failure()
	for count: int in [1, 4, 16]:
		_contact_comparison(count)
	_retirement_callback_case()
	print("RAPIER_SEGMENT_CONSUMER_EXPERIMENT ", JSON.stringify({"ok": failures.is_empty(),
		"checks": checks, "failures": failures, "rows": rows, "engine": Engine.get_version_info(),
		"prototype_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/segmented_owned_session.gd"),
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/test_segmented_owned_session.gd"),
		"actual_native_operations": 0, "native_ack_scope": "synthetic host attestations only",
		"consumer_admission": "HOLD", "scope": "isolated derived-owner mechanical segment prototype"}))
	quit(0 if failures.is_empty() else 1)
