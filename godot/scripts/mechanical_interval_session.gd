extends "res://scripts/rapier_owned_session.gd"

# The production owner itself coordinates bounded segments. Native receipts
# come from an actual CyberNativeCellWorld and are checked against fresh native
# status. There is deliberately no public caller-attestation/ACK entry point.
const MAX_SEGMENTS: int = 16
const NATIVE_METHODS: Array[String] = ["mechanical_interval_begin", "mechanical_segment_prepare",
	"mechanical_segment_commit", "mechanical_segment_constrain", "mechanical_interval_complete", "mechanical_interval_cancel",
	"mechanical_interval_status", "get_liquid_policy_session_generation", "mechanical_owner_bind", "mechanical_owner_retire"]

var _native_world: Object
var _native_instance: int = 0
var _native_generation: int = 0
var _interval_phase: String = "idle"
var _interval_id: int = 0
var _interval_delta: float = 0.0
var _segment_count: int = 0
var _completed_segments: int = 0
var _native_completed_segments: int = 0
var _consumed_delta: float = 0.0
var _native_consumed_delta: float = 0.0
var _segment_delta: float = 0.0
var _interval_dispatch: bool = false
var _native_tick_before: int = -1
var _native_lease: int = 0
var _prepared_identity: Dictionary = {}
var _sustained_commands: Array[Dictionary] = []
var _cancelled_loads: int = 0
var _interval_fault: String = ""
var _last_interval: Dictionary = {}
var _last_native_receipt: Dictionary = {}
var _completed_hulls: Dictionary = {}
var _native_retirement_pending: bool = false
var _native_retirement_receipt: Dictionary = {}
# OBJECTSHARD-SUPPORTED-REST-001 evidence: wall-clock microseconds spent in
# each segment phase (read only; no decision reads it).
var _segment_cost: Dictionary = {}


func segment_cost_status(reset: bool = false) -> Dictionary:
	var copy: Dictionary = _segment_cost.duplicate()
	if reset:
		_segment_cost = {}
	return copy


func _cost(key: String, usec: int) -> void:
	_segment_cost[key] = int(_segment_cost.get(key, 0)) + usec


func initialize_cohort(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array,
		ids: PackedInt64Array) -> Error:
	if not _on_owner_thread():
		return ERR_UNAUTHORIZED
	if _native_world != null:
		return ERR_ALREADY_IN_USE
	var error: Error = super.initialize_cohort(space, bodies, sizes, ids)
	if error == OK:
		_interval_phase = "idle"
		_interval_id = 0
		_interval_fault = ""
		_interval_dispatch = false
		_native_retirement_pending = false
		_native_retirement_receipt = {}
		_last_interval = {}
	return error


func bind_native_world(world: Object) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if not _initialized or not _dynamic_roster or _native_world != null or _interval_phase != "idle":
		return _interval_refuse("binding_lifecycle")
	if not is_instance_valid(world) or not world.is_class("CyberNativeCellWorld"):
		return _interval_refuse("actual_native_world_required")
	for method: String in NATIVE_METHODS:
		if not world.has_method(method):
			return _interval_refuse("native_capability_" + method)
	var binding: Dictionary = world.call("mechanical_owner_bind", {"generation": _generation})
	if not binding.get("accepted", false):
		return _interval_refuse("native_owner_" + str(binding.get("reason", "refused")))
	_native_world = world
	_native_instance = world.get_instance_id()
	_native_generation = int(world.call("get_liquid_policy_session_generation"))
	return {"accepted": true, "reason": "native_world_bound", "generation": _generation,
		"native_instance_id": _native_instance, "native_generation": _native_generation}


func fixed_delta() -> float:
	return _segment_delta if _interval_dispatch else super.fixed_delta()


func submit_commands(envelope: Dictionary) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_phase not in ["idle", "prepared"]:
		return _interval_refuse("command_interval_boundary")
	return super.submit_commands(envelope)


