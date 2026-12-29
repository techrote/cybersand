class_name CyberRapierOwnedSession
extends "res://scripts/rapier_physics_bridge.gd"

# Opt-in owner prototype. The accepted adapter performs all solver work.
# Public command/observation records contain values, never RIDs or scene objects.
const GENERATION_META: StringName = &"_cybersand_physics_generation_v1"
const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"
const MAX_ID: int = 9007199254740991
const MAX_COMMANDS: int = 4096
const MAX_COMMAND_COMPONENT: float = 1000000.0
const OBSERVATION_STRIDE: int = 10
const MemberRoster = preload("res://scripts/mechanical_member_roster.gd")

var _generation: int = 0
var _logical_ids := PackedInt64Array()
var _logical_slots: Dictionary = {}
var _queued_commands: Array[Dictionary] = []
var _accepted_sequence: int = 0
var _applied_sequence: int = 0
var _cancelled_sequence: int = 0
var _queued_at_usec: int = 0
var _stepping: bool = false
var _retire_requested: bool = false
var _publication: Dictionary = {}
# A completed observation owns values even when nobody requests its flattened
# representation. Every array is copied at the completed frontier, never on a
# later read: GDScript assignment alone aliases even the packed-array values.
var _completed_transforms: Array[Transform2D] = []
var _completed_linear := PackedVector2Array()
var _completed_angular := PackedFloat32Array()
var _completed_masses := PackedFloat32Array()
var _completed_sizes := PackedVector2Array()
var _completed_sleeping: Array[bool] = []
var _observation_pending: bool = false
var _observation_materializations: int = 0
var _last_observation_pack_usec: int = 0
var _last_outcome: Dictionary = {}
var _compatibility_mode: bool = false
var _published_sequence: int = 0
var _lease_space_id: int = 0
var _dynamic_roster: bool = false
var _roster_revision: int = 0
var roster_shape_capacity: int = MemberRoster.MAX_SHAPES
var _geometry_revisions: Dictionary = {}
# In how many checks every member's shapes are read back once. What changed is always read.
# One: all of them, every time.
var roster_rounds: int = 1
var _roster_round: int = 0


func next_roster_round() -> int:
	_roster_round = (_roster_round + 1) % maxi(1,roster_rounds)
	return _roster_round


var _member_configurations: Dictionary = {}
var _cohort_fault: String = ""
var _cohort_sampling: bool = false
var _completed_pose_sample_ready: bool = false


# Existing Workbench consumers can retain the accepted bridge route while one
# derived adapter adds opt-in ownership. Both routes reserve the same exclusive
# space lease. These delegates never call advance() implicitly.
func initialize_compatibility(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array) -> Error:
	if not _on_owner_thread():
		return ERR_UNAUTHORIZED
	if _initialized or _stepping or _lease_space_id != 0:
		return ERR_ALREADY_IN_USE
	var loop: MainLoop = Engine.get_main_loop()
	if loop == null or not space.is_valid():
		return ERR_INVALID_PARAMETER
	if (loop.get_meta(LEASES_META, {}) as Dictionary).has(space.get_id()):
		return ERR_ALREADY_IN_USE
	var previous: int = int(loop.get_meta(GENERATION_META, 0))
	if previous < 0 or previous >= MAX_ID:
		return ERR_OUT_OF_MEMORY
	var error: Error = super.initialize(space, bodies, body_sizes)
	if error == OK:
		_acquire_space_lease(loop, space, previous + 1)
		_compatibility_mode = true
		_retire_requested = false
	return error


func step_compatibility() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not _compatibility_mode or not _initialized or _stepping:
		return {"accepted": false, "reason": "compatibility_route"}
	# Compatibility retains the original integration route, but the same
	# exclusive lease cannot authorize bodies moved into another World.
	if not _live_members():
		shutdown_compatibility()
		return {"accepted": false, "reason": "retired_body"}
	_stepping = true
	super.step()
	_stepping = false
	if _retire_requested:
		var completed_step: int = _manual_step_count
		shutdown_compatibility()
		return {"accepted": true, "reason": "retired_after_step", "step": completed_step, "retired": true}
	return {"accepted": true, "reason": "stepped", "step": _manual_step_count}


