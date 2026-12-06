extends "res://tests/test_architecture_gameplay.gd"
## Observation only: inherit every original route, control, predicate and deadline.
## No shader, renderer, pacing, native-worker or physical-owner setting changes.

var _recovery_next_report_usec: int = 0
var _recovery_last_world: int = -1
var _recovery_last_tick: int = -1
var _recovery_samples: int = 0
var _recovery_native_sum_usec: int = 0
var _recovery_native_max_usec: int = 0
var _recovery_worker_sum_usec: int = 0
var _recovery_worker_max_usec: int = 0


func native_tick() -> int:
	var tick: int = super.native_tick()
	if host == null or host.simulation_worker == null:
		return tick
	var snapshot: RefCounted = host.simulation_worker.take_latest_snapshot(0)
	if snapshot == null:
		return tick
	var world: int = snapshot.last_native_tick_world_generation
	var observed_tick: int = snapshot.tick_index
	if world != _recovery_last_world or observed_tick != _recovery_last_tick:
		_recovery_last_world = world
		_recovery_last_tick = observed_tick
		var native_usec: int = snapshot.last_native_tick_completed_usec - snapshot.last_native_tick_started_usec
		if snapshot.last_native_tick_started_usec >= 0 and native_usec >= 0:
			_recovery_samples += 1
			_recovery_native_sum_usec += native_usec
			_recovery_native_max_usec = maxi(_recovery_native_max_usec, native_usec)
			var worker_usec: int = roundi(snapshot.worker_step_time_ms * 1000.0)
			_recovery_worker_sum_usec += worker_usec
			_recovery_worker_max_usec = maxi(_recovery_worker_max_usec, worker_usec)
	var now_usec: int = Time.get_ticks_usec()
	if now_usec < _recovery_next_report_usec:
		return tick
	_recovery_next_report_usec = now_usec + 10000000
	var row: Dictionary = {
		"time_usec": now_usec, "world_generation": world, "native_tick": observed_tick,
		"actor_tick": host.physical_actor_session.tick if host.physical_actor_session != null else -1,
		"process_frames": Engine.get_process_frames(), "physics_frames": Engine.get_physics_frames(),
		"drawn_frames": Engine.get_frames_drawn(), "paused": host.paused,
		"frame_time_ms": host.frame_time_ms,
		"frame_duration_seconds": Performance.get_monitor(Performance.TIME_PROCESS),
		"physics_frame_duration_seconds": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"observed_native_completions": _recovery_samples,
		"native_sample_mean_usec": float(_recovery_native_sum_usec) / maxi(1, _recovery_samples),
		"native_sample_max_usec": _recovery_native_max_usec,
		"worker_sample_mean_usec": float(_recovery_worker_sum_usec) / maxi(1, _recovery_samples),
		"worker_sample_max_usec": _recovery_worker_max_usec,
		"native_scheduler_lateness_usec": snapshot.last_native_tick_lateness_usec,
		"render_tick": snapshot.render_tick_index, "uploaded_serial": host.last_uploaded_render_snapshot_serial,
		"native_render_serial": snapshot.render_snapshot_serial,
		"physics_handoff_usec": snapshot.physics_handoff_usec,
		"native_completed_usec": snapshot.last_native_tick_completed_usec,
		"pending_hard_chunks": host.rapier_bridge.pending_hard_surface_chunks(),
		"last_collider_ms": host.rapier_bridge.last_hard_surface_build_time_ms(),
		"foundation_main_callback_usec": host._foundation_process_usec,
		"foundation_material_consumption_usec": host._foundation_material_usec,
		"foundation_shader_parameter_usec": host._foundation_shader_usec,
		"foundation_timing_enabled": host._foundation_timing,
		"foundation_physics_hold_counts": host._foundation_hold_counts.duplicate(),
		"ambient_proof_enabled": host._check_ambient_sources,
		"ambient_sources_absent": host._ambient_sources_absent,
		"ambient_bounds_valid": host._ambient_bounds_valid,
		"ambient_source_bounds": str(host._ambient_source_bounds),
		"render_channels": host.render_channels,
		"snapshot_blend": host.world_shader.get_shader_parameter("snapshot_blend") if host.world_shader != null else -1.0,
		"native_rendezvous": host.native_rendezvous_status(),
		"frame_error": str(host.get("_workbench_frame_error")),
		"scope": "Sampled immutable publication, prior main callback elapsed intervals and frame counters; no GPU-completion claim"
	}
	print("CUMULATIVE_ARCHITECTURE_OBSERVATION ", JSON.stringify(row))
	_recovery_samples = 0
	_recovery_native_sum_usec = 0
	_recovery_native_max_usec = 0
	_recovery_worker_sum_usec = 0
	_recovery_worker_max_usec = 0
	return tick
