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

# Frozen pre-batching renderer. Comparing actual framebuffers against its
# separate line primitives checks raster coverage, gaps and clipping without
# using the candidate's endpoint-pair construction as its own oracle.
class SegmentReference extends "res://scripts/workbench_netgraph.gd":
	var segment_counts: Dictionary = {}

	func _draw_chart(area: Rect2, label: String, values: PackedFloat64Array, color: Color, floor_scale: float) -> void:
		draw_rect(area, Color(0.08, 0.11, 0.13, 0.55))
		var peak: float = floor_scale
		for value: float in values:
			peak = maxf(peak, value)
		var times: PackedInt64Array = _history.get("times_usec", PackedInt64Array())
		var last: int = times[times.size() - 1] if not times.is_empty() else 0
		var window: float = float(Model.CAPACITY * Model.REFRESH_USEC)
		var previous := Vector2.INF
		var segments: int = 0
		for index: int in range(values.size()):
			if values[index] < 0.0 or not is_finite(values[index]):
				previous = Vector2.INF
				continue
			var x: float = area.end.x - clampf(float(last - times[index]) / window, 0.0, 1.0) * area.size.x
			var point := Vector2(x, area.end.y - 1.0 - clampf(values[index] / peak, 0.0, 1.0) * (area.size.y - 11.0))
			if previous.is_finite():
				draw_line(previous, point, color, 1.0, false)
				segments += 1
			previous = point
		segment_counts[label] = segments
		_font.draw_string(get_canvas_item(), area.position + Vector2(2.0, 9.0), "%s %.0f" % [label, peak],
			HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 4.0, 9, DIM)

var failures: int = 0
var checks: int = 0
var evidence_dir: String = ""
var captures: Array[String] = []
var graphical_history_receipts: Array[Dictionary] = []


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
	check(diagnostics.history_payload_bytes == Model.CAPACITY * 9 * 8,
		"sample ring payload is a fixed 6912 bytes")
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
	check(overlay.size == Vector2(314, 105) and overlay.position == Vector2(580, 369), "compact overlay retains a small canvas-relative corner footprint")
	for line: String in captured.lines:
		check(overlay._font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Overlay.FONT_SIZE).x <= 302.0,
			"compact monospace line fits: " + line)
	await capture(overlay, "netgraph-compact-fixture.png")
	overlay.set_expanded(true)
	check(overlay.size == Vector2(314, 170) and overlay.diagnostic_snapshot().latest.godot_static_bytes > 0,
		"expanded diagnostics honestly expose Godot-tracked memory")
	check(overlay.diagnostic_snapshot().lines.size() == 10, "expanded diagnostic rows retain the compact default")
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


func prime_history(overlay: Control, gaps: bool, isolated: bool, short_history: bool = false, flat_clipped: bool = false) -> void:
	# Fill and wrap the actual model ring before injecting unavailable graph
	# samples. The observer is stopped so real time cannot replace this fixture.
	var now: int = 1000000
	var ticks: int = 0
	var publications: int = 0
	overlay.model.reset(now)
	for index: int in range(4 if short_history else Model.CAPACITY + 17):
		now += 500000 if flat_clipped else 160000 + (index % 7) * 10000
		ticks += 24 if index % 19 == 0 else 2
		publications += 20 if index % 23 == 0 else 1
		overlay.model.observe_frame(now)
		overlay.model.sample(now, observation(now, ticks, publications))
	overlay._history = overlay.model.history()
	overlay._display_data = overlay.model.latest.duplicate(true)
	for key: String in ["frame_peak_ms", "native_steps_per_second", "material_publications_per_second"]:
		var values: PackedFloat64Array = overlay._history[key]
		if short_history:
			values.fill(20.0)
			values[1] = -1.0
		elif flat_clipped:
			# A slow real history extends beyond the visible19.2s span. Its
			# clamped equal points exercise zero-length line/quad primitives.
			values.fill(20.0)
		elif isolated:
			values.fill(-1.0)
			values[37] = 25.0
			values[60] = NAN
			values[74] = INF
		elif gaps:
			for index: int in range(30, 46):
				values[index] = -1.0
			for index: int in range(56, 63):
				values[index] = NAN
		overlay._history[key] = values
	overlay._build_lines()
	overlay.queue_redraw()


func chart_area(overlay: Control, index: int) -> Rect2:
	var width: float = (overlay.size.x - 16.0) / 3.0
	return Rect2(6.0 + float(index) * (width + 2.0), 6.0 + float(overlay._lines.size()) * Overlay.LINE_HEIGHT, width, 27.0)


func graph_color(pixel: Color, expected: Color) -> bool:
	return absf(pixel.r - expected.r) < 0.03 and absf(pixel.g - expected.g) < 0.03 and absf(pixel.b - expected.b) < 0.03


