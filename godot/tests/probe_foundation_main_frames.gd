extends "res://tests/test_architecture_gameplay.gd"
## Supplemental actual-Main timing, not original Architecture route acceptance.
## No forced draw, sync or framebuffer read occurs inside timing windows.

class MeasuredHost extends "res://scripts/main.gd":
	var probe_process_usec := 0
	var probe_material_usec := 0
	var probe_shader_usec := 0
	var probe_physics_usec := 0
	var probe_physics_calls := 0
	var _probe_physics_pending_usec := 0
	var _probe_physics_pending_calls := 0
	var _probe_material_depth := 0
	func _actor_window_has_focus() -> bool:
		return DisplayServer.get_name() == "headless" or super._actor_window_has_focus()
	func _process(delta: float) -> void:
		probe_material_usec = 0
		probe_shader_usec = 0
		probe_physics_usec = _probe_physics_pending_usec
		probe_physics_calls = _probe_physics_pending_calls
		_probe_physics_pending_usec = 0
		_probe_physics_pending_calls = 0
		var began: int = Time.get_ticks_usec()
		super._process(delta)
		probe_process_usec = Time.get_ticks_usec() - began
	func _physics_process(delta: float) -> void:
		var began: int = Time.get_ticks_usec()
		super._physics_process(delta)
		_probe_physics_pending_usec += Time.get_ticks_usec() - began
		_probe_physics_pending_calls += 1
	func consume_worker_snapshot() -> void:
		var began: int = Time.get_ticks_usec()
		_probe_material_depth += 1
		super.consume_worker_snapshot()
		_probe_material_depth -= 1
		if _probe_material_depth == 0: probe_material_usec += Time.get_ticks_usec() - began
	func _drain_material_deadline(now_usec: int = -1) -> void:
		var began: int = Time.get_ticks_usec()
		_probe_material_depth += 1
		super._drain_material_deadline(now_usec)
		_probe_material_depth -= 1
		if _probe_material_depth == 0: probe_material_usec += Time.get_ticks_usec() - began
	func _drain_material_steps(now_usec: int = -1) -> void:
		var began: int = Time.get_ticks_usec()
		_probe_material_depth += 1
		super._drain_material_steps(now_usec)
		_probe_material_depth -= 1
		if _probe_material_depth == 0: probe_material_usec += Time.get_ticks_usec() - began
	func update_shader_parameters() -> void:
		var began: int = Time.get_ticks_usec()
		super.update_shader_parameters()
		probe_shader_usec += Time.get_ticks_usec() - began

var probe_rows: Array[Dictionary] = []
var preparation: Array[Dictionary] = []
var property_names: Dictionary = {}
var probe_actor_id := -1
var route: Dictionary = {}
var target_index := 0
var command_refusals := 0
var last_command_tick := -1
var sample_count := 144
var warmup_count := 24
var block_order: Array[bool] = [true, false, false, true]
var single_source := false

func start_host() -> bool:
	# Same startup/capacity/focus semantics as the original Architecture harness;
	# this diagnostic subclass adds elapsed-call observers on every source arm.
	root.size = Vector2i(1280, 900)
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(MeasuredHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null, "ordinary Workbench opens"): return false
	wb = host.shared_workbench
	return await until(installed, "native Workbench owner installed")

func optional(name: String, fallback: Variant = null) -> Variant:
	return host.get(name) if property_names.has(name) else fallback

func cache_status() -> Dictionary:
	var cache: Variant = optional("_palette_presentation_cache")
	return cache.status() if cache != null else {"active": false, "reason": "source_has_no_cache"}

func pilot() -> void:
	var view: Dictionary = wb.actor_observation(probe_actor_id, true)
	var tick: int = int(view.get("tick", -1))
	if tick <= last_command_tick: return
	last_command_tick = tick
	var points: Array = route.waypoints
	var position: Vector2 = view.get("position", Vector2.ZERO)
	if target_index < points.size() and position.distance_to(Setup.point(points[target_index])) <= 10.0:
		target_index += 1
	var landing: bool = target_index >= points.size()
	var target: Vector2 = Setup.point(route.landing if landing else points[target_index])
	var action: Dictionary = Witness.action(view, target, landing)
	var command: Dictionary = ActorSession.make_command(view, int(view.get("last_sequence", -1)) + 1, action, 12)
	if not wb.submit_actor_policy(probe_actor_id, command): command_refusals += 1

