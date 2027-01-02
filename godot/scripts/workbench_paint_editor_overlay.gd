extends Control

# Presentation only: pointer/World authority remains with the existing host.
# Preview IDs come from the copied native-material packet, never RG8 pixels.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const MAX_PREVIEW_CELLS: int = 16384
const MAX_TRUE_CELLS: int = 65536      # the finished picture costs one texture, however many cells the stamp has
const MAX_MATERIAL_SPANS: int = 16384
const PREVIEW := Color(0.35, 0.85, 1.0, 0.36)
const EDGE := Color(0.6, 0.92, 1.0, 0.95)
const ERASE := Color(1.0, 0.38, 0.35, 0.32)
const SELECTION := Color(1.0, 0.8, 0.3, 0.95)

const TruePreview = preload("res://scripts/workbench_true_preview.gd")
var true_preview := TruePreview.new()
var _dab: Dictionary = {}
var _dab_key: Array = []
var _true_wanted := false
var editor: Control
var _content := Rect2()
var _camera := Vector2.ZERO
var _scale := Vector2.ONE
var _extent := Vector2i.ZERO
var _line_key: Array = []
var _line_spans: Array[Rect2i] = []
var _line_bounds_only: bool = false
var _clipboard: Dictionary = {}
var _clipboard_spans: Array[Dictionary] = []
var _clipboard_bounds_only: bool = false
var _clipboard_skip_empty := false
var _stroke_seen: int = 0
var _stroke_radius: int = -1
var _stroke_first := Vector2i(-1, -1)
var _stroke_cells: Dictionary = {}
var _stroke_spans: Array[Rect2i] = []
var _stroke_bounds := Rect2i()
var _stroke_bounds_only: bool = false
var _procedural_key: Array = []
var _procedural_clip: Dictionary = {}
var _procedural_plan: Dictionary = {}
var _procedural_spans: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 80
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true


func _process(_delta: float) -> void:
	# All expensive previews are cached. A redraw reflects pan/zoom and clears
	# cancellation immediately, including a cancelled drag over another panel.
	queue_redraw()
	_true_wanted = _true_picture()


func _exit_tree() -> void:
	true_preview.end()


# Paused, on Play, nothing in flight: show the finished picture itself instead of a tint over the old one.
func _true_picture() -> bool:
	if editor == null or not is_instance_valid(editor) or editor.host == null or not true_preview.on or not editor.paint_mode_active() \
			or not editor.host.paused or editor.busy() or not is_visible_in_tree() or not _on_play():
		true_preview.end()
		return false
	var tool: String = editor.tool_name()
	var cursor: Vector2i = editor.cursor
	var area: Vector2i = editor.extent()
	var clip: Dictionary = {}
	var at := cursor
	var skip := false
	var art := false
	var smith: Variant = editor.bench.get("worldsmith")
	if is_instance_valid(smith) and smith.active():
		clip = smith.clip()
		at = clip.get("at",cursor)
	elif is_instance_valid(editor.shelf) and editor.shelf.compare.button_pressed:
		clip = editor.shelf.clip()
		at = clip.get("at",cursor)
	elif is_instance_valid(editor.review) and editor.review.visible:
		clip = editor.review.clip()
		at = clip.get("at",cursor)
		art = not clip.is_empty()
	elif tool == "GEN brush" and is_instance_valid(editor.gen_brush):
		clip = editor.gen_brush.clip()
		at = clip.get("at",cursor)
	elif cursor.x >= 0 and cursor.y >= 0 and cursor.x < area.x and cursor.y < area.y and not editor.drag_erase:
		if tool == "Paste" and not editor.dragging and editor.clipboard.has("size"):
			if editor.clipboard.materials.size() <= MAX_TRUE_CELLS and cursor.x+editor.clipboard.size.x <= area.x and cursor.y+editor.clipboard.size.y <= area.y:
				clip = editor.clipboard
				skip = editor._transparent_paste.button_pressed
		elif tool in ["Brush","Line","Taper Line"] and (tool != "Brush" or not editor.dragging):
			var from: Vector2i = editor.anchor if editor.dragging else cursor
			var key: Array = [from,cursor,editor.radius(),area,tool,editor.paint_value()]
			if key != _dab_key:
				_dab_key = key
				_dab = {}
				if _reasonable_preview(from,cursor,editor.radius()):
					var plan: Dictionary = Shapes.line(from,cursor,editor.radius(),area,MAX_PREVIEW_CELLS,tool == "Taper Line")
					if plan.get("accepted",false): _dab = TruePreview.dab(_cell_spans(plan.cells),editor.paint_value())
			clip = _dab
			at = clip.get("at",cursor)
	return true_preview.show(editor.host.world_view,editor.host.glow_source_shader,editor.host.world_shader,
		clip,at,skip,[editor.host.last_uploaded_world_generation,editor.host.last_uploaded_revision],
		art,editor.host.glow_composite_shader if art else null)