func can_advance() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world != null and not _interval_dispatch:
		return _interval_refuse("native_interval_required")
	return super.can_advance()


func advance() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _native_world != null:
		return _interval_refuse("native_interval_required")
	return super.advance()


func _cohort_reconciliation_allowed() -> bool:
	return _interval_phase in ["idle", "ready", "prepared"] and not _interval_dispatch


func _native_is_current() -> bool:
	return (is_instance_valid(_native_world) and _native_world.get_instance_id() == _native_instance
		and int(_native_world.call("get_liquid_policy_session_generation")) == _native_generation)


func begin_interval(segment_count: int, interval_delta: float = 1.0 / 60.0) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_phase != "idle" or not _native_is_current():
		return _interval_refuse("interval_lifecycle_or_native_generation")
	var admission: Dictionary = super.can_advance()
	if not admission.get("accepted", false):
		return admission
	if segment_count < 1 or segment_count > MAX_SEGMENTS or _manual_step_count > MAX_ID - segment_count or _interval_id >= MAX_ID:
		return _interval_refuse("segment_capacity")
	if not is_finite(interval_delta) or interval_delta <= 0.0 or interval_delta > 1.0:
		return _interval_refuse("interval_duration")
	var request: Dictionary = {"generation": _generation, "physics_step": _manual_step_count,
		"interval_id": _interval_id + 1, "interval_delta": interval_delta, "segment_count": segment_count}
	var receipt: Dictionary = _native_world.call("mechanical_interval_begin", request)
	if not receipt.get("accepted", false):
		return _interval_refuse("native_begin_" + str(receipt.get("reason", "refused")))
	_interval_id += 1
	_interval_delta = interval_delta
	_segment_count = segment_count
	_completed_segments = 0
	_native_completed_segments = 0
	_consumed_delta = 0.0
	_native_consumed_delta = 0.0
	_cancelled_loads = 0
	_interval_fault = ""
	_prepared_identity = {}
	# Native returns a fresh detached value; retain it privately. Every public
	# status/completion path still copies before handing observations to callers.
	_last_native_receipt = receipt
	var identity: Dictionary = receipt.get("identity", {})
	_native_lease = int(identity.get("native_lease", 0))
	_native_tick_before = int(receipt.get("native_tick", -1))
	if not _valid_native_identity(identity) or _native_tick_before < 0:
		return _interval_quarantine("native_begin_identity")
	_sustained_commands = []
	for command: Dictionary in _queued_commands:
		if command.kind in ["force", "force_at", "torque"]:
			var retained: Dictionary = command.duplicate(true)
			var slot: int = int(command.slot)
			retained["logical_id"] = _logical_ids[slot]
			retained["member_rid"] = _body_rids[slot].get_id()
			retained["geometry_revision"] = _geometry_revisions[_logical_ids[slot]]
			_sustained_commands.append(retained)
	_interval_phase = "ready"
	return {"accepted": true, "reason": "interval_admitted", "status": interval_status(),
		"load_scope": "queued per-time loads cover the interval; queued impulses apply once"}


func prepare_segment(worker_mode: int = 0) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_phase != "ready" or not _native_is_current():
		return _interval_refuse("native_segment_boundary")
	var request: Dictionary = {"native_lease": _native_lease, "interval_id": _interval_id,
		"generation": _generation, "physics_step": _manual_step_count + 1, "segment_index": _completed_segments}
	var receipt: Dictionary = (_native_world.call("mechanical_segment_prepare", request, worker_mode)
		if worker_mode != 0 else _native_world.call("mechanical_segment_prepare", request))
	_last_native_receipt = receipt
	if not receipt.get("accepted", false):
		return _interval_refuse("native_prepare_" + str(receipt.get("reason", "refused")))
	_prepared_identity = receipt.get("identity", {}).duplicate(true)
	_segment_delta = _interval_delta - _consumed_delta if _completed_segments + 1 == _segment_count else _interval_delta / _segment_count
	if not _valid_native_identity(_prepared_identity, _completed_segments, _manual_step_count + 1):
		return _interval_quarantine("native_prepare_identity")
	if not _same_time(float(receipt.get("segment_delta", -1.0)), _segment_delta):
		return _interval_quarantine("native_prepare_duration")
	_interval_phase = "prepared"
	return {"accepted": true, "reason": "native_prepared", "identity": _prepared_identity.duplicate(true),
		"segment_delta": _segment_delta, "roster_revision": _roster_revision}


