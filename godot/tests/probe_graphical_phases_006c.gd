extends "res://tests/test_megaflora_performance_app.gd"

## Read-only, additive timing of the entire unchanged original fixture. No
## native call, extra Step, render callback, force_draw or acknowledgement is
## introduced. Nested intervals are labelled; their totals must not be added.
var _phase_rows: Array[Dictionary] = []
var _frame_buffer: Array[Dictionary] = []
var _frame_file: FileAccess
var _phase_file: FileAccess
var _active_phase := "startup"
var _phase_begin_usec := 0
var _phase_sequence := 0
var _phase_frame_count := 0
var _phase_frame_dropped := 0
var _phase_observer_usec := 0
var _phase_completed := false
var _exercise_ran := false
var _exercise_succeeded := false
var _first_exercise_begin_usec := 0
var _last_frame_usec := 0
var _last_exercise_end_usec := 0
var _viewports: Array[Viewport] = []
var _measure_viewports := OS.get_environment("CYBERSAND_006C_VIEWPORT_TIMING") == "1"


func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	var graphical_source := {}
	for path: String in [get_script().resource_path, "res://scripts/main.gd",
		"res://scripts/emission_presentation_reuse.gd", "res://scripts/exact_material_upload.gd",
		"res://scripts/palette_material_domain_certificate.gd", "res://scripts/vapour_source_certificate.gd"]:
		graphical_source[path] = FileAccess.get_sha256(path)
	var selectors := {}
	for key: String in ["CYBERSAND_VAPOUR_NATIVE_SCAN", "CYBERSAND_EXACT_MATERIAL_UPLOAD",
		"CYBERSAND_EXPERIMENTAL_EMISSION_REUSE", "CYBERSAND_EMISSION_REUSE_TRACE",
		"CYBERSAND_PALETTE_MATERIAL_DOMAIN", "CYBERSAND_PALETTE_STATIC_REGION_CACHE",
		"CYBERSAND_FOUNDATION_TIMING", "CYBERSAND_006C_VIEWPORT_TIMING"]:
		selectors[key] = OS.get_environment(key)
	observed.graphical_source_sha256 = graphical_source
	observed.graphical_selectors = selectors
	return observed


func _initialize() -> void:
	_phase_begin_usec = Time.get_ticks_usec()
	_last_frame_usec = _phase_begin_usec
	super._initialize()
	if not evidence.is_empty():
		_frame_file = FileAccess.open(evidence.path_join("006c-frames.jsonl"), FileAccess.WRITE)
		_phase_file = FileAccess.open(evidence.path_join("006c-phases.jsonl"), FileAccess.WRITE)
	process_frame.connect(_observe_phase_frame)


func _resource_sample() -> Dictionary:
	if OS.get_name() != "Linux": return {}
	var file := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if file == null: return {}
	var text := file.get_line()
	file.close()
	var closing := text.rfind(")")
	if closing < 0: return {}
	var fields := text.substr(closing+2).split(" ",false)
	if fields.size() < 22: return {}
	return {"user_cpu_ticks":int(fields[11]),"system_cpu_ticks":int(fields[12]),
		"virtual_bytes":int(fields[20]),"resident_pages":int(fields[21])}


func _phase_boundary() -> Dictionary:
	var row := {"time_usec":Time.get_ticks_usec(),"process_frame":Engine.get_process_frames(),
		"rendered_frame":Engine.get_frames_drawn(),"resources":_resource_sample()}
	if not is_instance_valid(host) or host.latest_snapshot == null: return row
	var snap: Variant = host.latest_snapshot
	row.merge({"generation":snap.render_world_generation,"tick":snap.tick_index,
		"native_started_usec":snap.last_native_tick_started_usec,"native_completed_usec":snap.last_native_tick_completed_usec,
		"physics_handoff_usec":snap.first_physics_handoff_usec,"worker_handoff_usec":snap.worker_handoff_usec,
		"native_ms":snap.simulation_time_ms,"worker_step_ms":snap.worker_step_time_ms,
		"snapshot_copy_ms":snap.snapshot_copy_time_ms,"render_exchange_ms":snap.render_exchange_time_ms,
		"snapshot_publication_ms":snap.snapshot_publication_time_ms,"hard_surface_packet_ms":snap.hard_surface_packet_time_ms,
		"visited_cells":snap.scanned_last_tick,"scheduled_jobs":snap.scheduler_jobs_last_tick,
		"eligible_blocks":snap.eligible_blocks_last_tick,"moves":snap.moves_last_tick,
		"render_serial":snap.render_snapshot_serial,"uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"revision":snap.simulation_world_revision,"publication":host.material_publication_status(),
		"vapour_scan":host._vapour_source_certificate.source_scan_status()})
	return row