func _on_play() -> bool:
	var layers: Variant = editor.bench.strata
	return not is_instance_valid(layers) or not layers.enabled() or layers.active_layer() == "play"


func invalidate() -> void:
	_line_key.clear()
	_procedural_key.clear()
	_procedural_clip={}
	_procedural_plan={}
	_procedural_spans.clear()
	_clipboard = {}
	_reset_stroke()
	queue_redraw()


func _draw() -> void:
	if editor == null or not is_instance_valid(editor) or not editor.paint_mode_active():
		_reset_stroke()
		return
	var smith: Variant = editor.bench.get("worldsmith")
	if is_instance_valid(smith) and smith.active():
		_reset_stroke()
		return
	var host: Control = editor.host
	if host == null or editor.bench.applied.is_empty():
		return
	_content = host.view_content_rect()
	var view_size: Vector2i = host.current_view_size
	if not _content.has_area() or view_size.x <= 0 or view_size.y <= 0:
		return
	_camera = host.presentation_camera_origin()
	_scale = _content.size / Vector2(view_size)
	_extent = editor.extent()
	if _on_play() and is_instance_valid(editor.shelf) and editor.shelf.compare.button_pressed:
		editor.shelf.clip()
		editor.shelf.guide(self,_true_wanted)
		return
	if _on_play() and is_instance_valid(editor.review) and editor.review.visible:
		if editor.review.guide(self,_true_wanted):
			_reset_stroke()
			return
	if editor.tool_name() == "GEN brush" and is_instance_valid(editor.gen_brush):
		if _on_play(): editor.gen_brush.draw_guide(self,_true_wanted)
		return
	var selection: Rect2i = editor.selection
	if selection.has_area():
		_draw_region(selection, Color(SELECTION, 0.05), SELECTION)
	var cursor: Vector2i = editor.cursor
	if cursor.x < 0 or cursor.y < 0 or cursor.x >= _extent.x or cursor.y >= _extent.y:
		if not editor.dragging:
			_reset_stroke()
		return
	var tool: String = editor.tool_name()
	# A right drag submits an eraser stroke even when Paste is selected.
	if tool == "Paste" and editor.dragging and editor.drag_erase: tool = "Brush"
	var erasing: bool = tool == "Eraser" or editor.drag_erase
	var tint: Color = ERASE if erasing else PREVIEW
	var edge: Color = Color(1.0, 0.6, 0.5, 0.95) if erasing else EDGE
	var radius: int = editor.radius()
	if tool in Procedural.TOOLS and not erasing:
		_draw_procedural(tool,cursor,radius,edge)
		_reset_stroke()
		return
	if tool == "Paste":
		_draw_paste(cursor, editor.clipboard)
		_reset_stroke()
		return
	if editor.dragging and tool in ["Rectangle", "Outline", "Select"]:
		var region: Rect2i = editor.drag_region()
		if tool == "Rectangle":
			_draw_region(region, tint, edge)
		elif tool == "Outline":
			_draw_outline_cells(region, tint)
			_draw_region(region, Color.TRANSPARENT, edge)
		else:
			_draw_region(region, Color(SELECTION, 0.08), SELECTION)
		_reset_stroke()
		return
	# Running edits publish actual disc samples; never preview an interpolated
	# paused stroke across cells that were not admitted to the native queue.
	if editor.dragging and not editor._live_stroke and (tool in ["Brush", "Eraser"] or (tool == "Taper Line" and erasing)):
		_draw_stroke(editor.stroke, radius, tint, edge)
	else:
		_reset_stroke()
	if tool == "Taper Line" and erasing and editor.dragging:
		# Right-button drag submits an ordinary eraser stroke, not a tapered line.
		return
	if tool in ["Brush", "Eraser", "Line", "Taper Line"]:
		var from_cell: Vector2i = editor.anchor if editor.dragging and tool in ["Line", "Taper Line"] else cursor
		_draw_line_preview(from_cell, cursor, radius, tint, edge, tool == "Taper Line" and not erasing)
	elif tool == "Fill":
		var centre: Vector2 = _point(Vector2(cursor) + Vector2(0.5, 0.5))
		draw_line(centre - Vector2(6, 0), centre + Vector2(6, 0), edge, 1.0)
		draw_line(centre - Vector2(0, 6), centre + Vector2(0, 6), edge, 1.0)
		_draw_region(Rect2i(cursor, Vector2i.ONE), tint, edge)
	else:
		_draw_region(Rect2i(cursor, Vector2i.ONE), Color.TRANSPARENT, edge)


