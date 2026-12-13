extends "res://scripts/rapier_owned_session.gd"

# EXPERIMENTAL donor, not selected by Workbench or the production evaluator.
# This object is the existing exclusive owner, not another scheduler/space lease.
# Native fields below are checked host attestations. No native receipt decoder,
# material authority, coherent roster mutation or reversible recovery is supplied.
const MAX_SEGMENTS: int = 16

var _segment_route: bool = false
var _segment_phase: String = "idle"
var _segment_dispatch: bool = false
var _segment_delta: float = 0.0
var _interval_delta: float = 0.0
var _interval_sequence: int = 0
var _interval_native_generation: int = 0
var _interval_native_tick: int = -1
var _last_completed_native_tick: int = -1
var _interval_native_lease: int = 0
var _last_native_lease: int = 0
var _interval_base_step: int = 0
var _segment_count: int = 0
var _completed_segments: int = 0
var _acknowledged_segments: int = 0
var _completed_duration: float = 0.0
var _acknowledged_duration: float = 0.0
var _sustained_commands: Array[Dictionary] = []
var _pending_segment: Dictionary = {}
var _last_segment: Dictionary = {}
var _completed_interval_publication: Dictionary = {}
var _actor_sample_digest: String = ""
var _segment_fault: String = ""


func initialize_owned(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array,
		logical_ids: PackedInt64Array) -> Error:
	var error: Error = super.initialize_owned(space, bodies, body_sizes, logical_ids)
	if error == OK:
		_segment_route = false
		_segment_phase = "idle"
		_segment_dispatch = false
		_interval_sequence = 0
		_interval_native_generation = 0
		_last_completed_native_tick = -1
		_last_native_lease = 0
		_segment_fault = ""
		_completed_interval_publication = {}
		_clear_interval()
	return error


func fixed_delta() -> float:
	# The velocity-only differential proves this duration reaches the inherited
	# bridge's one solver invocation. It is independent of the global tick-rate
	# setting used by the selected backend's convenience force APIs.
	return _segment_delta if _segment_dispatch else super.fixed_delta()


