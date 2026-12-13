extends RefCounted

# Bounded observer of copied Flight telemetry. Owns no World or clock and
# never changes sampling, simulation, input, publication or owner scheduling.
const Timing = preload("res://scripts/pixelflyers/timing_observation.gd")
const SCHEMA := "pixelflyers-native-tail-profile-v1"
const SLOW_SAMPLE_CAPACITY := 16
const LINEAR_BIN_USEC := 250.0
const LINEAR_BINS := 256
const TAIL_UPPER_USEC := [128000.0,256000.0,512000.0,1000000.0,2000000.0,
	4000000.0,8000000.0,16000000.0,32000000.0,64000000.0]
const CONTEXT_FIELDS := ["worker_step_usec","snapshot_copy_usec","render_exchange_usec",
	"hard_surface_packet_usec","snapshot_publication_usec","step_usec","flush_usec",
	"collider_update_usec","active_blocks","scanned_cells"]
var _started := false
var _finished := false
var _metadata: Dictionary = {}
var _boundary: Dictionary = {}
var _world_generation := -1
var _rigid_epoch := -1
var _baseline_tick := -1
var _first_tick := -1
var _last_tick := -1
var _last_completion := -1
var _last_duration_usec := -1.0
var _final_tick := -1
var _accepted := 0
var _missing_ticks := 0
var _minimum_usec := 0.0
var _maximum_usec := 0.0
var _mean_usec := 0.0
var _counts: Dictionary = {}
var _histogram := PackedInt64Array()
var _slowest: Array[Dictionary] = []

func begin(metadata: Dictionary = {}, initial_timing: Dictionary = {}) -> bool:
	if JSON.stringify(metadata).to_utf8_buffer().size()>16384: return false
	var initial: Dictionary = Timing.copied_identity(initial_timing)
	if not initial_timing.is_empty() and (initial.is_empty()
			or int(initial.get("world_generation",-1))<0 or int(initial.get("rigid_epoch",-1))<0
			or int(initial.get("native_tick",-1))<0
			or (int(initial.get("native_tick",0))>0 and not initial.get("native_completion_valid",false))): return false
	_metadata = metadata.duplicate(true)
	_boundary = {}
	_world_generation = int(initial.get("world_generation",-1))
	_rigid_epoch = int(initial.get("rigid_epoch",-1))
	_baseline_tick = int(initial.get("native_tick",-1))
	_first_tick = -1
	_last_tick = -1
	_last_completion = -1
	_last_duration_usec = -1.0
	_final_tick = -1
	_accepted = 0
	_missing_ticks = 0
	_minimum_usec = 0.0
	_maximum_usec = 0.0
	_mean_usec = 0.0
	_counts = {"calls":0,"duplicates":0,"stale":0,"before_start":0,"unavailable":0,
		"invalid_duration":0,"inconsistent_completion":0,"after_boundary":0,"invalid_final_identity":0}
	_histogram.resize(LINEAR_BINS+TAIL_UPPER_USEC.size()+1)
	_histogram.fill(0)
	_slowest.clear()
	_started = true
	_finished = false
	return true

