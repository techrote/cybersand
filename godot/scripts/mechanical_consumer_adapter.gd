extends RefCounted

# Main-thread consumer binding. The application supplies its actual semantic
# capture and live World/roster identity providers. No caller-authored generation
# echo can replace the private binding or the independently repeated capture.
# A successful submit means the sole owner queued commands, not physical effect.
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")

var _authority: RefCounted
var _capture: Callable
var _identity: Callable
var _bound_generation: int = 0
var _bound_identity: Dictionary = {}
var _sampled: Dictionary = {}
var _planned: Dictionary = {}
var _ticket: int = 0
var _busy: bool = false
var _retired: bool = true
var _counts: Dictionary = {"samples": 0, "prepared": 0, "queued": 0,
	"empty": 0, "cancelled": 0, "refused": 0,
	"sample_usec": 0, "prepare_usec": 0, "submit_usec": 0, "deliver_usec": 0}


func _refuse(reason: String) -> Dictionary:
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		_counts.refused += 1
	return {"ok": false, "accepted": false, "reason": reason,
		"queued": false, "advanced": false}


func _available() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id() \
		and not _retired and is_instance_valid(_authority) \
		and _capture.is_valid() and _identity.is_valid()


func _status() -> Dictionary:
	var result: Dictionary = _authority.command_status().duplicate(true)
	var interval: Dictionary = {}
	if _authority.has_method("consumer_command_boundary"):
		interval = _authority.consumer_command_boundary()
	elif _authority.has_method("interval_status"):
		interval = _authority.interval_status().duplicate(true)
		var delta: float = _authority.fixed_delta()
		if interval.get("phase") == "prepared":
			var count: int = int(interval.get("segment_count", 0))
			var completed: int = int(interval.get("completed_segments", -1))
			if count > 0 and completed >= 0 and completed < count:
				delta = float(interval.interval_delta) - float(interval.consumed_delta) if completed + 1 == count \
					else float(interval.interval_delta) / count
			else:
				delta = 0.0
		interval["command_delta"] = delta
	if not interval.is_empty():
		var boundary: Dictionary = {}
		for key: String in ["generation", "roster_revision", "interval_id", "phase", "interval_delta",
			"segment_count", "completed_segments", "native_completed_segments", "consumed_delta",
			"native_consumed_delta", "native_lease", "native_instance_id", "native_generation", "command_delta"]:
			boundary[key] = interval.get(key)
		result["command_boundary"] = boundary
	return result


func _read() -> Dictionary:
	if not _available():
		return Commands.fail("binding")
	var before: Dictionary = _status()
	var identity: Variant = _identity.call()
	if not identity is Dictionary or not Commands.keys(identity, ["world_generation", "roster_revision"]):
		return Commands.fail("host_identity_schema")
	for key: String in ["world_generation", "roster_revision"]:
		if typeof(identity[key]) != TYPE_INT or identity[key] <= 0 or identity[key] > Owner.MAX_ID:
			return Commands.fail("host_identity")
	identity = identity.duplicate(true)
	var captured: Variant = _capture.call()
	if not captured is Dictionary or not captured.get("ok", false) \
		or not captured.get("state") is Dictionary:
		return Commands.fail("capture_refused")
	captured = captured.duplicate(true)
	if not captured.get("consumer_frontier", {}) is Dictionary:
		return Commands.fail("consumer_frontier_schema")
	if not _available():
		return Commands.fail("binding_changed")
	var snapshot: Dictionary = _authority.observe()
	var after: Dictionary = _status()
	var current_identity: Variant = _identity.call()
	if before != after or current_identity != identity:
		return Commands.fail("changed_during_capture")
	var checked: Dictionary = Commands.frame(snapshot, after, captured.state)
	if not checked.ok:
		return checked
	if _bound_generation != 0 and (checked.generation != _bound_generation \
		or identity != _bound_identity):
		return Commands.fail("binding_generation_changed")
	return {"ok": true, "reason": "", "snapshot": snapshot.duplicate(true),
		"status": after.duplicate(true), "configuration": captured.state.duplicate(true),
		"identity": identity.duplicate(true), "bodies": checked.bodies,
		"consumer_frontier": captured.get("consumer_frontier", {}).duplicate(true),
		"segment_delta": checked.segment_delta, "observation_delta": checked.observation_delta}


func bind(authority: RefCounted, capture_provider: Callable,
		identity_provider: Callable) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _busy or not _retired:
		return _refuse("lifecycle")
	if not is_instance_valid(authority) or not capture_provider.is_valid() or not identity_provider.is_valid():
		return _refuse("provider")
	for method: String in ["observe", "command_status", "submit_commands"]:
		if not authority.has_method(method):
			return _refuse("authority_interface")
	_authority = authority
	_capture = capture_provider
	_identity = identity_provider
	_bound_generation = 0
	_bound_identity.clear()
	_retired = false
	_busy = true
	var current: Dictionary = _read()
	_busy = false
	if not current.ok:
		retire()
		return _refuse(current.reason)
	_bound_generation = int(current.snapshot.generation)
	_bound_identity = current.identity.duplicate(true)
	return {"ok": true, "reason": "bound", "generation": _bound_generation,
		"identity": _bound_identity.duplicate(true), "advanced": false}