func advance_segment(full_evidence: bool = true) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	var result: Dictionary = _advance_segment(full_evidence)
	if not full_evidence and not result.get("accepted", false):
		# A bounded synchronous success never becomes a bounded external
		# failure. Preserve both the retained owner receipt and fresh native
		# custody, including an explicitly changed binding or its retirement.
		result["status"] = interval_status()
		result["partial"] = _interval_phase != "idle" and (_consumed_delta > 0.0 or _native_effects_committed())
		result["native_binding_current"] = _native_is_current()
		result["native_custody_available"] = is_instance_valid(_native_world)
		if is_instance_valid(_native_world):
			result["native_custody"] = _native_world.call("mechanical_interval_status")
	return result


func _advance_segment(full_evidence: bool) -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_phase != "prepared" or not _native_is_current():
		return _interval_refuse("prepared_native_segment_required")
	var admission: Dictionary = super.can_advance()
	if not admission.get("accepted", false):
		return admission
	var native_before: Dictionary = _native_world.call("mechanical_interval_status", false)
	if not _valid_native_identity(native_before.get("identity", {}), _completed_segments, _manual_step_count + 1):
		return _interval_quarantine("native_prepared_frontier_changed")
	_interval_dispatch = true
	_interval_phase = "dispatching"
	if _completed_segments > 0:
		for command: Dictionary in _sustained_commands:
			if command.get("cancelled", false):
				continue
			var id: int = int(command.logical_id)
			if (not _logical_slots.has(id)
					or _body_rids[int(_logical_slots[id])].get_id() != int(command.member_rid)
					or _geometry_revisions.get(id, -1) != command.geometry_revision):
				command["cancelled"] = true
				_cancelled_loads += 1
				continue
			command.slot = _logical_slots[id]
			_apply_command(command)
	_before_mechanical_segment()
	var before: int = _manual_step_count
	var cost_start: int = Time.get_ticks_usec()
	var outcome: Dictionary = super.advance()
	_cost("physics_usec", Time.get_ticks_usec() - cost_start)
	_cost("segments", 1)
	_after_mechanical_step()
	_interval_dispatch = false
	var advanced_steps: int = _manual_step_count - before
	if advanced_steps > 0:
		_completed_segments += advanced_steps
		_consumed_delta += _segment_delta * advanced_steps
	if advanced_steps != 1 or not outcome.get("accepted", false):
		var failure: Dictionary = _interval_quarantine("unproved_mechanical_segment")
		if _native_retirement_pending:
			_retire_native_owner()
		return failure
	if outcome.get("retired", false) or not _initialized:
		_interval_quarantine("retired_after_consumed_segment")
		_retire_native_owner()
		return {"accepted": false, "reason": _interval_fault, "partial": true, "status": interval_status()}
	_publication["interval_id"] = _interval_id
	_publication["segment_index"] = _completed_segments - 1
	_publication["segment_count"] = _segment_count
	_publication["interval_delta"] = _interval_delta
	_publication["consumed_delta"] = _consumed_delta
	_publication["native_tick_completed"] = false
	cost_start = Time.get_ticks_usec()
	var observation: Dictionary = super.observe()
	var payload: Dictionary = _native_segment_payload(observation)
	_cost("observe_usec", Time.get_ticks_usec() - cost_start)
	# Consumer translation is an extension boundary. A host may retire or
	# replace its World there; consumed time survives but its lease does not.
	if not _initialized or not _native_is_current():
		return _interval_quarantine("native_binding_changed_after_consumption")
	if (not _exact_keys(payload, ["poses", "workbench_sample"])
			or typeof(payload.poses) != TYPE_ARRAY or typeof(payload.workbench_sample) != TYPE_DICTIONARY):
		return _interval_quarantine("native_payload_after_consumption")
	_interval_phase = "awaiting_native"
	cost_start = Time.get_ticks_usec()
	var receipt: Dictionary = _native_world.call("mechanical_segment_commit", _prepared_identity, payload.poses, payload.workbench_sample)
	_cost("commit_usec", Time.get_ticks_usec() - cost_start)
	if receipt.has("motion_worker_us"):
		_cost("motion_jobs", 1)
		_cost("motion_service_usec", int(receipt.motion_worker_us))
		_cost("motion_overlap_usec", int(receipt.motion_overlap_us))
		_cost("motion_join_usec", int(receipt.motion_join_us))
	_last_native_receipt = receipt
	if not receipt.get("accepted", false):
		var continuation: Dictionary = {}
		if receipt.get("recoverable", false) and receipt.get("reason", "") == "native_motion_response_required":
			cost_start = Time.get_ticks_usec()
			continuation = _recover_native_motion_constraint(receipt, payload, observation)
			_cost("recovery_usec", Time.get_ticks_usec() - cost_start)
			_cost("responses", 1)
		if not continuation.get("accepted", false):
			if not continuation.is_empty():
				# Diagnostic only: why the owner could not honour the response.
				_last_native_receipt = receipt.duplicate(true)
				_last_native_receipt["constraint_refusal"] = {"reason": str(continuation.get("reason", "")),
					"detail": continuation.get("detail", {})}
			var witness: Dictionary = _refusal_witness(payload)
			if not witness.is_empty():
				_last_native_receipt = receipt.duplicate(true)
				_last_native_receipt["owner_witness"] = witness
			return _interval_quarantine("native_commit_" + str(receipt.get("reason", "refused")))
		receipt = continuation.get("native_receipt", {})
		observation = continuation.get("observation", observation)
		_last_native_receipt = receipt
		if not receipt.get("accepted", false):
			return _interval_quarantine("native_constraint_" + str(receipt.get("reason", "refused")))
	var native_after: Dictionary = _native_world.call("mechanical_interval_status", false)
	if (not _valid_native_identity(receipt.get("identity", {}), _completed_segments - 1, _manual_step_count)
			or not _valid_native_identity(native_after.get("identity", {}))
			or int(native_after.get("completed_segments", -1)) != _completed_segments
			or not _same_time(float(native_after.get("consumed_delta", -1.0)), _consumed_delta)):
		return _interval_quarantine("native_commit_readback")
	_native_completed_segments = _completed_segments
	_native_consumed_delta = float(native_after.consumed_delta)
	_after_native_segment()
	_prepared_identity = {}
	_interval_phase = "completion_pending" if _completed_segments == _segment_count else "ready"
	if not full_evidence:
		return {"accepted": true, "reason": "segment_completed", "observation_scope": "completed-segment-frontier",
			"generation": _generation, "interval_id": _interval_id, "completed_segments": _completed_segments,
			"native_completed_segments": _native_completed_segments, "consumed_delta": _consumed_delta,
			"native_consumed_delta": _native_consumed_delta}
	return {"accepted": true, "reason": "segment_completed", "observation": observation,
		"native_receipt": receipt.duplicate(true), "status": interval_status()}