func _point(cell: Vector2) -> Vector2:
	return _content.position + (cell - _camera) * _scale


func _screen_region(region: Rect2i) -> Rect2:
	var bounded: Rect2i = region.intersection(Rect2i(Vector2i.ZERO, _extent))
	if not bounded.has_area():
		return Rect2()
	return Rect2(_point(Vector2(bounded.position)), Vector2(bounded.size) * _scale).intersection(_content)


func draw_join(area: Rect2i, picture: ImageTexture, gaps: Array) -> void:
	var rect := Rect2(_point(Vector2(area.position)),Vector2(area.size)*_scale)
	preload("res://scripts/workbench_art_fit.gd").draw(self,rect,_content,picture,gaps)


func _draw_region(region: Rect2i, fill: Color, edge: Color = Color.TRANSPARENT) -> void:
	var screen: Rect2 = _screen_region(region)
	if not screen.has_area():
		return
	if fill.a > 0.0:
		draw_rect(screen, fill, true)
	if edge.a > 0.0:
		draw_rect(screen, Color(0.03, 0.05, 0.07, 0.85), false, 3.0)
		draw_rect(screen, edge, false, 1.0)


func _draw_outline_cells(region: Rect2i, tint: Color) -> void:
	if not region.has_area():
		return
	_draw_region(Rect2i(region.position, Vector2i(region.size.x, 1)), tint)
	if region.size.y > 1:
		_draw_region(Rect2i(region.position + Vector2i(0, region.size.y - 1), Vector2i(region.size.x, 1)), tint)
	if region.size.y > 2:
		_draw_region(Rect2i(region.position + Vector2i(0, 1), Vector2i(1, region.size.y - 2)), tint)
		if region.size.x > 1:
			_draw_region(Rect2i(region.position + Vector2i(region.size.x - 1, 1), Vector2i(1, region.size.y - 2)), tint)


func _line_bounds(a: Vector2i, b: Vector2i, radius: int) -> Rect2i:
	var start := Vector2i(mini(a.x, b.x), mini(a.y, b.y)) - Vector2i(radius, radius)
	var finish := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y)) + Vector2i(radius + 1, radius + 1)
	return Rect2i(start, finish - start)


func _reasonable_preview(a: Vector2i, b: Vector2i, radius: int) -> bool:
	# Conservative cost guard before entering the canonical rasterizer. This
	# is a preview limit only; it never changes the committed operation.
	var diameter: int = radius * 2 + 1
	return (absi(a.x - b.x) + absi(a.y - b.y) + diameter) * diameter <= MAX_PREVIEW_CELLS


func _draw_line_preview(a: Vector2i, b: Vector2i, radius: int, tint: Color, edge: Color, taper: bool = false) -> void:
	var key: Array = [a, b, radius, _extent, taper]
	if key != _line_key:
		_line_key = key
		_line_spans.clear()
		_line_bounds_only = not _reasonable_preview(a, b, radius)
		if not _line_bounds_only:
			var plan: Dictionary = Shapes.line(a, b, radius, _extent, MAX_PREVIEW_CELLS, taper)
			_line_bounds_only = not plan.get("accepted", false)
			if not _line_bounds_only:
				_line_spans = _cell_spans(plan.cells)
	if _line_bounds_only:
		_draw_region(_line_bounds(a, b, radius), Color.TRANSPARENT, edge)
		_note(b, "bounds preview")
		return
	if not (_true_wanted and tint == PREVIEW):
		for span: Rect2i in _line_spans: _draw_region(span, tint)
	if a == b:
		_draw_region(Rect2i(b, Vector2i.ONE), Color.TRANSPARENT, edge)


