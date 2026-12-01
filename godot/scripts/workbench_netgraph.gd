extends Control
## Tiny Workbench HUD. The existing owners supply immutable/cached values;
## toggling this Control never changes native sampling, publication or physics.

signal enabled_changed(value: bool)
signal expanded_changed(value: bool)
signal presentation_mode_changed(value: String)
signal frozen_changed(value: bool)

const Model = preload("res://scripts/workbench_netgraph_model.gd")
const MODES := ["off", "micro", "compact", "expanded", "laboratory"]
const PRESENT_USEC: int = 500000
const BASIC_PRESENT_USEC: int = 1000000
const MARKER_CAPACITY: int = 16
const WIDTH: float = 314.0
const INSET: float = 6.0
const FONT_SIZE: int = 11
const LINE_HEIGHT: float = 13.0
const TEXT: Color = Color(0.86, 0.91, 0.94)
const DIM: Color = Color(0.58, 0.67, 0.71)
const FRAME_COLOR: Color = Color(0.48, 0.79, 0.95)
const NATIVE_COLOR: Color = Color(0.55, 0.89, 0.66)
const PUBLICATION_COLOR: Color = Color(0.95, 0.76, 0.43)
const DRAW_PROBE_CAPACITY: int = 128
const DRAW_PROBE_FIELDS := ["started_usec", "elapsed_usec", "panel_usec", "fallback_shape_usec", "text_usec",
	"frame_panel_usec", "frame_geometry_usec", "frame_label_usec", "native_panel_usec", "native_geometry_usec", "native_label_usec",
	"publication_panel_usec", "publication_geometry_usec", "publication_label_usec", "process_frame",
	"fallback_shape_calls", "body_text_calls", "chart_geometry_calls"]

var enabled: bool = false
var expanded: bool = false
var frozen: bool = false
var _selected_mode: String = "compact"
var _ui_scale: float = 1.0
var _last_present_usec: int = -1
var _presentation_deferred: bool = false
var _scheduled_phase_deferrals: int = 0
var _scheduled_phase_fallbacks: int = 0
var _acquisition_usec: int = 0
var _model_usec: int = 0
var _display_data: Dictionary = {}
var _shaped_lines: Array[TextLine] = []
var _shaped_strings := PackedStringArray()
var _shaped_ascents := PackedFloat64Array()
var _chart_cache: Dictionary = {}
var _quad_indices := PackedInt32Array()
var _presentation_usec: int = 0
var _presentation_calls: int = 0
var _markers: Array[Dictionary] = []
var _capture_a: Dictionary = {}
var _capture_b: Dictionary = {}
var _frozen_at_usec: int = -1
var model: Model = Model.new()
var _workbench: Variant = null
var _font := SystemFont.new()
var _history: Dictionary = {}
var _lines := PackedStringArray()
var _processing_usec: int = 0
var _processing_calls: int = 0
var _sampling_usec: int = 0
var _sampling_calls: int = 0
var _draw_usec: int = 0
var _draw_calls: int = 0
var _latest_sampling_usec: int = 0
var _latest_draw_usec: int = 0
var _corner: int = 3 # 0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right.
var _draw_probe_enabled: bool = false
var _draw_probe_variant: String = "normal"
var _draw_probe_records := PackedInt64Array()
var _draw_probe_next: int = 0
var _draw_probe_count: int = 0
var _draw_probe_total: int = 0
var _draw_probe_slot: int = 0
var _draw_probe_chart: int = 0


func configure_draw_probe(variant: String) -> bool:
	# Explicit diagnostic API only: no menu, preference, environment selector or
	# production mode invokes this path. Ablations never qualify acceptance.
	if variant not in ["off", "normal", "instrumented", "text_only", "graph_only"]:
		return false
	_draw_probe_variant = variant
	_draw_probe_enabled = variant in ["instrumented", "text_only", "graph_only"]
	_draw_probe_records.resize(DRAW_PROBE_CAPACITY * DRAW_PROBE_FIELDS.size() if _draw_probe_enabled else 0)
	_draw_probe_records.fill(0)
	_draw_probe_next = 0
	_draw_probe_count = 0
	_draw_probe_total = 0
	return true


