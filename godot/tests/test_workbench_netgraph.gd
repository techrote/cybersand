extends SceneTree

const Model = preload("res://scripts/workbench_netgraph_model.gd")
const Overlay = preload("res://scripts/workbench_netgraph.gd")
const Snapshot = preload("res://scripts/simulation_snapshot.gd")

class FakeBridge extends RefCounted:
	var _bodies: Array = [null, null, null, null]

class FakeSession extends RefCounted:
	var bridge: RefCounted = FakeBridge.new()

class FakeCounter extends RefCounted:
	var coalesced: int = 7

class FakeHost extends Control:
	var world_view := Control.new()
	var latest_snapshot: RefCounted = Snapshot.new()
	var pending_microscenario_apply: Dictionary = {}
	var paused: bool = false
	var physical_actor_session: RefCounted = FakeSession.new()
	var tower_context: Dictionary = {}
	var _workbench_frame_error: String = ""
	var worker_start_error: Error = OK
	var _cadence_upload: Dictionary = {}
	var upload_time_ms: float = 0.4
	var worker_publication_counter: RefCounted = FakeCounter.new()
	var rejected_render_snapshot_count: int = 2

class FakeWorkbench extends Control:
	var host: Control
	var applied: Dictionary = {"actors":[{}, {}]}
	var step_pending: bool = false

var failures: int = 0
var checks: int = 0
var evidence_dir: String = ""
var captures: Array[String] = []


func check(value: bool, label: String) -> void:
	checks += 1
	if value:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)


func observation(now: int, tick: int, publication: int, generation: int = 1) -> Dictionary:
	return {"world_generation":generation, "tick_index":tick, "material_serial":publication,
		"native_available":true, "backend":"native-phased", "ready":true,
		"native_completed_usec":now - 4000, "native_tick_ms":4.0,
		"snapshot_published_usec":now - 2000, "material_generated_usec":now - 1000,
		"engine_fps":120.0, "actors":2, "bodies":4}


func _init() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="):
			evidence_dir = argument.trim_prefix("--wb-evidence=")
	call_deferred("run")


