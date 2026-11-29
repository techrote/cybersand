extends Control
## Tiny Workbench HUD. The existing owners supply immutable/cached values;
## toggling this Control never changes native sampling, publication or physics.

signal enabled_changed(value: bool)
signal expanded_changed(value: bool)

const Model = preload("res://scripts/workbench_netgraph_model.gd")
const WIDTH: float = 314.0
const INSET: float = 6.0
const FONT_SIZE: int = 11
const LINE_HEIGHT: float = 13.0
const TEXT: Color = Color(0.86, 0.91, 0.94)
const DIM: Color = Color(0.58, 0.67, 0.71)
const FRAME_COLOR: Color = Color(0.48, 0.79, 0.95)
const NATIVE_COLOR: Color = Color(0.55, 0.89, 0.66)
const PUBLICATION_COLOR: Color = Color(0.95, 0.76, 0.43)

var enabled: bool = false
var expanded: bool = false
var model: RefCounted = Model.new()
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
	enabled_changed.emit(value)


func toggle() -> void:
	set_enabled(not enabled)


func set_expanded(value: bool) -> void:
	if expanded == value:
		return
	expanded = value
	_place()
	if enabled:
		sample_now()
	expanded_changed.emit(value)


func toggle_expanded() -> void:
	set_expanded(not expanded)
	set_enabled(true)


func set_corner(value: int) -> void:
	_corner = clampi(value, 0, 3)
	_place()


func _place() -> void:
	var canvas: Control = get_parent() as Control
	if canvas == null:
		return
	var height: float = 144.0 if expanded else 79.0
	size = Vector2(minf(WIDTH, maxf(0.0, canvas.size.x - INSET * 2.0)), minf(height, maxf(0.0, canvas.size.y - INSET * 2.0)))
	position = Vector2(INSET if _corner % 2 == 0 else maxf(INSET, canvas.size.x - size.x - INSET),
		INSET if _corner < 2 else maxf(INSET, canvas.size.y - size.y - INSET))
	queue_redraw()


func _process(_delta: float) -> void:
	if not enabled or not is_instance_valid(_workbench):
		return
	var started: int = Time.get_ticks_usec()
	if model.observe_frame(started):
		sample_now(started)
	_processing_calls += 1
	_processing_usec += Time.get_ticks_usec() - started


func _observation() -> Dictionary:
	var result := {"engine_fps":Engine.get_frames_per_second(),
		"godot_static_bytes":OS.get_static_memory_usage() if expanded else -1}
	if not is_instance_valid(_workbench) or not is_instance_valid(_workbench.host):
		return result
	var host: Variant = _workbench.host
	var snapshot: Variant = host.latest_snapshot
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
		result.exchange_ms = snapshot.render_exchange_time_ms
		result.copy_ms = snapshot.snapshot_copy_time_ms
		result.pending_patches = snapshot.render_pending_patch_count
		result.pending_patch_bytes = snapshot.render_pending_patch_bytes
		result.gate_holds = snapshot.render_publication_gate_holds
	var upload: Dictionary = host._cadence_upload
	if upload.get("world_generation", -1) == snapshot.physics_world_generation:
		result.upload_completed_usec = upload.get("completed_usec", -1)
		result.upload_cpu_ms = host.upload_time_ms
	result.blocked = bool(result.blocked) or snapshot.simulation_failed
	if snapshot.simulation_failed:
		result.reason = snapshot.last_tick_error
	result.coalesced_snapshots = host.worker_publication_counter.coalesced
	result.rejected_materials = host.rejected_render_snapshot_count
	return result


func sample_now(now_usec: int = -1) -> Dictionary:
	# Explicit test/diagnostic refresh. The ordinary callback requests it at
	# most five times per second; the disabled overlay never schedules work.
	var started: int = Time.get_ticks_usec()
	if now_usec < 0:
		now_usec = started
	model.sample(now_usec, _observation())
	_history = model.history()
	_build_lines()
	queue_redraw()
	_latest_sampling_usec = Time.get_ticks_usec() - started
	_sampling_usec += _latest_sampling_usec
	_sampling_calls += 1
	return model.latest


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
	var data: Dictionary = model.latest
	_lines = PackedStringArray([
		"ENG %5sfps  FRAME %s/%sms" % [_number(data.engine_fps), _number(data.frame_mean_ms), _number(data.frame_peak_ms)],
		"NAT %5s/s  TICK %5sms  %s" % [_number(data.native_steps_per_second), _number(data.native_tick_ms), data.state],
		"PUB %5sHz AGE %6s A%s B%s" % [_number(data.material_publications_per_second), _duration_ms(data.material_age_ms), _integer(data.actors), _integer(data.bodies)]
	])
	if expanded:
		_lines.append("CPU xchg %s copy %s up %sms" % [_number(data.exchange_ms, 2), _number(data.copy_ms, 2), _number(data.upload_cpu_ms, 2)])
		_lines.append("HOLD %s PATCH %s/%sKiB" % [_integer(data.gate_holds), _integer(data.pending_patches), _number(float(data.pending_patch_bytes) / 1024.0)])
		_lines.append("COAL %s REJECT %s UPAGE %s" % [_integer(data.coalesced_snapshots), _integer(data.rejected_materials), _duration_ms(data.upload_age_ms)])
		_lines.append("GODOT %sMiB  RSS -- NATIVE --" % [_number(float(data.godot_static_bytes) / 1048576.0)])
		_lines.append("GPU --  collect %dus draw %dus" % [_latest_sampling_usec, _latest_draw_usec])