func draw_probe_snapshot() -> Dictionary:
	# The only allocation/copy is an explicitly requested diagnostic export.
	var rows: Array = []
	for index: int in range(_draw_probe_count):
		var slot: int = posmod(_draw_probe_next - _draw_probe_count + index, DRAW_PROBE_CAPACITY) * DRAW_PROBE_FIELDS.size()
		rows.append(Array(_draw_probe_records.slice(slot, slot + DRAW_PROBE_FIELDS.size())))
	return {"schema":"wb-draw-regions-v1", "diagnostic_variant":_draw_probe_variant,
		"instrumented":_draw_probe_enabled, "capacity":DRAW_PROBE_CAPACITY, "count":_draw_probe_count,
		"total_records":_draw_probe_total, "overwritten_records":maxi(0, _draw_probe_total - DRAW_PROBE_CAPACITY),
		"payload_bytes":_draw_probe_records.size() * 8, "fields":DRAW_PROBE_FIELDS.duplicate(), "records":rows,
		"scope":"opt-in elapsed wall regions; last 128 draws; not OS CPU consumption or GPU/display timing; diagnostic ablations are not acceptance"}


func _init() -> void:
	name = "WorkbenchNetgraph"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	_font.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Liberation Mono", "monospace"])
	set_process(false)
	hide()
	# These definitions also remain available through diagnostic_snapshot() and
	# the controls guide; this input-ignoring overlay never owns mouse hover.
	tooltip_text = "ENG: engine FPS; FRAME: process wall interval mean / 1s peak. " \
		+ "NAT: completed native ticks per wall second; TICK: last native tick wall duration. " \
		+ "PUB: native material publication sequence advances/s; AGE: age of those published bytes. " \
		+ "These are not measured physical display cadence or GPU timings. F12 toggle; Shift+F12 details."


func mount(workbench: Control) -> void:
	_workbench = workbench
	var canvas: Control = workbench.host.world_view
	if get_parent() == null:
		canvas.add_child(self)
	canvas.resized.connect(_place)
	z_index = 100
	_place()


func _ready() -> void:
	# Overriding _process causes Godot to enable it as the node enters the tree.
	# Reassert the default-OFF preference at that boundary as well as at init.
	set_process(enabled)


func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	visible = value
	set_process(value)
	model.reset(Time.get_ticks_usec())
	_history.clear()
	_lines.clear()
	_last_present_usec = -1
	_presentation_deferred = false
	_scheduled_phase_deferrals = 0
	_scheduled_phase_fallbacks = 0
	_acquisition_usec = 0
	_model_usec = 0
	_display_data = {}
	_shaped_lines.clear()
	_shaped_strings.clear()
	_shaped_ascents.clear()
	_chart_cache.clear()
	_presentation_usec = 0
	_presentation_calls = 0
	frozen = false
	_frozen_at_usec = -1
	_processing_usec = 0
	_processing_calls = 0
	_sampling_usec = 0
	_sampling_calls = 0
	_draw_usec = 0
	_draw_calls = 0
	_latest_sampling_usec = 0
	_latest_draw_usec = 0
	if value:
		sample_now()
	_place()
	enabled_changed.emit(value)
	presentation_mode_changed.emit(presentation_mode())


func toggle() -> void:
	set_enabled(not enabled)


func presentation_mode() -> String:
	return _selected_mode if enabled else "off"


func set_presentation_mode(value: String) -> void:
	if value not in MODES:
		return
	if value == "off":
		set_enabled(false)
		return
	var changed: bool = _selected_mode != value
	_selected_mode = value
	var was_expanded: bool = expanded
	expanded = value in ["expanded", "laboratory"]
	var was_enabled: bool = enabled
	set_enabled(true)
	if changed and was_enabled:
		_place()
		if not frozen:
			sample_now()
		else:
			_build_lines()
			queue_redraw()
		presentation_mode_changed.emit(value)
	if was_expanded != expanded:
		expanded_changed.emit(expanded)


func set_expanded(value: bool) -> void:
	if expanded == value and _selected_mode != "laboratory":
		return
	expanded = value
	_selected_mode = "expanded" if value else "compact"
	_place()
	if enabled:
		if not frozen:
			sample_now()
		else:
			_build_lines()
			queue_redraw()
	expanded_changed.emit(value)
	presentation_mode_changed.emit(presentation_mode())


func toggle_expanded() -> void:
	set_expanded(not expanded)
	set_enabled(true)


func set_ui_scale(value: float) -> void:
	if not is_finite(value) or value < 1.0 or value > 1.5:
		return
	_ui_scale = value
	scale = Vector2.ONE * value
	_place()


func set_corner(value: int) -> void:
	_corner = clampi(value, 0, 3)
	_place()


