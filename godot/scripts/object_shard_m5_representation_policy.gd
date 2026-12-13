extends RefCounted

## Detached scene policy only. Native reservations and actual physical retirement
## remain the existing owner's authority. No material, resource or clock lives here.
const MIN_RESIDENCE_INTERVALS: int = 60
const MIN_REST_INTERVALS: int = 30
const REEVALUATION_INTERVALS: int = 12
const REFUSAL_COOLDOWN_INTERVALS: int = 60
var _world: String = ""
var _incarnation: String = ""
var _owner: String = ""
var _last_tick: int = -1
var _next_evaluation: int = 0
var _slots: Dictionary = {}
var _evaluations: int = 0
var _attempts: int = 0
var _last_decision: Dictionary = {}


func reset() -> void:
	_world = ""
	_incarnation = ""
	_owner = ""
	_last_tick = -1
	_next_evaluation = 0
	_slots.clear()
	_evaluations = 0
	_attempts = 0
	_last_decision.clear()


static func route(inspection: Dictionary) -> Dictionary:
	var result: Dictionary = {"accepted":false,"destination":"deferred","admission_granted":false,"owns_material":false}
	if not inspection.has("capture") or not inspection.has("native_refusals") or not inspection.has("compact_refusals"):
		result["reason"] = "fresh_component_inspection_required"
		return result
	var capture: Dictionary = inspection.capture
	result["source_id"] = str(inspection.source_id)
	result["source_generation"] = str(capture.source_generation)
	result["material_revision"] = str(capture.material_revision)
	result["component_digest"] = str(capture.component_digest)
	result["captured_tick"] = str(capture.captured_tick)
	result["native_refusals"] = inspection.native_refusals.duplicate()
	result["compact_refusals"] = inspection.compact_refusals.duplicate()
	if inspection.native_refusals.is_empty():
		result["accepted"] = true
		result["destination"] = "native"
		result["reason"] = "eligible_lattice_candidate"
	elif inspection.compact_refusals.is_empty():
		result["accepted"] = true
		result["destination"] = "compact"
		result["reason"] = "eligible_coherent_candidate"
	else:
		result["reason"] = "no_supported_candidate"
	return result


func observe(frontier: Dictionary) -> Dictionary:
	if not frontier.get("ok",false) or str(frontier.get("schema","")) != "cybersand.m5.compact-frontier.v1" or frontier.get("admission_granted",true):
		reset()
		return {"accepted":false,"reason":"completed_compact_frontier_required"}
	var tick: int = int(frontier.completed_tick)
	var world: String = str(frontier.world_identity)
	var incarnation: String = str(frontier.world_incarnation)
	var owner: String = str(frontier.owner_generation)
	if world != _world or incarnation != _incarnation or owner != _owner:
		reset()
		_world = world
		_incarnation = incarnation
		_owner = owner
	if tick < _last_tick:
		reset()
		return {"accepted":false,"reason":"completed_frontier_reversed"}
	var consecutive: bool = _last_tick >= 0 and tick == _last_tick + 1
	var repeated: bool = tick == _last_tick
	var live: Dictionary = {}
	for row: Dictionary in frontier.slots:
		var slot: int = int(row.slot)
		if not row.active:
			continue
		var observation: Dictionary = row.observation
		if int(row.completed_native_tick) != tick or int(observation.physics_step) != int(frontier.physics_step):
			reset()
			return {"accepted":false,"reason":"mixed_compact_frontier"}
		var generation: String = str(observation.destination_generation)
		var resource: String = str(observation.resource_id)
		var transaction: String = str(observation.transaction)
		var state: Dictionary = _slots.get(slot,{})
		if state.is_empty() or str(state.generation) != generation or str(state.resource) != resource or str(state.transaction) != transaction:
			state = {"generation":generation,"resource":resource,"transaction":transaction,"first_tick":tick,"rest_since":-1,"next_attempt":tick}
		var unchanged: bool = repeated and state.get("observation",{})==observation and bool(state.get("eligible_payload",false))==bool(row.eligible_payload)
		var pose: Array = observation.pose
		var resting: bool = bool(row.eligible_payload) and bool(observation.sleeping) and pose.size()==6
		for value: Variant in pose:
			resting = resting and is_finite(float(value))
		if pose.size()==6:
			resting = resting and float(pose[3])==0.0 and float(pose[4])==0.0 and float(pose[5])==0.0
		if not resting:
			state.rest_since = -1
		elif not unchanged and (not consecutive or int(state.rest_since)<0):
			state.rest_since = tick
		state["last_tick"] = tick
		state["sleeping"] = bool(observation.sleeping)
		state["eligible_payload"] = bool(row.eligible_payload)
		state["observation"] = observation.duplicate(true)
		live[slot] = state
	_slots = live
	_last_tick = tick
	var result: Dictionary = {"accepted":true,"candidate":{},"completed_tick":tick,"consecutive":consecutive,"admission_granted":false}
	# Exact paused readback neither ages nor erases established history. Changed
	# observations at that same tick reset rest above and never trigger an attempt.
	if repeated:
		return result
	if tick < _next_evaluation:
		return result
	_next_evaluation = tick + REEVALUATION_INTERVALS
	_evaluations += 1
	var ids: Array = _slots.keys()
	ids.sort()
	for slot: int in ids:
		var state: Dictionary = _slots[slot]
		if int(state.rest_since)<0 or tick-int(state.first_tick)<MIN_RESIDENCE_INTERVALS or tick-int(state.rest_since)<MIN_REST_INTERVALS or tick<int(state.next_attempt):
			continue
		result.candidate = {"slot":slot,"destination_generation":state.generation,"resource_id":state.resource,
			"world_identity":_world,"world_incarnation":_incarnation,"owner_generation":_owner,"completed_tick":tick,
			"transaction":state.transaction,
			"residence_intervals":tick-int(state.first_tick),"rest_intervals":tick-int(state.rest_since),
			"admission_granted":false,"reason":"observed_rest_candidate_requires_actual_native_prepare"}
		break
	return result


func record_attempt(candidate: Dictionary, receipt: Dictionary) -> void:
	var slot: int = int(candidate.get("slot",-1))
	if str(candidate.get("world_identity","")) != _world or str(candidate.get("world_incarnation","")) != _incarnation or str(candidate.get("owner_generation","")) != _owner or int(candidate.get("completed_tick",-1)) != _last_tick or not _slots.has(slot):
		return
	if str(_slots[slot].generation) != str(candidate.get("destination_generation","")) or str(_slots[slot].resource) != str(candidate.get("resource_id","")) or str(_slots[slot].transaction) != str(candidate.get("transaction","")):
		return
	_slots[slot].next_attempt = _last_tick + REFUSAL_COOLDOWN_INTERVALS
	_attempts += 1
	_last_decision = {"candidate":candidate.duplicate(true),"prepared":bool(receipt.get("accepted",false)),
		"reason":str(receipt.get("reason",receipt.get("outcome",""))),"completed_tick":_last_tick}


func status() -> Dictionary:
	return {"world_identity":_world,"world_incarnation":_incarnation,"owner_generation":_owner,"completed_tick":_last_tick,
		"slots":_slots.duplicate(true),"evaluations":_evaluations,"attempts":_attempts,
		"minimum_residence_intervals":MIN_RESIDENCE_INTERVALS,"minimum_rest_intervals":MIN_REST_INTERVALS,
		"reevaluation_intervals":REEVALUATION_INTERVALS,"refusal_cooldown_intervals":REFUSAL_COOLDOWN_INTERVALS,
		"last_decision":_last_decision.duplicate(true),"owns_material":false,"admission_granted":false}
