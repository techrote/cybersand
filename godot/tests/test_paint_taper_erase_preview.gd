extends SceneTree

# Exercise the production overlay's draw dispatch and logical fill footprints.
# The sink records submitted regions without a display; it does not claim a
# framebuffer, native edit, performance or mounted Workbench acceptance result.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")

class FixtureHost extends Control:
	var current_view_size := Vector2i(64, 64)
	func view_content_rect() -> Rect2: return Rect2(Vector2.ZERO, Vector2(current_view_size))
	func presentation_camera_origin() -> Vector2: return Vector2.ZERO

class FixtureEditor extends Control:
	var host: Control
	var bench := {"applied":{"fixture":true},"strata":null}
	var shelf: Control
	var review: Control
	var selection := Rect2i()
	var cursor := Vector2i(22, 22)
	var anchor := Vector2i(10, 10)
	var dragging := true
	var drag_erase := true
	var _live_stroke := false
	var stroke: Array[Vector2i] = [Vector2i(10, 10), Vector2i(22, 10), Vector2i(22, 22)]
	var active := true
	var brush_radius := 0
	var selected_tool := "Taper Line"
	var canvas_extent := Vector2i(512, 512)
	func paint_mode_active() -> bool: return active
	func extent() -> Vector2i: return canvas_extent
	func tool_name() -> String: return selected_tool
	func radius() -> int: return brush_radius

class RegionSink extends "res://scripts/workbench_paint_editor_overlay.gd":
	var fills: Dictionary = {}
	var notes: Array[String] = []
	func _draw_region(region: Rect2i, fill: Color, _edge: Color = Color.TRANSPARENT) -> void:
		if fill.a <= 0.0: return
		for y: int in range(region.position.y, region.end.y):
			for x: int in range(region.position.x, region.end.x): fills[Vector2i(x, y)] = true
	func _note(_cell: Vector2i, text: String) -> void: notes.append(text)
	func observe() -> Dictionary:
		fills.clear()
		notes.clear()
		_draw()
		return fills.duplicate()

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("PAINT_TAPER_ERASE_PREVIEW: " + message)

# Independent distance oracle for the fixed horizontal-then-vertical gesture;
# no production rasterizer or overlay cache is used to obtain its expected set.
func elbow_cells(radius: int) -> Dictionary:
	var expected := {}
	for y: int in range(64):
		for x: int in range(64):
			var horizontal_dx := x - clampi(x, 10, 22)
			var horizontal_dy := y - 10
			var vertical_dx := x - 22
			var vertical_dy := y - clampi(y, 10, 22)
			if mini(horizontal_dx * horizontal_dx + horizontal_dy * horizontal_dy,
					vertical_dx * vertical_dx + vertical_dy * vertical_dy) <= radius * radius:
				expected[Vector2i(x, y)] = true
	return expected

func _run() -> void:
	var host := FixtureHost.new()
	var editor := FixtureEditor.new()
	editor.host = host
	var overlay := RegionSink.new()
	overlay.editor = editor
	for radius: int in [0, 2]:
		editor.brush_radius = radius
		overlay.invalidate()
		var observed := overlay.observe()
		expect(observed == elbow_cells(radius), "paused right-drag previews every curved eraser cell, radius %d" % radius)
		expect(observed.has(Vector2i(22, 10)) and not observed.has(Vector2i(16, 16)),
			"curved eraser retains its elbow without an anchor-to-cursor diagonal, radius %d" % radius)
		expect(overlay._line_key.is_empty(), "right-drag does not submit a second line preview")
	# The same gesture under the ordinary Eraser remains the positive control.
	editor.selected_tool = "Eraser"
	overlay.invalidate()
	expect(overlay.observe() == elbow_cells(2), "Taper right-drag and ordinary Eraser have the same logical footprint")
	editor.selected_tool = "Taper Line"
	editor._live_stroke = true
	overlay.invalidate()
	expect(overlay.observe().is_empty() and overlay._stroke_seen == 0,
		"running right-drag never previews an interpolated paused stroke")
	editor._live_stroke = false
	editor.drag_erase = false
	overlay.invalidate()
	var tapered := overlay.observe()
	var plan: Dictionary = Shapes.line(editor.anchor, editor.cursor, 2, editor.extent(), 16384, true)
	var expected_taper := {}
	for offset: int in range(0, plan.cells.size(), 2):
		expected_taper[Vector2i(plan.cells[offset], plan.cells[offset + 1])] = true
	expect(plan.accepted and tapered == expected_taper, "left-drag still uses the canonical directed tapered plan")
	editor.drag_erase = true
	editor.canvas_extent = Vector2i(2048, 2048)
	editor.brush_radius = 24
	editor.anchor = Vector2i(30, 30)
	editor.cursor = Vector2i(2000, 2000)
	editor.stroke = [editor.anchor, Vector2i(2000, 30), editor.cursor]
	overlay.invalidate()
	expect(overlay.observe().is_empty() and overlay._stroke_bounds_only and overlay.notes.has("bounds preview"),
		"large eraser preview retains the existing bounded fallback without claiming exact filled cells")
	editor.active = false
	expect(overlay.observe().is_empty() and overlay._stroke_seen == 0, "leaving paint mode clears the stroke cache")
	overlay.free()
	editor.free()
	host.free()
	print("PAINT_TAPER_ERASE_PREVIEW checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