func _recover_native_motion_constraint(_receipt: Dictionary, _payload: Dictionary, _observation: Dictionary) -> Dictionary:
	return {}


# Consumer specialization may record the exact pre-step frontier it would need
# to honour an opt-in native contact arrest (value snapshot only, no effects).
func _after_mechanical_step() -> void:
	pass


func _after_native_segment() -> void:
	pass


func _before_mechanical_segment() -> void:
	pass


# Consumer specialization may describe a refused payload (diagnostic only).
func _refusal_witness(_payload: Dictionary) -> Dictionary:
	return {}


func _native_segment_payload(_observation: Dictionary) -> Dictionary:
	# Consumer specialization translates this completed value observation. The
	# actual native World authenticates each pose/sample against its own roster.
	return {"poses": [], "workbench_sample": {}}


func _apply_command(command: Dictionary) -> void:
	if not _interval_dispatch:
		super._apply_command(command)
		return
	# Selected addon convenience forces use the global tick delta. Integrate
	# actual segment duration through its qualified impulse delivery instead.
	match command.kind:
		"force":
			super._apply_command({"kind": "impulse", "slot": command.slot,
				"impulse": Vector2(command.force) * _segment_delta, "torque": float(command.torque) * _segment_delta})
		"force_at":
			super._apply_command({"kind": "impulse_at", "slot": command.slot,
				"impulse": Vector2(command.force) * _segment_delta, "offset": command.offset})
		"torque":
			super._apply_command({"kind": "impulse", "slot": command.slot,
				"impulse": Vector2.ZERO, "torque": float(command.torque) * _segment_delta})
		_:
			super._apply_command(command)


