extends RefCounted
## Presentation-only, bounded observations. Nothing in this model can query or
## alter a World, acknowledge a publication, or grant a native edit lease.

const CAPACITY: int = 96
const REFRESH_USEC: int = 200000
const RATE_WINDOW_USEC: int = 1000000
const STALE_USEC: int = 2000000
const FRAME_CAPACITY: int = 512
const FRAME_WINDOW_USEC: int = 10000000
const STATISTICS_USEC: int = 1000000
const UNAVAILABLE_DETAILS := {
	"world_width":-1, "world_height":-1, "active_blocks":-1, "eligible_blocks":-1, "deferred_blocks":-1,
	"moved_cells":-1, "native_jobs":-1, "worker_capacity":-1, "worker_overruns":-1,
	"publication_cpu_ms":-1.0, "terrain_cpu_ms":-1.0, "ack_age_ms":-1.0,
	"upload_age_ms":-1.0, "exchange_ms":-1.0, "copy_ms":-1.0, "upload_cpu_ms":-1.0,
	"pending_patches":-1, "pending_patch_bytes":-1, "gate_holds":-1, "coalesced_snapshots":-1,
	"rejected_materials":-1, "godot_static_bytes":-1, "process_rss_bytes":-1, "native_heap_bytes":-1, "gpu_ms":-1.0}
const UNAVAILABLE_STATISTICS := {"available":false, "reason":"not_computed_in_micro; actual callback intervals remain buffered",
	"count":0, "p50_ms":-1.0, "p95_ms":-1.0, "p99_ms":-1.0, "max_ms":-1.0,
	"stalls_over_50ms":-1, "window_seconds":0.0, "sample_usec":-1}

var _times := PackedInt64Array()
var _ticks := PackedInt64Array()
var _publications := PackedInt64Array()
var _physics_steps := PackedInt64Array()
var _drawn_frames := PackedInt64Array()
var _frame_times := PackedInt64Array()
var _frame_intervals := PackedFloat64Array()
var _frame_next: int = 0
var _frame_count: int = 0
var _last_statistics_usec: int = -1
var frame_statistics: Dictionary = {}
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
	_physics_steps.resize(CAPACITY)
	_drawn_frames.resize(CAPACITY)
	_frame_times.resize(FRAME_CAPACITY)
	_frame_intervals.resize(FRAME_CAPACITY)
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
	# Reset discards the old callback population. Do not sort an obsolete
	# population only to immediately replace its statistics.
	latest = {}
	_reset_frame_statistics()


