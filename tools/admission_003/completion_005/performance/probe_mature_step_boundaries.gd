extends "res://tests/test_megaflora_performance_app.gd"

# Read-only boundary observer. The original Step implementation, complete
# fixture, checks, native work, rendering, and natural shutdown are inherited.
# Frame pre/post callbacks describe CPU-visible render return, not GPU timing
# or physical presentation. No force_draw, wait, extra Step, or early ACK.
var _boundary_file: FileAccess
var _boundary_index := 0
var _boundary_active := false
var _draw_started_usec := -1
var _draw_count := 0
var _draw_span_usec := 0
var _draw_max_usec := 0
var _first_draw_usec := -1
var _last_draw_return_usec := -1
var _callback_read_usec := 0
var _observer_sha := ""
var _fixture_sha := ""

func _initialize() -> void:
	super._initialize()
	_observer_sha = FileAccess.get_sha256(get_script().resource_path)
	_fixture_sha = FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd")
	if not evidence.is_empty():
		_boundary_file = FileAccess.open(evidence.path_join("step-boundaries.jsonl"),FileAccess.WRITE)
	RenderingServer.frame_pre_draw.connect(_boundary_draw_begin)
	RenderingServer.frame_post_draw.connect(_boundary_draw_end)
	print("CYBERSAND_STEP_BOUNDARY_OBSERVER ",JSON.stringify({"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_sha,"original_fixture_sha256":_fixture_sha,
		"maximum_rows":4610,"process_id":OS.get_process_id(),"original_acceptance":false,
		"physical_acceptance":false,"file_opened":_boundary_file!=null}))

func _boundary_draw_begin() -> void:
	if not _boundary_active: return
	var began := Time.get_ticks_usec()
	_draw_started_usec = began
	if _first_draw_usec<0: _first_draw_usec = began
	_callback_read_usec += Time.get_ticks_usec()-began

func _boundary_draw_end() -> void:
	if not _boundary_active or _draw_started_usec<0: return
	var began := Time.get_ticks_usec()
	var duration := began-_draw_started_usec
	_draw_count += 1
	_draw_span_usec += duration
	_draw_max_usec = maxi(_draw_max_usec,duration)
	_last_draw_return_usec = began
	_draw_started_usec = -1
	_callback_read_usec += Time.get_ticks_usec()-began

func _boundary_values() -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	var state: Dictionary = worker.paint_state()
	return {"tick":int(snapshot.tick_index),"native_tick":int(state.tick),
		"snapshot_serial":int(snapshot.serial),"simulation_generation":int(snapshot.physics_world_generation),
		"simulation_revision":int(snapshot.simulation_world_revision),"render_revision":int(snapshot.world_revision),
		"render_serial":int(snapshot.render_snapshot_serial),"render_tick":int(snapshot.render_tick_index),
		"render_generation":int(snapshot.render_world_generation),"render_generated_usec":int(snapshot.render_generated_usec),
		"uploaded_generation":int(host.last_uploaded_world_generation),"uploaded_revision":int(host.last_uploaded_revision),
		"uploaded_serial":int(host.last_uploaded_render_snapshot_serial),"step_pending":bench.step_pending,
		"native_started_usec":int(snapshot.last_native_tick_started_usec),
		"native_completed_usec":int(snapshot.last_native_tick_completed_usec),
		"worker_handoff_usec":int(snapshot.worker_handoff_usec),"main_receipt_usec":int(host._cadence_received_usec),
		"native_ms":float(snapshot.simulation_time_ms),"worker_step_ms":float(snapshot.worker_step_time_ms),
		"snapshot_copy_ms":float(snapshot.snapshot_copy_time_ms),"render_exchange_ms":float(snapshot.render_exchange_time_ms),
		"hard_surface_packet_ms":float(snapshot.hard_surface_packet_time_ms),
		"snapshot_publication_ms":float(snapshot.snapshot_publication_time_ms),
		"visited_cells":int(snapshot.scanned_last_tick),"scheduled_jobs":int(snapshot.scheduler_jobs_last_tick),
		"eligible_cores":int(snapshot.eligible_blocks_last_tick),"moves":int(snapshot.moves_last_tick),
		"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
		"physics_frame":Engine.get_physics_frames(),"last_main_process_usec":int(host._foundation_process_usec),
		"last_main_material_usec":int(host._foundation_material_usec),"last_main_shader_usec":int(host._foundation_shader_usec),
		"last_process_monitor_seconds":Performance.get_monitor(Performance.TIME_PROCESS),
		"last_physics_monitor_seconds":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"memory_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
		"last_upload_ms":host.upload_time_ms,"current_content_id":host._presentation_current_content_id,
		"previous_content_id":host._presentation_previous_content_id,
		"paused_step_disposition":state.get("paused_step_disposition",{}).duplicate(true)}

func literal_step(phase: String, require_rest: bool = false) -> bool:
	var read_began := Time.get_ticks_usec()
	var before := _boundary_values()
	var observer_read_usec := Time.get_ticks_usec()-read_began
	_draw_started_usec = -1
	_draw_count = 0
	_draw_span_usec = 0
	_draw_max_usec = 0
	_first_draw_usec = -1
	_last_draw_return_usec = -1
	_callback_read_usec = 0
	_boundary_active = true
	var requested_usec := Time.get_ticks_usec()
	var accepted := await super.literal_step(phase,require_rest)
	var observed_usec := Time.get_ticks_usec()
	_boundary_active = false
	read_began = Time.get_ticks_usec()
	var after := _boundary_values()
	observer_read_usec += Time.get_ticks_usec()-read_began
	var row := {"schema":"cybersand.completion005.mature-step-boundary.v1",
		"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),"observer_sha256":_observer_sha,
		"original_fixture_sha256":_fixture_sha,"index":_boundary_index,"phase":phase,
		"original_step_ok":accepted,"required_rest":require_rest,
		"requested_usec":requested_usec,"observed_usec":observed_usec,
		"elapsed_usec":observed_usec-requested_usec,"observer_read_usec":observer_read_usec,
		"callback_read_usec":_callback_read_usec,"draw_callbacks":_draw_count,
		"draw_callback_span_total_usec":_draw_span_usec,"draw_callback_span_max_usec":_draw_max_usec,
		"first_draw_callback_usec":_first_draw_usec,"last_draw_callback_return_usec":_last_draw_return_usec,
		"before":before,"after":after,"original_acceptance":false,"physical_acceptance":false}
	if _boundary_index<4610 and _boundary_file!=null:
		var write_began := Time.get_ticks_usec()
		_boundary_file.store_line(JSON.stringify(row))
		_boundary_file.flush()
		# This cost is outside the inherited Step timer and remains visible.
		if _boundary_index%32==0 or not accepted:
			print("CYBERSAND_STEP_BOUNDARY_WRITE ",JSON.stringify({"index":_boundary_index,
				"phase":phase,"elapsed_usec":Time.get_ticks_usec()-write_began}))
	_boundary_index += 1
	return accepted
