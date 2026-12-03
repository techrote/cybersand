extends "res://tests/measure_workbench_netgraph.gd"
## Newly registered continuous protocol; historical external driver unavailable.
## No duration override, synthetic history, external request or native edit loop.
const PHASES := [{"mode":"laboratory", "seconds":720}, {"mode":"off", "seconds":120}, {"mode":"compact", "seconds":360}]
const PERIOD_USEC: int = 10000000
const MAX_RECORDS: int = 128
const WARMUP_LIMIT_USEC: int = 300000000
var observations: Array[Dictionary] = []
var record_file: FileAccess
var generation: int = -1
var physical_epoch: int = -1
var host_exit_seen: bool = false

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="):
			output = argument.trim_prefix("--wb-evidence=")
	_run_continuous.call_deferred()

func _healthy() -> bool:
	return is_instance_valid(host) and host.latest_snapshot != null \
		and not host.latest_snapshot.simulation_failed and not host.simulation_worker.has_failed() \
		and host._workbench_frame_error.is_empty() and not host.paused \
		and host.latest_snapshot.physics_world_generation == generation \
		and host._physical_epoch == physical_epoch and host.physical_actor_session != null

func _full_history() -> bool:
	return ui.netgraph.model._count == 96 and ui.netgraph.model._frame_count == 512

func _callback_history() -> Dictionary:
	var model: RefCounted = ui.netgraph.model
	var times := PackedInt64Array()
	var intervals := PackedFloat64Array()
	for offset: int in range(model._frame_count):
		var slot: int = posmod(model._frame_next - model._frame_count + offset, 512)
		times.append(model._frame_times[slot])
		intervals.append(model._frame_intervals[slot])
	return {"times_usec":Array(times), "intervals_ms":Array(intervals)}

func _snapshot(phase: int, kind: String, started: int, nominal_usec: int = 0) -> Dictionary:
	var now: int = Time.get_ticks_usec()
	var model: RefCounted = ui.netgraph.model
	var history: Dictionary = model.history()
	var frame_count: int = model._frame_count
	var first_slot: int = posmod(model._frame_next - frame_count, 512)
	var last_slot: int = posmod(model._frame_next - 1, 512)
	return {"phase":phase, "kind":kind, "monotonic_usec":now,
		"phase_elapsed_usec":now - started, "nominal_phase_usec":nominal_usec,
		"mode":ui.netgraph.presentation_mode(), "healthy":_healthy(),
		"native_tick":host.latest_snapshot.tick_index, "physical_step":host.physical_actor_session.tick,
		"material_serial":host.latest_snapshot.render_snapshot_serial,
		"world_generation":host.latest_snapshot.physics_world_generation, "physical_epoch":host._physical_epoch,
		"actors":ui.applied.actors.size(), "bodies":host.physical_actor_session.bridge._bodies.size(),
		"godot_static_bytes":OS.get_static_memory_usage(), "observer":ui.netgraph.diagnostic_snapshot(),
		"owner_history_usec":Array(history.times_usec),
		"callback_history_first_usec":int(model._frame_times[first_slot]) if frame_count > 0 else -1,
		"callback_history_last_usec":int(model._frame_times[last_slot]) if frame_count > 0 else -1}

func _record(row: Dictionary) -> bool:
	if not check(observations.size() < MAX_RECORDS, "bounded continuous record capacity"):
		return false
	var previous: Dictionary = observations[-1] if not observations.is_empty() else {}
	observations.append(row)
	record_file.store_line(JSON.stringify(row))
	record_file.flush()
	var stored: bool = check(record_file.get_error() == OK, "continuous record was stored")
	if not previous.is_empty() and int(previous.phase) == int(row.phase):
		stored = check(int(row.native_tick) > int(previous.native_tick)
			and int(row.physical_step) > int(previous.physical_step),
			"native and physical owners advance at every continuous observation") and stored
	return stored

func _save_checkpoint() -> void:
	result.checks = checks
	result.failures = failures.duplicate()
	result.observations = observations
	var file := FileAccess.open(output.path_join("continuous.json"), FileAccess.WRITE)
	if file == null:
		check(false, "continuous checkpoint opened")
		return
	file.store_string(JSON.stringify(result, "  ") + "\n")
	file.close()

