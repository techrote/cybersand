extends RefCounted
## Presentation-only, bounded observations. Nothing in this model can query or
## alter a World, acknowledge a publication, or grant a native edit lease.

const CAPACITY: int = 96
const REFRESH_USEC: int = 200000
const RATE_WINDOW_USEC: int = 1000000
const STALE_USEC: int = 2000000

var _times := PackedInt64Array()
var _ticks := PackedInt64Array()
var _publications := PackedInt64Array()
var _frame_peaks := PackedFloat64Array()
var _frame_means := PackedFloat64Array()
var _native_rates := PackedFloat64Array()
var _publication_rates := PackedFloat64Array()
var _next: int = 0
var _count: int = 0
var _world: int = -1
var _previous_tick: int = -1
var _previous_publication: int = -1
var _last_frame_usec: int = -1
var _last_refresh_usec: int = -1
var _bucket_frames: int = 0
var _bucket_frame_usec: int = 0
var _bucket_peak_usec: int = 0
var frame_observations: int = 0
var sample_count: int = 0
var latest: Dictionary = {}


func _init() -> void:
	# Packed arrays use value semantics; allocate each owned ring explicitly.
	_times.resize(CAPACITY)
	_ticks.resize(CAPACITY)
	_publications.resize(CAPACITY)
	_frame_peaks.resize(CAPACITY)
	_frame_means.resize(CAPACITY)
	_native_rates.resize(CAPACITY)
	_publication_rates.resize(CAPACITY)
	reset()


func reset(now_usec: int = -1) -> void:
	_clear_history()
	_world = -1
	_previous_tick = -1
	_previous_publication = -1
	_last_frame_usec = now_usec
	_last_refresh_usec = now_usec
	_bucket_frames = 0
	_bucket_frame_usec = 0
	_bucket_peak_usec = 0
	frame_observations = 0
	sample_count = 0
	latest = {}


func _clear_history() -> void:
	_next = 0
	_count = 0
	_times.fill(-1)
	_ticks.fill(-1)
	_publications.fill(-1)
	_frame_peaks.fill(-1.0)
	_frame_means.fill(-1.0)
	_native_rates.fill(-1.0)
	_publication_rates.fill(-1.0)


func observe_frame(now_usec: int) -> bool:
	# Real callback-to-callback wall time, not Godot's capped/scaled delta and
	# never a claim about scanout, displayed frames, or GPU completion.
	if _last_frame_usec >= 0 and now_usec > _last_frame_usec:
		var elapsed: int = now_usec - _last_frame_usec
		_bucket_frames += 1
		_bucket_frame_usec += elapsed
		_bucket_peak_usec = maxi(_bucket_peak_usec, elapsed)
		frame_observations += 1
	elif _last_frame_usec > now_usec:
		reset(now_usec)
	_last_frame_usec = now_usec
	return _last_refresh_usec < 0 or now_usec - _last_refresh_usec >= REFRESH_USEC


static func _nonnegative_number(value: Variant) -> float:
	if not value is int and not value is float:
		return -1.0
	var number := float(value)
	return number if is_finite(number) and number >= 0.0 else -1.0


static func _counter(value: Variant) -> int:
	return int(value) if value is int and int(value) >= 0 else -1


static func _age_ms(now_usec: int, timestamp: Variant) -> float:
	var stamp: int = _counter(timestamp)
	return float(now_usec - stamp) / 1000.0 if stamp > 0 and stamp <= now_usec else -1.0


