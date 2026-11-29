extends SceneTree
## Explicit finite diagnostic only. Ordinary netgraph has no disk recording.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var ui: Control
var output: String = ""
var workload: String = "ordinary"
var enabled: bool = false
var separated: bool = false
var blueprint_enabled: bool = false
var duration: float = 12.0
var checks: int = 0
var failures: Array[String] = []
var result: Dictionary = {}
const NATIVE_WORKERS: int = 2
const WARMUP_SECONDS: float = 3.0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): output = argument.trim_prefix("--wb-evidence=")
		elif argument.begins_with("--wb-workload="): workload = argument.trim_prefix("--wb-workload=")
		elif argument == "--wb-overlay=on": enabled = true
		elif argument == "--wb-separated": separated = true
		elif argument == "--wb-blueprint=on": blueprint_enabled = true
		elif argument.begins_with("--wb-duration="): duration = clampf(argument.trim_prefix("--wb-duration=").to_float(), 4.0, 60.0)
	_run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WB_NETGRAPH_MEASURE: " + label)
	return ok

func until(predicate: Callable, limit: int = 90000) -> bool:
	var deadline: int = Time.get_ticks_msec() + limit
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.latest_snapshot != null and host.latest_snapshot.simulation_failed: return false
		await process_frame
	return false

func ready() -> bool:
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() and host._pending_physical_candidate == null \
		and host.latest_snapshot != null and host.last_uploaded_revision >= 0 \
		and host.last_uploaded_world_generation == host.latest_snapshot.physics_world_generation \
		and (host.physical_actor_session == null or host._physical_terrain_ready)