func model_cases() -> void:
	check(Overlay._duration_ms(13500.0) == "13.5s", "long publication age uses readable seconds")
	check(Overlay._duration_ms(90000.0) == "1.5m", "prolonged pause age uses compact minutes")
	check(Overlay._duration_ms(123.0) == "123ms", "short publication age retains milliseconds")
	check(Overlay._duration_ms(-1.0) == "--" and Overlay._duration_ms(NAN) == "--", "unknown age remains visibly unavailable")
	var model := Model.new()
	var start: int = 1000000
	model.reset(start)
	var first: Dictionary = model.sample(start, observation(start, 10, 1))
	check(first.native_steps_per_second < 0.0 and first.material_publications_per_second < 0.0,
		"one counter has no invented rate")
	for bucket: int in range(1, 7):
		for frame: int in range(1, 21):
			model.observe_frame(start + (bucket - 1) * 200000 + frame * 10000)
		model.sample(start + bucket * 200000, observation(start + bucket * 200000, 10 + bucket, 1 + bucket * 2))
	var data: Dictionary = model.latest
	check(is_equal_approx(data.native_steps_per_second, 5.0), "native rate uses semantic counter delta / wall window")
	check(is_equal_approx(data.material_publications_per_second, 10.0), "material sequence cadence remains independently measured")
	check(data.engine_fps == 120.0 and is_equal_approx(data.frame_mean_ms, 10.0), "engine FPS and observed process interval remain separately defined")
	check(data.native_tick_ms == 4.0 and data.native_tick_age_ms == 4.0, "native tick duration and completion age retain independent units")
	check(data.rate_window_ms == 1000.0, "rolling rate uses an actual one-second window after warmup")
	check(data.process_rss_bytes < 0 and data.native_heap_bytes < 0 and data.gpu_ms < 0,
		"unsupported process/native/GPU metrics remain unavailable")
	check(data.frame_scope.contains("not_display"), "no measured physical display cadence claim")
	model.observe_frame(start + 1600000)
	model.sample(start + 1600000, observation(start + 1600000, 18, 17))
	check(is_equal_approx(model.latest.frame_peak_ms, 400.0), "wall-clock callback stall survives interval collection")
	var old: Dictionary = observation(start + 1600000, 18, 17)
	old.paused = true
	for index: int in range(1, 8):
		model.sample(start + 1600000 + index * 200000, old)
	check(model.latest.state == "PAUSE" and model.latest.native_steps_per_second == 0.0,
		"pause decays measured throughput to zero without erasing the last tick duration")
	old.step_pending = true
	old.tick_index = 19
	model.sample(start + 3200000, old)
	check(model.latest.state == "STEP" and model.latest.native_steps_per_second > 0.0,
		"one paused semantic step contributes exactly through the native counter")
	old.step_pending = false
	old.paused = false
	old.snapshot_published_usec = start + 3400000
	model.sample(start + 5000000, old)
	check(model.latest.state == "WAIT" and not model.latest.blocked_is_explicit,
		"missing native completion is waiting rather than fabricated blocking")
	model.sample(start + 6000000, old)
	check(model.latest.state == "STALE" and model.latest.native_steps_per_second < 0.0,
		"old owner snapshot is visibly stale with unavailable current throughput")
	old.blocked = true
	old.reason = "native owner quarantined"
	model.sample(start + 6200000, old)
	check(model.latest.state == "BLOCK" and model.latest.reason == old.reason,
		"explicit failure/block reason remains distinct from slow cadence")
	model.sample(start + 6400000, observation(start + 6400000, 0, 0, 2))
	check(model.latest.history_size == 1 and model.latest.native_steps_per_second < 0.0,
		"world replacement retires old rates and history joins")
	model.sample(start + 6600000, observation(start + 6600000, 7, 1, 2))
	check(is_equal_approx(model.latest.native_steps_per_second, 35.0), "coalesced observations still count seven actual completed semantic steps")
	model.sample(start + 6800000, observation(start + 6800000, 1, 2, 2))
	check(model.latest.history_size == 1 and model.latest.native_steps_per_second < 0.0,
		"counter rollback cannot produce negative or cross-reset throughput")
	var invalid: Dictionary = observation(start + 7000000, 2, 3, 2)
	invalid.native_available = false
	invalid.native_tick_ms = NAN
	invalid.material_generated_usec = start + 9000000
	invalid.engine_fps = INF
	model.sample(start + 7000000, invalid)
	check(model.latest.native_steps_per_second < 0.0 and model.latest.native_tick_ms < 0.0,
		"script fallback and nonfinite timing never impersonate native observations")
	check(model.latest.material_age_ms < 0.0 and model.latest.engine_fps < 0.0,
		"future clocks and nonfinite engine data remain unknown")
	for index: int in range(1000):
		var now: int = start + 7200000 + index * 200000
		model.sample(now, observation(now, index, index, 3))
	var history: Dictionary = model.history()
	var diagnostics: Dictionary = model.diagnostics()
	check(diagnostics.history_size == Model.CAPACITY and history.times_usec.size() == Model.CAPACITY,
		"long sampling retains the fixed 96-entry ring only")
	check(diagnostics.history_payload_bytes == Model.CAPACITY * 7 * 8,
		"raw ring payload is a fixed 5376 bytes")
	check(history.times_usec[0] < history.times_usec[-1] and history.times_usec[-1] == model.latest.sample_usec,
		"wrapped history preserves chronological order and newest sample")
	model.reset(start)
	check(model.diagnostics().history_size == 0 and model.latest.is_empty(), "toggle/scene reset cannot revive historical samples")
	check(not model.observe_frame(start + 199999) and model.observe_frame(start + 200000), "scheduled refresh is bounded to five Hz")
	model.sample(start, observation(start, 0, 0))
	model.sample(start + 1100000, observation(start + 1100000, 5, 1))
	check(model.latest.native_steps_per_second < 0.0 and model.latest.rate_window_ms == 0.0,
		"a gap longer than the declared rate window has no invented interpolation")
	model.sample(start + 1350000, observation(start + 1350000, 7, 2))
	check(is_equal_approx(model.latest.native_steps_per_second, 8.0) and model.latest.rate_window_ms == 250.0,
		"irregular refresh divides by actual elapsed time rather than configured frequency")
	var unready: Dictionary = observation(start + 1550000, 9, 3)
	unready.ready = false
	model.sample(start + 1550000, unready)
	check(model.latest.state == "PREP" and model.latest.native_steps_per_second < 0.0,
		"a preparing source cannot advertise stale throughput")
	model.sample(start + 1750000, observation(start + 1750000, 1, 1))
	check(model.latest.history_size == 1 and model.latest.native_steps_per_second < 0.0,
		"rollback after an unavailable observation still resets the counter domain")