func _run_phase(index: int) -> bool:
	var phase: Dictionary = PHASES[index]
	ui.netgraph.set_presentation_mode(phase.mode)
	await process_frame
	if not check(_healthy() and ui.netgraph.presentation_mode() == phase.mode, "phase entered through ordinary mode control"):
		return false
	var started: int = Time.get_ticks_usec()
	if index == 0 and not check(started >= int(result.warmup.ended_usec), "timed Laboratory starts after completed warmup"):
		return false
	var deadline: int = started + int(phase.seconds) * 1000000
	var next_record: int = started + PERIOD_USEC
	var first: Dictionary = _snapshot(index, "start", started)
	if not _record(first): return false
	var callbacks: int = 0
	var missed: int = 0
	while Time.get_ticks_usec() < deadline:
		await process_frame
		callbacks += 1
		var now: int = Time.get_ticks_usec()
		if now >= deadline: break
		if now >= next_record:
			var skipped: int = int((now - next_record) / PERIOD_USEC)
			missed += skipped
			var row: Dictionary = _snapshot(index, "periodic", started, next_record - started)
			row.missed_prior_intervals = skipped
			if not _record(row) or not check(bool(row.healthy), "cached owners healthy at periodic observation"):
				return false
			next_record += (skipped + 1) * PERIOD_USEC
			_save_checkpoint()
	var last: Dictionary = _snapshot(index, "end", started, int(phase.seconds) * 1000000)
	if not _record(last): return false
	var summary := {"index":index, "mode":phase.mode, "requested_seconds":phase.seconds,
		"started_usec":started, "ended_usec":last.monotonic_usec,
		"elapsed_usec":int(last.monotonic_usec) - started, "callbacks":callbacks,
		"missed_record_intervals":missed, "start":first, "end":last}
	# Detached, chronological endpoint copies preserve the actual complete rings.
	# These are explicit evidence work after the phase endpoint, not native reads.
	summary.owner_history = ui.netgraph.model.history()
	summary.callback_history = _callback_history()
	result.phases.append(summary)
	check(int(summary.elapsed_usec) >= int(phase.seconds) * 1000000, "full registered phase duration executed")
	check(missed == 0, "no ten-second observation interval was skipped")
	check(bool(last.healthy) and int(last.native_tick) > int(first.native_tick)
		and int(last.physical_step) > int(first.physical_step), "native and physical owners advance in the same World")
	if phase.mode == "off":
		check(last.observer.processing_calls == 0 and last.observer.sampling_calls == 0
			and last.observer.draw_calls == 0 and last.observer.presentation_calls == 0,
			"Off has no scheduled NetGraph processing acquisition presentation or draw")
		check(last.observer.history_size == 0 and last.observer.frame_history_size == 0, "Off does not refill diagnostic histories")
	else:
		check(_full_history() and last.owner_history_usec.size() == 96, "enabled phase ends with full actual owner and callback histories")
		check(int(last.owner_history_usec[-1]) - int(last.owner_history_usec[0]) >= 19000000, "full owner history spans real observation time")
		check(last.observer.sampling_calls > first.observer.sampling_calls and last.observer.draw_calls > first.observer.draw_calls,
			"enabled observer samples and draws during continuous native play")
	_save_checkpoint()
	return failures.is_empty()