func _draw() -> void:
	if not enabled or _lines.is_empty():
		return
	var started: int = Time.get_ticks_usec()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.045, 0.055, 0.73))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.42, 0.48, 0.28), false)
	for index: int in range(_lines.size()):
		var color: Color = TEXT
		if index == 1:
			color = NATIVE_COLOR if model.latest.state == "RUN" else PUBLICATION_COLOR
		_font.draw_string(get_canvas_item(), Vector2(6.0, 12.0 + float(index) * LINE_HEIGHT),
			_lines[index], HORIZONTAL_ALIGNMENT_LEFT, size.x - 12.0, FONT_SIZE, color)
	var chart_y: float = 6.0 + float(_lines.size()) * LINE_HEIGHT
	var chart_width: float = (size.x - 16.0) / 3.0
	_draw_chart(Rect2(6.0, chart_y, chart_width, 27.0), "F ms", _history.get("frame_peak_ms", PackedFloat64Array()), FRAME_COLOR, 16.667)
	_draw_chart(Rect2(8.0 + chart_width, chart_y, chart_width, 27.0), "N /s", _history.get("native_steps_per_second", PackedFloat64Array()), NATIVE_COLOR, 60.0)
	_draw_chart(Rect2(10.0 + chart_width * 2.0, chart_y, chart_width, 27.0), "P Hz", _history.get("material_publications_per_second", PackedFloat64Array()), PUBLICATION_COLOR, 30.0)
	_latest_draw_usec = Time.get_ticks_usec() - started
	_draw_usec += _latest_draw_usec
	_draw_calls += 1


func _draw_chart(area: Rect2, label: String, values: PackedFloat64Array, color: Color, floor_scale: float) -> void:
	draw_rect(area, Color(0.08, 0.11, 0.13, 0.55))
	var peak: float = floor_scale
	for value: float in values:
		peak = maxf(peak, value)
	var times: PackedInt64Array = _history.get("times_usec", PackedInt64Array())
	var last: int = times[times.size() - 1] if not times.is_empty() else 0
	var window: float = float(Model.CAPACITY * Model.REFRESH_USEC)
	var previous := Vector2.INF
	# Endpoint pairs preserve every existing disconnected segment, including
	# unavailable gaps, while avoiding one CanvasItem submission per segment.
	# The 96-entry history bounds this temporary array to 190 points.
	var segments := PackedVector2Array()
	for index: int in range(values.size()):
		if values[index] < 0.0 or not is_finite(values[index]):
			previous = Vector2.INF
			continue
		var x: float = area.end.x - clampf(float(last - times[index]) / window, 0.0, 1.0) * area.size.x
		var point := Vector2(x, area.end.y - 1.0 - clampf(values[index] / peak, 0.0, 1.0) * (area.size.y - 11.0))
		if previous.is_finite():
			segments.append(previous)
			segments.append(point)
		previous = point
	if not segments.is_empty():
		draw_multiline(segments, color, 1.0, false)
	_font.draw_string(get_canvas_item(), area.position + Vector2(2.0, 9.0), "%s %.0f" % [label, peak],
		HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 4.0, 9, DIM)


func diagnostic_snapshot() -> Dictionary:
	var result: Dictionary = model.diagnostics()
	result.enabled = enabled
	result.expanded = expanded
	result.processing_calls = _processing_calls
	result.processing_cpu_usec = _processing_usec
	result.sampling_calls = _sampling_calls
	result.sampling_cpu_usec = _sampling_usec
	result.draw_calls = _draw_calls
	result.draw_submission_cpu_usec = _draw_usec
	result.scope = "CPU_side_elapsed_wall_regions_not_OS_CPU_consumption_excludes_GPU_compositing_and_system_overhead"
	result.lines = _lines.duplicate()
	return result