func observe() -> Dictionary:
	var snapshot: RefCounted = host.simulation_worker.take_latest_snapshot(0)
	var actor: Dictionary = wb.actor_observation(probe_actor_id)
	return {"time_usec": Time.get_ticks_usec(), "process_frames": Engine.get_process_frames(),
		"drawn_frames": Engine.get_frames_drawn(), "physics_frames": Engine.get_physics_frames(),
		"native_tick": int(snapshot.tick_index), "actor_tick": int(actor.get("tick", -1)),
		"native_usec": float(snapshot.simulation_time_ms) * 1000.0,
		"worker_usec": float(snapshot.worker_step_time_ms) * 1000.0,
		"native_completion_usec": snapshot.last_native_tick_completed_usec,
		"native_lateness_usec": snapshot.last_native_tick_lateness_usec,
		"physics_handoff_usec": snapshot.physics_handoff_usec,
		"main_callback_usec": optional("_foundation_process_usec", -1),
		"material_consumption_usec": optional("_foundation_material_usec", -1),
		"shader_parameters_usec": optional("_foundation_shader_usec", -1),
		"observed_main_callback_usec": host.probe_process_usec,
		"observed_material_calls_usec": host.probe_material_usec,
		"observed_shader_calls_usec": host.probe_shader_usec,
		"observed_main_physics_usec": host.probe_physics_usec,
		"observed_main_physics_calls": host.probe_physics_calls,
		"process_monitor_usec": Performance.get_monitor(Performance.TIME_PROCESS) * 1000000.0,
		"physics_monitor_usec": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000000.0,
		"render_serial": snapshot.render_snapshot_serial,
		"uploaded_serial": host.last_uploaded_render_snapshot_serial,
		"camera_origin": Witness._json(host.presentation_camera_origin()),
		"view_size": Witness._json(host.current_view_size),
		"actor_position": Witness._json(actor.get("position", Vector2.ZERO)),
		"actor_suspended": actor.get("suspended", false),
		"paused": host.paused, "cache": cache_status(),
		"physics_holds": optional("_foundation_hold_counts", {}).duplicate(),
		"frame_error": str(host.get("_workbench_frame_error")),
		"actor_fault": str(actor.get("fault", ""))}

func collect(block: int, phase: String, count: int, retain: bool) -> bool:
	var previous: Dictionary = observe()
	var first: Dictionary = previous.duplicate(true)
	var measured: Array[Dictionary] = []
	var deadline: int = Time.get_ticks_msec() + 120000
	while measured.size() < count and Time.get_ticks_msec() < deadline:
		if phase == "active": pilot()
		await RenderingServer.frame_post_draw
		var current: Dictionary = observe()
		if current.drawn_frames <= previous.drawn_frames: continue
		current.interval_usec = current.time_usec - previous.time_usec
		current.drawn_delta = current.drawn_frames - previous.drawn_frames
		current.process_delta = current.process_frames - previous.process_frames
		current.physics_delta = current.physics_frames - previous.physics_frames
		measured.append(current)
		previous = current
		if host.simulation_worker.has_failed() or not current.actor_fault.is_empty(): break
	var complete: bool = check(measured.size() == count, "complete naturally drawn " + phase + " window")
	if phase == "paused":
		complete = check(previous.native_tick == first.native_tick and previous.actor_tick == first.actor_tick,
			"acknowledged Pause preserves native and actor ticks during real draws") and complete
	elif retain:
		complete = check(previous.native_tick > first.native_tick and previous.actor_tick > first.actor_tick,
			"active timing window advances actual native and actor owners") and complete
	if retain:
		probe_rows.append({"block": block, "cache_requested": block_order[block], "phase": phase,
			"first": first, "samples": measured, "requested_samples": count, "completed": complete,
			"command_refusals": command_refusals, "waypoints_reached": target_index})
		print("FOUNDATION_MAIN_WINDOW ", JSON.stringify({"block": block, "phase": phase,
			"cache_requested": block_order[block], "samples": measured.size(),
			"elapsed_usec": previous.time_usec - first.time_usec, "cache": cache_status(),
			"native_tick_delta": previous.native_tick - first.native_tick,
			"actor_tick_delta": previous.actor_tick - first.actor_tick}))
	return complete