func graph_pixels(frame: Image, area: Rect2, color: Color, factor: float, column: int = -1, include_legend: bool = false) -> int:
	# Exclude the legend: count only the actual colored trace below its label.
	# Flat-peak edge fixtures explicitly include the strip: their valid stroke
	# lies at its boundary, and trace colors remain distinct from label colors.
	var first := Vector2i((area.position + Vector2(0, 0 if include_legend else 10)) * factor)
	var end := Vector2i((area.end * factor).ceil()).min(frame.get_size())
	var count: int = 0
	for y: int in range(first.y, end.y):
		for x: int in range(first.x if column < 0 else column, end.x if column < 0 else column + 1):
			if graph_color(frame.get_pixel(x, y), color):
				count += 1
	return count


func full_history_graphics() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var prior_scale_size: Vector2i = root.content_scale_size
	var prior_factor: float = root.content_scale_factor
	var prior_size: Vector2i = root.size
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1000, 600)
	var host := FakeHost.new()
	var wb := FakeWorkbench.new()
	wb.host = host
	root.add_child(host)
	host.add_child(wb)
	host.add_child(host.world_view)
	host.world_view.size = Vector2(900, 480)
	var overlay := Overlay.new()
	var reference := SegmentReference.new()
	overlay.mount(wb)
	reference.mount(wb)
	for target: Control in [overlay, reference]:
		target.set_enabled(true)
		target.set_process(false)
	for caption: Dictionary in [{"text":"Batched indexed quads", "x":20}, {"text":"Frozen individual-segment reference", "x":400}]:
		var label := Label.new()
		label.text = caption.text
		label.position = Vector2(caption.x, 12)
		host.add_child(label)
	for fixture: Dictionary in [
			{"name":"compact-full96", "expanded":false, "gaps":false, "isolated":false, "scale":1.0, "canvas_width":900},
			{"name":"expanded-full96-gaps", "expanded":true, "gaps":true, "isolated":false, "scale":1.0, "canvas_width":900},
			{"name":"scaled-compact-full96-gaps", "expanded":false, "gaps":true, "isolated":false, "scale":1.25, "canvas_width":260},
			{"name":"scaled150-compact-full96-gaps", "expanded":false, "gaps":true, "isolated":false, "scale":1.5, "canvas_width":260},
			{"name":"compact-short4-gap", "expanded":false, "gaps":false, "isolated":false, "short":true, "scale":1.0, "canvas_width":900},
			{"name":"compact-flat-clipped96", "expanded":false, "gaps":false, "isolated":false, "flat_clipped":true, "scale":1.0, "canvas_width":900},
			{"name":"expanded-full96-isolated", "expanded":true, "gaps":false, "isolated":true, "scale":1.0, "canvas_width":900}]:
		root.content_scale_factor = fixture.scale
		host.world_view.size.x = fixture.canvas_width
		overlay.set_expanded(fixture.expanded)
		reference.set_expanded(fixture.expanded)
		overlay._place()
		reference._place()
		overlay.position = Vector2(20, 40)
		reference.position = Vector2(400, 40)
		prime_history(overlay, fixture.gaps, fixture.isolated, bool(fixture.get("short",false)), bool(fixture.get("flat_clipped",false)))
		reference.model = overlay.model
		reference._history = overlay._history.duplicate(true)
		reference._display_data = overlay._display_data.duplicate(true)
		# Expanded diagnostic self-timing text must be identical for this
		# framebuffer comparison; the ordinary counters themselves are untouched.
		reference._lines = overlay._lines.duplicate()
		# Both independent fixtures now explicitly install their shaped text.
		# Assigning the source strings bypasses the production presentation path.
		overlay._shape_lines(true)
		reference._shaped_lines = overlay._shaped_lines.duplicate()
		reference._shaped_strings = overlay._shaped_strings.duplicate()
		reference._shaped_ascents = overlay._shaped_ascents.duplicate()
		reference.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		await capture(overlay, "netgraph-" + fixture.name + ".png")
		var frame: Image = root.get_texture().get_image()
		var transform: Transform2D = root.get_final_transform() * overlay.get_global_transform_with_canvas()
		var reference_transform: Transform2D = root.get_final_transform() * reference.get_global_transform_with_canvas()
		var factor: float = transform.x.x
		check(is_equal_approx(factor, float(fixture.scale)) and is_zero_approx(transform.x.y)
			and is_zero_approx(transform.y.x) and is_equal_approx(transform.y.y, factor)
			and reference_transform.x == transform.x and reference_transform.y == transform.y,
			"actual physical graph transform equals the registered100/125/150percent scale: " + fixture.name)
		var dimensions := Vector2i((overlay.size * factor).ceil())
		var image: Image = frame.get_region(Rect2i(Vector2i((transform * Vector2.ZERO).round()), dimensions))
		var expected: Image = frame.get_region(Rect2i(Vector2i((reference_transform * Vector2.ZERO).round()), dimensions))
		var expected_history: int = 4 if fixture.get("short",false) else 96
		check(overlay.model.diagnostics().history_size == expected_history and overlay._history.times_usec.size() == expected_history,
			"actual bounded model renders every registered history entry: " + fixture.name)
		# The successor adds percentile/quality text, and separate CanvasItem
		# origins at fractional scale can differ in font edge rasterization.
		# Keep exact pixel equality for the independent graph geometry oracle;
		# retain whole-frame equality as evidence instead of changing tolerance.
		var graph_region := Rect2i(Vector2i(Vector2(6.0, chart_area(overlay, 0).position.y) * factor),
			Vector2i(Vector2(overlay.size.x - 12.0, 27.0) * factor))
		var graph_equal: bool = image.get_region(graph_region).get_data() == expected.get_region(graph_region).get_data()
		check(image.get_size() == dimensions and graph_equal,
			"actual graph framebuffer equals frozen segment renderer exactly: " + fixture.name)
		var counts: Array[int] = []
		for index: int in range(3):
			var area: Rect2 = chart_area(overlay, index)
			var color: Color = [Overlay.FRAME_COLOR, Overlay.NATIVE_COLOR, Overlay.PUBLICATION_COLOR][index]
			var chart_name: String = ["F ms", "N /s", "P Hz"][index]
			var mesh: Dictionary = overlay._chart_cache[chart_name]
			var expected_segments: int = int(reference.segment_counts[chart_name])
			check(mesh.segment_count == expected_segments and mesh.vertices.size() == expected_segments * 4
				and mesh.indices.size() == expected_segments * 6 and expected_segments <= 95,
				"indexed batch retains exactly the independently counted valid segments and fixed bounds: " + fixture.name + " " + chart_name)
			if fixture.get("flat_clipped",false):
				check(mesh.vertices[0] == mesh.vertices[1] and mesh.vertices[0] == mesh.vertices[2]
					and mesh.vertices[0] == mesh.vertices[3],
					"clamped equal samples retain a finite zero-area primitive matching the legacy line: " + chart_name)
			var edge_fixture: bool = fixture.get("short",false) or fixture.get("flat_clipped",false)
			var count: int = graph_pixels(image, area, color, factor, -1, edge_fixture)
			counts.append(count)
			check(count == 0 if fixture.isolated else count > (0 if fixture.get("short",false) else 10),
				"actual trace coverage respects isolated/finite samples: " + fixture.name + " chart " + str(index))
			if fixture.gaps:
				var times: PackedInt64Array = overlay._history.times_usec
				var x: float = area.end.x - float(times[-1] - times[37]) / float(Model.CAPACITY * Model.REFRESH_USEC) * area.size.x
				check(graph_pixels(image, area, color, factor, int(x * factor)) == 0,
					"unavailable interval remains visibly disconnected: " + fixture.name + " chart " + str(index))
		graphical_history_receipts.append({"case":fixture.name, "history_size":expected_history,
			"ui_scale":factor, "pixels":[dimensions.x, dimensions.y],
			"physical_basis":[transform.x.x,transform.x.y,transform.y.x,transform.y.y],
			"framebuffer_equal":image.get_data() == expected.get_data(), "graph_framebuffer_equal":graph_equal, "colored_trace_pixels":counts,
			"reference_segments":reference.segment_counts.duplicate(),
			"scope":"exact graph framebuffer versus frozen individual-line renderer; whole-frame font raster identity reported separately; not a performance measurement"})
	host.queue_free()
	await process_frame
	root.content_scale_factor = prior_factor
	root.content_scale_size = prior_scale_size
	root.size = prior_size


func run() -> void:
	model_cases()
	await overlay_cases()
	await full_history_graphics()
	if not evidence_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(evidence_dir)
		var file := FileAccess.open(evidence_dir.path_join("netgraph-controls.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"schema":1, "checks":checks, "failures":failures,
				"engine":Engine.get_version_info().string, "platform":OS.get_name(),
				"display_server":DisplayServer.get_name(), "captures":captures,
				"graphical_history_receipts":graphical_history_receipts,
				"scope":"deterministic metric controls and mounted graphical presentation fixture; full native Workbench qualification is separate"}, "\t") + "\n")
			file.close()
		else:
			check(false, "evidence JSON could be written")
	print("WB netgraph: %d checks / %d failures" % [checks, failures])
	quit(1 if failures else 0)
