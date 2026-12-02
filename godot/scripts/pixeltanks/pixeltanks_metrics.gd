extends RefCounted
# Independent completed-stage counters. Rates measure wall time; distributions
# measure bounded stage costs. Neither is renderer FPS.
const CAPACITY: int=600
const WINDOW_USEC: int=1000000
var native_ticks: int=0
var rapier_steps: int=0
var coupled_steps: int=0
var activation_ms: float=0.0
var _samples: Dictionary={}
var _cursor: int=0
var _count: int=0
var _epochs: Array[Dictionary]=[]
var _cached: Dictionary={}
var _next_report: int=0
func reset(activation: float=0.0) -> void:
	native_ticks=0
	rapier_steps=0
	coupled_steps=0
	activation_ms=activation
	_cursor=0
	_count=0
	_epochs.clear()
	_epochs.append({"time":Time.get_ticks_usec(),"native":0,"rapier":0,"coupled":0})
	_samples.clear()
	for key: String in ["step","native","rapier","machinery","contacts","geometry"]:
		var values:=PackedFloat64Array()
		values.resize(CAPACITY)
		_samples[key]=values
	_cached.clear()
	_next_report=0
func native_completed() -> void: native_ticks+=1
func rapier_completed() -> void: rapier_steps+=1
func coupled_completed(stage_ms: Dictionary) -> void:
	coupled_steps+=1
	for key: String in _samples:
		_samples[key][_cursor]=maxf(0.0,float(stage_ms.get(key,0.0)))
	_cursor=(_cursor+1)%CAPACITY
	_count=mini(CAPACITY,_count+1)
func report() -> Dictionary:
	var now: int=Time.get_ticks_usec()
	if now<_next_report and not _cached.is_empty():
		_cached.native_ticks=native_ticks
		_cached.rapier_steps=rapier_steps
		_cached.coupled_steps=coupled_steps
		return _cached.duplicate(true)
	_next_report=now+250000
	if _epochs.is_empty(): _epochs.append({"time":now,"native":native_ticks,"rapier":rapier_steps,"coupled":coupled_steps})
	while _epochs.size()>1 and now-int(_epochs[1].time)>=WINDOW_USEC: _epochs.pop_front()
	var base: Dictionary=_epochs[0]
	var seconds: float=maxf(.001,(now-int(base.time))/1000000.0)
	_cached={"native_ticks":native_ticks,"rapier_steps":rapier_steps,"coupled_steps":coupled_steps,
		"native_ticks_per_second":(native_ticks-int(base.native))/seconds,
		"rapier_steps_per_second":(rapier_steps-int(base.rapier))/seconds,
		"coupled_steps_per_second":(coupled_steps-int(base.coupled))/seconds,
		"window_seconds":seconds,"activation_ms":activation_ms,"samples":_count,"capacity":CAPACITY,
		"distribution_as_of_coupled_step":coupled_steps,
		"rates":"completed stages per recent wall-clock second; separate from rendered FPS",
		"distribution_scope":"last at most 600 completed coupled steps; milliseconds"}
	for key: String in _samples:
		var values: PackedFloat64Array=_samples[key].slice(0,_count)
		values.sort()
		_cached[key]={"median":_quantile(values,.5),"p95":_quantile(values,.95),"p99":_quantile(values,.99)}
	_epochs.append({"time":now,"native":native_ticks,"rapier":rapier_steps,"coupled":coupled_steps})
	return _cached.duplicate(true)
func _quantile(values: PackedFloat64Array, fraction: float) -> float:
	if values.is_empty(): return 0.0
	return values[clampi(ceili(fraction*values.size())-1,0,values.size()-1)]
