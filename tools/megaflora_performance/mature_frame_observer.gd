extends "res://tests/test_megaflora_performance_app.gd"

# DIAGNOSTIC ONLY (megaflora-mature-response-001; run with --script <absolute path>).
# Inherits the complete original exercise, horizons, assertions and quit path.
# Adds (a) one bounded per-frame value row from already published Main state and
# (b) at most three 8-second windows of the worker's existing bounded cadence
# trace. No extra tick, pause, capture, screenshot, render sync or wait.
const FIELDS := 18
const CAPACITY := 16000
var _rows := PackedFloat64Array()
var _count := 0
var _dropped := 0
var _phase_ids := {}
var _last_usec := 0
var _trace_active := false
var _trace_started := 0
var _trace_phase := ""
var _trace_done := {}
var _observer_usec := 0
var _mode := ""
var _measure_enabled := false

func _initialize() -> void:
	_mode = OS.get_environment("DIAG_OBSERVER_MODE")
	_rows.resize(CAPACITY*FIELDS)
	super._initialize()

func _phase_id(phase: String) -> int:
	if not _phase_ids.has(phase): _phase_ids[phase] = _phase_ids.size()+1
	return int(_phase_ids[phase])

func _process(_delta: float) -> bool:
	if host == null or not is_instance_valid(host) or host.latest_snapshot == null: return false
	var began := Time.get_ticks_usec()
	if _count >= CAPACITY:
		_dropped += 1
	else:
		var s: Variant = host.latest_snapshot
		var o := _count*FIELDS
		_rows[o] = began
		_rows[o+1] = began-_last_usec if _last_usec>0 else 0
		_rows[o+2] = Engine.get_process_frames()
		_rows[o+3] = Engine.get_frames_drawn()
		_rows[o+4] = int(s.serial)
		_rows[o+5] = int(s.tick_index)
		_rows[o+6] = float(s.worker_step_time_ms)
		_rows[o+7] = float(s.simulation_time_ms)
		_rows[o+8] = int(host.last_uploaded_render_snapshot_serial)
		_rows[o+9] = Performance.get_monitor(Performance.TIME_PROCESS)*1000.0
		_rows[o+10] = RenderingServer.get_frame_setup_time_cpu()
		_rows[o+11] = _phase_id(progress_phase)
		_rows[o+12] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_rows[o+13] = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		_rows[o+14] = float(host.get("_foundation_process_usec"))/1000.0 if host.get("_foundation_timing") else -1.0
		_rows[o+15] = float(host.get("_foundation_material_usec"))/1000.0 if host.get("_foundation_timing") else -1.0
		_rows[o+16] = float(host.get("_foundation_shader_usec"))/1000.0 if host.get("_foundation_timing") else -1.0
		if not _measure_enabled and _mode.contains("render"):
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
			_measure_enabled = true
		_rows[o+17] = RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) if _measure_enabled else -1.0
		_count += 1
	_last_usec = began
	_observer_usec += Time.get_ticks_usec()-began
	return false

func _finish_trace(reason: String) -> void:
	if not _trace_active: return
	var packet: Dictionary = worker.finish_render_cadence_trace()
	_trace_active = false
	packet["diagnostic_only"] = true
	packet["phase"] = _trace_phase
	packet["reason"] = reason
	packet["window_elapsed_usec"] = Time.get_ticks_usec()-_trace_started
	if not evidence.is_empty():
		var f := FileAccess.open(evidence.path_join("diag-trace-"+_trace_phase+".json"),FileAccess.WRITE)
		if f != null: f.store_string(JSON.stringify(packet)+"\n")
	print("DIAG_TRACE_WINDOW ",JSON.stringify({"phase":_trace_phase,"events":packet.events.size(),"dropped":packet.dropped,"elapsed_usec":packet.window_elapsed_usec}))

func progress_observation(phase: String, force: bool = false) -> void:
	super.progress_observation(phase,force)
	if _mode != "frames+trace": return
	var began := Time.get_ticks_usec()
	if _trace_active and (phase != _trace_phase or began-_trace_started >= 8000000):
		_finish_trace("bounded_window" if phase == _trace_phase else "phase_changed")
	var eligible: bool = (phase == "growth" and int(host.latest_snapshot.tick_index) > 16000) \
		or phase in ["mature-before-cut","damage-response"]
	if eligible and not _trace_active and not _trace_done.has(phase):
		_trace_active = worker.begin_render_cadence_trace()
		if _trace_active:
			_trace_started = began
			_trace_phase = phase
			_trace_done[phase] = true
	_observer_usec += Time.get_ticks_usec()-began

func exercise() -> bool:
	var result := await super.exercise()
	_finish_trace("original_exercise_returned")
	if not evidence.is_empty():
		var f := FileAccess.open(evidence.path_join("diag-frames.json"),FileAccess.WRITE)
		if f != null:
			var rows: Array = Array(_rows.slice(0,_count*FIELDS))
			f.store_string(JSON.stringify({"fields":["usec","dt_usec","process_frames","frames_drawn","serial","tick","worker_step_ms",
				"simulation_ms","uploaded_render_serial","time_process_ms","frame_setup_cpu_ms","phase_id","draw_calls","objects","main_process_ms","main_material_ms","main_shader_ms","viewport_render_cpu_ms"],
				"phase_ids":_phase_ids,"count":_count,"dropped":_dropped,"observer_usec":_observer_usec,"mode":_mode,"rows":rows})+"\n")
	print("DIAG_FRAMES ",JSON.stringify({"count":_count,"dropped":_dropped,"observer_usec":_observer_usec}))
	return result