func _run_continuous() -> void:
	result = {"schema":"workbench-netgraph-continuous-v1", "source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"registration_sha256":OS.get_environment("CYBERSAND_NETGRAPH_CONTINUOUS_REGISTRATION_SHA256"),
		"historical_driver_byte_equivalence":false, "phases":[], "completed":false,
		"scope":"Newly registered 1200-second continuous actor workshop; no matched performance or physical-display claim"}
	if not check(not output.is_empty(), "fresh evidence path supplied"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	record_file = FileAccess.open(output.path_join("observations.jsonl"), FileAccess.WRITE)
	if not check(record_file != null, "bounded continuous record opened"):
		await _finish_continuous()
		return
	if not check(DisplayServer.get_name() != "headless", "actual graphical Compatibility execution"):
		await _finish_continuous()
		return
	Engine.max_fps = 60
	ProjectSettings.set_setting("cybersand/native_worker_threads", NATIVE_WORKERS)
	root.size = Vector2i(1280, 800)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not check(await until(ready), "ordinary native Workbench startup"):
		await _finish_continuous()
		return
	ui = host.shared_workbench
	if not check(ui.get("netgraph") != null, "integrated NetGraph available"):
		await _finish_continuous()
		return
	var setup := Setup.mixed_actor_workshop(PackedInt32Array(ui.applied.liquid_policy))
	var previous_generation: int = host.latest_snapshot.physics_world_generation
	if not check(ui.apply(setup, false, 0, false, false, {}, {}, false), "original actor workshop admitted") \
			or not check(await until(func() -> bool: return ready() and host.latest_snapshot.physics_world_generation > previous_generation), "fresh native actor workshop installed"):
		await _finish_continuous()
		return
	ui.set_camera(2)
	ui.workspace_layout.blueprint.set_enabled(false)
	ui.netgraph.set_presentation_mode("laboratory")
	generation = host.latest_snapshot.physics_world_generation
	physical_epoch = host._physical_epoch
	var pacing: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	check(int(pacing.target_hz) == 60 and bool(pacing.sample_wake), "original native cadence and sample wake preserved")
	check(host.latest_snapshot.backend_name == "native-phased" and host.latest_snapshot.native_worker_request == 2, "actual native backend and original worker request")
	check(host.engine_lab_wait_native_sample and Engine.physics_ticks_per_second == 60 and host.render_snapshot_hz == 60, "original mechanical and publication pacing preserved")
	check(host.world_extent == Vector2i(1024, 512) and ui.applied.actors.size() == 6
		and host.physical_actor_session.bridge._bodies.size() == 24, "original six-actor 24-body workshop population")
	if not check(host.paused and ui.toggle_pause() and not host.paused, "ordinary Play resumes the admitted actor workshop"):
		await _finish_continuous()
		return
	result.setup_sha256 = JSON.stringify(setup).sha256_text()
	result.settings = {"frame_cap":60, "native_workers_requested":2, "native_pixel_target_hz":pacing.target_hz,
		"native_sample_wake":pacing.sample_wake, "physics_ticks_per_second":Engine.physics_ticks_per_second,
		"rapier_waits_for_native_sample":host.engine_lab_wait_native_sample, "material_target_hz":host.render_snapshot_hz,
		"extent":[host.world_extent.x, host.world_extent.y], "actors":6, "bodies":24, "blueprint":false,
		"viewport":[root.size.x,root.size.y], "camera_mode":2}
	result.engine = Engine.get_version_info()
	result.platform = OS.get_name()
	result.display = DisplayServer.get_name()
	result.renderer = RenderingServer.get_current_rendering_driver_name()
	result.adapter = RenderingServer.get_video_adapter_name()
	if not failures.is_empty():
		await _finish_continuous()
		return
	var warmup_started: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - warmup_started < WARMUP_LIMIT_USEC:
		if Time.get_ticks_usec() - warmup_started >= int(WARMUP_SECONDS * 1000000.0) and _full_history(): break
		await process_frame
		if not _healthy(): break
	result.warmup = {"started_usec":warmup_started, "ended_usec":Time.get_ticks_usec(), "minimum_seconds":WARMUP_SECONDS,
		"limit_usec":WARMUP_LIMIT_USEC, "owner_count":ui.netgraph.model._count, "callback_count":ui.netgraph.model._frame_count}
	var warmup_elapsed: int = int(result.warmup.ended_usec) - warmup_started
	if not check(_healthy() and _full_history() and warmup_elapsed >= int(WARMUP_SECONDS * 1000000.0)
		and warmup_elapsed <= WARMUP_LIMIT_USEC, "real owner96 and callback512 histories fill within the registered 60-to-300-second warmup"):
		await _finish_continuous()
		return
	await RenderingServer.frame_post_draw
	if not check(root.get_texture().get_image().save_png(output.path_join("laboratory-start.png")) == OK, "actual Laboratory start captured"):
		await _finish_continuous()
		return
	_save_checkpoint()
	for index: int in range(PHASES.size()):
		if not await _run_phase(index):
			await _finish_continuous()
			return
	check(_full_history(), "final Compact callback ring and owner history remain full")
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join("compact-complete.png")) == OK, "actual full-duration Compact completion captured")
	result.completed = failures.is_empty() and result.phases.size() == 3
	await _finish_continuous()

func _finish_continuous() -> void:
	if record_file != null: record_file.close()
	var worker: RefCounted = null
	if is_instance_valid(host):
		worker = host.simulation_worker
		host.tree_exited.connect(func() -> void: host_exit_seen = true, CONNECT_ONE_SHOT)
		host.queue_free()
		await process_frame
		await process_frame
	result.shutdown = {"host_tree_exited":host_exit_seen, "host_freed":not is_instance_valid(host),
		"native_thread_stopped":worker == null or not worker._thread.is_started()}
	if bool(result.get("completed", false)):
		check(host_exit_seen and not is_instance_valid(host) and not worker._thread.is_started(), "normal application teardown releases the host and joins the native worker")
	_save_checkpoint()
	print("WB_NETGRAPH_CONTINUOUS ", JSON.stringify({"checks":checks, "failures":failures, "completed":result.get("completed", false), "phases":result.phases.size()}))
	quit(0 if failures.is_empty() and bool(result.get("completed", false)) else 1)