func shutdown_compatibility() -> void:
	if not _on_owner_thread() or not _compatibility_mode:
		return
	if _stepping:
		_retire_requested = true
		return
	super.shutdown()
	_release_space_lease_if_retired()
	# Close integration immediately, but preserve the compatibility cleanup
	# route until refused raw resources and their old lease actually retire.
	# Derived Workbench shutdown continues to call this explicit delegate.
	_compatibility_mode = _lease_space_id != 0
	_retire_requested = false


func initialize(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array) -> Error:
	if not _on_owner_thread():
		return ERR_UNAUTHORIZED
	var ids := PackedInt64Array()
	for index: int in range(bodies.size()):
		ids.append(index + 1)
	return initialize_owned(space, bodies, body_sizes, ids)


func initialize_owned(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array,
		logical_ids: PackedInt64Array) -> Error:
	if not _on_owner_thread():
		return ERR_UNAUTHORIZED
	if _initialized or _stepping or _lease_space_id != 0:
		return ERR_ALREADY_IN_USE
	var loop: MainLoop = Engine.get_main_loop()
	if (loop == null or not space.is_valid() or (bodies.is_empty() and not _dynamic_roster)
			or bodies.size() != body_sizes.size() or logical_ids.size() != bodies.size()
			or bodies.size() > CyberRigidBodyCoupling.MAX_BODIES):
		return ERR_INVALID_PARAMETER
	var slots: Dictionary = {}
	for index: int in range(logical_ids.size()):
		var id: int = logical_ids[index]
		if id <= 0 or id > MAX_ID or slots.has(id):
			return ERR_INVALID_DATA
		var body: RigidBody2D = bodies[index]
		if (not is_instance_valid(body) or not body.is_inside_tree()
				or PhysicsServer2D.body_get_space(body.get_rid()) != space
				or not body.global_transform.is_finite()
				or not body.linear_velocity.is_finite() or not is_finite(body.angular_velocity)):
			return ERR_INVALID_DATA
		slots[id] = index
	var leases: Dictionary = loop.get_meta(LEASES_META, {})
	if leases.has(space.get_id()):
		return ERR_ALREADY_IN_USE
	var previous: int = int(loop.get_meta(GENERATION_META, 0))
	if previous < 0 or previous >= MAX_ID:
		return ERR_OUT_OF_MEMORY
	var error: Error = super.initialize(space, bodies, body_sizes)
	if error != OK:
		return error
	_acquire_space_lease(loop, space, previous + 1)
	_logical_ids = logical_ids.duplicate()
	_logical_slots = slots
	_queued_commands.clear()
	_accepted_sequence = 0
	_applied_sequence = 0
	_cancelled_sequence = 0
	_queued_at_usec = 0
	_retire_requested = false
	_compatibility_mode = false
	_published_sequence = 0
	_observation_materializations = 0
	_last_observation_pack_usec = 0
	_manual_step_count = 0
	_sample_serial = 0
	_last_result_snapshot_serial = -1
	_roster_revision = 1
	_geometry_revisions = {}
	_member_configurations = {}
	_cohort_fault = ""
	for index: int in range(_logical_ids.size()):
		_geometry_revisions[_logical_ids[index]] = 0
		if _dynamic_roster:
			_member_configurations[_logical_ids[index]] = MemberRoster.configuration(_body_rids[index], _bodies[index])
	_last_outcome = {"accepted": true, "reason": "initialized", "generation": _generation}
	_publish()
	return OK


func initialize_cohort(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array,
		logical_ids: PackedInt64Array) -> Error:
	# Explicit opt-in preserves the historical static-roster/compatibility API.
	if not _on_owner_thread():
		return ERR_UNAUTHORIZED
	if _initialized or _stepping or _lease_space_id != 0:
		return ERR_ALREADY_IN_USE
	_dynamic_roster = true
	var error: Error = initialize_owned(space, bodies, body_sizes, logical_ids)
	if error != OK:
		_dynamic_roster = false
	return error


func _allows_empty_roster() -> bool:
	return _dynamic_roster


func roster_status() -> Dictionary:
	if not _on_owner_thread():
		return {}
	return {"generation": _generation, "roster_revision": _roster_revision,
		"dynamic": _dynamic_roster, "body_ids": _logical_ids.duplicate(),
		"geometry_revisions": _geometry_revisions.duplicate(), "fault": _cohort_fault}


func _cohort_reconciliation_allowed() -> bool:
	return true


