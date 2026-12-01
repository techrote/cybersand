extends SceneTree
## Explicit finite diagnostic only. Ordinary netgraph has no disk recording.
const Setup = preload("res://scripts/workbench_setup.gd")
var host: Control
var ui: Control
var output: String = ""
var workload: String = "ordinary"
var enabled: bool = false
var presentation_mode: String = "compact"
var separated: bool = false
var blueprint_enabled: bool = false
var duration: float = 12.0
var checks: int = 0
var failures: Array[String] = []
var result: Dictionary = {}
var source_rearms: Array[int] = []
var source_last_request_usec: int = -1
const NATIVE_WORKERS: int = 2
const WARMUP_SECONDS: float = 60.0

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): output = argument.trim_prefix("--wb-evidence=")
		elif argument.begins_with("--wb-workload="): workload = argument.trim_prefix("--wb-workload=")
		elif argument == "--wb-overlay=on": enabled = true
		elif argument.begins_with("--wb-mode="): presentation_mode = argument.trim_prefix("--wb-mode=")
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
		if is_instance_valid(host) and not host._workbench_frame_error.is_empty(): return false
		await process_frame
	return false

func ready() -> bool:
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() and host._pending_physical_candidate == null \
		and host.latest_snapshot != null and host.last_uploaded_revision >= 0 \
		and host.last_uploaded_world_generation == host.latest_snapshot.physics_world_generation \
		and (host.physical_actor_session == null or host._physical_terrain_ready)

func source_receipt() -> Dictionary:
	return host.latest_snapshot.lab_context.get("workbench_source", {}) if host.latest_snapshot != null else {}

func service_registered_source() -> void:
	if workload != "active_publication": return
	var receipt: Dictionary = source_receipt()
	var now: int = Time.get_ticks_usec()
	if not bool(receipt.get("armed", false)) or bool(receipt.get("stream_enabled", false)):
		return
	# The existing source is intentionally capped at 600 native ticks. Re-arm
	# only through its ordinary control, and disclose every finite request.
	if source_last_request_usec >= 0 and now - source_last_request_usec < 1000000:
		return
	if source_rearms.size() >= 64:
		check(false, "registered source rearm capacity exceeded")
		return
	source_last_request_usec = now
	if check(ui.stream(true), "existing capped source accepts a registered rearm"):
		source_rearms.append(now)