func sample() -> Dictionary:
	if not _available() or _busy or _ticket == Owner.MAX_ID:
		return _refuse("lifecycle")
	var started: int = Time.get_ticks_usec()
	_busy = true
	var current: Dictionary = _read()
	_busy = false
	_counts.sample_usec = Time.get_ticks_usec() - started
	if not current.ok:
		return _refuse(current.reason)
	_ticket += 1
	_sampled = current
	_planned.clear()
	_counts.samples += 1
	# Deep detachment also covers packed arrays, not only ordinary Arrays.
	var detached: Dictionary = current.duplicate(true)
	detached.ticket = _ticket
	return detached


func _same_frontier(current: Dictionary) -> bool:
	return current.ok and current.snapshot == _sampled.snapshot \
		and current.status == _sampled.status \
		and current.configuration == _sampled.configuration \
		and current.consumer_frontier == _sampled.consumer_frontier \
		and current.identity == _sampled.identity


func prepare(ticket: int, intents: Array) -> Dictionary:
	if not _available() or _busy or _sampled.is_empty() or ticket != _ticket:
		return _refuse("sample_ticket")
	var started: int = Time.get_ticks_usec()
	_busy = true
	var current: Dictionary = _read()
	_busy = false
	if not current.ok or not _same_frontier(current):
		return _refuse(current.get("reason", "") if not current.ok else "stale_sample")
	var result: Dictionary = Commands.build(_sampled.snapshot, _sampled.status,
		_sampled.configuration, intents)
	_counts.prepare_usec = Time.get_ticks_usec() - started
	if not result.ok:
		return _refuse(result.reason)
	_planned = result.duplicate(true)
	_counts.prepared += 1
	# The owner envelope is retained privately; editing the returned plan cannot
	# change a subsequently queued force or redirect it to another body.
	result.erase("envelope")
	result.ticket = ticket
	result.generation = _bound_generation
	result.target_step = int(_sampled.snapshot.step) + 1
	return result


func submit(ticket: int) -> Dictionary:
	if not _available() or _busy or _planned.is_empty() or ticket != _ticket:
		return _refuse("plan_ticket")
	var started: int = Time.get_ticks_usec()
	_busy = true
	var current: Dictionary = _read()
	if not current.ok or not _same_frontier(current):
		_busy = false
		return _refuse(current.get("reason", "") if not current.ok else "stale_sample")
	var result: Dictionary = _queue_planned(ticket)
	_busy = false
	_counts.submit_usec = Time.get_ticks_usec() - started
	return result


func deliver(ticket: int, intents: Array) -> Dictionary:
	# Synchronous prepare-and-submit keeps one live validation boundary. There is
	# no externally observable plan gap, provider call or await between building
	# the private envelope and its owner queue. Deferred plans keep prepare/submit.
	if not _available() or _busy or _sampled.is_empty() or ticket != _ticket:
		return _refuse("sample_ticket")
	var started: int = Time.get_ticks_usec()
	_busy = true
	var current: Dictionary = _read()
	if not current.ok or not _same_frontier(current):
		_busy = false
		return _refuse(current.get("reason", "") if not current.ok else "stale_sample")
	var prepared: Dictionary = Commands.build(_sampled.snapshot, _sampled.status,
		_sampled.configuration, intents)
	if not prepared.ok:
		_busy = false
		return _refuse(prepared.reason)
	_planned = prepared
	_counts.prepared += 1
	var result: Dictionary = _queue_planned(ticket)
	_busy = false
	_counts.deliver_usec = Time.get_ticks_usec() - started
	return result


func _queue_planned(ticket: int) -> Dictionary:
	var result: Dictionary
	if _planned.dispatch_required:
		result = _authority.submit_commands(_planned.envelope.duplicate(true))
		result["ok"] = bool(result.get("accepted", false))
		result["queued"] = result.ok
		if result.ok:
			_counts.queued += 1
	else:
		result = {"ok": true, "accepted": true, "queued": false, "reason": "empty_effect"}
		_counts.empty += 1
	result["advanced"] = false
	result["ticket"] = ticket
	result["identity"] = _bound_identity.duplicate(true)
	_sampled.clear()
	_planned.clear()
	return result


func cancel(ticket: int) -> Dictionary:
	if not _available() or _busy or _sampled.is_empty() or ticket != _ticket:
		return _refuse("sample_ticket")
	_sampled.clear()
	_planned.clear()
	_counts.cancelled += 1
	return {"ok": true, "reason": "unsubmitted_work_cancelled", "ticket": ticket,
		"queued": false, "advanced": false}


func retire() -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _busy:
		return _refuse("lifecycle")
	_sampled.clear()
	_planned.clear()
	_authority = null
	_capture = Callable()
	_identity = Callable()
	_bound_generation = 0
	_bound_identity.clear()
	_retired = true
	return {"ok": true, "reason": "consumer_retired", "advanced": false,
		"scope": "consumer values only; mechanical and native ownership remain with the host"}


func statistics() -> Dictionary:
	return _counts.duplicate(true) if OS.get_thread_caller_id() == OS.get_main_thread_id() else {}