func reconcile_members(expected_generation: int, expected_revision: int,
		members: Array[Dictionary]) -> Dictionary:
	return MemberRoster.reconcile(self, expected_generation, expected_revision, members)


func pack_body_states() -> PackedFloat32Array:
	if _dynamic_roster and not _cohort_sampling:
		return PackedFloat32Array()
	return super.pack_body_states()


func pack_cohort_body_states(expected_generation: int, expected_revision: int) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if (not _initialized or not _dynamic_roster or _stepping or not _live_members()
			or not _cohort_fault.is_empty() or expected_generation != _generation or expected_revision != _roster_revision):
		return _refuse_command("roster_frontier")
	_cohort_sampling = true
	var values: PackedFloat32Array = pack_body_states()
	_cohort_sampling = false
	return {"accepted": true, "generation": _generation, "roster_revision": _roster_revision,
		"body_ids": _logical_ids.duplicate(), "states": values}


func apply_cellular_results(snapshot_serial: int, results: PackedFloat32Array) -> int:
	# Legacy positional samples do not identify a dynamic roster generation.
	if _dynamic_roster:
		return 0
	return super.apply_cellular_results(snapshot_serial, results)


func apply_cohort_cellular_results(expected_generation: int, expected_revision: int,
		snapshot_serial: int, results: PackedFloat32Array) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if (not _initialized or not _dynamic_roster or _stepping or not _live_members()
			or not _cohort_fault.is_empty() or expected_generation != _generation or expected_revision != _roster_revision):
		return _refuse_command("roster_frontier")
	return {"accepted": true, "generation": _generation, "roster_revision": _roster_revision,
		"applied": super.apply_cellular_results(snapshot_serial, results)}


func generation() -> int:
	return _generation if _on_owner_thread() else 0


func next_step() -> int:
	return _manual_step_count + 1 if _on_owner_thread() and _initialized else -1


