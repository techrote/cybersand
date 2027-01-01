extends RefCounted
## A bounded read-only observer clock. Diagnostic polling follows monotonic wall
## time; capped engine delta remains a separate measurement, never a deadline.

const SAMPLE_INTERVAL_USEC := 500000
const HISTORY_CAPACITY := 600

var _started_usec := 0
var _next_sample_usec := 0
var _last_callback_usec := -1
var _last_sample_started_usec := -1
var _sample_started_usec := -1
var _callback_count := 0
var _sample_count := 0
var _process_delta_ms_total := 0.0
var _wall_history := PackedFloat64Array()
var _delta_history := PackedFloat64Array()
var _wall_cursor := 0
var _delta_cursor := 0
var _wall_count := 0
var _delta_count := 0
var _last_sample_interval_ms := 0.0
var _last_sample_lateness_ms := 0.0
var _last_sample_cost_ms := 0.0
var _maximum_sample_cost_ms := 0.0
var _total_sample_cost_ms := 0.0


func start(now_usec: int) -> void:
	_started_usec = now_usec
	_next_sample_usec = now_usec + SAMPLE_INTERVAL_USEC
	_last_callback_usec = -1
	_last_sample_started_usec = -1
	_sample_started_usec = -1
	_callback_count = 0
	_sample_count = 0
	_process_delta_ms_total = 0.0
	_wall_history.resize(HISTORY_CAPACITY)
	_delta_history.resize(HISTORY_CAPACITY)
	_wall_cursor = 0
	_delta_cursor = 0
	_wall_count = 0
	_delta_count = 0
	_last_sample_interval_ms = 0.0
	_last_sample_lateness_ms = 0.0
	_last_sample_cost_ms = 0.0
	_maximum_sample_cost_ms = 0.0
	_total_sample_cost_ms = 0.0


func observe_callback(delta: float, now_usec: int) -> bool:
	# The engine supplies finite nonnegative process deltas. Rejecting an invalid
	# diagnostic sample here cannot advance or mutate any simulation state.
	if not is_finite(delta) or delta < 0.0 or now_usec < _started_usec:
		return false
	_callback_count += 1
	_process_delta_ms_total += delta * 1000.0
	_delta_history[_delta_cursor] = delta * 1000.0
	_delta_cursor = (_delta_cursor + 1) % HISTORY_CAPACITY
	_delta_count = mini(HISTORY_CAPACITY, _delta_count + 1)
	if _last_callback_usec >= 0:
		_wall_history[_wall_cursor] = maxf(0.0, (now_usec - _last_callback_usec) / 1000.0)
		_wall_cursor = (_wall_cursor + 1) % HISTORY_CAPACITY
		_wall_count = mini(HISTORY_CAPACITY, _wall_count + 1)
	_last_callback_usec = now_usec
	if now_usec < _next_sample_usec:
		return false
	_last_sample_lateness_ms = (now_usec - _next_sample_usec) / 1000.0
	# One observation on the first available callback. A background-tab gap must
	# not enqueue a burst of stale observations when the tab becomes runnable.
	_next_sample_usec = now_usec + SAMPLE_INTERVAL_USEC
	return true


func begin_sample(now_usec: int) -> void:
	_sample_count += 1
	_sample_started_usec = now_usec
	if _last_sample_started_usec >= 0:
		_last_sample_interval_ms = (now_usec - _last_sample_started_usec) / 1000.0
	_last_sample_started_usec = now_usec


func finish_sample(now_usec: int) -> void:
	if _sample_started_usec < 0:
		return
	_last_sample_cost_ms = maxf(0.0, (now_usec - _sample_started_usec) / 1000.0)
	_maximum_sample_cost_ms = maxf(_maximum_sample_cost_ms, _last_sample_cost_ms)
	_total_sample_cost_ms += _last_sample_cost_ms
	_sample_started_usec = -1


static func _ordered(values: PackedFloat64Array, count: int, cursor: int) -> PackedFloat64Array:
	if count < HISTORY_CAPACITY:
		return values.slice(0, count)
	var result := values.slice(cursor)
	result.append_array(values.slice(0, cursor))
	return result


func observation(now_usec: int) -> Dictionary:
	return {"schema":"cybersand-web-observation-clock-v1", "sequence":_sample_count,
		"callback_count":_callback_count, "wall_elapsed_ms":maxf(0.0,(now_usec-_started_usec)/1000.0),
		"process_delta_ms_total":_process_delta_ms_total,
		"nominal_sample_interval_ms":SAMPLE_INTERVAL_USEC/1000.0,
		"sample_interval_ms":_last_sample_interval_ms, "sample_lateness_ms":_last_sample_lateness_ms,
		"previous_sample_cost_ms":_last_sample_cost_ms,
		"maximum_completed_sample_cost_ms":_maximum_sample_cost_ms,
		"total_completed_sample_cost_ms":_total_sample_cost_ms,
		"history_capacity":HISTORY_CAPACITY,
		"wall_frame_intervals_ms":_ordered(_wall_history,_wall_count,_wall_cursor),
		"process_delta_ms":_ordered(_delta_history,_delta_count,_delta_cursor),
		"scope":"Monotonic intervals between observer process callbacks, distinct from capped engine delta; neither is GPU completion. Sample costs cover the previous completed observation including serialization and JS publication."}