func _clear_history() -> void:
	_next = 0
	_count = 0
	_times.fill(-1)
	_ticks.fill(-1)
	_publications.fill(-1)
	_physics_steps.fill(-1)
	_drawn_frames.fill(-1)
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
		_frame_times[_frame_next] = now_usec
		_frame_intervals[_frame_next] = float(elapsed) / 1000.0
		_frame_next = (_frame_next + 1) % FRAME_CAPACITY
		_frame_count = mini(_frame_count + 1, FRAME_CAPACITY)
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
	var profile: String = str(observation.get("observation_profile", "full"))
	if profile not in ["micro", "core", "full"]:
		profile = "full"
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
		_reset_frame_statistics()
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
	_physics_steps[slot] = _counter(observation.get("physical_step_count", -1))
	_drawn_frames[slot] = _counter(observation.get("engine_drawn_frames", -1))
	_frame_means[slot] = float(_bucket_frame_usec) / float(_bucket_frames) / 1000.0 if _bucket_frames > 0 else -1.0
	_frame_peaks[slot] = float(_bucket_peak_usec) / 1000.0 if _bucket_frames > 0 else -1.0
	_next = (_next + 1) % CAPACITY
	_count = mini(_count + 1, CAPACITY)
	var first: int = slot
	var recent_peak: float = _frame_peaks[slot]
	# Rate endpoints and bucket peak use precisely the same time window.
	for offset: int in range(1, _count):
		var previous: int = posmod(slot - offset, CAPACITY)
		if now_usec - _times[previous] > RATE_WINDOW_USEC:
			break
		first = previous
		recent_peak = maxf(recent_peak, _frame_peaks[previous])
	var span: int = now_usec - _times[first]
	var native_rate: float = -1.0
	var publication_rate: float = -1.0
	if span > 0 and tick >= 0 and _ticks[first] >= 0 and tick >= _ticks[first]:
		native_rate = float(tick - _ticks[first]) * 1000000.0 / float(span)
	if span > 0 and publication >= 0 and _publications[first] >= 0 and publication >= _publications[first]:
		publication_rate = float(publication - _publications[first]) * 1000000.0 / float(span)
	var physics_rate: float = -1.0
	var draw_rate: float = -1.0
	if span > 0 and _physics_steps[first] >= 0 and _physics_steps[slot] >= _physics_steps[first]:
		physics_rate = float(_physics_steps[slot] - _physics_steps[first]) * 1000000.0 / float(span)
	if span > 0 and _drawn_frames[first] >= 0 and _drawn_frames[slot] >= _drawn_frames[first]:
		draw_rate = float(_drawn_frames[slot] - _drawn_frames[first]) * 1000000.0 / float(span)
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
	if profile != "micro" and (_last_statistics_usec < 0 or now_usec - _last_statistics_usec >= STATISTICS_USEC):
		_refresh_frame_statistics(now_usec)
	latest = {
		"world_generation":generation, "sample_usec":now_usec,
		"physics_steps_per_second":physics_rate, "engine_draws_per_second":draw_rate,
		"physical_step_count":_physics_steps[slot], "engine_drawn_frames":_drawn_frames[slot],
		"frame_statistics":UNAVAILABLE_STATISTICS if profile == "micro" else frame_statistics,
		"observation_profile":profile, "detail_status":"observed" if profile == "full" else ("unavailable_in_micro" if profile == "micro" else "unavailable_in_core"),
		"state":state, "reason":str(observation.get("reason", "")),
		"engine_fps":_nonnegative_number(observation.get("engine_fps", -1)),
		"frame_mean_ms":_frame_means[slot], "frame_peak_ms":recent_peak,
		"native_steps_per_second":native_rate, "native_tick_ms":tick_ms,
		"native_tick_age_ms":native_age, "snapshot_age_ms":snapshot_age,
		"material_publications_per_second":publication_rate,
		"material_age_ms":_age_ms(now_usec, observation.get("material_generated_usec", -1)),
		"actors":_counter(observation.get("actors", -1)), "bodies":_counter(observation.get("bodies", -1)),
		"rate_window_ms":float(span) / 1000.0, "history_size":_count,
		"backend":str(observation.get("backend", "unknown")),
		"blocked_is_explicit":bool(observation.get("blocked", false)),
		"frame_scope":"main_process_callback_wall_intervals_not_display_cadence",
		"publication_scope":"native_material_sequence_advances_not_gpu_or_display_completions"
	}
	if profile == "full":
		latest.merge({
			"world_width":_counter(observation.get("world_width", -1)), "world_height":_counter(observation.get("world_height", -1)),
			"active_blocks":_counter(observation.get("active_blocks", -1)), "eligible_blocks":_counter(observation.get("eligible_blocks", -1)),
			"deferred_blocks":_counter(observation.get("deferred_blocks", -1)), "moved_cells":_counter(observation.get("moved_cells", -1)),
			"native_jobs":_counter(observation.get("native_jobs", -1)), "worker_capacity":_counter(observation.get("worker_capacity", -1)),
			"worker_overruns":_counter(observation.get("worker_overruns", -1)),
			"publication_cpu_ms":_nonnegative_number(observation.get("publication_cpu_ms", -1)),
			"terrain_cpu_ms":_nonnegative_number(observation.get("terrain_cpu_ms", -1)),
			"ack_age_ms":_age_ms(now_usec, observation.get("ack_observed_usec", -1)),
			"upload_age_ms":_age_ms(now_usec, observation.get("upload_completed_usec", -1)),
			"exchange_ms":_nonnegative_number(observation.get("exchange_ms", -1)), "copy_ms":_nonnegative_number(observation.get("copy_ms", -1)),
			"upload_cpu_ms":_nonnegative_number(observation.get("upload_cpu_ms", -1)),
			"pending_patches":_counter(observation.get("pending_patches", -1)), "pending_patch_bytes":_counter(observation.get("pending_patch_bytes", -1)),
			"gate_holds":_counter(observation.get("gate_holds", -1)), "coalesced_snapshots":_counter(observation.get("coalesced_snapshots", -1)),
			"rejected_materials":_counter(observation.get("rejected_materials", -1)), "godot_static_bytes":_counter(observation.get("godot_static_bytes", -1)),
			"process_rss_bytes":-1, "native_heap_bytes":-1, "gpu_ms":-1.0})
	else:
		# A bulk constant copy retires old detailed values without repeated
		# observation, validation or formatting of fields this mode cannot show.
		latest.merge(UNAVAILABLE_DETAILS)
	_bucket_frames = 0
	_bucket_frame_usec = 0
	_bucket_peak_usec = 0
	_last_refresh_usec = now_usec
	sample_count += 1
	return latest