func submit_commands(envelope: Dictionary) -> Dictionary:
	# Refuse before reading session state on a foreign thread. Producers route
	# values through the application's existing main-thread admission queue.
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not _initialized:
		return _refuse_command("retired")
	if _compatibility_mode:
		return _refuse_command("compatibility_route")
	if _stepping:
		return _refuse_command("step_in_progress")
	if not _cohort_fault.is_empty():
		return _refuse_command("cohort_quarantined")
	if not _live_members():
		return _refuse_command("retired_body")
	var envelope_keys: Array = ["generation", "sequence", "target_step", "commands"]
	if _dynamic_roster:
		envelope_keys.append("roster_revision")
	if not _exact_keys(envelope, envelope_keys):
		return _refuse_command("envelope")
	if _dynamic_roster and (typeof(envelope.roster_revision) != TYPE_INT or envelope.roster_revision != _roster_revision):
		return _refuse_command("roster_frontier")
	for key: String in ["generation", "sequence", "target_step"]:
		if typeof(envelope[key]) != TYPE_INT:
			return _refuse_command("identity_type")
	if int(envelope.generation) != _generation:
		return _refuse_command("generation")
	if int(envelope.target_step) != _manual_step_count + 1:
		return _refuse_command("target_step")
	if _accepted_sequence >= MAX_ID or int(envelope.sequence) != _accepted_sequence + 1:
		return _refuse_command("sequence")
	if not _queued_commands.is_empty():
		return _refuse_command("queue_full")
	if typeof(envelope.commands) != TYPE_ARRAY:
		return _refuse_command("commands_type")
	var commands: Array = envelope.commands
	if commands.is_empty() or commands.size() > MAX_COMMANDS:
		return _refuse_command("command_capacity")
	var admitted: Array[Dictionary] = []
	for item: Variant in commands:
		if typeof(item) != TYPE_DICTIONARY:
			return _refuse_command("command_type")
		var command: Dictionary = item
		if (typeof(command.get("body_id")) != TYPE_INT
				or not _logical_slots.has(command.body_id)
				or typeof(command.get("kind")) != TYPE_STRING):
			return _refuse_command("body_identity")
		var slot: int = int(_logical_slots[command.body_id])
		match command.kind:
			"impulse":
				if (not _exact_keys(command, ["kind", "body_id", "impulse", "torque"])
						or not _bounded_vector(command.get("impulse"))
						or not _bounded_scalar(command.get("torque"))):
					return _refuse_command("impulse")
				admitted.append({"kind": "impulse", "slot": slot,
					"impulse": Vector2(command.impulse), "torque": float(command.torque)})
			"impulse_at":
				if (not _exact_keys(command, ["kind", "body_id", "impulse", "offset"])
						or not _bounded_vector(command.get("impulse"))
						or not _bounded_vector(command.get("offset"))):
					return _refuse_command("impulse_at")
				admitted.append({"kind": "impulse_at", "slot": slot,
					"impulse": Vector2(command.impulse), "offset": Vector2(command.offset)})
			"force":
				if (not _exact_keys(command, ["kind", "body_id", "force", "torque"])
						or not _bounded_vector(command.get("force"))
						or not _bounded_scalar(command.get("torque"))):
					return _refuse_command("force")
				admitted.append({"kind": "force", "slot": slot,
					"force": Vector2(command.force), "torque": float(command.torque)})
			"force_at":
				if (not _exact_keys(command, ["kind", "body_id", "force", "offset"])
						or not _bounded_vector(command.get("force"))
						or not _bounded_vector(command.get("offset"))):
					return _refuse_command("force_at")
				admitted.append({"kind": "force_at", "slot": slot,
					"force": Vector2(command.force), "offset": Vector2(command.offset)})
			"torque":
				if (not _exact_keys(command, ["kind", "body_id", "torque"])
						or not _bounded_scalar(command.get("torque"))):
					return _refuse_command("torque")
				admitted.append({"kind": "torque", "slot": slot, "torque": float(command.torque)})
			"velocity":
				if (not _exact_keys(command, ["kind", "body_id", "linear", "angular"])
						or not _bounded_vector(command.get("linear"))
						or not _bounded_scalar(command.get("angular"))):
					return _refuse_command("velocity")
				admitted.append({"kind": "velocity", "slot": slot,
					"linear": Vector2(command.linear), "angular": float(command.angular)})
			"sleep":
				if (not _exact_keys(command, ["kind", "body_id", "sleeping"])
						or typeof(command.get("sleeping")) != TYPE_BOOL):
					return _refuse_command("sleep")
				admitted.append({"kind": "sleep", "slot": slot, "sleeping": bool(command.sleeping)})
			_:
				return _refuse_command("operation")
	# Complete validation/copy precedes changes to authority or physical state.
	_queued_commands = admitted
	_accepted_sequence = int(envelope.sequence)
	_queued_at_usec = Time.get_ticks_usec()
	return {"accepted": true, "reason": "queued", "generation": _generation,
		"sequence": _accepted_sequence, "target_step": _manual_step_count + 1,
		"command_count": admitted.size()}


func step() -> void:
	advance()


func can_advance() -> Dictionary:
	# Read-only transaction preflight: a host must call this before applying a
	# native response or changing actor controls. It neither retires members nor
	# consumes command, native-response or completed-step authority.
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not _initialized:
		return _refuse_command("retired")
	if _compatibility_mode:
		return _refuse_command("compatibility_route")
	if _stepping:
		return _refuse_command("step_in_progress")
	if not _cohort_fault.is_empty():
		return _refuse_command("cohort_quarantined")
	if not _live_members():
		return _refuse_command("retired_body")
	# New consumers admit a complete terrain generation before commands/steps.
	# This is a refusal, not a wait; the owner drains its bounded install budget.
	if pending_hard_surface_chunks() > 0:
		return _refuse_command("terrain_pending")
	if not hard_surface_install_failure().is_empty():
		return _refuse_command("terrain_install_failed")
	if _retire_requested:
		return _refuse_command("retirement_pending")
	return {"accepted": true, "reason": "ready", "generation": _generation,
		"target_step": _manual_step_count + 1, "command_count": _queued_commands.size()}


