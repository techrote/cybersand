extends "res://tests/test_megaflora_performance_app.gd"

# Boundary observer using built-in engine viewport timestamp queries. The
# original Step implementation, complete
# fixture, checks, native work, rendering, and natural shutdown are inherited.
# No render callbacks are connected: foreign frame_pre_draw listeners revoke
# the original material-domain certificate. Existing counters are read only.
# No force_draw, wait, extra Step, early ACK, or physical GPU acceptance.
# Timing enablement can add instrumentation overhead; no improvement claim.
var _boundary_file: FileAccess
var _boundary_index := 0
var _observer_sha := ""
var _fixture_sha := ""
var _timed_viewports: Array[Viewport] = []
var _measurement_enabled := false

func _initialize() -> void:
	super._initialize()
	_observer_sha = FileAccess.get_sha256(get_script().resource_path)
	_fixture_sha = FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd")
	if not evidence.is_empty():
		_boundary_file = FileAccess.open(evidence.path_join("step-boundaries.jsonl"),FileAccess.WRITE)
	print("CYBERSAND_STEP_BOUNDARY_OBSERVER ",JSON.stringify({"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_sha,"original_fixture_sha256":_fixture_sha,
		"maximum_rows":4610,"process_id":OS.get_process_id(),"original_acceptance":false,
		"physical_acceptance":false,"file_opened":_boundary_file!=null}))

# Engine timestamp queries only. No render callback, extra draw, force-sync,
# frame omission, changed material, or native work. Values may describe a
# previous completed draw; zero values do not establish zero cost.
func _viewport_measurements() -> Array:
	if not _measurement_enabled:
		for value: Variant in [root, host.glow_viewport]:
			if value is Viewport and is_instance_valid(value):
				_timed_viewports.append(value)
				RenderingServer.viewport_set_measure_render_time(value.get_viewport_rid(), true)
		_measurement_enabled = true
	var result: Array = []
	for viewport: Viewport in _timed_viewports:
		if not is_instance_valid(viewport):
			result.append({"retired":true})
			continue
		var rid := viewport.get_viewport_rid()
		result.append({"path":str(viewport.get_path()), "instance_id":viewport.get_instance_id(),
			"viewport_rid":rid.get_id(), "last_draw_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(rid),
			"last_draw_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(rid),
			"draw_calls":RenderingServer.viewport_get_render_info(rid,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"process_frame_at_read":Engine.get_process_frames(),"rendered_frame_at_read":Engine.get_frames_drawn(),
			"profile_scope":"last available engine viewport timestamp query; asynchronous/possibly lagged, no physical adapter acceptance",
			"update_mode":viewport.render_target_update_mode if viewport is SubViewport else -1})
	return result

func _boundary_values() -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	var state: Dictionary = worker.paint_state()
	var domain: Dictionary = host._palette_domain_certificate.status()
	var viewports := _viewport_measurements()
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
		"viewports":viewports,"engine_reported_frame_setup_time_cpu":RenderingServer.get_frame_setup_time_cpu(),
		"last_upload_ms":host.upload_time_ms,"current_content_id":host._presentation_current_content_id,
		"previous_content_id":host._presentation_previous_content_id,
		"palette_domain_reason":domain.reason,"palette_domain_active":domain.active,
		"palette_domain_absent_families":domain.absent_families,
		"palette_domain_owner_supported":host._palette_domain_owner_supported(),
		"shader_instance_id":host.world_shader.shader.get_instance_id(),
		"paused_step_completion_ready":state.get("paused_step_completion_ready",{}).duplicate(true),
		"paused_step_disposition":state.get("paused_step_disposition",{}).duplicate(true)}

func literal_step(phase: String, require_rest: bool = false) -> bool:
	var read_began := Time.get_ticks_usec()
	var before := _boundary_values()
	var observer_read_usec := Time.get_ticks_usec()-read_began
	var requested_usec := Time.get_ticks_usec()
	var accepted := await super.literal_step(phase,require_rest)
	var observed_usec := Time.get_ticks_usec()
	read_began = Time.get_ticks_usec()
	var after := _boundary_values()
	observer_read_usec += Time.get_ticks_usec()-read_began
	var row := {"schema":"cybersand.completion005.mature-step-boundary.v1",
		"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),"observer_sha256":_observer_sha,
		"original_fixture_sha256":_fixture_sha,"index":_boundary_index,"phase":phase,
		"original_step_ok":accepted,"required_rest":require_rest,
		"requested_usec":requested_usec,"observed_usec":observed_usec,
		"elapsed_usec":observed_usec-requested_usec,"observer_read_usec":observer_read_usec,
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