func observe(performance: Dictionary) -> bool:
	if not _started or _finished: return false
	_counts.calls += 1
	if not _boundary.is_empty():
		_counts.after_boundary += 1
		return false
	var identity: Dictionary = Timing.copied_identity(performance.get("timing",{}))
	if identity.is_empty() or int(identity.get("world_generation",-1))<0 or int(identity.get("rigid_epoch",-1))<0:
		_counts.unavailable += 1
		return false
	var generation: int = int(identity.world_generation)
	var epoch: int = int(identity.rigid_epoch)
	if _world_generation<0:
		_world_generation = generation
		_rigid_epoch = epoch
	elif generation!=_world_generation or epoch!=_rigid_epoch:
		_boundary = {"previous_world_generation":_world_generation,"previous_rigid_epoch":_rigid_epoch,
			"next_world_generation":generation,"next_rigid_epoch":epoch,
			"next_native_tick":int(identity.get("native_tick",-1)),
			"snapshot_serial":int(identity.get("snapshot_serial",-1))}
		return false
	if not identity.get("native_completion_valid",false):
		_counts.unavailable += 1
		return false
	var duration: Variant = performance.get("native_usec")
	if not (duration is int or duration is float) or not is_finite(float(duration)) or float(duration)<0.0:
		_counts.invalid_duration += 1
		return false
	var tick: int = int(identity.native_tick)
	var completed: int = int(identity.native_completed_usec)
	if _baseline_tick>=0 and tick<=_baseline_tick:
		_counts.before_start += 1
		return false
	if tick<_last_tick:
		_counts.stale += 1
		return false
	if tick==_last_tick:
		if completed==_last_completion and float(duration)==_last_duration_usec: _counts.duplicates += 1
		else: _counts.inconsistent_completion += 1
		return false
	if _last_completion>=0 and completed<_last_completion:
		_counts.inconsistent_completion += 1
		return false
	var preceding: int = _last_tick if _last_tick>=0 else (_baseline_tick if _baseline_tick>=0 else tick-1)
	_missing_ticks += maxi(0,tick-preceding-1)
	if _first_tick<0: _first_tick = tick
	_last_tick = tick
	_last_completion = completed
	_last_duration_usec = float(duration)
	_accepted += 1
	var usec: float = float(duration)
	_minimum_usec = usec if _accepted==1 else minf(_minimum_usec,usec)
	_maximum_usec = usec if _accepted==1 else maxf(_maximum_usec,usec)
	_mean_usec += (usec-_mean_usec)/float(_accepted)
	_histogram[_bucket(usec)] += 1
	if _slowest.size()<SLOW_SAMPLE_CAPACITY or usec>float(_slowest[-1].native_usec):
		var row: Dictionary = {"native_usec":usec,"native_tick":tick,
			"tick_modulo_256":tick%256,"timing":identity}
		for key: String in CONTEXT_FIELDS:
			var value: Variant = performance.get(key)
			if (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0: row[key] = value
		var at: int = 0
		while at<_slowest.size() and float(_slowest[at].native_usec)>=usec: at += 1
		_slowest.insert(at,row)
		if _slowest.size()>SLOW_SAMPLE_CAPACITY: _slowest.pop_back()
	return true

func finish(final_performance: Dictionary = {}) -> Dictionary:
	if _finished: return summary()
	if _started and not final_performance.is_empty():
		observe(final_performance)
		var identity: Dictionary = Timing.copied_identity(final_performance.get("timing",{}))
		var tick: int = int(identity.get("native_tick",-1))
		# A fresh paused status packet can close the window by retaining its
		# native identity; an unavailable/stale clock must not certify coverage.
		var known_tick: bool = bool(identity.get("native_completion_valid",false)) \
			or (tick==0 and _last_tick<0)
		if not identity.is_empty() and _boundary.is_empty() and known_tick \
				and _world_generation>=0 and _rigid_epoch>=0 \
				and int(identity.get("world_generation",-1))==_world_generation \
				and int(identity.get("rigid_epoch",-1))==_rigid_epoch \
				and tick>=maxi(_baseline_tick,_last_tick):
			_final_tick = tick
		else:
			_counts.invalid_final_identity += 1
	_finished = true
	return summary()

func summary() -> Dictionary:
	var endpoint: int = _final_tick if _final_tick>=0 else _last_tick
	var span: int = maxi(0,endpoint-_baseline_tick) if _baseline_tick>=0 else (maxi(0,endpoint-_first_tick+1) if _first_tick>=0 else 0)
	var result: Dictionary = {"schema":SCHEMA,"started":_started,"finished":_finished,
		"metadata":_metadata.duplicate(true),"world_generation":_world_generation,"rigid_epoch":_rigid_epoch,
		"baseline_native_tick":_baseline_tick,"first_native_tick":_first_tick,"last_native_tick":_last_tick,
		"accepted_native_samples":_accepted,"native_tick_span":span,"missing_native_ticks":maxi(0,span-_accepted),
		"gaps_between_observations":_missing_ticks,"final_native_tick":_final_tick,
		"leading_coverage_known":_baseline_tick>=0,"trailing_coverage_known":_final_tick>=0,
		"coverage_complete":_baseline_tick>=0 and _final_tick>=0 and _last_tick==_final_tick and _accepted>0
			and span==_accepted and _boundary.is_empty() and int(_counts.get("inconsistent_completion",0))==0
			and int(_counts.get("invalid_duration",0))==0,
		"counts":_counts.duplicate(true),"boundary_change":_boundary.duplicate(true),
		"slow_sample_capacity":SLOW_SAMPLE_CAPACITY,"slowest":_slowest.duplicate(true),
		"histogram":{"linear_bin_usec":LINEAR_BIN_USEC,"linear_bins":LINEAR_BINS,
			"tail_upper_usec":TAIL_UPPER_USEC.duplicate(),"counts":Array(_histogram)},
		"scope":"Observed fresh native completions only; gaps are explicit. Latest worker/publication context can belong to a different turn. Quantiles are histogram bounds, not exact interpolated values. Tick modulo256 is descriptive and does not identify an epoch reset or establish causality."}
	if _accepted>0:
		result["minimum_native_usec"] = _minimum_usec
		result["maximum_native_usec"] = _maximum_usec
		result["mean_native_usec"] = _mean_usec
		result["p50_native_usec_bounds"] = _quantile_bounds(0.50)
		result["p95_native_usec_bounds"] = _quantile_bounds(0.95)
		result["p99_native_usec_bounds"] = _quantile_bounds(0.99)
	return result

static func _bucket(usec: float) -> int:
	if usec<=LINEAR_BIN_USEC*LINEAR_BINS: return clampi(int(ceil(usec/LINEAR_BIN_USEC))-1,0,LINEAR_BINS-1)
	for index: int in TAIL_UPPER_USEC.size():
		if usec<=float(TAIL_UPPER_USEC[index]): return LINEAR_BINS+index
	return LINEAR_BINS+TAIL_UPPER_USEC.size()

func _quantile_bounds(fraction: float) -> Dictionary:
	var rank: int = maxi(1,int(ceil(float(_accepted)*fraction)))
	var cumulative: int = 0
	for index: int in _histogram.size():
		cumulative += _histogram[index]
		if cumulative<rank: continue
		var lower: float = float(index)*LINEAR_BIN_USEC if index<=LINEAR_BINS else float(TAIL_UPPER_USEC[index-LINEAR_BINS-1])
		var upper: Variant = float(index+1)*LINEAR_BIN_USEC if index<LINEAR_BINS else (
			TAIL_UPPER_USEC[index-LINEAR_BINS] if index<LINEAR_BINS+TAIL_UPPER_USEC.size() else null)
		return {"lower_usec":lower,"upper_usec":upper,"lower_inclusive":index==0,"upper_inclusive":upper!=null,"rank":rank}
	return {}