func advance() -> Dictionary:
	var admission: Dictionary = can_advance()
	if not admission.get("accepted", false):
		if admission.get("reason", "") == "retired_body":
			shutdown()
		return admission
	_stepping = true
	var latency_usec: int = 0
	var count: int = _queued_commands.size()
	if count > 0:
		latency_usec = Time.get_ticks_usec() - _queued_at_usec
		for command: Dictionary in _queued_commands:
			_apply_command(command)
		_applied_sequence = _accepted_sequence
		_queued_commands.clear()
		_queued_at_usec = 0
	# The selected Rapier pool stays independent of PersistentWorkerPool.
	super.step()
	_stepping = false
	var completed_step: int = _manual_step_count
	if _retire_requested or not _live_members():
		shutdown()
		_last_outcome = {"accepted": true, "reason": "retired_after_step",
			"generation": _generation, "step": completed_step, "retired": true}
		return _last_outcome.duplicate(true)
	var publication_start: int = Time.get_ticks_usec()
	_publish()
	_last_outcome = {"accepted": true, "reason": "stepped", "generation": _generation,
		"step": completed_step, "command_count": count, "command_latency_usec": latency_usec,
		"publication_usec": Time.get_ticks_usec() - publication_start,
		"applied_sequence": _applied_sequence, "published_sequence": _published_sequence}
	return _last_outcome.duplicate(true)


func command_status() -> Dictionary:
	if not _on_owner_thread():
		return {}
	return {"generation": _generation, "accepted_sequence": _accepted_sequence,
		"cancelled_sequence": _cancelled_sequence, "settled_sequence": maxi(_applied_sequence, _cancelled_sequence),
		"roster_revision": _roster_revision, "dynamic_roster": _dynamic_roster,
		"retained_count": _queued_commands.size(), "dispatched_sequence": _applied_sequence,
		"published_sequence": _published_sequence, "completed_step": _manual_step_count,
		"published_step": int(_publication.get("step", -1)), "retired": not _initialized,
		"effect_scope": "dispatch and completed publication; physical effect requires a mechanical witness"}


func _cancel_retained_commands() -> void:
	if not _queued_commands.is_empty():
		_cancelled_sequence = _accepted_sequence
	_queued_commands.clear()
	_queued_at_usec = 0


func capture_frontier(host_boundary: Dictionary = {}) -> Dictionary:
	# This reports the authority that this adapter actually owns. A coupled host
	# must supply its live native/material boundary; an omitted record never
	# certifies the native World or pending contact-response state.
	if not _on_owner_thread():
		return {"ok": false, "reason": "owner_thread"}
	var result: Dictionary = {"ok": false, "reason": "", "generation": _generation,
		"physics_step": _manual_step_count, "published_step": int(_publication.get("step", -1)),
		"commands_pending": not _queued_commands.is_empty(),
		"terrain_pending": pending_hard_surface_chunks() > 0,
		"scope": "physics_session_only" if host_boundary.is_empty() else "coupled_host_attestation"}
	var admission: Dictionary = can_advance()
	if not admission.get("accepted", false):
		result.reason = admission.get("reason", "unavailable")
	elif result.commands_pending:
		result.reason = "commands_pending"
	elif int(result.published_step) != _manual_step_count or _published_sequence != _applied_sequence:
		result.reason = "publication_pending"
	elif not host_boundary.is_empty():
		var required: Array = ["generation", "physics_step", "native_tick", "native_pending",
			"response_pending", "material_pending", "replacing"]
		if not _exact_keys(host_boundary, required):
			result.reason = "host_boundary_schema"
		else:
			for key: String in ["generation", "physics_step", "native_tick"]:
				if typeof(host_boundary[key]) != TYPE_INT or int(host_boundary[key]) < 0:
					result.reason = "host_boundary_counter"
			if result.reason == "" and (host_boundary.generation != _generation
					or host_boundary.physics_step != _manual_step_count):
				result.reason = "stale_host_boundary"
			for key: String in ["native_pending", "response_pending", "material_pending", "replacing"]:
				if result.reason != "":
					break
				if typeof(host_boundary[key]) != TYPE_BOOL:
					result.reason = "host_boundary_flag"
				elif host_boundary[key]:
					result.reason = key
			result["host_boundary"] = host_boundary.duplicate(true)
	result.ok = result.reason == ""
	return result


func observe() -> Dictionary:
	if not _on_owner_thread():
		return {}
	# Reading never advances physics or spends coupling/sample authority.
	# Packing reads only the immutable completed snapshot, not live bodies.
	if _observation_pending:
		_materialize_publication()
	return _publication.duplicate(true)


func observation_statistics() -> Dictionary:
	if not _on_owner_thread():
		return {}
	return {"generation": _generation, "completed_step": _manual_step_count,
		"flattened_reads": _observation_materializations,
		"flattening_pending": _observation_pending,
		"last_flattening_usec": _last_observation_pack_usec}