func _place() -> void:
	var canvas: Control = get_parent() as Control
	if canvas == null:
		return
	var heights := {"micro":34.0, "compact":105.0, "expanded":170.0, "laboratory":222.0}
	var height: float = heights.get(_selected_mode, 105.0)
	size = Vector2(minf(WIDTH, maxf(0.0, canvas.size.x - INSET * 2.0) / _ui_scale),
		minf(height, maxf(0.0, canvas.size.y - INSET * 2.0) / _ui_scale))
	position = Vector2(INSET if _corner % 2 == 0 else maxf(INSET, canvas.size.x - size.x * _ui_scale - INSET),
		INSET if _corner < 2 else maxf(INSET, canvas.size.y - size.y * _ui_scale - INSET))
	if not _lines.is_empty():
		_shape_lines(true)
		_prepare_charts()
	queue_redraw()


func _process(_delta: float) -> void:
	if not enabled or not is_instance_valid(_workbench):
		return
	var started: int = Time.get_ticks_usec()
	var sample_due: bool = model.observe_frame(started)
	if sample_due:
		sample_now(started, false, false)
	# Preserve the owner sampling ceiling and every callback interval. If the
	# presentation deadline coincides with acquisition, give presentation the
	# next callback rather than stacking both phases. After one deferral it
	# must run even if a slow frame makes sampling due again. No catch-up loop.
	var interval: int = BASIC_PRESENT_USEC if _selected_mode == "micro" or _selected_mode == "compact" else PRESENT_USEC
	if not frozen and (_last_present_usec < 0 or started - _last_present_usec >= interval):
		if sample_due and not _presentation_deferred:
			_presentation_deferred = true
			_scheduled_phase_deferrals += 1
		else:
			if sample_due:
				_scheduled_phase_fallbacks += 1
			_present_now(started)
	_processing_calls += 1
	_processing_usec += Time.get_ticks_usec() - started


func _observation(profile: String = "full") -> Dictionary:
	var result := {"engine_fps":Engine.get_frames_per_second(),
		"observation_profile":profile,
		"godot_static_bytes":OS.get_static_memory_usage() if profile == "full" else -1,
		"engine_drawn_frames":Engine.get_frames_drawn()}
	if not is_instance_valid(_workbench) or not is_instance_valid(_workbench.host):
		return result
	var host: Variant = _workbench.host
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var preparing: bool = not host.pending_microscenario_apply.is_empty() or _workbench.applied.is_empty()
	result.ready = not preparing and snapshot != null
	result.paused = host.paused
	result.step_pending = _workbench.step_pending
	result.actors = _workbench.applied.get("actors", []).size()
	result.bodies = 0
	if host.physical_actor_session != null:
		# Main owns this already-bounded array. Do not query PhysicsServer or
		# native state, nor copy all poses, merely to count physical parts.
		result.bodies = host.physical_actor_session.bridge._bodies.size()
		var physical_tick: Variant = host.physical_actor_session.get("tick")
		if physical_tick is int:
			result.physical_step_count = physical_tick
	var refusal: String = str(host.tower_context.get("workbench_refusal", ""))
	if not str(host._workbench_frame_error).is_empty():
		refusal = str(host._workbench_frame_error)
	result.blocked = not refusal.is_empty() or host.worker_start_error != OK
	result.reason = refusal
	if snapshot == null:
		return result
	result.world_generation = snapshot.physics_world_generation
	result.native_available = snapshot.backend_name == "native-phased"
	result.backend = snapshot.backend_name
	result.tick_index = snapshot.tick_index
	result.snapshot_published_usec = snapshot.published_usec
	if snapshot.last_native_tick_world_generation == snapshot.physics_world_generation:
		result.native_completed_usec = snapshot.last_native_tick_completed_usec
		result.native_tick_ms = snapshot.simulation_time_ms
	if snapshot.render_world_generation == snapshot.physics_world_generation:
		result.material_serial = snapshot.render_snapshot_serial
		result.material_generated_usec = snapshot.render_generated_usec
	result.blocked = bool(result.blocked) or snapshot.simulation_failed
	if snapshot.simulation_failed:
		result.reason = snapshot.last_tick_error
	if profile != "full":
		return result
	var extent: Variant = host.get("world_extent")
	if extent is Vector2i:
		result.world_width = extent.x
		result.world_height = extent.y
	result.active_blocks = snapshot.active_blocks_last_tick
	result.eligible_blocks = snapshot.eligible_blocks_last_tick
	result.deferred_blocks = snapshot.deferred_blocks_last_tick
	result.moved_cells = snapshot.moves_last_tick
	result.native_jobs = snapshot.scheduler_jobs_last_tick
	result.worker_capacity = snapshot.scheduler_thread_capacity_hint
	result.worker_overruns = snapshot.worker_overruns
	result.publication_cpu_ms = snapshot.snapshot_publication_time_ms
	result.terrain_cpu_ms = snapshot.hard_surface_packet_time_ms
	result.ack_observed_usec = snapshot.render_ack_observed_usec
	if snapshot.render_world_generation == snapshot.physics_world_generation:
		result.exchange_ms = snapshot.render_exchange_time_ms
		result.copy_ms = snapshot.snapshot_copy_time_ms
		result.pending_patches = snapshot.render_pending_patch_count
		result.pending_patch_bytes = snapshot.render_pending_patch_bytes
		result.gate_holds = snapshot.render_publication_gate_holds
	var upload: Dictionary = host._cadence_upload
	if upload.get("world_generation", -1) == snapshot.physics_world_generation:
		result.upload_completed_usec = upload.get("completed_usec", -1)
		result.upload_cpu_ms = host.upload_time_ms
	result.coalesced_snapshots = host.worker_publication_counter.coalesced
	result.rejected_materials = host.rejected_render_snapshot_count
	return result