func _run() -> void:
	if not check(DisplayServer.get_name() != "headless", "measurement requires actual graphical renderer"):
		await finish()
		return
	if not check(workload in ["ordinary", "actors", "paused_small", "large2048", "active_publication"], "registered workload"):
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
	if workload in ["paused_small", "large2048", "active_publication"]:
		setup = Setup.fresh(policy, Vector2i(2048, 2048) if workload == "large2048" else Vector2i(512, 512))
		if workload == "large2048":
			setup.edits = [[64,64,512,512,Setup.WATER], [0,2000,2048,8,Setup.WALL]]
		elif workload == "active_publication":
			setup.edits = [[0,504,512,8,Setup.WALL]]
			setup.source = [254,24,Setup.SAND]
	if workload != "actors":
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
	if enabled:
		ui.netgraph.set_presentation_mode(presentation_mode)
	else:
		ui.netgraph.set_enabled(false)
	check(ui.netgraph.presentation_mode() == (presentation_mode if enabled else "off"), "registered presentation mode installed")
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
	if workload != "paused_small":
		if not check(host.paused and ui.toggle_pause() and not host.paused, "ordinary Play control resumes the admitted workload"):
			await finish()
			return
	else:
		check(host.paused, "paused survey retains the ordinary paused start")
	if workload == "active_publication":
		if not check(await until(func() -> bool: return bool(source_receipt().get("armed", false))), "copied owner receipt confirms configured source"):
			await finish()
			return
		service_registered_source()
	var warmup_started: int = Time.get_ticks_usec()
	var warmup_end: int = warmup_started + int(WARMUP_SECONDS * 1000000.0)
	while Time.get_ticks_usec() < warmup_end:
		await process_frame
		service_registered_source()
	var observer_start: Dictionary = ui.netgraph.diagnostic_snapshot()
	# Observe the actual ring outside the measured interval. A fixed wait alone
	# does not prove that a slow graphical host has filled the 96-entry history.
	var history_start: PackedInt64Array = ui.netgraph.model.history().times_usec
	var source_start: Dictionary = source_receipt().duplicate(true)
	var first: int = Time.get_ticks_usec()
	var first_unix: float = Time.get_unix_time_from_system()
	var previous: int = first
	var tick_start: int = host.latest_snapshot.tick_index
	var serial_start: int = host.latest_snapshot.render_snapshot_serial
	var generation_start: int = host.latest_snapshot.physics_world_generation
	var frames := PackedFloat64Array()
	# Read the existing cumulative counters once per measured callback in both
	# arms. No new timers or history snapshots in the production observer.
	var observer_regions_usec := PackedInt64Array()
	var previous_observer_usec: int = int(observer_start.processing_cpu_usec) + int(observer_start.draw_submission_cpu_usec)
	var physics_start: int = host.physical_actor_session.tick if host.physical_actor_session != null else -1
	var observations: Array = []
	var last_observation: int = first
	var injected: bool = false
	while float(Time.get_ticks_usec() - first) / 1000000.0 < duration and frames.size() < 20000:
		await process_frame
		var now: int = Time.get_ticks_usec()
		service_registered_source()
		frames.append(float(now - previous) / 1000.0)
		previous = now
		var observer_usec: int = ui.netgraph._processing_usec + ui.netgraph._draw_usec
		observer_regions_usec.append(observer_usec - previous_observer_usec)
		previous_observer_usec = observer_usec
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
	var physics_end: int = host.physical_actor_session.tick if host.physical_actor_session != null else -1
	var observer_end: Dictionary = ui.netgraph.diagnostic_snapshot()
	var history_end: PackedInt64Array = ui.netgraph.model.history().times_usec
	var body_count: int = host.physical_actor_session.bridge._bodies.size() if host.physical_actor_session != null else 0
	var actual_window: Vector2i = root.size
	var engine_info: Dictionary = Engine.get_version_info()
	var engine_identity: String = "%d.%d" % [engine_info.major, engine_info.minor]
	if int(engine_info.patch) > 0: engine_identity += ".%d" % engine_info.patch
	engine_identity += ".%s.%s.%s" % [engine_info.status, engine_info.build, str(engine_info.hash).left(9)]
	result = {"schema":"wb-netgraph-matched-window-v2", "source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"engine":engine_identity, "engine_description":engine_info.string, "platform":OS.get_name(), "display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(), "adapter":RenderingServer.get_video_adapter_name(),
		"overlay":enabled, "presentation_mode":presentation_mode if enabled else "off", "workload":workload, "separated":separated, "blueprint":blueprint_enabled,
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
			"requested_measurement_seconds":duration, "measurement_paused":workload == "paused_small",
			"continuous_source":workload == "active_publication"},
		"measurement_started_unix_seconds":first_unix, "measurement_ended_unix_seconds":ended_unix,
		"warmup_started_monotonic_usec":warmup_started,
		"measurement_started_monotonic_usec":first,"measurement_ended_monotonic_usec":ended,
		"warmup_elapsed_seconds":float(first - warmup_started) / 1000000.0,
		"observer_history_start_usec":Array(history_start),"observer_history_end_usec":Array(history_end),
		"elapsed_seconds":float(ended - first) / 1000000.0, "frame_intervals_ms":Array(frames),
		"observer_callback_regions_usec":Array(observer_regions_usec),
		"observer_callback_region_scope":"delta of scheduled processing plus draw submission elapsed-wall counters between process_frame signals; includes zeros; not CPU utilisation or GPU timing",
		"physical_step_start":physics_start, "physical_step_end":physics_end,
		"world_generation_start":generation_start,"world_generation_end":host.latest_snapshot.physics_world_generation,
		"native_tick_start":tick_start, "native_tick_end":tick_end,
		"material_serial_start":serial_start, "material_serial_end":serial_end,
		"source_start":source_start, "source_end":source_receipt().duplicate(true),
		"source_rearms_usec":source_rearms, "source_rearm_scope":"existing 600-native-tick cap preserved; explicit receipt-driven requests in both arms",
		"godot_static_bytes":OS.get_static_memory_usage(), "observer_start":observer_start, "observer_end":observer_end,
		"observations":observations, "single_injected_stall_ms":80 if injected else 0,
		"scope":"Main callback wall intervals and observed completed native ticks; software hosted graphics, not physical display cadence"}
	check(observer_regions_usec.size() == frames.size()
		and previous_observer_usec == int(observer_end.processing_cpu_usec) + int(observer_end.draw_submission_cpu_usec),
		"per-callback elapsed-region witness covers exactly the registered observer counters")
	check(not host.simulation_worker.has_failed(), "native owner remains healthy")
	check(first - warmup_started >= int(WARMUP_SECONDS * 1000000.0), "both arms receive the registered complete warmup")
	check(generation_start == host.latest_snapshot.physics_world_generation, "measured window retains one native World generation")
	if blueprint_enabled:
		check(bool(result.blueprint_statistics.get("effective", false)), "blueprint is actually drawing in the pilot")
	check(frames.size() > 5 and (tick_end == tick_start if workload == "paused_small" else tick_end > tick_start),
		"render callbacks advance and native progression matches the registered active/paused workload")
	if workload == "active_publication":
		check(serial_end > serial_start, "continuous source produces actual material publications during measurement")
		check(int(result.source_end.get("inserted",0)) > int(source_start.get("inserted",0)),
			"copied owner receipts prove actual source insertion during measurement")
	if enabled:
		check(observer_start.history_size == 96 and observer_start.history_capacity == 96 and history_start.size() == 96,
			"measured ON window begins with the complete actual 96-entry history")
		check(history_start.size() == 96 and history_start[-1] - history_start[0] >= 95 * 200000,
			"full history spans actual refresh time rather than synthetic prefill")
		check(observer_end.sampling_calls > observer_start.sampling_calls and observer_end.draw_calls > observer_start.draw_calls,
			"integrated overlay samples and draws during native play")
		check(observer_end.history_size == 96 and observer_end.history_capacity == 96 and history_end.size() == 96,
			"measured ON window ends with the complete bounded history")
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
	if workload == "paused_small":
		# Outside the measured paused window, exercise the ordinary Resume and
		# Pause lifecycle so an old pause boolean cannot satisfy command custody.
		check(ui.toggle_pause() and not host.paused, "paused survey resumes only after measurement")
		check(await until(func() -> bool: return host.latest_snapshot.tick_index > tick_end, 10000),
			"post-measurement Resume completes an actual native tick")
	result.lifecycle_before_pause = lifecycle()
	check(not host.paused and ui.toggle_pause() and host.paused, "ordinary Pause control suspends the installed owners")
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	check(pause_serial > int(result.lifecycle_before_pause.pause_request_serial), "Pause publishes a new owner acknowledgement request")
	# A paused native snapshot can predate the UI pause while Play waits for a
	# body sample. The existing acknowledgement serial fences this exact command.
	var pause_settled: bool = await until(func() -> bool:
		return host.paused and host.latest_snapshot.paused \
			and host.latest_snapshot.physics_world_generation == generation_start \
			and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial", -1)) >= pause_serial \
			and (host.physical_actor_session == null or host.physical_actor_session._suspended), 10000)
	check(pause_settled, "native and physical owners acknowledge this Pause command")
	result.lifecycle_paused = lifecycle()
	if enabled and pause_settled:
		ui.netgraph.sample_now()
		result.lifecycle_paused = lifecycle()
		check(ui.netgraph.model.latest.state == "PAUSE", "actual pause state is reported")
		var paused_tick: int = host.latest_snapshot.tick_index
		var paused_actor_step: int = host.physical_actor_session.tick if host.physical_actor_session != null else -1
		check(ui.step_once(), "ordinary single step admitted")
		var requested_step: int = ui.step_serial
		check(await until(func() -> bool:
			return host.latest_snapshot.tick_index > paused_tick and not ui.step_pending and not ui.step_requested \
				and host.paused and host.latest_snapshot.paused \
				and host.latest_snapshot.physics_world_generation == generation_start \
				and not host.simulation_worker.has_failed() \
				and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial", -1)) >= pause_serial \
				and (host.physical_actor_session == null or host.physical_actor_session._suspended) \
				and int(host.tower_context.get("workbench_step_serial", -1)) == requested_step \
				and host._workbench_frame_error.is_empty() \
				and str(host.tower_context.get("workbench_refusal", "")).is_empty(), 10000),
			"the requested ordinary single-step serial is acknowledged without refusal")
		check(host.latest_snapshot.tick_index == paused_tick + 1, "single step advances exactly one native semantic tick")
		if paused_actor_step >= 0:
			check(host.physical_actor_session.tick == paused_actor_step + 1, "single step advances exactly one physical actor owner step")
		ui.netgraph.sample_now()
		result.lifecycle_after_step = lifecycle()
		check(ui.netgraph.model.latest.state == "PAUSE", "single-step returns to pause")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("workload.png")) == OK, "actual workload framebuffer captured")
	await finish()

func lifecycle() -> Dictionary:
	return {"host_paused":host.paused, "snapshot_paused":host.latest_snapshot.paused,
		"tick":host.latest_snapshot.tick_index, "native_failed":host.simulation_worker.has_failed(),
		"world_generation":host.latest_snapshot.physics_world_generation, "physical_epoch":host._physical_epoch,
		"pause_request_serial":host.simulation_worker.workbench_pause_request_serial(),
		"pause_acknowledged_serial":host.latest_snapshot.lab_context.get("workbench_pause_ack_serial", -1),
		"physical_actor_step":host.physical_actor_session.tick if host.physical_actor_session != null else -1,
		"physical_suspended":host.physical_actor_session._suspended if host.physical_actor_session != null else true,
		"step_requested":ui.step_requested, "step_pending":ui.step_pending, "step_serial":ui.step_serial,
		"acknowledged_step_serial":host.tower_context.get("workbench_step_serial", -1),
		"frame_error":host._workbench_frame_error, "refusal":host.tower_context.get("workbench_refusal", ""),
		"netgraph":ui.netgraph.model.latest.duplicate()}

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