func outcome() -> Dictionary:
	return _last_outcome.duplicate(true) if _on_owner_thread() else {}


func shutdown() -> void:
	if not _on_owner_thread():
		return
	if _compatibility_mode:
		shutdown_compatibility()
		return
	if _stepping:
		# Query-flush signals can request teardown. Retire in this owner turn
		# after the backend returns, never free RIDs inside an active step.
		_retire_requested = true
		return
	_queued_commands.clear()
	_queued_at_usec = 0
	_retire_requested = false
	super.shutdown()
	_release_space_lease_if_retired()
	_logical_slots.clear()
	_logical_ids = PackedInt64Array()
	_geometry_revisions.clear()
	_member_configurations.clear()
	_dynamic_roster = false
	_clear_completed_values()
	_publication = {"schema": 1, "generation": _generation, "step": _manual_step_count,
		"retired": true, "body_ids": PackedInt64Array(), "states": PackedFloat64Array(),
		"stride": OBSERVATION_STRIDE, "applied_sequence": _applied_sequence}


func _acquire_space_lease(loop: MainLoop, space: RID, value: int) -> void:
	_generation = value
	_lease_space_id = space.get_id()
	loop.set_meta(GENERATION_META, _generation)
	# Only scalar identities live in process metadata; no object is retained.
	var leases: Dictionary = loop.get_meta(LEASES_META, {})
	leases[_lease_space_id] = _generation
	loop.set_meta(LEASES_META, leases)


func _release_space_lease_if_retired() -> void:
	# Base shutdown can report independent release refusals. Keep authority over
	# their old space until a later shutdown closes every remaining resource.
	if _lease_space_id == 0 or not _terrain_unreleased.is_empty():
		return
	var loop: MainLoop = Engine.get_main_loop()
	if loop != null:
		var leases: Dictionary = loop.get_meta(LEASES_META, {})
		if int(leases.get(_lease_space_id, 0)) == _generation:
			leases.erase(_lease_space_id)
			loop.set_meta(LEASES_META, leases)
	_lease_space_id = 0


func _refresh_active_transforms(active_body_rids: Array) -> void:
	# The owned route captures every authoritative transform after query flush.
	# Preparing an active-only transform batch before that flush
	# would be immediately overwritten. Compatibility keeps its original route.
	if _compatibility_mode:
		super._refresh_active_transforms(active_body_rids)


func refresh_dynamic_states() -> void:
	if not _initialized:
		return
	if not _stepping or _compatibility_mode:
		_completed_pose_sample_ready = false
		super.refresh_dynamic_states()
		return
	# Capture the completed transform in the same post-flush population walk
	# as mass, velocity and sleeping state. The scalar server reads retain the
	# original authority and do not repeat the rejected batch-transform path.
	for slot: int in range(_body_rids.size()):
		var rid: RID = _body_rids[slot]
		_body_masses[slot] = float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS))
		_linear_velocities[slot] = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		_angular_velocities[slot] = float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		_sleeping[slot] = bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING))
		_transforms[slot] = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	# Ordinary refreshes and initialization do not grant a later publication
	# a fresh-pose promise. This flag is consumed in this synchronous turn.
	_completed_pose_sample_ready = true


func _publish() -> void:
	# Base initialize()/step() already refreshes every body's dynamic state,
	# after query flushing on a completed turn. Reuse that exact completed
	# sample instead of issuing three identical server reads per body again.
	# Completed turns already captured every transform after query flushing.
	# Initialization and out-of-turn publication still read every pose here.
	if not _completed_pose_sample_ready:
		for slot: int in range(_body_rids.size()):
			var pose: Transform2D = PhysicsServer2D.body_get_state(_body_rids[slot],PhysicsServer2D.BODY_STATE_TRANSFORM)
			_transforms[slot] = pose
	_completed_pose_sample_ready = false
	_completed_transforms = _transforms.duplicate()
	_completed_linear = _linear_velocities.duplicate()
	_completed_angular = _angular_velocities.duplicate()
	_completed_masses = _body_masses.duplicate()
	_completed_sizes = _body_sizes.duplicate()
	_completed_sleeping = _sleeping.duplicate()
	_observation_pending = true
	_published_sequence = _applied_sequence
	_publication = {"schema": 1, "generation": _generation, "step": _manual_step_count,
		"retired": false, "body_ids": _logical_ids.duplicate(), "states": PackedFloat64Array(),
		"stride": OBSERVATION_STRIDE, "fixed_delta": fixed_delta(),
		"applied_sequence": _applied_sequence}
	if _dynamic_roster:
		_publication["roster_revision"] = _roster_revision
		_publication["geometry_revisions"] = _geometry_revisions.duplicate()