func sample_now(now_usec: int = -1, present: bool = true, full_details: bool = true) -> Dictionary:
	# Explicit callers may refresh a visible snapshot. OFF does no collection,
	# even if a diagnostic consumer accidentally requests a sample.
	if not enabled:
		return model.latest.duplicate(true)
	var started: int = Time.get_ticks_usec()
	if now_usec < 0:
		now_usec = started
	var profile: String = "full" if full_details or expanded else ("micro" if _selected_mode == "micro" else "core")
	# Separate these elapsed wall regions; both remain within sampling and
	# scheduled processing totals, not additional additive observer work.
	var observation: Dictionary = _observation(profile)
	var acquired: int = Time.get_ticks_usec()
	model.sample(now_usec, observation)
	var modeled: int = Time.get_ticks_usec()
	_acquisition_usec += acquired - started
	_model_usec += modeled - acquired
	if present and not frozen:
		_present_now(now_usec)
	_latest_sampling_usec = Time.get_ticks_usec() - started
	_sampling_usec += _latest_sampling_usec
	_sampling_calls += 1
	return model.latest.duplicate(true) if full_details else model.latest


func _present_now(now_usec: int = -1) -> void:
	_presentation_deferred = false
	if model.latest.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	# Model publishes a new dictionary for every sample and never mutates its
	# statistics dictionary in place. Retaining that internal snapshot is safe;
	# Explicit full refresh returns and exported snapshots remain deep copies;
	# the scheduled internal path ignores its return value.
	_display_data = model.latest
	_history = model.history() if _selected_mode != "micro" else {}
	_build_lines()
	queue_redraw()
	_last_present_usec = started if now_usec < 0 else now_usec
	_presentation_usec += Time.get_ticks_usec() - started
	_presentation_calls += 1


static func _number(value: Variant, precision: int = 1) -> String:
	var number: float = float(value)
	if not is_finite(number) or number < 0.0:
		return "--"
	return ("%.*f" % [precision, number]) if number < 10000.0 else ("%.1fk" % (number / 1000.0))


static func _integer(value: Variant) -> String:
	return str(int(value)) if int(value) >= 0 else "--"


static func _duration_ms(value: Variant) -> String:
	var duration: float = float(value)
	if not is_finite(duration) or duration < 0.0:
		return "--"
	if duration >= 60000.0:
		return "%.1fm" % (duration / 60000.0)
	if duration >= 1000.0:
		return "%.1fs" % (duration / 1000.0)
	return "%.0fms" % duration