func submit_commands(envelope: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "idle":
		return _segment_refusal("interval_active")
	return super.submit_commands(envelope)


func can_advance() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "idle" and not _segment_dispatch:
		return _segment_refusal("interval_" + _segment_phase)
	return super.can_advance()


func advance() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	# Once this instance selects segmented admission it cannot bypass the ACK
	# gates using inherited step()/advance(). A normal production owner and an
	# as-yet-unselected instance keep their existing one-step behavior.
	if _segment_route:
		return _segment_refusal("segmented_route")
	return super.advance()


func begin_interval(request: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "idle":
		return _segment_refusal("interval_" + _segment_phase)
	var admission: Dictionary = super.can_advance()
	if not admission.get("accepted", false):
		return admission
	var keys: Array = ["generation", "physics_step", "interval", "native_generation",
		"native_tick", "native_lease", "segments"]
	if not _exact_keys(request, keys):
		return _segment_refusal("interval_schema")
	for key: String in keys:
		if typeof(request[key]) != TYPE_INT or request[key] < 0 or request[key] > MAX_ID:
			return _segment_refusal("interval_identity")
	if request.generation != _generation or request.physics_step != _manual_step_count:
		return _segment_refusal("stale_owner")
	if request.interval != _interval_sequence + 1 or request.native_generation <= 0:
		return _segment_refusal("interval_sequence")
	if request.native_lease <= _last_native_lease or request.native_tick >= MAX_ID:
		return _segment_refusal("native_frontier")
	if _interval_native_generation != 0 and request.native_generation != _interval_native_generation:
		return _segment_refusal("native_generation")
	if _last_completed_native_tick >= 0 and request.native_tick != _last_completed_native_tick:
		return _segment_refusal("native_tick")
	if request.segments < 1 or request.segments > MAX_SEGMENTS \
		or _manual_step_count > MAX_ID - request.segments:
		return _segment_refusal("segment_capacity")
	var delta: float = super.fixed_delta()
	if not is_finite(delta) or delta <= 0.0:
		return _segment_refusal("interval_duration")
	var retained: Array[Dictionary] = []
	for command: Dictionary in _queued_commands:
		if command.kind in ["force", "force_at", "torque"]:
			retained.append(command.duplicate(true))
	_clear_interval()
	_interval_delta = delta
	_interval_base_step = _manual_step_count
	_interval_native_generation = request.native_generation
	_interval_native_tick = request.native_tick
	_interval_native_lease = request.native_lease
	_last_native_lease = request.native_lease
	_segment_count = request.segments
	_sustained_commands = retained
	_segment_route = true
	_segment_phase = "ready"
	return {"accepted": true, "reason": "interval_admitted", "interval": _interval_sequence + 1,
		"admitted_duration": _interval_delta, "segments": _segment_count,
		"native_ack_scope": "host_attestation_only"}


func expected_segment() -> Dictionary:
	if not _on_owner_thread() or _segment_phase != "ready":
		return {}
	return {"generation": _generation, "interval": _interval_sequence + 1,
		"native_generation": _interval_native_generation, "native_lease": _interval_native_lease,
		"segment": _completed_segments + 1, "physics_step": _manual_step_count + 1}


func advance_segment(request: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "ready":
		return _segment_refusal("interval_" + _segment_phase)
	if request != expected_segment():
		return _segment_refusal("segment_identity")
	var admission: Dictionary = super.can_advance()
	if not admission.get("accepted", false):
		# A native motion permit has already been admitted. This prototype has
		# no native cancel/release operation and cannot claim a reusable permit.
		return _quarantine("segment_preflight_" + str(admission.get("reason", "refused")))
	_segment_delta = (_interval_delta - _completed_duration
		if _completed_segments + 1 == _segment_count else _interval_delta / _segment_count)
	var before: int = _manual_step_count
	_segment_phase = "dispatching"
	_segment_dispatch = true
	if _completed_segments > 0:
		# These are per-time loads, not replayed command envelopes. Impulses,
		# velocity assignments and sleep/wake commands were dispatched only by
		# the first owner advance. A force_at retains its admitted world-axis
		# body-origin offset; no invented COM/central-force substitution occurs.
		for command: Dictionary in _sustained_commands:
			_apply_command(command)
	# Retain the selected owner's sole solver invocation, query flush, actual
	# state sampling, publication, command sequence and retirement semantics.
	var outcome: Dictionary = super.advance()
	_segment_dispatch = false
	if not outcome.get("accepted", false) or _manual_step_count != before + 1:
		return _quarantine("unproved_segment_completion")
	# Retirement during the query flush can remove observation authority after
	# an actual solver invocation. Preserve consumed physical time separately
	# from the absent snapshot/ACK; shutdown cannot turn that step into zero.
	_completed_segments += 1
	_completed_duration += _segment_delta
	if outcome.get("retired", false) or not _initialized:
		return _quarantine("retired_after_segment")
	_publication["fixed_delta"] = _segment_delta
	_publication["semantic_delta"] = _interval_delta
	_publication["interval"] = _interval_sequence + 1
	_publication["segment"] = _completed_segments
	_publication["native_tick_completed"] = false
	var observation: Dictionary = super.observe()
	var identity: Dictionary = {"generation": _generation, "interval": _interval_sequence + 1,
		"native_generation": _interval_native_generation, "native_tick": _interval_native_tick,
		"native_lease": _interval_native_lease, "segment": _completed_segments,
		"physics_step": _manual_step_count, "delta": _segment_delta,
		"completed_duration": _completed_duration, "observation_sha256": _digest(observation)}
	_pending_segment = {"identity": identity, "observation": observation}
	_last_segment = _pending_segment.duplicate(true)
	_segment_phase = "awaiting_segment_ack"
	_last_outcome = {"accepted": true, "reason": "segment_completed", "receipt": _pending_segment.duplicate(true),
		"completed_intervals": _interval_sequence, "native_tick_completed": false,
		"first_command_count": outcome.get("command_count", 0),
		"sustained_command_count": _sustained_commands.size()}
	return _last_outcome.duplicate(true)


func _apply_command(command: Dictionary) -> void:
	if not _segment_dispatch:
		super._apply_command(command)
		return
	# The selected 0.35.2 force convenience methods convert to impulse using
	# 1 / ProjectSettings.physics_ticks_per_second, not the manual space delta.
	# Integrate only the admitted per-time load for this actual segment. Reuse
	# the qualified impulse and impulse_at delivery, including authored COM and
	# wake behavior. Point inputs retain their separate application points.
	match command.kind:
		"force":
			super._apply_command({"kind": "impulse", "slot": command.slot,
				"impulse": Vector2(command.force) * _segment_delta,
				"torque": float(command.torque) * _segment_delta})
		"force_at":
			super._apply_command({"kind": "impulse_at", "slot": command.slot,
				"impulse": Vector2(command.force) * _segment_delta, "offset": command.offset})
		"torque":
			super._apply_command({"kind": "impulse", "slot": command.slot,
				"impulse": Vector2.ZERO, "torque": float(command.torque) * _segment_delta})
		_:
			super._apply_command(command)


func attest_segment(receipt: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "awaiting_segment_ack":
		return _segment_refusal("no_segment_pending")
	# Real native integration must authenticate the native receipt before this
	# call. Comparing these values alone establishes no native material result.
	if not _exact_keys(receipt, ["identity", "accepted"]) \
		or typeof(receipt.get("accepted")) != TYPE_BOOL \
		or typeof(receipt.get("identity")) != TYPE_DICTIONARY \
		or receipt.identity != _pending_segment.identity:
		return _quarantine("segment_ack_identity")
	if not receipt.accepted:
		return _quarantine("segment_ack_refused")
	_acknowledged_segments += 1
	_acknowledged_duration += float(_pending_segment.identity.delta)
	_pending_segment = {}
	_segment_phase = "awaiting_native_completion" if _completed_segments == _segment_count else "ready"
	return {"accepted": true, "reason": "host_segment_attested", "phase": _segment_phase,
		"native_ack_scope": "host_attestation_only", "native_tick_completed": false}


func attest_native_completion(receipt: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "awaiting_native_completion":
		return _segment_refusal("native_completion_not_due")
	var keys: Array = ["generation", "interval", "native_generation", "native_lease",
		"native_tick", "actor_sample_sha256", "accepted"]
	if not _exact_keys(receipt, keys) or not _matching_native_identity(receipt, _interval_native_tick) \
		or receipt.get("accepted") != true or typeof(receipt.get("accepted")) != TYPE_BOOL \
		or not _valid_digest(receipt.get("actor_sample_sha256")):
		return _quarantine("native_completion_identity")
	_actor_sample_digest = receipt.actor_sample_sha256
	_segment_phase = "awaiting_native_tick"
	return {"accepted": true, "reason": "host_native_completion_attested", "native_tick_completed": false}


func attest_native_tick(receipt: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _segment_phase != "awaiting_native_tick":
		return _segment_refusal("native_tick_not_due")
	if not _exact_keys(receipt, ["generation", "interval", "native_generation",
		"native_lease", "native_tick", "actor_sample_sha256"]) \
		or not _matching_native_identity(receipt, _interval_native_tick + 1) \
		or receipt.get("actor_sample_sha256") != _actor_sample_digest:
		return _quarantine("native_tick_identity")
	_interval_sequence += 1
	_last_completed_native_tick = _interval_native_tick + 1
	_completed_interval_publication = {"generation": _generation, "interval": _interval_sequence,
		"physics_step": _manual_step_count, "native_generation": _interval_native_generation,
		"native_tick": _last_completed_native_tick, "native_lease": _interval_native_lease,
		"admitted_duration": _interval_delta, "completed_duration": _completed_duration,
		"solver_segments": _completed_segments, "observation": _last_segment.observation.duplicate(true),
		"native_ack_scope": "host_attestation_only", "retired": false}
	_sustained_commands.clear()
	_segment_phase = "idle"
	return {"accepted": true, "reason": "host_interval_attested", "completed_intervals": _interval_sequence,
		"completed_duration": _completed_duration, "actual_solver_segments": _completed_segments,
		"native_tick_completed": true, "native_ack_scope": "host_attestation_only"}


func interval_status() -> Dictionary:
	if not _on_owner_thread():
		return {}
	return {"generation": _generation, "phase": _segment_phase, "fault": _segment_fault,
		"completed_intervals": _interval_sequence, "physics_step": _manual_step_count,
		"base_physics_step": _interval_base_step, "segments": _segment_count,
		"completed_segments": _completed_segments, "acknowledged_segments": _acknowledged_segments,
		"admitted_duration": _interval_delta, "completed_duration": _completed_duration,
		"acknowledged_duration": _acknowledged_duration, "native_generation": _interval_native_generation,
		"native_tick": _interval_native_tick, "last_completed_native_tick": _last_completed_native_tick,
		"native_lease": _interval_native_lease, "native_ack_scope": "host_attestation_only"}


func observe_segment() -> Dictionary:
	return _last_segment.duplicate(true) if _on_owner_thread() else {}


func observe_interval() -> Dictionary:
	return _completed_interval_publication.duplicate(true) if _on_owner_thread() else {}


func capture_frontier(host_boundary: Dictionary = {}) -> Dictionary:
	if not _on_owner_thread():
		return {"ok": false, "reason": "owner_thread"}
	if _segment_phase != "idle":
		return {"ok": false, "reason": "interval_" + _segment_phase,
			"generation": _generation, "physics_step": _manual_step_count}
	return super.capture_frontier(host_boundary)


func shutdown() -> void:
	if not _on_owner_thread():
		return
	var active: bool = _stepping
	super.shutdown()
	if not active:
		_segment_phase = "retired"
		_sustained_commands.clear()
		_pending_segment = {}
		if not _completed_interval_publication.is_empty():
			_completed_interval_publication["retired"] = true


func _matching_native_identity(receipt: Dictionary, tick: int) -> bool:
	for key: String in ["generation", "interval", "native_generation", "native_lease", "native_tick"]:
		if typeof(receipt.get(key)) != TYPE_INT:
			return false
	return (receipt.generation == _generation and receipt.interval == _interval_sequence + 1
		and receipt.native_generation == _interval_native_generation
		and receipt.native_lease == _interval_native_lease and receipt.native_tick == tick)


func _clear_interval() -> void:
	_segment_delta = 0.0
	_interval_delta = 0.0
	_interval_native_tick = -1
	_interval_native_lease = 0
	_interval_base_step = 0
	_segment_count = 0
	_completed_segments = 0
	_acknowledged_segments = 0
	_completed_duration = 0.0
	_acknowledged_duration = 0.0
	_sustained_commands.clear()
	_pending_segment = {}
	_last_segment = {}
	_actor_sample_digest = ""


func _segment_refusal(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason, "generation": _generation,
		"phase": _segment_phase, "physics_step": _manual_step_count,
		"completed_intervals": _interval_sequence}


func _quarantine(reason: String) -> Dictionary:
	_segment_phase = "quarantined"
	_segment_fault = reason
	return _segment_refusal(reason)


static func _digest(value: Dictionary) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes(value))
	return hash.finish().hex_encode()


static func _valid_digest(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING or value.length() != 64:
		return false
	for i: int in range(value.length()):
		if not value.substr(i, 1) in "0123456789abcdef":
			return false
	return true