func _cell_spans(cells: PackedInt32Array) -> Array[Rect2i]:
	var spans: Array[Rect2i] = []
	for offset: int in range(0, cells.size(), 2):
		var x: int = cells[offset]
		var y: int = cells[offset + 1]
		if not spans.is_empty():
			var last: Rect2i = spans.back()
			if last.position.y == y and last.end.x == x:
				last.size.x += 1
				spans[spans.size() - 1] = last
				continue
		spans.append(Rect2i(Vector2i(x, y), Vector2i.ONE))
	return spans


func _reset_stroke() -> void:
	_stroke_seen = 0
	_stroke_radius = -1
	_stroke_first = Vector2i(-1, -1)
	_stroke_cells.clear()
	_stroke_spans.clear()
	_stroke_bounds = Rect2i()
	_stroke_bounds_only = false


func _draw_stroke(points: Array[Vector2i], radius: int, tint: Color, edge: Color) -> void:
	if points.is_empty():
		return
	if _stroke_radius != radius or _stroke_first != points[0] or points.size() < _stroke_seen:
		_reset_stroke()
		_stroke_radius = radius
		_stroke_first = points[0]
	var changed: bool = points.size() != _stroke_seen
	for i: int in range(_stroke_seen, points.size()):
		var a: Vector2i = points[maxi(0, i - 1)]
		var b: Vector2i = points[i]
		var bounds: Rect2i = _line_bounds(a, b, radius)
		_stroke_bounds = bounds if not _stroke_bounds.has_area() else _stroke_bounds.merge(bounds)
		if _stroke_bounds_only:
			continue
		if not _reasonable_preview(a, b, radius):
			_stroke_bounds_only = true
			continue
		var plan: Dictionary = Shapes.line(a, b, radius, _extent, MAX_PREVIEW_CELLS)
		if not plan.get("accepted", false):
			_stroke_bounds_only = true
			continue
		var cells: PackedInt32Array = plan.cells
		for offset: int in range(0, cells.size(), 2):
			var cell_key: int = cells[offset + 1] * _extent.x + cells[offset]
			_stroke_cells[cell_key] = true
			if _stroke_cells.size() > MAX_PREVIEW_CELLS:
				_stroke_bounds_only = true
				break
	_stroke_seen = points.size()
	if _stroke_bounds_only:
		_stroke_cells.clear()
		_stroke_spans.clear()
		_draw_region(_stroke_bounds, Color.TRANSPARENT, edge)
		_note(points.back(), "bounds preview")
		return
	if changed:
		var keys: Array = _stroke_cells.keys()
		keys.sort()
		var cells := PackedInt32Array()
		cells.resize(keys.size() * 2)
		for i: int in range(keys.size()):
			cells[i * 2] = int(keys[i]) % _extent.x
			cells[i * 2 + 1] = int(int(keys[i]) / _extent.x)
		_stroke_spans = _cell_spans(cells)
	for span: Rect2i in _stroke_spans:
		_draw_region(span, tint)


func _draw_procedural(tool: String,to: Vector2i,radius: int,edge: Color) -> void:
	var from: Vector2i = editor.anchor if editor.dragging else to
	var p: Dictionary = editor.procedural_options
	var clip: Dictionary = editor.clipboard
	var selection: Rect2i = editor.selection
	var region: Rect2i = Procedural.bounds(tool,from,to,radius,_extent,p,clip,selection)
	if not region.has_area(): return
	if not Rect2i(Vector2i.ZERO,_extent).encloses(region):
		_draw_region(region,Color.TRANSPARENT,Color(1.0,0.35,0.3,0.95))
		_note(to,"outside canvas")
		return
	# Replacement must capture actual stored IDs on release. Bounds are not
	# presented as an exact affected-cell preview before source capture.
	if tool=="Replace Material":
		_draw_region(region,Color(0.6,0.7,1.0,0.12),edge)
		_note(to,"replace: capture on release")
		return
	if region.get_area()>MAX_PREVIEW_CELLS:
		_draw_region(region,Color.TRANSPARENT,edge)
		_note(to,"bounds preview · %d cells max" % region.get_area())
		return
	var key: Array = [tool,from,to,radius,_extent,editor.paint_value(),p.duplicate(),selection]
	if key!=_procedural_key or not is_same(_procedural_clip,clip):
		_procedural_key=key
		_procedural_clip=clip
		_procedural_plan=Procedural.plan(tool,from,to,radius,int(editor.paint_value()),_extent,p,clip,selection,MAX_PREVIEW_CELLS)
		_procedural_spans.clear()
		if _procedural_plan.get("accepted",false):
			var cells: PackedInt32Array = _procedural_plan.cells
			var i: int = 0
			while i<cells.size():
				var start: int = cells[i]
				var y: int = cells[i+1]
				var material: int = cells[i+2]
				var finish: int = start+1
				i+=3
				while i<cells.size() and cells[i]==finish and cells[i+1]==y and cells[i+2]==material:
					finish+=1
					i+=3
				_procedural_spans.append({"region":Rect2i(start,y,finish-start,1),"material":material})
	if not _procedural_plan.get("accepted",false):
		_draw_region(region,Color.TRANSPARENT,Color(1.0,0.35,0.3,0.95))
		_note(to,"preview refused")
		return
	for span: Dictionary in _procedural_spans:
		_draw_region(span.region,_material_tint(int(span.material)))
	_draw_region(region,Color.TRANSPARENT,edge)
	_note(to,"%d cells" % int(_procedural_plan.count))