func _build_lines() -> void:
	var data: Dictionary = _display_data if not _display_data.is_empty() else model.latest
	if data.is_empty():
		return
	var stats: Dictionary = data.get("frame_statistics", {})
	if _selected_mode == "micro":
		_lines = PackedStringArray([
			"%sfps  N%s/s  %s" % [_number(data.engine_fps, 0), _number(data.native_steps_per_second), data.state],
			"basic obs<=5Hz ui<=1Hz" if not frozen else "FROZEN @ %.1fs" % (float(_frozen_at_usec) / 1000000.0)])
	else:
		_lines = PackedStringArray([
			"ENG %5sfps  FRAME %s/%sms" % [_number(data.engine_fps), _number(data.frame_mean_ms), _number(data.frame_peak_ms)],
			"NAT %5s/s  TICK %5sms  %s" % [_number(data.native_steps_per_second), _number(data.native_tick_ms), data.state],
			"PUB %5sHz AGE %6s A%s B%s" % [_number(data.material_publications_per_second), _duration_ms(data.material_age_ms), _integer(data.actors), _integer(data.bodies)],
			"p50/95/99 %s/%s/%sms" % [_number(stats.get("p50_ms", -1), 0), _number(stats.get("p95_ms", -1), 0), _number(stats.get("p99_ms", -1), 0)]
		])
		if expanded:
			_lines.append("DRAW %s/s PHY %s/s (engine)" % [_number(data.engine_draws_per_second), _number(data.physics_steps_per_second)])
			_lines.append("CPU xchg %s copy %s up %sms" % [_number(data.exchange_ms, 2), _number(data.copy_ms, 2), _number(data.upload_cpu_ms, 2)])
			_lines.append("HOLD %s PATCH %s/%sKiB" % [_integer(data.gate_holds), _integer(data.pending_patches), _number(float(data.pending_patch_bytes) / 1024.0)])
			_lines.append("COAL %s REJECT %s UPAGE %s" % [_integer(data.coalesced_snapshots), _integer(data.rejected_materials), _duration_ms(data.upload_age_ms)])
			_lines.append("GODOT %sMiB RSS/NATIVE/GPU --" % [_number(float(data.godot_static_bytes) / 1048576.0)])
		if _selected_mode == "laboratory":
			_lines.append("WORLD %sx%s BLOCK %s/%s" % [_integer(data.world_width), _integer(data.world_height), _integer(data.active_blocks), _integer(data.eligible_blocks)])
			_lines.append("MOVE %s JOB %s DEFER %s" % [_integer(data.moved_cells), _integer(data.native_jobs), _integer(data.deferred_blocks)])
			_lines.append("SLOW>50ms %s/%s PEAK %sms" % [_integer(stats.get("stalls_over_50ms", 0)), _integer(stats.get("count", 0)), _number(stats.get("max_ms", -1), 0)])
			_lines.append("SNAP %s ACK %s CPU pub %sms" % [_duration_ms(data.snapshot_age_ms), _duration_ms(data.ack_age_ms), _number(data.publication_cpu_ms, 2)])
		_lines.append("obs<=5Hz view<=%dHz win %.1fs" % [1 if _selected_mode == "compact" else 2, float(stats.get("window_seconds", 0.0))] if not frozen else "FROZEN @ %.1fs; observer LIVE" % (float(_frozen_at_usec) / 1000000.0))
	_shape_lines()
	_prepare_charts()


func _shape_lines(force: bool = false) -> void:
	_shaped_lines.resize(_lines.size())
	_shaped_strings.resize(_lines.size())
	_shaped_ascents.resize(_lines.size())
	for index: int in range(_lines.size()):
		if force or _shaped_lines[index] == null or _shaped_strings[index] != _lines[index]:
			var shaped: TextLine = _shaped_lines[index]
			if shaped == null:
				shaped = TextLine.new()
			else:
				shaped.clear()
			shaped.width = maxf(0.0, size.x - 12.0)
			shaped.add_string(_lines[index], _font, FONT_SIZE)
			# add_string marks the shape dirty. Resolve actual shaping inside
			# charged presentation work; glyph/atlas work may still occur in draw.
			_shaped_ascents[index] = shaped.get_line_ascent()
			_shaped_lines[index] = shaped
			_shaped_strings[index] = _lines[index]


