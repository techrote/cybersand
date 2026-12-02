extends RefCounted

# A passive, bounded observation window. It owns no World or worker and never
# dispatches input, changes pacing, pauses, restores, or acknowledges anything.
const CAPACITY: int = 8192
const MAX_MARKERS: int = 16
var active: bool = false
var _intervals := PackedFloat64Array()
var _count: int = 0
var _dropped: int = 0
var _started: int = 0
var _previous: int = 0
var _deadline: int = 0
var _identity: Dictionary = {}
var _before: Dictionary = {}
var _markers: Array[Dictionary] = []
var input_events: int = 0

func begin(now_usec: int, identity: Dictionary, counters: Dictionary, seconds: float = 10.0) -> bool:
	if active or now_usec < 0 or not is_finite(seconds) or seconds <= 0.0 or seconds > 30.0:
		return false
	if int(identity.get("world_generation", -1)) < 0:
		return false
	_intervals.resize(CAPACITY)
	_count = 0
	_dropped = 0
	input_events = 0
	_markers.clear()
	_started = now_usec
	_previous = -1
	_deadline = now_usec + int(seconds * 1000000.0)
	_identity = identity.duplicate(true)
	_before = counters.duplicate(true)
	active = true
	return true

func observe(now_usec: int) -> bool:
	if not active: return false
	# The click-to-first-callback fragment is not a complete frame interval.
	if _previous < 0:
		_previous = now_usec
		return now_usec >= _deadline
	if now_usec > _previous:
		if _count < CAPACITY:
			_intervals[_count] = float(now_usec - _previous) / 1000.0
			_count += 1
		else:
			_dropped += 1
		_previous = now_usec
	return now_usec >= _deadline

func identity_matches(identity: Dictionary) -> bool:
	return active and identity == _identity

func mark(now_usec: int, label: String) -> bool:
	if not active or _markers.size() >= MAX_MARKERS: return false
	_markers.append({"elapsed_ms":float(maxi(0, now_usec - _started)) / 1000.0,
		"label":label.substr(0, 80)})
	return true

static func distribution(samples: PackedFloat64Array) -> Dictionary:
	if samples.is_empty(): return {"count":0, "p50_ms":null, "p95_ms":null, "p99_ms":null, "max_ms":null}
	var ordered: PackedFloat64Array = samples.duplicate()
	ordered.sort()
	var result := {"count":ordered.size(), "max_ms":ordered[-1]}
	for percentile: int in [50, 95, 99]:
		var position: float = float(ordered.size() - 1) * float(percentile) / 100.0
		var low := int(floor(position))
		result["p%d_ms" % percentile] = lerpf(ordered[low], ordered[mini(low + 1, ordered.size() - 1)], position - float(low))
	return result

func finish(now_usec: int, identity: Dictionary, counters: Dictionary, reason: String = "completed") -> Dictionary:
	if not active: return {}
	active = false
	var elapsed: float = float(maxi(0, now_usec - _started)) / 1000000.0
	var status: String = reason
	if identity != _identity: status = "invalid_source_or_configuration_changed"
	elif _dropped > 0: status = "incomplete_capacity"
	elif status == "completed" and (now_usec < _deadline or _count < 2): status = "incomplete_window"
	var counts: Dictionary = {}
	var rates: Dictionary = {}
	for key: String in ["native_ticks", "rapier_steps", "render_uploaded_serial", "process_frames"]:
		var first: int = int(_before.get(key, -1))
		var last: int = int(counters.get(key, -1))
		counts[key] = last - first if first >= 0 and last >= first else null
		rates[key] = float(last - first) / elapsed if counts[key] != null and elapsed > 0.0 else null
		if first >= 0 and last < first and status == "completed": status = "invalid_counter_reset"
	var samples: PackedFloat64Array = _intervals.slice(0, _count)
	return {"schema":"wb-passive-observation-v1", "status":status,
		"scope":"Live current-World observation; no reset or injected input. Not a reproducible matched-start benchmark or physical display measurement.",
		"identity_before":_identity.duplicate(true), "identity_after":identity.duplicate(true),
		"started_usec":_started, "ended_usec":now_usec, "elapsed_seconds":elapsed,
		"before":_before.duplicate(true), "after":counters.duplicate(true),
		"counts":counts, "rates_per_second":rates, "frame_intervals_ms":samples,
		"frame_distribution":distribution(samples), "sample_capacity":CAPACITY,
		"dropped_intervals":_dropped, "input_events_observed":input_events,
		"no_input_observed":input_events == 0, "markers":_markers.duplicate(true)}

static func compare(first: Dictionary, second: Dictionary) -> Dictionary:
	if first.get("schema") != "wb-passive-observation-v1" or second.get("schema") != "wb-passive-observation-v1":
		return {"ok":false, "reason":"Select two passive observation reports."}
	if first.get("status") != "completed" or second.get("status") != "completed":
		return {"ok":false, "reason":"Incomplete, cancelled or invalid reports cannot be compared."}
	if first.get("identity_before") != second.get("identity_before"):
		return {"ok":false, "reason":"Source, World, renderer, viewport or configuration differs; use a matched external campaign."}
	return {"ok":true, "kind":"descriptive_live_windows", "causal_or_equivalence_claim":false,
		"scope":"Same configuration, different live starting state. Repeat from an identical saved start in fresh processes for causal comparisons.",
		"first":first.frame_distribution, "second":second.frame_distribution,
		"first_rates":first.rates_per_second, "second_rates":second.rates_per_second,
		"first_inputs":first.input_events_observed, "second_inputs":second.input_events_observed}
