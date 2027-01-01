extends SceneTree
## Deterministic clock-contract regression; no native World or wall-clock sleeps.
const Clock = preload("res://scripts/web_observation_clock.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


func _run() -> void:
	var clock := Clock.new()
	clock.start(1000)
	clock.begin_sample(1000)
	clock.finish_sample(3000)
	_check(not clock.observe_callback(0.033333,251000),"No observation before wall deadline")
	_check(clock.observe_callback(0.033333,501000),"500ms wall deadline ignores small accumulated engine delta")
	clock.begin_sample(501000)
	var sample := clock.observation(501000)
	_check(sample.sequence == 2 and sample.callback_count == 2,"Observation and callback counters have independent owners")
	_check(is_equal_approx(sample.process_delta_ms_total,66.666),"Capped process delta stays explicit")
	_check(sample.wall_frame_intervals_ms == PackedFloat64Array([250.0]),"Real callback intervals use monotonic timestamps")
	_check(sample.process_delta_ms == PackedFloat64Array([33.333,33.333]),"Legacy engine deltas are preserved separately")
	_check(sample.sample_interval_ms == 500.0 and sample.previous_sample_cost_ms == 2.0,"Sampling latency and prior observer CPU cost are separate")
	clock.finish_sample(504000)
	_check(clock.observe_callback(0.033333,110001000),"Long blocked/background interval permits one fresh observation")
	_check(not clock.observe_callback(0.033333,110001001),"A long gap does not enqueue catch-up observations")
	clock.begin_sample(110001000)
	clock.finish_sample(110005000)
	sample = clock.observation(110005000)
	_check(sample.maximum_completed_sample_cost_ms == 4.0 and sample.total_completed_sample_cost_ms == 9.0,"Observer self-cost is bounded scalar accounting")
	var preserved: PackedFloat64Array = sample.wall_frame_intervals_ms
	_check(not clock.observe_callback(-1.0,110006000),"Invalid process delta is refused without an observation")
	_check(not clock.observe_callback(INF,110006000),"Nonfinite process delta is refused")
	_check(not clock.observe_callback(0.1,0),"Timestamp before clock origin is refused")
	_check(clock.observation(110006000).callback_count == 4,"Invalid diagnostic samples change no counters")
	clock.start(0)
	var samples := 0
	for frame: int in range(1,331):
		if clock.observe_callback(0.033333,frame*333333):
			samples += 1
			clock.begin_sample(frame*333333)
			clock.finish_sample(frame*333333+100)
	sample = clock.observation(110000000)
	_check(samples == 165,"Three callbacks/second retain wall sampling opportunities instead of waiting 15 callbacks")
	_check(sample.sample_interval_ms < 667.0 and sample.sample_interval_ms >= 666.0,"Slow-render observation occurs on first available frame after deadline")
	_check(sample.process_delta_ms_total < 11001.0 and sample.wall_elapsed_ms == 110000.0,"110 seconds wall and 11 seconds process time are not conflated")
	_check(sample.wall_frame_intervals_ms.size() == 329,"First callback does not invent a prior callback interval")
	for frame: int in range(331,1001):
		clock.observe_callback(float(frame)/1000.0,frame*333333)
	sample = clock.observation(333333000)
	_check(sample.process_delta_ms.size() == Clock.HISTORY_CAPACITY and sample.wall_frame_intervals_ms.size() == Clock.HISTORY_CAPACITY,"Both histories retain a fixed 600-sample bound")
	_check(sample.process_delta_ms[0] == 401.0 and sample.process_delta_ms[-1] == 1000.0,"Ring history preserves chronological order after wrap")
	_check(preserved == PackedFloat64Array([250.0,109500.0,0.001]),"Published histories remain independent of later callbacks and resets")
	print("Web observation clock: %d checks, %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