func _prepare_charts() -> void:
	if _selected_mode == "micro" or _history.is_empty():
		_chart_cache.clear()
		return
	if _quad_indices.is_empty():
		_quad_indices.resize((Model.CAPACITY - 1) * 6)
		for segment: int in range(Model.CAPACITY - 1):
			var vertex: int = segment * 4
			var element: int = segment * 6
			_quad_indices[element] = vertex
			_quad_indices[element + 1] = vertex + 1
			_quad_indices[element + 2] = vertex + 2
			_quad_indices[element + 3] = vertex
			_quad_indices[element + 4] = vertex + 2
			_quad_indices[element + 5] = vertex + 3
	var chart_y: float = 6.0 + float(_lines.size()) * LINE_HEIGHT
	var width: float = (size.x - 16.0) / 3.0
	var keys := ["frame_peak_ms", "native_steps_per_second", "material_publications_per_second"]
	var labels := ["F ms", "N /s", "P Hz"]
	var floors := [16.667, 60.0, 30.0]
	var colors := [FRAME_COLOR, NATIVE_COLOR, PUBLICATION_COLOR]
	var times: PackedInt64Array = _history.get("times_usec", PackedInt64Array())
	var last: int = times[-1] if not times.is_empty() else 0
	var window: float = float(Model.CAPACITY * Model.REFRESH_USEC)
	for chart: int in range(3):
		var area := Rect2(6.0 + float(chart) * (width + 2.0), chart_y, width, 27.0)
		var values: PackedFloat64Array = _history.get(keys[chart], PackedFloat64Array())
		var peak: float = floors[chart]
		for value: float in values:
			peak = maxf(peak, value)
		var previous := Vector2.INF
		var vertices := PackedVector2Array()
		vertices.resize(maxi(0, values.size() - 1) * 4)
		var count: int = 0
		for index: int in range(values.size()):
			if values[index] < 0.0 or not is_finite(values[index]):
				previous = Vector2.INF
				continue
			var x: float = area.end.x - clampf(float(last - times[index]) / window, 0.0, 1.0) * area.size.x
			var point := Vector2(x, area.end.y - 1.0 - clampf(values[index] / peak, 0.0, 1.0) * (area.size.y - 11.0))
			if previous.is_finite():
				# Match Godot 4.7 positive-width non-AA line corners exactly.
				# Positive draw_multiline expands into one retained engine command
				# per segment; this indexed mesh is one command per whole chart.
				var half_width: Vector2 = (previous - point).orthogonal().normalized() * 0.5
				var vertex: int = count * 4
				vertices[vertex] = previous + half_width
				vertices[vertex + 1] = previous - half_width
				vertices[vertex + 2] = point - half_width
				vertices[vertex + 3] = point + half_width
				count += 1
			previous = point
		vertices.resize(count * 4)
		var indices: PackedInt32Array = _quad_indices if count == Model.CAPACITY - 1 else _quad_indices.slice(0, count * 6)
		var cached: Dictionary = _chart_cache.get(labels[chart], {})
		var label: TextLine = cached.get("label")
		var label_ascent: float = float(cached.get("label_ascent", 0.0))
		var label_text: String = "%s %.0f" % [labels[chart], peak]
		var label_width: float = maxf(0.0, area.size.x - 4.0)
		if label == null or cached.get("label_text", "") != label_text or not is_equal_approx(float(cached.get("label_width", -1.0)), label_width):
			if label == null:
				label = TextLine.new()
			else:
				label.clear()
			label.width = label_width
			label.add_string(label_text, _font, 9)
			label_ascent = label.get_line_ascent()
		_chart_cache[labels[chart]] = {"vertices":vertices, "indices":indices, "segment_count":count,
			"colors":PackedColorArray([colors[chart]]), "label":label, "label_ascent":label_ascent, "area":area,
			"label_text":label_text, "label_width":label_width}