func _materialize_publication() -> void:
	var started: int = Time.get_ticks_usec()
	var values := PackedFloat64Array()
	values.resize(_completed_transforms.size() * OBSERVATION_STRIDE)
	for slot: int in range(_completed_transforms.size()):
		var pose: Transform2D = _completed_transforms[slot]
		var offset: int = slot * OBSERVATION_STRIDE
		values[offset] = pose.origin.x
		values[offset + 1] = pose.origin.y
		values[offset + 2] = pose.get_rotation()
		values[offset + 3] = _completed_linear[slot].x
		values[offset + 4] = _completed_linear[slot].y
		values[offset + 5] = _completed_angular[slot]
		values[offset + 6] = _completed_masses[slot]
		values[offset + 7] = _completed_sizes[slot].x
		values[offset + 8] = _completed_sizes[slot].y
		values[offset + 9] = 1.0 if _completed_sleeping[slot] else 0.0
	_publication["states"] = values
	_observation_materializations += 1
	_last_observation_pack_usec = Time.get_ticks_usec() - started
	_clear_completed_values()


func _clear_completed_values() -> void:
	_completed_pose_sample_ready = false
	_completed_transforms = []
	_completed_linear = PackedVector2Array()
	_completed_angular = PackedFloat32Array()
	_completed_masses = PackedFloat32Array()
	_completed_sizes = PackedVector2Array()
	_completed_sleeping = []
	_observation_pending = false


func _apply_command(command: Dictionary) -> void:
	var rid: RID = _body_rids[int(command.slot)]
	match command.kind:
		"impulse":
			PhysicsServer2D.body_apply_central_impulse(rid, command.impulse)
			PhysicsServer2D.body_apply_torque_impulse(rid, command.torque)
			if command.impulse != Vector2.ZERO or command.torque != 0.0:
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"impulse_at":
			# Godot's offset uses world axes relative to the body origin. The
			# backend accounts for COM; callers must not subtract COM twice.
			PhysicsServer2D.body_apply_impulse(rid, command.impulse, command.offset)
			if command.impulse != Vector2.ZERO:
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"force":
			PhysicsServer2D.body_apply_central_force(rid, command.force)
			PhysicsServer2D.body_apply_torque(rid, command.torque)
			if command.force != Vector2.ZERO or command.torque != 0.0:
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"force_at":
			PhysicsServer2D.body_apply_force(rid, command.force, command.offset)
			if command.force != Vector2.ZERO:
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"torque":
			PhysicsServer2D.body_apply_torque(rid, command.torque)
			if command.torque != 0.0:
				PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"velocity":
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, command.linear)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, command.angular)
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		"sleep":
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, command.sleeping)


func _live_members() -> bool:
	for slot: int in range(_bodies.size()):
		var body: RigidBody2D = _bodies[slot]
		if (not is_instance_valid(body) or not body.is_inside_tree()
				or body.get_rid() != _body_rids[slot]
				or PhysicsServer2D.body_get_space(_body_rids[slot]) != _space):
			return false
	return true


func _refuse_command(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason, "generation": _generation,
		"expected_sequence": _accepted_sequence + 1, "target_step": _manual_step_count + 1}


func _on_owner_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


func _exact_keys(value: Dictionary, keys: Array) -> bool:
	if value.size() != keys.size():
		return false
	for key: String in keys:
		if not value.has(key):
			return false
	return true


func _bounded_scalar(value: Variant) -> bool:
	return ((typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT)
		and is_finite(float(value)) and absf(float(value)) <= MAX_COMMAND_COMPONENT)


func _bounded_vector(value: Variant) -> bool:
	return (typeof(value) == TYPE_VECTOR2 and value.is_finite()
		and absf(value.x) <= MAX_COMMAND_COMPONENT and absf(value.y) <= MAX_COMMAND_COMPONENT)
