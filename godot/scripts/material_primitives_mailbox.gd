extends RefCounted

# Every field belongs to one CyberSimulationWorker and is accessed under that
# worker's mutex. This mailbox carries values, never a World or scene object.
var pending: Dictionary = {}
var configuration: Dictionary = {"ok":false}
var receipt: Dictionary = {}
const RECEIPT_CAPACITY: int = 16
var receipts: Dictionary = {}
var observed_generation: int = -1
var observed_failed: bool = false
var startup_refusal: String = ""
var sequence: int = 0

func observe(value: Dictionary, generation: int, failed: bool = false) -> void:
	configuration = value.duplicate(true)
	observed_generation = generation
	observed_failed = failed
	if failed: configuration["ok"] = false

func acknowledge(request_sequence: int) -> bool:
	return receipts.erase(request_sequence)

func refuse(reason: String) -> void:
	_complete("refused",observed_generation,reason)

func submit(kind: String, value: Variant, generation: int, current_generation: int,
		owner_refusal: String) -> Dictionary:
	var reason := owner_refusal
	if reason.is_empty() and generation != current_generation:
		reason = "The native World changed; retry against its current generation."
	if reason.is_empty() and not pending.is_empty():
		reason = "Wait for the pending native material option."
	if reason.is_empty() and receipts.size() >= RECEIPT_CAPACITY:
		reason = "Acknowledge completed material-option receipts before submitting another."
	if reason.is_empty():
		if kind in ["wetting","profiles"]:
			if typeof(value) != TYPE_BOOL: reason = "This material option requires a boolean."
		elif kind == "mechanisms":
			if typeof(value) != TYPE_INT or int(value) < 0 or int(value) > 15:
				reason = "Absorption mechanisms must be an integer bit mask from 0 to 15."
		else:
			reason = "Unknown native material option."
	if not reason.is_empty():
		return {"accepted":false,"status":"refused","reason":reason,"generation":generation}
	sequence += 1
	pending = {"sequence":sequence,"generation":generation,"kind":kind,"value":value}
	return {"accepted":true,"status":"queued","sequence":sequence,"generation":generation}

func finish(status: String, observed: Dictionary, generation: int, reason: String = "") -> void:
	observe(observed,generation,observed_failed)
	_complete(status,generation,reason)

func _complete(status: String, generation: int, reason: String) -> void:
	if pending.is_empty(): return
	receipt = pending.duplicate(true)
	receipt.merge({"status":status,"accepted":status == "applied",
		"observed_generation":generation,"reason":reason},true)
	receipts[int(receipt.sequence)] = receipt.duplicate(true)
	pending.clear()

func stop(generation: int) -> void:
	# A completed applied receipt remains applied. Stopping after commit is not
	# rollback; only a still-pending request receives a stopped disposition.
	_complete("stopped",observed_generation,"The native owner stopped at generation %d before applying this option." % generation)

func snapshot(generation: int) -> Dictionary:
	var answer := configuration.duplicate(true)
	answer["world_generation"] = generation
	answer["observed_generation"] = observed_generation
	answer["ok"] = bool(configuration.get("ok",false)) and observed_generation == generation
	answer["request_pending"] = not pending.is_empty()
	answer["last_request"] = receipt.duplicate(true)
	answer["requests"] = receipts.duplicate(true)
	answer["startup_refusal"] = startup_refusal
	return answer