func capture(overlay: Control, filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	check(overlay.diagnostic_snapshot().draw_calls > 0, "graphical renderer actually executed overlay draw submission")
	if evidence_dir.is_empty():
		return
	var made: Error = DirAccess.make_dir_recursive_absolute(evidence_dir)
	check(made == OK, "capture destination exists")
	var frame: Image = root.get_texture().get_image()
	check(not frame.is_empty(), "actual graphical framebuffer is readable")
	var path: String = evidence_dir.path_join(filename)
	check(frame.save_png(path) == OK, "saved actual graphical capture " + filename)
	captures.append(path)


func overlay_cases() -> void:
	var host := FakeHost.new()
	var wb := FakeWorkbench.new()
	wb.host = host
	root.add_child(host)
	host.add_child(wb)
	host.add_child(host.world_view)
	host.world_view.size = Vector2(900, 480)
	var snapshot: RefCounted = host.latest_snapshot
	snapshot.physics_world_generation = 4
	snapshot.render_world_generation = 4
	snapshot.last_native_tick_world_generation = 4
	snapshot.backend_name = "native-phased"
	snapshot.tick_index = 8
	snapshot.last_native_tick_completed_usec = Time.get_ticks_usec() - 1000
	snapshot.published_usec = snapshot.last_native_tick_completed_usec
	snapshot.render_generated_usec = snapshot.published_usec
	snapshot.simulation_time_ms = 2.3
	snapshot.render_snapshot_serial = 12
	snapshot.render_exchange_time_ms = 0.1
	snapshot.snapshot_copy_time_ms = 0.2
	host._cadence_upload = {"world_generation":4, "completed_usec":snapshot.published_usec}
	var overlay := Overlay.new()
	overlay.mount(wb)
	await process_frame
	check(not overlay.enabled and not overlay.visible and not overlay.is_processing(), "overlay defaults off with no process work")
	check(overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE and overlay.focus_mode == Control.FOCUS_NONE,
		"overlay cannot capture canvas input or keyboard focus")
	overlay.set_enabled(true)
	await process_frame
	var captured: Dictionary = overlay.diagnostic_snapshot()
	check(captured.latest.actors == 2 and captured.latest.bodies == 4, "collector distinguishes actor count from physical part count")
	check(captured.latest.native_tick_ms == 2.3 and captured.latest.upload_cpu_ms == 0.4,
		"collector reuses the existing copied native and cached CPU-upload metrics")
	check(captured.latest.coalesced_snapshots == 7 and captured.latest.rejected_materials == 2,
		"coalesced owner snapshots stay distinct from rejected material packets")
	check(overlay.size == Vector2(314, 79) and overlay.position == Vector2(580, 395), "compact overlay retains a small canvas-relative corner footprint")
	for line: String in captured.lines:
		check(overlay._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Overlay.FONT_SIZE).x <= 302.0,
			"compact monospace line fits: " + line)
	await capture(overlay, "netgraph-compact-fixture.png")
	overlay.set_expanded(true)
	check(overlay.size == Vector2(314, 144) and overlay.diagnostic_snapshot().latest.godot_static_bytes > 0,
		"expanded diagnostics honestly expose Godot-tracked memory")
	check(overlay.diagnostic_snapshot().lines.size() == 8, "expanded diagnostic rows retain the compact default")
	await capture(overlay, "netgraph-expanded-fixture.png")
	host.world_view.size = Vector2(260, 200)
	await process_frame
	check(overlay.position.x >= 0 and overlay.position.y >= 0 and overlay.get_rect().end.x <= 260 and overlay.get_rect().end.y <= 200,
		"resizing contains the overlay within the canvas")
	overlay.set_corner(0)
	check(overlay.position == Vector2(6, 6), "optional corner placement follows the canvas")
	snapshot.physics_world_generation = 5
	overlay.sample_now()
	check(overlay.diagnostic_snapshot().latest.material_age_ms < 0.0 and overlay.diagnostic_snapshot().latest.native_tick_ms < 0.0,
		"old material and tick clocks are suppressed during generation transition")
	for index: int in range(10):
		overlay.set_enabled(false)
		overlay.set_enabled(true)
	check(overlay.model.diagnostics().history_size == 1, "repeated toggles reinitialize bounded samples")
	overlay.set_enabled(false)
	var calls: int = overlay.diagnostic_snapshot().processing_calls
	await process_frame
	await process_frame
	check(overlay.diagnostic_snapshot().processing_calls == calls and not overlay.is_processing(),
		"OFF stops observer scheduling completely")
	host.queue_free()
	await process_frame


func run() -> void:
	model_cases()
	await overlay_cases()
	if not evidence_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(evidence_dir)
		var file := FileAccess.open(evidence_dir.path_join("netgraph-controls.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"schema":1, "checks":checks, "failures":failures,
				"engine":Engine.get_version_info().string, "platform":OS.get_name(),
				"display_server":DisplayServer.get_name(), "captures":captures,
				"scope":"deterministic metric controls and mounted graphical presentation fixture; full native Workbench qualification is separate"}, "\t") + "\n")
			file.close()
		else:
			check(false, "evidence JSON could be written")
	print("WB netgraph: %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)