func sample(now_usec: int, observation: Dictionary) -> Dictionary:
	var generation: int = _counter(observation.get("world_generation", -1))
	var native_available: bool = bool(observation.get("native_available", false)) and generation >= 0
	var tick: int = _counter(observation.get("tick_index", -1)) if native_available else -1
	var publication: int = _counter(observation.get("material_serial", -1)) if generation >= 0 else -1
	if generation != _world or (tick >= 0 and _previous_tick > tick) \
			or (publication >= 0 and _previous_publication > publication) \
			or (_last_refresh_usec >= 0 and now_usec < _last_refresh_usec):
		# No rates, stale timings or graph joins across source replacement or
		# counter rollback. The normal first sample is deliberately unknown.
		_clear_history()
		_world = generation
		_previous_tick = -1
		_previous_publication = -1
	if tick >= 0:
		_previous_tick = tick
	if publication >= 0:
		_previous_publication = publication
	var slot: int = _next
	_times[slot] = now_usec
	_ticks[slot] = tick
	_publications[slot] = publication
	_frame_means[slot] = float(_bucket_frame_usec) / float(_bucket_frames) / 1000.0 if _bucket_frames > 0 else -1.0
	_frame_peaks[slot] = float(_bucket_peak_usec) / 1000.0 if _bucket_frames > 0 else -1.0
	_next = (_next + 1) % CAPACITY
	_count = mini(_count + 1, CAPACITY)
	var first: int = slot
	for offset: int in range(1, _count):
		var previous: int = posmod(slot - offset, CAPACITY)
		if now_usec - _times[previous] > RATE_WINDOW_USEC:
			break
		first = previous
	var span: int = now_usec - _times[first]
	var native_rate: float = -1.0
	var publication_rate: float = -1.0
	if span > 0 and tick >= 0 and _ticks[first] >= 0 and tick >= _ticks[first]:
		native_rate = float(tick - _ticks[first]) * 1000000.0 / float(span)
	if span > 0 and publication >= 0 and _publications[first] >= 0 and publication >= _publications[first]:
		publication_rate = float(publication - _publications[first]) * 1000000.0 / float(span)
	var recent_peak: float = _frame_peaks[slot]
	for offset: int in range(_count):
		var previous: int = posmod(slot - offset, CAPACITY)
		if now_usec - _times[previous] > RATE_WINDOW_USEC:
			break
		recent_peak = maxf(recent_peak, _frame_peaks[previous])
	var native_age: float = _age_ms(now_usec, observation.get("native_completed_usec", -1))
	var snapshot_age: float = _age_ms(now_usec, observation.get("snapshot_published_usec", -1))
	var tick_ms: float = _nonnegative_number(observation.get("native_tick_ms", -1)) if native_age >= 0.0 and native_available else -1.0
	var state: String = "RUN"
	if not bool(observation.get("ready", false)):
		state = "PREP"
	elif bool(observation.get("blocked", false)):
		state = "BLOCK"
	elif bool(observation.get("step_pending", false)):
		state = "STEP"
	elif bool(observation.get("paused", false)):
		state = "PAUSE"
	elif snapshot_age < 0.0 or snapshot_age > float(STALE_USEC) / 1000.0:
		state = "STALE"
	elif native_available and (native_age < 0.0 or native_age > maxf(float(STALE_USEC) / 1000.0, tick_ms * 4.0)):
		# Absence of a recent completion does not prove a native lock/deadlock.
		state = "WAIT"
	if state in ["STALE", "PREP"]:
		# An old mailbox does not prove the underlying simulation has stopped.
		# Retire the observation interval rather than calling stale data zero.
		native_rate = -1.0
		publication_rate = -1.0
		_ticks[slot] = -1
		_publications[slot] = -1
	_native_rates[slot] = native_rate
	_publication_rates[slot] = publication_rate
	latest = {
		"world_generation":generation, "sample_usec":now_usec,
		"state":state, "reason":str(observation.get("reason", "")),
		"engine_fps":_nonnegative_number(observation.get("engine_fps", -1)),
		"frame_mean_ms":_frame_means[slot], "frame_peak_ms":recent_peak,
		"native_steps_per_second":native_rate, "native_tick_ms":tick_ms,
		"native_tick_age_ms":native_age, "snapshot_age_ms":snapshot_age,
		"material_publications_per_second":publication_rate,
		"material_age_ms":_age_ms(now_usec, observation.get("material_generated_usec", -1)),
		"upload_age_ms":_age_ms(now_usec, observation.get("upload_completed_usec", -1)),
		"exchange_ms":_nonnegative_number(observation.get("exchange_ms", -1)),
		"copy_ms":_nonnegative_number(observation.get("copy_ms", -1)),
		"upload_cpu_ms":_nonnegative_number(observation.get("upload_cpu_ms", -1)),
		"pending_patches":_counter(observation.get("pending_patches", -1)),
		"pending_patch_bytes":_counter(observation.get("pending_patch_bytes", -1)),
		"gate_holds":_counter(observation.get("gate_holds", -1)),
		"coalesced_snapshots":_counter(observation.get("coalesced_snapshots", -1)),
		"rejected_materials":_counter(observation.get("rejected_materials", -1)),
		"actors":_counter(observation.get("actors", -1)), "bodies":_counter(observation.get("bodies", -1)),
		"godot_static_bytes":_counter(observation.get("godot_static_bytes", -1)),
		"process_rss_bytes":-1, "native_heap_bytes":-1, "gpu_ms":-1,
		"rate_window_ms":float(span) / 1000.0, "history_size":_count,
		"backend":str(observation.get("backend", "unknown")),
		"blocked_is_explicit":bool(observation.get("blocked", false)),
		"frame_scope":"main_process_callback_wall_intervals_not_display_cadence",
		"publication_scope":"native_material_sequence_advances_not_gpu_or_display_completions"
	}
	_bucket_frames = 0
	_bucket_frame_usec = 0
	_bucket_peak_usec = 0
	_last_refresh_usec = now_usec
	sample_count += 1
	return latest


func history() -> Dictionary:
	# Only the modest UI refresh calls this. Never retain a growing Array of
	# snapshot objects or native/material payloads.
	var result := {"times_usec":PackedInt64Array(), "frame_peak_ms":PackedFloat64Array(),
		"native_steps_per_second":PackedFloat64Array(), "material_publications_per_second":PackedFloat64Array()}
	for offset: int in range(_count):
		var index: int = posmod(_next - _count + offset, CAPACITY)
		result.times_usec.append(_times[index])
		result.frame_peak_ms.append(_frame_peaks[index])
		result.native_steps_per_second.append(_native_rates[index])
		result.material_publications_per_second.append(_publication_rates[index])
	return result


func diagnostics() -> Dictionary:
	return {"latest":latest.duplicate(), "history_size":_count, "history_capacity":CAPACITY,
		"frame_observations":frame_observations, "sample_count":sample_count,
		"refresh_usec":REFRESH_USEC, "rate_window_usec":RATE_WINDOW_USEC,
		"history_payload_bytes":CAPACITY * 8 * 7}