func _reset_frame_statistics() -> void:
	_frame_next = 0
	_frame_count = 0
	_last_statistics_usec = -1
	frame_statistics = {"available":false, "count":0, "p50_ms":-1.0, "p95_ms":-1.0, "p99_ms":-1.0,
		"max_ms":-1.0, "stalls_over_50ms":0, "window_seconds":0.0, "sample_usec":-1}


func _refresh_frame_statistics(now_usec: int) -> void:
	var values := PackedFloat64Array()
	values.resize(_frame_count)
	var count: int = 0
	var first: int = now_usec
	var stalls: int = 0
	# observe_frame records strictly increasing timestamps and resets on rollback.
	# Begin at the newest callback so the first expired entry ends the scan;
	# low-cadence windows need not revisit hundreds of already expired entries.
	# The inclusive cutoff, retained values and sorted percentiles are unchanged.
	for offset: int in range(_frame_count):
		var index: int = posmod(_frame_next - 1 - offset, FRAME_CAPACITY)
		if now_usec - _frame_times[index] > FRAME_WINDOW_USEC:
			break
		values[count] = _frame_intervals[index]
		first = mini(first, _frame_times[index] - int(_frame_intervals[index] * 1000.0))
		if _frame_intervals[index] > 50.0:
			stalls += 1
		count += 1
	values.resize(count)
	values.sort()
	frame_statistics = {"available":count > 0, "count":count, "p50_ms":_percentile(values, 0.5),
		"p95_ms":_percentile(values, 0.95), "p99_ms":_percentile(values, 0.99),
		"max_ms":values[-1] if count > 0 else -1.0, "stalls_over_50ms":stalls,
		"window_seconds":float(now_usec - first) / 1000000.0, "sample_usec":now_usec}
	_last_statistics_usec = now_usec


static func _percentile(ordered: PackedFloat64Array, fraction: float) -> float:
	if ordered.is_empty():
		return -1.0
	var position: float = float(ordered.size() - 1) * fraction
	var low: int = int(floor(position))
	var high: int = int(ceil(position))
	return lerpf(ordered[low], ordered[high], position - float(low))


func history() -> Dictionary:
	# Chronological ring contents consist of at most two contiguous spans.
	# Packed-array slice/append moves those spans in engine code rather than
	# crossing the GDScript indexing boundary four times for every entry.
	# These remain detached values for freeze, graph presentation and export.
	var first: int = posmod(_next - _count, CAPACITY)
	var end: int = mini(CAPACITY, first + _count)
	var wrapped: int = _count - (end - first)
	var times: PackedInt64Array = _times.slice(first, end)
	var frames: PackedFloat64Array = _frame_peaks.slice(first, end)
	var native: PackedFloat64Array = _native_rates.slice(first, end)
	var publications: PackedFloat64Array = _publication_rates.slice(first, end)
	if wrapped > 0:
		times.append_array(_times.slice(0, wrapped))
		frames.append_array(_frame_peaks.slice(0, wrapped))
		native.append_array(_native_rates.slice(0, wrapped))
		publications.append_array(_publication_rates.slice(0, wrapped))
	return {"times_usec":times, "frame_peak_ms":frames, "native_steps_per_second":native,
		"material_publications_per_second":publications}


func diagnostics() -> Dictionary:
	return {"latest":latest.duplicate(true), "history_size":_count, "history_capacity":CAPACITY,
		"frame_observations":frame_observations, "sample_count":sample_count,
		"refresh_usec":REFRESH_USEC, "rate_window_usec":RATE_WINDOW_USEC,
		"history_payload_bytes":CAPACITY * 8 * 9,
		"frame_history_capacity":FRAME_CAPACITY, "frame_history_size":_frame_count,
		"frame_history_payload_bytes":FRAME_CAPACITY * 16,
		"statistics_refresh_usec":STATISTICS_USEC}