func _begin_phase(name: String) -> Dictionary:
	var row := {"sequence":_phase_sequence,"phase":name,"parent":_active_phase,"before":_phase_boundary()}
	_phase_sequence += 1
	_active_phase = name
	return row


func _end_phase(row: Dictionary, ok: bool = true) -> void:
	row.after = _phase_boundary()
	row.elapsed_usec = int(row.after.time_usec)-int(row.before.time_usec)
	row.original_operation_ok = ok
	row.scope = "nested inclusive wall interval; native pacing and rendering may overlap"
	_phase_rows.append(row)
	_active_phase = row.parent
	if _phase_file != null:
		_phase_file.store_line(JSON.stringify(row))
		_phase_file.flush()


func _observe_phase_frame() -> void:
	var began := Time.get_ticks_usec()
	if _phase_frame_count >= 100000:
		_phase_frame_dropped += 1
		return
	var row := {"index":_phase_frame_count,"phase":_active_phase,"time_usec":began,
		"interval_usec":began-_last_frame_usec,"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn()}
	_last_frame_usec = began
	_phase_frame_count += 1
	if is_instance_valid(host) and host.latest_snapshot != null:
		row.merge({"tick":host.latest_snapshot.tick_index,"generation":host.latest_snapshot.render_world_generation,
			"last_main_process_usec":host._foundation_process_usec,"last_material_consume_usec":host._foundation_material_usec,
			"last_shader_update_usec":host._foundation_shader_usec,"last_upload_ms":host.upload_time_ms,
			"foundation_timing_enabled":host._foundation_timing,
			"memory_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
			"emission":host._emission_presentation_reuse.status()})
		if _measure_viewports and _phase_frame_count%30==0:
			var candidates: Array = [root, host.glow_viewport, host._palette_presentation_cache.viewport]
			candidates.append_array(host.vapour_trail_viewports)
			for value: Variant in candidates:
				if value is Viewport and is_instance_valid(value) and value not in _viewports:
					_viewports.append(value)
					RenderingServer.viewport_set_measure_render_time(value.get_viewport_rid(),true)
			var measurements: Array[Dictionary] = []
			for viewport: Viewport in _viewports:
				if not is_instance_valid(viewport): continue
				var rid := viewport.get_viewport_rid()
				measurements.append({"path":str(viewport.get_path()),"rid":rid.get_id(),
					"last_available_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(rid),
					"last_available_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(rid),
					"draw_calls":RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					"requested_update_mode":viewport.render_target_update_mode if viewport is SubViewport else -1,
					"query_scope":"last available viewport result; disabled targets retain stale time and draw statistics"})
			row.viewport_queries = measurements
	_frame_buffer.append(row)
	if _frame_buffer.size()>=256: _flush_phase_frames()
	_phase_observer_usec += Time.get_ticks_usec()-began


func _flush_phase_frames() -> void:
	if _frame_file != null:
		for row: Dictionary in _frame_buffer: _frame_file.store_line(JSON.stringify(row))
		_frame_file.flush()
	_frame_buffer.clear()


func install_fixture() -> bool:
	var row := _begin_phase("world_preparation_installation_and_seed_census")
	var ok := await super.install_fixture()
	_end_phase(row,ok)
	return ok


func laboratory_installed(scene_id: String, previous_generation: int, request_serial: int) -> bool:
	var row := _begin_phase("installation:"+scene_id)
	var ok := await super.laboratory_installed(scene_id,previous_generation,request_serial)
	_end_phase(row,ok)
	return ok


func flora_census(extent: Vector2i) -> Dictionary:
	var row := _begin_phase("native_census")
	var result := await super.flora_census(extent)
	_end_phase(row,not result.is_empty())
	return result


func capture(region: Rect2i) -> PackedInt32Array:
	var row := _begin_phase("native_region_capture")
	row.region = [region.position.x,region.position.y,region.size.x,region.size.y]
	var result := await super.capture(region)
	_end_phase(row,result.size()==region.get_area())
	return result


func literal_step(phase: String, require_rest: bool = false) -> bool:
	var row := _begin_phase(phase)
	row.require_rest = require_rest
	var ok := await super.literal_step(phase,require_rest)
	_end_phase(row,ok)
	return ok


func play_window(phase: String, ticks: int, timeout_seconds: int) -> bool:
	var row := _begin_phase(phase)
	var ok := await super.play_window(phase,ticks,timeout_seconds)
	_end_phase(row,ok)
	return ok


func pause_ack() -> bool:
	var row := _begin_phase("pause_acknowledgement")
	var ok := await super.pause_ack()
	_end_phase(row,ok)
	return ok


func damage_and_recover() -> bool:
	var row := _begin_phase("cut_damage_recovery_and_rest")
	var ok := await super.damage_and_recover()
	_end_phase(row,ok)
	return ok


func live_edit_and_reopen() -> bool:
	var row := _begin_phase("live_edit_authored_reopen")
	var ok := await super.live_edit_and_reopen()
	_end_phase(row,ok)
	return ok


func laboratory_screenshot(id: String, primary: bool = true) -> bool:
	var row := _begin_phase("gallery_capture:"+id)
	var ok := await super.laboratory_screenshot(id,primary)
	_end_phase(row,ok)
	return ok


func exercise() -> bool:
	_exercise_ran = true
	_first_exercise_begin_usec = Time.get_ticks_usec()
	var row := _begin_phase("original_exercise")
	var ok := await super.exercise()
	_end_phase(row,ok)
	_exercise_succeeded = ok
	_last_exercise_end_usec = Time.get_ticks_usec()
	_active_phase = "natural_shutdown"
	return ok


func run() -> void:
	await super.run()
	_phase_completed = performance.get("natural_shutdown",false) and _exercise_ran \
		and _exercise_succeeded and failures.is_empty()
	_flush_phase_frames()
	var phase_counts := {}
	for row: Dictionary in _phase_rows:
		phase_counts[row.phase] = int(phase_counts.get(row.phase,0))+1
	var report := {"schema":"cybersand.006c.original-phase-observer.v1","completed":_phase_completed,
		"original_fixture_ok":failures.is_empty(),"original_checks":checks,"original_failures":failures,
		"natural_shutdown":performance.get("natural_shutdown",false),"exercise_ran":_exercise_ran,
		"exercise_succeeded":_exercise_succeeded,"phase_counts":phase_counts,
		"observer_sha256":FileAccess.get_sha256(get_script().resource_path),"original_identity":source_identity,
		"script_started_usec":_phase_begin_usec,"ended_usec":Time.get_ticks_usec(),
		"exercise_started_usec":_first_exercise_begin_usec,
		"exercise_ended_usec":_last_exercise_end_usec,"phase_intervals":_phase_rows,
		"frame_rows":_phase_frame_count,"frame_dropped":_phase_frame_dropped,"frame_observer_usec":_phase_observer_usec,
		"viewport_queries_enabled":_measure_viewports,"viewport_scope":"last available engine queries; asynchronous and possibly lagged; zero does not prove zero cost; disabled targets retain old times/draw statistics, which must not be summed per frame",
		"callback_timing_scope":"previous completed Main callback; material/shader are nested subsets, not additive to Main",
		"unattributed_scope":"Step residual includes pacing, frame observation and other owner work; it is not a rendering measurement",
		"extra_native_work":false,"original_acceptance":false,"physical_gpu_acceptance":false}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("006c-phase-observer.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"\t")+"\n")
	print("GRAPHICAL_PHASE_OBSERVER_006C ",JSON.stringify({"completed":_phase_completed,"checks":checks,
		"failures":failures,"phases":_phase_rows.size(),"frames":_phase_frame_count}))
