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

var _generation: int = 0
var _logical_ids := PackedInt64Array()
var _logical_slots: Dictionary = {}
var _queued_commands: Array[Dictionary] = []
var _accepted_sequence: int = 0
var _applied_sequence: int = 0
var _queued_at_usec: int = 0
var _stepping: bool = false
var _retire_requested: bool = false
var _publication: Dictionary = {}
var _last_outcome: Dictionary = {}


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
	if _initialized or _stepping:
		return ERR_ALREADY_IN_USE
	var loop: MainLoop = Engine.get_main_loop()
	if (loop == null or not space.is_valid() or bodies.is_empty()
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
	_generation = previous + 1
	loop.set_meta(GENERATION_META, _generation)
	# Only scalars live in process metadata; no script/object survives via a lease.
	leases[space.get_id()] = _generation
	loop.set_meta(LEASES_META, leases)
	_logical_ids = logical_ids.duplicate()
	_logical_slots = slots
	_queued_commands.clear()
	_accepted_sequence = 0
	_applied_sequence = 0
	_queued_at_usec = 0
	_retire_requested = false
	_manual_step_count = 0
	_sample_serial = 0
	_last_result_snapshot_serial = -1
	_last_outcome = {"accepted": true, "reason": "initialized", "generation": _generation}
	_publish()
	return OK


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
	if _stepping:
		return _refuse_command("step_in_progress")
	if not _live_members():
		return _refuse_command("retired_body")
	if not _exact_keys(envelope, ["generation", "sequence", "target_step", "commands"]):
		return _refuse_command("envelope")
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


func advance() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not _initialized:
		return _refuse_command("retired")
	if _stepping:
		return _refuse_command("step_in_progress")
	if not _live_members():
		shutdown()
		return _refuse_command("retired_body")
	# New consumers admit a complete terrain generation before commands/steps.
	# This is a refusal, not a wait; the owner drains its bounded install budget.
	if pending_hard_surface_chunks() > 0:
		return _refuse_command("terrain_pending")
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
		"applied_sequence": _applied_sequence}
	return _last_outcome.duplicate(true)


func observe() -> Dictionary:
	if not _on_owner_thread():
		return {}
	# Reading never advances physics or spends coupling/sample authority.
	return _publication.duplicate(true)


func outcome() -> Dictionary:
	return _last_outcome.duplicate(true) if _on_owner_thread() else {}


func shutdown() -> void:
	if not _on_owner_thread():
		return
	if _stepping:
		# Query-flush signals can request teardown. Retire in this owner turn
		# after the backend returns, never free RIDs inside an active step.
		_retire_requested = true
		return
	var loop: MainLoop = Engine.get_main_loop()
	if loop != null and _space.is_valid():
		var leases: Dictionary = loop.get_meta(LEASES_META, {})
		if int(leases.get(_space.get_id(), 0)) == _generation:
			leases.erase(_space.get_id())
			loop.set_meta(LEASES_META, leases)
	_queued_commands.clear()
	_queued_at_usec = 0
	_retire_requested = false
	super.shutdown()
	_logical_slots.clear()
	_logical_ids = PackedInt64Array()
	_publication = {"schema": 1, "generation": _generation, "step": _manual_step_count,
		"retired": true, "body_ids": PackedInt64Array(), "states": PackedFloat64Array(),
		"stride": OBSERVATION_STRIDE, "applied_sequence": _applied_sequence}


func _publish() -> void:
	# Read sleeping and active bodies; scene-node transforms are presentation.
	refresh_all_states()
	var values := PackedFloat64Array()
	values.resize(_body_rids.size() * OBSERVATION_STRIDE)
	for slot: int in range(_body_rids.size()):
		var pose: Transform2D = _transforms[slot]
		var offset: int = slot * OBSERVATION_STRIDE
		values[offset] = pose.origin.x
		values[offset + 1] = pose.origin.y
		values[offset + 2] = pose.get_rotation()
		values[offset + 3] = _linear_velocities[slot].x
		values[offset + 4] = _linear_velocities[slot].y
		values[offset + 5] = _angular_velocities[slot]
		values[offset + 6] = _body_masses[slot]
		values[offset + 7] = _body_sizes[slot].x
		values[offset + 8] = _body_sizes[slot].y
		values[offset + 9] = 1.0 if _sleeping[slot] else 0.0
	_publication = {"schema": 1, "generation": _generation, "step": _manual_step_count,
		"retired": false, "body_ids": _logical_ids.duplicate(), "states": values,
		"stride": OBSERVATION_STRIDE, "fixed_delta": fixed_delta(),
		"applied_sequence": _applied_sequence}


func _apply_command(command: Dictionary) -> void:
	var rid: RID = _body_rids[int(command.slot)]
	match command.kind:
		"impulse":
			PhysicsServer2D.body_apply_central_impulse(rid, command.impulse)
			PhysicsServer2D.body_apply_torque_impulse(rid, command.torque)
			if command.impulse != Vector2.ZERO or command.torque != 0.0:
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