func _draw() -> void:
	if not enabled or _lines.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	var stage_started: int = started
	if _draw_probe_enabled:
		_draw_probe_slot = _draw_probe_next * DRAW_PROBE_FIELDS.size()
		for field: int in range(DRAW_PROBE_FIELDS.size()):
			_draw_probe_records[_draw_probe_slot + field] = 0
		_draw_probe_records[_draw_probe_slot] = started
		_draw_probe_records[_draw_probe_slot + 14] = Engine.get_process_frames()
		stage_started = Time.get_ticks_usec()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.045, 0.055, 0.83))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.42, 0.48, 0.45), false)
	if _draw_probe_enabled:
		var after_panel: int = Time.get_ticks_usec()
		_draw_probe_records[_draw_probe_slot + 2] = after_panel - stage_started
		stage_started = after_panel
	if _shaped_strings != _lines:
		if _draw_probe_enabled: _draw_probe_records[_draw_probe_slot + 15] = 1
		_shape_lines()
	if _draw_probe_enabled:
		var after_fallback: int = Time.get_ticks_usec()
		_draw_probe_records[_draw_probe_slot + 3] = after_fallback - stage_started
		stage_started = after_fallback
	if not _draw_probe_enabled or _draw_probe_variant != "graph_only":
		if _draw_probe_enabled: _draw_probe_records[_draw_probe_slot + 16] = _lines.size()
		for index: int in range(_lines.size()):
			var color: Color = TEXT
			if index == 1 and _selected_mode != "micro":
				color = NATIVE_COLOR if str(_display_data.get("state", model.latest.get("state", ""))) == "RUN" else PUBLICATION_COLOR
			var line: TextLine = _shaped_lines[index]
			line.draw(get_canvas_item(), Vector2(6.0, 12.0 + float(index) * LINE_HEIGHT - _shaped_ascents[index]), color)
	if _draw_probe_enabled:
		_draw_probe_records[_draw_probe_slot + 4] = Time.get_ticks_usec() - stage_started
	if _selected_mode != "micro" and (not _draw_probe_enabled or _draw_probe_variant != "text_only"):
		var chart_y: float = 6.0 + float(_lines.size()) * LINE_HEIGHT
		var chart_width: float = (size.x - 16.0) / 3.0
		if _draw_probe_enabled: _draw_probe_chart = 0
		_draw_chart(Rect2(6.0, chart_y, chart_width, 27.0), "F ms", _history.get("frame_peak_ms", PackedFloat64Array()), FRAME_COLOR, 16.667)
		if _draw_probe_enabled: _draw_probe_chart = 1
		_draw_chart(Rect2(8.0 + chart_width, chart_y, chart_width, 27.0), "N /s", _history.get("native_steps_per_second", PackedFloat64Array()), NATIVE_COLOR, 60.0)
		if _draw_probe_enabled: _draw_probe_chart = 2
		_draw_chart(Rect2(10.0 + chart_width * 2.0, chart_y, chart_width, 27.0), "P Hz", _history.get("material_publications_per_second", PackedFloat64Array()), PUBLICATION_COLOR, 30.0)
	if _draw_probe_enabled:
		_draw_probe_next = (_draw_probe_next + 1) % DRAW_PROBE_CAPACITY
		_draw_probe_count = mini(_draw_probe_count + 1, DRAW_PROBE_CAPACITY)
		_draw_probe_total += 1
	_latest_draw_usec = Time.get_ticks_usec() - started
	if _draw_probe_enabled:
		_draw_probe_records[_draw_probe_slot + 1] = _latest_draw_usec
	_draw_usec += _latest_draw_usec
	_draw_calls += 1


func _draw_chart(area: Rect2, label: String, _values: PackedFloat64Array, color: Color, _floor_scale: float) -> void:
	var stage_started: int = Time.get_ticks_usec() if _draw_probe_enabled else 0
	draw_rect(area, Color(0.08, 0.11, 0.13, 0.55))
	if _draw_probe_enabled:
		var after_panel: int = Time.get_ticks_usec()
		_draw_probe_records[_draw_probe_slot + 5 + _draw_probe_chart * 3] = after_panel - stage_started
		stage_started = after_panel
	if not _chart_cache.has(label):
		return
	var chart: Dictionary = _chart_cache[label]
	var vertices: PackedVector2Array = chart.vertices
	if not vertices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), chart.indices, vertices, chart.colors)
		if _draw_probe_enabled: _draw_probe_records[_draw_probe_slot + 17] += 1
	if _draw_probe_enabled:
		var after_geometry: int = Time.get_ticks_usec()
		_draw_probe_records[_draw_probe_slot + 6 + _draw_probe_chart * 3] = after_geometry - stage_started
		stage_started = after_geometry
	var shaped: TextLine = chart.label
	shaped.draw(get_canvas_item(), area.position + Vector2(2.0, 9.0 - float(chart.label_ascent)), DIM)
	if _draw_probe_enabled:
		_draw_probe_records[_draw_probe_slot + 7 + _draw_probe_chart * 3] = Time.get_ticks_usec() - stage_started


func reset_observations() -> void:
	model.reset(Time.get_ticks_usec())
	_history.clear()
	_markers.clear()
	_capture_a.clear()
	_capture_b.clear()
	frozen = false
	_frozen_at_usec = -1
	if enabled:
		sample_now()
	frozen_changed.emit(false)


func set_frozen(value: bool) -> void:
	if not enabled or frozen == value:
		return
	if value:
		_present_now()
		# Explicit capture also retains history for later frozen mode changes
		# from Micro, which normally avoids all graph presentation copies.
		_history = model.history()
	frozen = value
	_frozen_at_usec = Time.get_ticks_usec() if value else -1
	if not value:
		_present_now()
	else:
		_build_lines()
		queue_redraw()
	frozen_changed.emit(value)


