extends "res://tests/test_megaflora_performance_app.gd"

# Additive bounded observation of the original growth. No added tick, Step,
# frame callback, forced render, timing change or original acceptance credit.
const START_TICKS: Array[int] = [256,12288,24576]
const WINDOW_TICKS := 512
var _cadence_file: FileAccess
var _observer_digest := ""
var _fixture_digest := ""
var _window := 0
var _window_active := false
var _window_first_tick := -1
var _last_drain_usec := 0
var _last_frame := -1
var _frame_rows: Array[Dictionary] = []
var _write_index := 0

func _initialize() -> void:
	super._initialize()
	_observer_digest = FileAccess.get_sha256(get_script().resource_path)
	_fixture_digest = FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd")
	if not evidence.is_empty():
		_cadence_file = FileAccess.open(evidence.path_join("running-cadence.jsonl"),FileAccess.WRITE)
	print("CYBERSAND_RUNNING_CADENCE_OBSERVER ",JSON.stringify({"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_digest,"original_fixture_sha256":_fixture_digest,
		"window_starts":START_TICKS,"window_ticks":WINDOW_TICKS,"file_opened":_cadence_file!=null,
		"original_acceptance":false,"physical_acceptance":false}))

func _sample_cadence() -> Dictionary:
	var began := Time.get_ticks_usec()
	var s: Variant = host.latest_snapshot
	var p: Dictionary = worker.paint_state()
	var pacing: Dictionary = worker.engine_lab_pixel_pacing()
	var idle: Dictionary = worker.workbench_sample_idle_status()
	var domain: Dictionary = host._palette_domain_certificate.status()
	var row := {"read_started_usec":began,"published_tick":int(s.tick_index),"native_tick":int(p.tick),
		"generation":int(p.generation),"published_generation":int(s.physics_world_generation),
		"native_generation":int(s.last_native_tick_world_generation),"snapshot_serial":int(s.serial),"world_revision":int(s.simulation_world_revision),
		"render_revision":int(s.world_revision),"render_tick":int(s.render_tick_index),
		"render_serial":int(s.render_snapshot_serial),"render_generation":int(s.render_world_generation),
		"native_started_usec":int(s.last_native_tick_started_usec),"native_completed_usec":int(s.last_native_tick_completed_usec),
		"native_lateness_usec":int(s.last_native_tick_lateness_usec),"native_body_sample":int(s.last_native_tick_body_sample),
		"worker_handoff_usec":int(s.worker_handoff_usec),"native_ms":float(s.simulation_time_ms),
		"worker_step_ms":float(s.worker_step_time_ms),"snapshot_copy_ms":float(s.snapshot_copy_time_ms),
		"render_exchange_ms":float(s.render_exchange_time_ms),"hard_surface_packet_ms":float(s.hard_surface_packet_time_ms),
		"snapshot_publication_ms":float(s.snapshot_publication_time_ms),"worker_overruns":int(s.worker_overruns),
		"visited_cells":int(s.scanned_last_tick),"scheduled_jobs":int(s.scheduler_jobs_last_tick),
		"eligible_cores":int(s.eligible_blocks_last_tick),"moves":int(s.moves_last_tick),
		"paused":host.paused,"step_pending":bench.step_pending,"pacing":pacing,"sample_idle":idle,
		"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
		"physics_frame":Engine.get_physics_frames(),"main_process_usec":int(host._foundation_process_usec),
		"main_material_usec":int(host._foundation_material_usec),"main_shader_usec":int(host._foundation_shader_usec),
		"last_upload_ms":float(host.upload_time_ms),"process_monitor_seconds":Performance.get_monitor(Performance.TIME_PROCESS),
		"physics_monitor_seconds":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"memory_static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
		"domain_active":domain.active,"domain_mask":domain.absent_families,
		"domain_owner_supported":host._palette_domain_owner_supported(),
		"worker_failed":worker.has_failed()}
	row.observer_read_usec = Time.get_ticks_usec()-began
	return row

func _drain_cadence(finished: bool, reason: String) -> void:
	var began := Time.get_ticks_usec()
	var packet: Dictionary = worker.finish_render_cadence_trace() if finished else worker.take_render_cadence_events()
	var row := {"schema":"cybersand.completion005.running-cadence.v1","source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_digest,"original_fixture_sha256":_fixture_digest,"index":_write_index,
		"window":_window,"requested_first_tick":START_TICKS[_window],"actual_first_tick":_window_first_tick,
		"window_ticks":WINDOW_TICKS,"finished":finished,"reason":reason,"trace":packet,"frames":_frame_rows,
		"original_acceptance":false,"physical_acceptance":false}
	if _cadence_file!=null:
		_cadence_file.store_line(JSON.stringify(row))
		_cadence_file.flush()
	print("CYBERSAND_RUNNING_CADENCE_DRAIN ",JSON.stringify({"index":_write_index,"window":_window,
		"finished":finished,"events":packet.events.size(),"frames":_frame_rows.size(),"dropped":packet.dropped,
		"observer_drain_write_usec":Time.get_ticks_usec()-began}))
	_frame_rows = []
	_write_index += 1
	_last_drain_usec = Time.get_ticks_usec()
	if finished:
		_window_active = false
		_window += 1

func progress_observation(phase: String, force: bool = false) -> void:
	super.progress_observation(phase,force)
	if _window>=START_TICKS.size() or host==null or worker==null: return
	var tick := int(host.latest_snapshot.tick_index)
	if not _window_active:
		if phase!="growth" or tick<START_TICKS[_window]: return
		if not worker.begin_render_cadence_trace():
			print("CYBERSAND_RUNNING_CADENCE_REFUSAL existing trace")
			_window = START_TICKS.size()
			return
		_window_active = true
		_window_first_tick = int(worker.paint_state().tick)
		_last_drain_usec = Time.get_ticks_usec()
		_last_frame = -1
	if _last_frame!=Engine.get_process_frames():
		_frame_rows.append(_sample_cadence())
		_last_frame = Engine.get_process_frames()
	var finished := phase!="growth" or int(worker.paint_state().tick)>=_window_first_tick+WINDOW_TICKS
	if finished or Time.get_ticks_usec()-_last_drain_usec>=2000000:
		_drain_cadence(finished,"original_growth_window_reached" if finished else "bounded_drain")

func exercise() -> bool:
	var result := await super.exercise()
	if _window_active: _drain_cadence(true,"original_exercise_ended")
	print("CYBERSAND_RUNNING_CADENCE_COMPLETE ",JSON.stringify({"windows":_window,"original_exercise_ok":result,
		"original_acceptance":false,"physical_acceptance":false}))
	return result