func author_producer_start() -> Dictionary:
	# The unchanged native producer supplies the original full-world geometry.
	# Use the original gameplay preparation operations once, before timed blocks.
	var start: Dictionary = _read_start(route)
	if not check(not start.is_empty(), "original producer authored start validates"): return {}
	start.actors = []
	start.selected = 0
	start.next_id = 1
	if not check(wb.apply(start), "original native producer start admitted") \
		or not await until(installed, "original native producer start installed"): return {}
	if not check(wb.place("midge", Setup.point(route.spawn)), "original Midge spawn admitted") \
		or not await until(installed, "original actor and native owner agree"): return {}
	var control: Dictionary = Catalog.default_control("midge")
	control.source = "policy"
	control.policy = "external"
	control.decision_ticks = 1
	if not check(wb.set_actor_control(int(wb.applied.selected), control), "original policy controller admitted"): return {}
	var saved_name := "arch-witness-orbital-fabrication"
	wb._name.text = saved_name
	if not check(wb.save_setup(), "ordinary Save freezes original authored actor start"): return {}
	var saved: Dictionary = Setup.read_named(saved_name)
	if not check(saved.has("setup") and saved.setup.actors.size() == 1,
		"saved start contains one authored actor rather than a live trajectory"): return {}
	return saved.setup