func bookmark(label: String = "") -> Dictionary:
	var marker := {"sample_usec":Time.get_ticks_usec(), "label":label.strip_edges().left(120),
		"world_generation":model.latest.get("world_generation", -1),
		"observed_state":model.latest.get("state", "OFF"), "mode":presentation_mode()}
	if _markers.size() == MARKER_CAPACITY:
		_markers.pop_front()
	_markers.append(marker)
	return marker.duplicate()


func capture_snapshot(label: String = "") -> Dictionary:
	if enabled:
		sample_now(-1, false, true)
	var captured := {"label":label.strip_edges().left(120), "captured_usec":Time.get_ticks_usec(),
		"mode":presentation_mode(), "metrics":model.latest.duplicate(true), "history":model.history()}
	if _capture_a.is_empty():
		_capture_a = captured
	else:
		_capture_b = captured
	return captured.duplicate(true)


func compare_snapshot() -> Dictionary:
	if _capture_a.is_empty() or _capture_b.is_empty():
		return {"available":false, "reason":"Capture A and B in the same World first."}
	var a: Dictionary = _capture_a.metrics
	var b: Dictionary = _capture_b.metrics
	if a.get("world_generation", -1) < 0 or a.get("world_generation") != b.get("world_generation"):
		return {"available":false, "reason":"Captured World identities differ or are unavailable."}
	var deltas: Dictionary = {}
	for key: String in ["native_steps_per_second", "physics_steps_per_second", "material_publications_per_second", "frame_mean_ms", "frame_peak_ms"]:
		var av: float = float(a.get(key, -1))
		var bv: float = float(b.get(key, -1))
		deltas[key] = bv - av if av >= 0.0 and bv >= 0.0 else null
	return {"available":true, "a_label":_capture_a.label, "b_label":_capture_b.label,
		"deltas_b_minus_a":deltas, "scope":"descriptive session snapshots; not a controlled benchmark"}


func diagnostic_report() -> Dictionary:
	if enabled:
		sample_now(-1, false, true)
	var version: Dictionary = Engine.get_version_info()
	return {"schema":"workbench-observer-report-v2", "source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"engine":version.string, "platform":OS.get_name(), "display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(), "snapshot":diagnostic_snapshot(),
		"history":model.history(), "markers":_markers.duplicate(true),
		"capture_a":_capture_a.duplicate(true), "capture_b":_capture_b.duplicate(true),
		"retained_session_evidence":"markers and A/B captures survive Off; timestamps and modes identify their original observations",
		"comparison":compare_snapshot(), "scope":"passive session observation; no World edits or benchmark configuration changes"}


func export_report(path: String) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var content: String = JSON.stringify(diagnostic_report(), "\t") + "\n"
	file.store_string(content)
	file.flush()
	var status: Error = file.get_error()
	file.close()
	if status != OK:
		return status
	var closed := FileAccess.open(path, FileAccess.READ)
	if closed == null:
		return FileAccess.get_open_error()
	var matches: bool = closed.get_as_text() == content
	closed.close()
	return OK if matches else ERR_FILE_CORRUPT


func diagnostic_snapshot() -> Dictionary:
	var result: Dictionary = model.diagnostics()
	result.enabled = enabled
	result.expanded = expanded
	result.mode = presentation_mode()
	result.frozen = frozen
	result.frozen_at_usec = _frozen_at_usec
	result.displayed_sample_usec = _display_data.get("sample_usec", -1)
	result.observation_age_ms = float(Time.get_ticks_usec() - int(model.latest.get("sample_usec", Time.get_ticks_usec()))) / 1000.0
	result.presentation_ceiling_hz = 1 if _selected_mode == "micro" or _selected_mode == "compact" else 2
	result.observation_ceiling_hz = 5
	result.ui_scale = _ui_scale
	result.processing_calls = _processing_calls
	result.processing_cpu_usec = _processing_usec
	result.sampling_calls = _sampling_calls
	result.sampling_cpu_usec = _sampling_usec
	result.acquisition_wall_usec = _acquisition_usec
	result.model_wall_usec = _model_usec
	result.scheduled_phase_deferrals = _scheduled_phase_deferrals
	result.scheduled_phase_fallbacks = _scheduled_phase_fallbacks
	result.presentation_deferred = _presentation_deferred
	result.presentation_calls = _presentation_calls
	result.presentation_cpu_usec = _presentation_usec
	result.draw_calls = _draw_calls
	result.draw_submission_cpu_usec = _draw_usec
	result.scope = "CPU_side_elapsed_wall_regions_not_OS_CPU_consumption_excludes_GPU_compositing_and_system_overhead"
	result.lines = _lines.duplicate()
	return result