func _cache_paste(clipboard: Dictionary, skip_empty: bool) -> bool:
	var stamp_size: Vector2i = clipboard.get("size", Vector2i.ZERO)
	var materials: PackedInt32Array = clipboard.get("materials", PackedInt32Array())
	if stamp_size.x <= 0 or stamp_size.y <= 0 or materials.size() != stamp_size.x * stamp_size.y or materials.size() > Shapes.MAX_CELLS:
		return false
	if not is_same(_clipboard, clipboard) or _clipboard_skip_empty != skip_empty:
		_clipboard = clipboard
		_clipboard_skip_empty = skip_empty
		_clipboard_spans.clear()
		_clipboard_bounds_only = false
		for y: int in range(stamp_size.y):
			var x: int = 0
			while x < stamp_size.x:
				var material_id: int = materials[y * stamp_size.x + x]
				var start: int = x
				x += 1
				while x < stamp_size.x and materials[y * stamp_size.x + x] == material_id:
					x += 1
				if skip_empty and material_id == 0: continue
				if _clipboard_spans.size() >= MAX_MATERIAL_SPANS:
					_clipboard_bounds_only = true
					break
				_clipboard_spans.append({"region": Rect2i(start, y, x - start, 1), "material": material_id})
			if _clipboard_bounds_only:
				_clipboard_spans.clear()
				break
	return true


func _draw_paste(cursor: Vector2i, clipboard: Dictionary) -> void:
	if not _cache_paste(clipboard, editor._transparent_paste.button_pressed): return
	var stamp_size: Vector2i = clipboard.size
	var valid: bool = cursor.x + stamp_size.x <= _extent.x and cursor.y + stamp_size.y <= _extent.y
	var blank := _clipboard_skip_empty and not _clipboard_bounds_only and _clipboard_spans.is_empty()
	var edge: Color = EDGE if valid and not blank else Color(1.0, 0.35, 0.3, 0.95)
	if not _clipboard_bounds_only and not _true_wanted:
		for span: Dictionary in _clipboard_spans:
			var region: Rect2i = span.region
			region.position += cursor
			_draw_region(region, _material_tint(int(span.material)))
	_draw_region(Rect2i(cursor, stamp_size), Color.TRANSPARENT, edge)
	if not valid:
		_note(cursor, "paste exceeds world")
	elif blank:
		_note(cursor, "only Empty · nothing to paste")
	elif _clipboard_bounds_only:
		_note(cursor, "bounds only · skip Empty" if _clipboard_skip_empty else "bounds preview")
	elif _clipboard_skip_empty:
		_note(cursor, "skip Empty")


func _material_tint(material_id: int) -> Color:
	if material_id == 0:
		return Color(0.8, 0.85, 0.9, 0.16)
	# Distinct-ID preview tint, not an alternative material appearance catalogue.
	return Color.from_hsv(fposmod(float(material_id) * 0.61803398875, 1.0), 0.58, 1.0, 0.52)


func _note(cell: Vector2i, text: String) -> void:
	var position: Vector2 = _point(Vector2(cell)) + Vector2(10, -8)
	position.x = clampf(position.x, _content.position.x + 6, maxf(_content.position.x + 6, _content.end.x - 165))
	position.y = clampf(position.y, _content.position.y + 18, _content.end.y - 6)
	var font: Font = ThemeDB.fallback_font
	draw_string_outline(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.03, 0.05, 0.07, 0.95))
	draw_string(font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, EDGE)