func complete_interval() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_phase != "completion_pending" or not _native_is_current():
		return _interval_refuse("interval_incomplete")
	if (_completed_segments != _segment_count or _native_completed_segments != _segment_count
			or not _same_time(_consumed_delta, _interval_delta)
			or not _same_time(_native_consumed_delta, _interval_delta)):
		return _interval_quarantine("interval_time_accounting")
	var completing: int = Time.get_ticks_usec()
	var receipt: Dictionary = _native_world.call("mechanical_interval_complete", _lease_request())
	_cost("complete_usec", Time.get_ticks_usec() - completing)
	if receipt.has("worker_costs"):
		for key: String in receipt.worker_costs: _cost(key,int(receipt.worker_costs[key]))
		receipt.erase("worker_costs")
	_completed_hulls = receipt.get("hull_response",{})
	if receipt.erase("hull_response"):
		_cost("hulls",int(receipt.hull_count))
		_cost("hull_usec",int(receipt.hull_usec))
	_last_native_receipt = receipt
	if not receipt.get("accepted", false) or int(receipt.get("native_tick", -1)) != _native_tick_before + 1:
		return _interval_quarantine("native_semantic_completion")
	var native_after: Dictionary = _native_world.call("mechanical_interval_status", false)
	if (not _valid_native_identity(native_after.get("identity", {}))
			or int(native_after.get("native_tick", -1)) != _native_tick_before + 1):
		return _interval_quarantine("native_semantic_readback")
	_interval_phase = "idle"
	_sustained_commands.clear()
	_publication["native_tick_completed"] = true
	_publication["native_tick"] = _native_tick_before + 1
	_last_interval = {"accepted": true, "reason": "interval_completed", "generation": _generation,
		"interval_id": _interval_id, "interval_delta": _interval_delta, "segment_count": _segment_count,
		"completed_segments": _completed_segments, "consumed_delta": _consumed_delta,
		"native_consumed_delta": _native_consumed_delta, "native_tick": _native_tick_before + 1,
		"cancelled_sustained_loads": _cancelled_loads, "native_receipt": receipt}
	return _last_interval.duplicate(true)


func cancel_interval() -> Dictionary:
	if not _on_owner_thread():
		return {"accepted": false, "reason": "owner_thread"}
	if _interval_dispatch or _stepping or _interval_phase == "idle":
		return _interval_refuse("cancel_boundary")
	var receipt: Dictionary = {}
	if _native_is_current():
		receipt = _native_world.call("mechanical_interval_cancel", _lease_request())
	_cancel_retained_commands()
	_sustained_commands.clear()
	_last_native_receipt = receipt
	if (_consumed_delta > 0.0 or _native_effects_committed()
		or not receipt.get("accepted", false)):
		return _interval_quarantine("partial_interval_requires_replacement")
	_interval_phase = "idle"
	_prepared_identity = {}
	return {"accepted": true, "reason": "unconsumed_interval_cancelled", "interval_id": _interval_id,
		"consumed_delta": 0.0, "native_receipt": receipt.duplicate(true)}


