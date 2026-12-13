extends "res://tests/test_megaflora_performance_app.gd"

# Original exercise, populations, controls, physics and quit path are inherited.
# This diagnostic adds at most two10-second windows of the existing bounded
# value trace. No extra tick, pause, screenshot or render synchronization.
var _poll_trace_active := false
var _poll_trace_started := 0
var _poll_trace_completed := 0
var _poll_trace_observer_usec := 0
var _poll_trace_first_tick := -1

func _initialize() -> void:
	print("POLL_DIAGNOSTIC_PROCESS ",JSON.stringify({"process_id":OS.get_process_id(),
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),
		"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),"diagnostic_only":true}))
	super._initialize()

func _finish_poll_trace(reason: String) -> void:
	if not _poll_trace_active: return
	var began := Time.get_ticks_usec()
	var packet: Dictionary = worker.finish_render_cadence_trace()
	_poll_trace_active = false
	packet["schema"] = "cybersand.poll-existing-cadence-window.v1"
	packet["diagnostic_only"] = true
	packet["window"] = _poll_trace_completed
	packet["reason"] = reason
	packet["observer_sha256"] = FileAccess.get_sha256(get_script().resource_path)
	packet["source"] = OS.get_environment("MEGAFLORA_SOURCE_SHA")
	packet["first_tick"] = _poll_trace_first_tick
	packet["last_tick"] = int(worker.paint_state().tick)
	packet["elapsed_usec"] = Time.get_ticks_usec()-_poll_trace_started
	packet["poll_stream_clock_join"] = "unjoined; nativeQPC and Godotrelative clocks retained separately"
	packet["progress_observer_elapsed_usec"] = _poll_trace_observer_usec
	packet["finish_elapsed_usec_before_write"] = Time.get_ticks_usec()-began
	var directory := OS.get_environment("CYBERSAND_POLL_TRACE_DIR")
	if not directory.is_empty():
		DirAccess.make_dir_recursive_absolute(directory)
		var file := FileAccess.open(directory.path_join("cadence-"+str(_poll_trace_completed)+".json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(packet)+"\n")
	_poll_trace_completed += 1
	print("POLL_CADENCE_WINDOW ",JSON.stringify({"window":packet.window,"events":packet.events.size(),
		"dropped":packet.dropped,"elapsed_usec":packet.elapsed_usec,"finish_elapsed_usec":Time.get_ticks_usec()-began}))

func progress_observation(phase: String, force: bool = false) -> void:
	super.progress_observation(phase,force)
	var began := Time.get_ticks_usec()
	if _poll_trace_active and (phase!="growth" or began-_poll_trace_started>=10000000):
		_finish_poll_trace("bounded_window" if phase=="growth" else "phase_changed")
	if phase=="growth" and not _poll_trace_active and _poll_trace_completed<2:
		var start_after_msec: int = 0 if _poll_trace_completed==0 else 300000
		if Time.get_ticks_msec()-progress_phase_started_msec>=start_after_msec:
			_poll_trace_active = worker.begin_render_cadence_trace()
			if _poll_trace_active:
				_poll_trace_started = Time.get_ticks_usec()
				_poll_trace_first_tick = int(worker.paint_state().tick)
	_poll_trace_observer_usec += Time.get_ticks_usec()-began

func exercise() -> bool:
	var result := await super.exercise()
	_finish_poll_trace("original_exercise_returned")
	return result
