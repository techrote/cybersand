extends RefCounted

## A bounded value queue over the existing material owner. It owns no matter,
## physics resources, solver clock or additional committed holder.
const MAX_REQUESTS: int = 4
const MAIN_BUDGET_USEC: int = 8000
var _owner: RefCounted
var _requests: Array[Dictionary] = []
var _current: Dictionary = {}
var _results: Array[Dictionary] = []
var _stalled: bool = false
var _serial: int = 0
var _worst_stage_usec: int = 0
var _budget_overruns: int = 0


func initialize(owner: RefCounted) -> bool:
	if _owner != null or owner == null:
		return false
	_owner = owner
	return true


func has_work() -> bool:
	return not _requests.is_empty() or not _current.is_empty()


func enqueue(requests: Array) -> Dictionary:
	if _owner == null or has_work() or _owner._m5_pending:
		return {"accepted":false,"reason":"batch_owner_busy"}
	if requests.is_empty() or requests.size() > MAX_REQUESTS:
		return {"accepted":false,"reason":"batch_capacity","capacity":MAX_REQUESTS}
	var staged: Array[Dictionary] = []
	var ids: Dictionary = {}
	for value: Variant in requests:
		if not value is Dictionary or not value.get("id",null) is int:
			return {"accepted":false,"reason":"batch_request_schema"}
		var id: int = int(value.id)
		var destination: String = str(value.get("destination",""))
		if id <= 0 or ids.has(id) or destination not in ["native","compact"]:
			return {"accepted":false,"reason":"batch_distinct_parent_and_explicit_destination_required"}
		if not _owner._material_bodies.has(id):
			return {"accepted":false,"reason":"batch_source_missing","id":id}
		var shard: Dictionary = _owner._find_material(id)
		var inspected: Dictionary = _owner._m5_operation("inspect",_owner._material_bodies[id].node,
			{"id":id,"generation":int(shard.generation)})
		if not inspected.get("ok",false):
			return {"accepted":false,"reason":"batch_capture_refused","id":id,"receipt":inspected}
		ids[id] = true
		staged.append({"id":id,"destination":destination,"generation":int(shard.generation),
			"component_digest":str(inspected.capture.component_digest),
			"material_revision":str(inspected.capture.material_revision)})
	staged.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.id) < int(b.id))
	_requests = staged
	_results.clear()
	_current.clear()
	_stalled = false
	_serial += 1
	_worst_stage_usec = 0
	_budget_overruns = 0
	return {"accepted":true,"batch":_serial,"requests":staged.duplicate(true),"owns_material":false}


func resume_known_pending() -> void:
	# Explicit UI action; the native owner still validates every phase and receipt.
	_stalled = false


func status() -> Dictionary:
	return {"batch":_serial,"active":has_work(),"stalled":_stalled,"queued":_requests.size(),
		"current":_current.duplicate(true),"completed_count":_results.size(),
		"worst_indivisible_stage_usec":_worst_stage_usec,"indivisible_budget_overruns":_budget_overruns,
		"main_budget_usec":MAIN_BUDGET_USEC,"individual_stage_budget_guaranteed":false,"atomic":false}


func results() -> Array[Dictionary]:
	return _results.duplicate(true)


func _start_current() -> Dictionary:
	_current = _requests.pop_front()
	var id: int = int(_current.id)
	var shard: Dictionary = _owner._find_material(id)
	if shard.is_empty() or int(shard.generation) != int(_current.generation):
		return {"accepted":false,"reason":"batch_stale_source"}
	var observed: Dictionary = _owner._m5_operation("inspect",_owner._material_bodies[id].node,
		{"id":id,"generation":int(shard.generation)})
	if not observed.get("ok",false):
		return {"accepted":false,"reason":"batch_capture_changed","observation":observed}
	if str(observed.capture.get("component_digest","")) != str(_current.component_digest) or str(observed.capture.get("material_revision","")) != str(_current.material_revision):
		return {"accepted":false,"reason":"batch_capture_changed","observation":observed}
	return _owner.request_m5_transfer(id,str(_current.destination) == "native","Prepared",str(_current.destination) == "compact")


func pump(budget_usec: int = MAIN_BUDGET_USEC) -> Dictionary:
	if _owner == null or _stalled or not has_work():
		return status()
	var started: int = Time.get_ticks_usec()
	var budget: int = clampi(budget_usec,1,MAIN_BUDGET_USEC)
	var operations: int = 0
	while has_work() and not _stalled and operations < 8:
		if operations > 0 and Time.get_ticks_usec() - started >= budget:
			break
		var stage_started: int = Time.get_ticks_usec()
		var receipt: Dictionary = _start_current() if _current.is_empty() else _owner.continue_m5_transfer("",1)
		var elapsed: int = Time.get_ticks_usec() - stage_started
		_worst_stage_usec = maxi(_worst_stage_usec,elapsed)
		if elapsed > MAIN_BUDGET_USEC:
			_budget_overruns += 1
		operations += 1
		if not _owner._m5_pending:
			_results.append({"id":_current.id,"destination":_current.destination,
				"accepted":bool(receipt.get("accepted",false)),"receipt":receipt.duplicate(true)})
			_current.clear()
		elif not receipt.get("ok",false) and str(receipt.get("reason","")) != "m5_forward_completion_deferred":
			_stalled = true
			_current["held_receipt"] = receipt.duplicate(true)
	var result: Dictionary = status()
	result["pump_usec"] = Time.get_ticks_usec() - started
	result["operations"] = operations
	return result