func interval_status() -> Dictionary:
	if not _on_owner_thread():
		return {}
	return {"generation": _generation, "roster_revision": _roster_revision, "interval_id": _interval_id,
		"phase": _interval_phase, "interval_delta": _interval_delta, "segment_count": _segment_count,
		"completed_segments": _completed_segments, "native_completed_segments": _native_completed_segments,
		"consumed_delta": _consumed_delta, "native_consumed_delta": _native_consumed_delta,
		"remaining_delta": maxf(0.0, _interval_delta - _consumed_delta), "native_lease": _native_lease,
		"native_instance_id": _native_instance, "native_generation": _native_generation,
		"native_tick_before": _native_tick_before, "cancelled_sustained_loads": _cancelled_loads,
		"fault": _interval_fault, "last_native_receipt": _last_native_receipt.duplicate(true),
		"native_effects_committed": _native_effects_committed(),
		"native_reference_held": _native_world != null, "native_retirement": _native_retirement_receipt.duplicate(true)}


func shutdown() -> void:
	if not _on_owner_thread():
		return
	if _stepping:
		_retire_requested = true
		_native_retirement_pending = true
		return
	# Query-callback retirement returns through advance_segment, which records
	# consumed time even when no completed observation survives that retirement.
	if _interval_dispatch:
		_native_retirement_pending = true
		super.shutdown()
		return
	if _interval_phase != "idle" and _native_world != null:
		cancel_interval()
	_retire_native_owner()
	super.shutdown()


func _retire_native_owner() -> void:
	if _native_world == null:
		return
	if _native_is_current():
		_native_retirement_receipt = _native_world.call("mechanical_owner_retire", {"generation": _generation})
	else:
		_native_retirement_receipt = {"accepted": false, "reason": "native_generation_replaced"}
	_native_world = null
	_native_retirement_pending = false


func _lease_request() -> Dictionary:
	return {"native_lease": _native_lease, "interval_id": _interval_id, "generation": _generation}


func _valid_native_identity(identity: Dictionary, index: int = -1, step: int = -1) -> bool:
	for key: String in ["native_instance_id", "native_generation", "native_lease", "interval_id", "generation", "segment_count"]:
		if typeof(identity.get(key)) != TYPE_INT:
			return false
	if (identity.native_instance_id != _native_instance or identity.native_generation != _native_generation
			or identity.native_lease != _native_lease or _native_lease <= 0 or identity.interval_id != _interval_id
			or identity.generation != _generation or identity.segment_count != _segment_count
			or not _same_time(float(identity.get("interval_delta", -1.0)), _interval_delta)):
		return false
	if index >= 0 and (typeof(identity.get("segment_index")) != TYPE_INT or identity.segment_index != index):
		return false
	if step >= 0 and (typeof(identity.get("physics_step")) != TYPE_INT or identity.physics_step != step):
		return false
	return true


func _same_time(a: float, b: float) -> bool:
	return is_finite(a) and is_finite(b) and absf(a - b) <= 1.0e-12


func _interval_refuse(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason, "generation": _generation,
		"interval_id": _interval_id, "phase": _interval_phase, "consumed_delta": _consumed_delta}


func _interval_quarantine(reason: String) -> Dictionary:
	_interval_fault = reason
	_interval_phase = "fault"
	return {"accepted": false, "reason": reason,
		"partial": _consumed_delta > 0.0 or _native_effects_committed(),
		"recovery": "retire and replace; committed evolution is not rolled back", "status": interval_status()}


func _native_effects_committed() -> bool:
	# Native ownership or material can commit at a Ready roster boundary before
	# the first solver segment. Zero mechanical time does not imply zero work.
	return (bool(_last_native_receipt.get("partial", false))
		or bool(_last_native_receipt.get("material_effects_committed", false))
		or bool(_last_native_receipt.get("occupancy_committed", false)))