func _run() -> void:
	if not check(DisplayServer.get_name() != "headless", "measurement requires actual graphical renderer"):
		await finish()
		return
	if not check(workload in ["ordinary", "actors"], "registered workload"):
		await finish()
		return
	Engine.max_fps = 60
	# The same existing constructor setting is used in every fresh process.
	# This finite diagnostic does not change an owner preference or runtime.
	ProjectSettings.set_setting("cybersand/native_worker_threads", NATIVE_WORKERS)
	root.size = Vector2i(1280, 800)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not check(await until(ready), "ordinary native Workbench startup"):
		await finish()
		return
	ui = host.shared_workbench
	if not check(ui.get("netgraph") != null, "integrated netgraph available"):
		await finish()
		return
	var policy := PackedInt32Array(ui.applied.liquid_policy)
	var setup := Setup.water_evaluation(policy) if workload == "ordinary" else Setup.mixed_actor_workshop(policy)
	if workload == "ordinary":
		setup.actors = []
		setup.selected = 0
		setup.next_id = 1
	# Actor-free replacement has no new Rapier epoch. Native World generation,
	# ready owner admission and the matching uploaded generation bind both routes.
	var generation: int = host.latest_snapshot.physics_world_generation
	if not check(ui.apply(setup, false, 0, false, false, {}, {}, false), "same authored workload admitted") \
			or not check(await until(func() -> bool: return ready() and host.latest_snapshot.physics_world_generation > generation), "fresh native workload installed"):
		await finish()
		return
	ui.set_camera(2)
	var workspace: Variant = ui.get("workspace_layout")
	var blueprint: Variant = workspace.blueprint if is_instance_valid(workspace) else null
	if is_instance_valid(blueprint):
		blueprint.set_enabled(blueprint_enabled)
	elif not check(not blueprint_enabled, "optional blueprint implementation is available when requested"):
		await finish()
		return
	ui.netgraph.set_expanded(false)
	ui.netgraph.set_enabled(enabled)
	# Frame-rate cap, native clock and camera are identical for each pair.
	# Only the explicit separation control changes the already accepted UI clock.
	if separated:
		host.engine_lab_wait_native_sample = false
		ui.engine_lab._widgets["wait_sample"].button_pressed = false
		ui.engine_lab._widgets["sample_wake"].button_pressed = false
		ui.engine_lab._widgets["pixel"].value = 2
	var pacing: Dictionary = host.simulation_worker.engine_lab_pixel_pacing()
	check(int(pacing.target_hz) == (2 if separated else 60), "registered native cadence target installed")
	check(not separated or not bool(pacing.sample_wake), "separation control disables early sample wake")
	check(host.latest_snapshot.backend_name == "native-phased", "actual native backend installed")
	check(host.latest_snapshot.native_worker_request == NATIVE_WORKERS, "fixed native worker request installed")
	host.paused = false
	host.update_worker_frame_state()
	var warmup_end: int = Time.get_ticks_usec() + int(WARMUP_SECONDS * 1000000.0)
	while Time.get_ticks_usec() < warmup_end: await process_frame
	var observer_start: Dictionary = ui.netgraph.diagnostic_snapshot()
	var first: int = Time.get_ticks_usec()
	var first_unix: float = Time.get_unix_time_from_system()
	var previous: int = first
	var tick_start: int = host.latest_snapshot.tick_index
	var serial_start: int = host.latest_snapshot.render_snapshot_serial
	var generation_start: int = host.latest_snapshot.physics_world_generation
	var frames := PackedFloat64Array()
	var observations: Array = []
	var last_observation: int = first
	var injected: bool = false
	while float(Time.get_ticks_usec() - first) / 1000000.0 < duration and frames.size() < 20000:
		await process_frame
		var now: int = Time.get_ticks_usec()
		frames.append(float(now - previous) / 1000.0)
		previous = now
		if now - last_observation >= 200000:
			observations.append({"elapsed_ms":float(now - first) / 1000.0, "tick":host.latest_snapshot.tick_index,
				"material_serial":host.latest_snapshot.render_snapshot_serial,
				"tick_ms":host.latest_snapshot.simulation_time_ms,
				# The matched arms perform identical measurement work. Only the
				# separate non-performance control copies the displayed trace.
				"netgraph":ui.netgraph.model.latest.duplicate() if separated else {}})
			last_observation = now
		if separated and not injected and now - first > 1500000:
			# A single deliberate main-thread stall tests the real frame peak trace.
			OS.delay_msec(80)
			injected = true
	var ended: int = Time.get_ticks_usec()
	var ended_unix: float = Time.get_unix_time_from_system()
	var tick_end: int = host.latest_snapshot.tick_index
	var serial_end: int = host.latest_snapshot.render_snapshot_serial
	var observer_end: Dictionary = ui.netgraph.diagnostic_snapshot()
	var body_count: int = host.physical_actor_session.bridge._bodies.size() if host.physical_actor_session != null else 0
	var actual_window: Vector2i = root.size
	var engine_info: Dictionary = Engine.get_version_info()
	var engine_identity: String = "%d.%d" % [engine_info.major, engine_info.minor]
	if int(engine_info.patch) > 0: engine_identity += ".%d" % engine_info.patch
	engine_identity += ".%s.%s.%s" % [engine_info.status, engine_info.build, str(engine_info.hash).left(9)]
	result = {"schema":"wb-netgraph-matched-window-v1", "source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"engine":engine_identity, "engine_description":engine_info.string, "platform":OS.get_name(), "display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(), "adapter":RenderingServer.get_video_adapter_name(),
		"overlay":enabled, "workload":workload, "separated":separated, "blueprint":blueprint_enabled,
		"blueprint_statistics":blueprint.statistics() if is_instance_valid(blueprint) else {},
		"setup_sha256":JSON.stringify(setup).sha256_text(), "extent":[host.world_extent.x, host.world_extent.y],
		"camera_origin":[host.camera_origin.x, host.camera_origin.y], "camera_size":[host.current_view_size.x, host.current_view_size.y],
		"viewport":[actual_window.x, actual_window.y], "actors":ui.applied.actors.size(), "bodies":body_count,
		"settings":{"frame_cap":Engine.max_fps,"native_workers_requested":host.latest_snapshot.native_worker_request,
			"native_worker_capacity":host.latest_snapshot.scheduler_thread_capacity_hint,
			"native_pixel_target_hz":pacing.target_hz,"native_sample_wake":pacing.sample_wake,
			"physics_ticks_per_second":Engine.physics_ticks_per_second,
			"rapier_waits_for_native_sample":host.engine_lab_wait_native_sample,
			"material_target_hz":host.render_snapshot_hz,"warmup_seconds":WARMUP_SECONDS,
			"requested_measurement_seconds":duration},
		"measurement_started_unix_seconds":first_unix, "measurement_ended_unix_seconds":ended_unix,
		"elapsed_seconds":float(ended - first) / 1000000.0, "frame_intervals_ms":Array(frames),
		"world_generation_start":generation_start,"world_generation_end":host.latest_snapshot.physics_world_generation,
		"native_tick_start":tick_start, "native_tick_end":tick_end,
		"material_serial_start":serial_start, "material_serial_end":serial_end,
		"godot_static_bytes":OS.get_static_memory_usage(), "observer_start":observer_start, "observer_end":observer_end,
		"observations":observations, "single_injected_stall_ms":80 if injected else 0,
		"scope":"Main callback wall intervals and observed completed native ticks; software hosted graphics, not physical display cadence"}
	check(not host.simulation_worker.has_failed(), "native owner remains healthy")
	check(generation_start == host.latest_snapshot.physics_world_generation, "measured window retains one native World generation")
	if blueprint_enabled:
		check(bool(result.blueprint_statistics.get("effective", false)), "blueprint is actually drawing in the pilot")
	check(frames.size() > 5 and tick_end > tick_start, "render callbacks and semantic native steps both advance")
	if enabled:
		check(observer_end.sampling_calls > observer_start.sampling_calls and observer_end.draw_calls > observer_start.draw_calls,
			"integrated overlay samples and draws during native play")
		check(observer_end.history_size <= observer_end.history_capacity, "history remains bounded")
		check(ui.netgraph.model.latest.native_steps_per_second >= 0.0, "native rate is observable from actual accepted snapshot")
		check(ui.netgraph.model.latest.actors == ui.applied.actors.size() and ui.netgraph.model.latest.bodies == body_count,
			"actual actor/body counts match owned session")
	else:
		check(observer_end.processing_calls == 0 and observer_end.sampling_calls == 0 and observer_end.draw_calls == 0,
			"disabled overlay has no sampling, process or draw work")
	if separated:
		var seconds: float = result.elapsed_seconds
		check(float(frames.size()) / seconds > 4.0 * float(tick_end - tick_start) / seconds,
			"native2Hz and render callbacks demonstrably separated")
		var peak: float = 0.0
		for row: Dictionary in observations:
			peak = maxf(peak, float(row.netgraph.get("frame_peak_ms", 0.0)))
		check(peak >= 75.0, "real injected stall appears in netgraph frame peak")
	host.paused = true
	host.update_worker_frame_state()
	check(await until(func() -> bool: return host.latest_snapshot.paused, 10000), "native owner acknowledges pause")
	if enabled:
		ui.netgraph.sample_now()
		check(ui.netgraph.model.latest.state == "PAUSE", "actual pause state is reported")
		var paused_tick: int = host.latest_snapshot.tick_index
		check(ui.step_once(), "ordinary single step admitted")
		check(await until(func() -> bool: return host.latest_snapshot.tick_index > paused_tick and not ui.step_pending, 10000),
			"ordinary single step completes while overlay is on")
		ui.netgraph.sample_now()
		check(ui.netgraph.model.latest.state == "PAUSE", "single-step returns to pause")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("workload.png")) == OK, "actual workload framebuffer captured")
	await finish()

func finish() -> void:
	result.checks = checks
	result.failures = failures
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("measurement.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(result, "  ") + "\n")
			file.close()
		else: failures.append("Cannot write measurement evidence")
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	print("WB_NETGRAPH_MEASUREMENT ", JSON.stringify({"checks":checks, "failures":failures, "workload":workload, "overlay":enabled}))
	quit(0 if failures.is_empty() else 1)