func run() -> void:
	evidence = OS.get_environment("CYBERSAND_FOUNDATION_MAIN_OUTPUT")
	var start_path: String = OS.get_environment("CYBERSAND_FOUNDATION_MAIN_START")
	manifest_path = OS.get_environment("ARCHITECTURE_GAMEPLAY_MANIFEST")
	single_source = "--foundation-main-source" in OS.get_cmdline_user_args()
	if "--foundation-main-smoke" in OS.get_cmdline_user_args():
		sample_count = 3
		warmup_count = 2
		block_order = [true, false]
	if not check(DisplayServer.get_name() != "headless", "actual displayed renderer required") \
		or not check(not evidence.is_empty() and FileAccess.file_exists(manifest_path)
			and (start_path.is_empty() or FileAccess.file_exists(start_path)),
			"explicit producer manifest and any supplied frozen start required"):
		await finish_probe(); return
	DirAccess.make_dir_recursive_absolute(evidence)
	var startup: int = Time.get_ticks_usec()
	if not await start_host(): await finish_probe(); return
	for row: Dictionary in host.get_property_list(): property_names[str(row.name)] = true
	if single_source: block_order = [bool(optional("_palette_cache_requested", false))]
	preparation.append({"phase": "ordinary_startup", "elapsed_usec": Time.get_ticks_usec() - startup,
		"initial_cache_requested": optional("_palette_cache_requested", false)})
	var producer: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not check(producer is Dictionary and producer.get("examples") is Array,
		"original native producer descriptor population available"):
		await finish_probe(); return
	for item: Dictionary in producer.examples:
		if item.id == "orbital-fabrication": route = Witness.descriptor(item)
	if not check(not route.is_empty(), "original orbital route controller descriptor present"):
		await finish_probe(); return
	var authored: Dictionary = {}
	var start_origin := "provided_frozen_fixture"
	if start_path.is_empty():
		var began: int = Time.get_ticks_usec()
		authored = await author_producer_start()
		if authored.is_empty(): await finish_probe(); return
		start_path = evidence.path_join("orbital-fabrication-workbench-start.json")
		var frozen := FileAccess.open(start_path, FileAccess.WRITE)
		if not check(frozen != null, "retain producer-derived frozen authored start"): await finish_probe(); return
		frozen.store_string(JSON.stringify(authored))
		frozen.close()
		start_origin = "original_native_producer_and_ordinary_actor_save"
		preparation.append({"phase": "original_actor_start_preparation", "elapsed_usec": Time.get_ticks_usec() - began})
	else:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(start_path))
		if parsed is Dictionary: authored = parsed
	if not check(not authored.is_empty() and Setup.validate(authored).is_empty(), "unchanged authored start validates"):
		await finish_probe(); return
	for block: int in block_order.size():
		var began: int = Time.get_ticks_usec()
		if not single_source and property_names.has("_palette_cache_requested"): host.set("_palette_cache_requested", block_order[block])
		if not check(wb.apply(authored.duplicate(true)), "identical original authored fixture admitted") \
			or not await until(installed, "identical original authored fixture installed"): break
		probe_actor_id = int(wb.applied.selected)
		target_index = 0
		command_refusals = 0
		last_command_tick = -1
		if not await pause_owners(probe_actor_id, "timing preparation"): break
		if not await collect(block, "paused", warmup_count, false): break
		preparation.append({"phase": "fixture_install_and_paused_warmup", "block": block,
			"cache_requested": block_order[block], "elapsed_usec": Time.get_ticks_usec() - began,
			"warmup_draws": warmup_count, "cache": cache_status()})
		if not await collect(block, "paused", sample_count, true): break
		began = Time.get_ticks_usec()
		if not check(wb.toggle_pause() and not host.paused, "ordinary Play admitted for active timing"): break
		if not await collect(block, "active", warmup_count, false): break
		preparation.append({"phase": "active_warmup", "block": block,
			"cache_requested": block_order[block], "elapsed_usec": Time.get_ticks_usec() - began,
			"warmup_draws": warmup_count})
		if not await collect(block, "active", sample_count, true): break
		if not check(command_refusals == 0, "existing leased controller commands admitted"): break
		if not await pause_owners(probe_actor_id, "timing block ended"): break
	output = {"schema": "cybersand.foundation.main-draw-intervals.v1", "source_revision": OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"probe_sha256": FileAccess.get_sha256("res://tests/probe_foundation_main_frames.gd"),
		"authored_start_sha256": FileAccess.get_sha256(start_path), "producer_manifest_sha256": FileAccess.get_sha256(manifest_path),
		"authored_start_path": start_path, "authored_start_origin": start_origin,
		"authored_world_extent": Witness._json(Setup.extent_of(authored)),
		"native_active_core_capacity": int(ProjectSettings.get_setting("cybersand/native_active_core_capacity", 1024)),
		"godot": Engine.get_version_info(), "display": DisplayServer.get_name(), "window_size": Witness._json(root.size),
		"max_fps": Engine.max_fps, "physics_ticks_per_second": Engine.physics_ticks_per_second,
		"timing_enabled": optional("_foundation_timing", false), "order": block_order,
		"single_production_source": single_source,
		"method_observer_semantics": "Same diagnostic subclass on every source. observed_main_callback wraps super._process; observed_material sums outermost consume_worker_snapshot and material drain calls without nested double counting; observed_shader sums update_shader_parameters; observed_main_physics sums Main physics callbacks since prior process. Timers include waits/descheduling, not isolated CPU work.",
		"preparation": preparation, "windows": probe_rows,
		"scope": "Supplemental actual-Main matched draw-interval timing, not original route acceptance. Natural post-draw elapsed includes engine, driver, synchronization and scheduling; not isolated GPU execution. Latest immutable native samples may repeat. No owner-platform FPS claim."}
	check(probe_rows.size() == block_order.size() * 2, "all balanced active and paused windows completed")
	await finish_probe()

func finish_probe() -> void:
	output.checks = checks
	output.failures = failures
	output.passed = failures.is_empty()
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("foundation-main-frames.json"), FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(output, "", true, true)); file.close()
	print("FOUNDATION_MAIN_FRAMES: %d checks, %d failures" % [checks, failures.size()])
	if is_instance_valid(host): host.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
