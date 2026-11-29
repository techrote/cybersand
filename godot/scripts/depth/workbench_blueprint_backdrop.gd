extends Control

# Optional ordinary-canvas presentation. Borrow Strata's transparent-Empty LUT
# seam; never create a decorative World, native cell, history item or saved field.
# Active authored Strata owns its complete backdrop, so the grid stands aside.
const StrataPresentation = preload("res://scripts/depth/workbench_strata_presentation.gd")
signal enabled_changed(value: bool)
var enabled := false
var wb: Control
var host: Control
var last_error := ""
var suspended_for_strata := false
var _target_material: ShaderMaterial
var _source_lut: Texture2D
var _transparent_lut: ImageTexture
var _content := Rect2()
var _mapping := Transform2D.IDENTITY
var _line_count := 0
var grid_spacing := 32
var coordinates := false
var boundaries := true
var _effective_spacing := 32
var _labels := 0
var _world_extent := Vector2i.ZERO
var _cursor := Vector2i(-1, -1)
var _selection := Rect2i()
var _process_usec_total := 0
var _draw_usec_total := 0
var _process_calls := 0
var _draw_calls := 0


func mount(workbench: Control) -> void:
	wb = workbench
	host = wb.host
	name = "WorkbenchBlueprintBackdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_meta("strata_independent_overlay", true)
	host.world_view.add_child(self)
	host.world_view.move_child(self, 0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	hide()


func set_enabled(value: bool) -> void:
	if enabled == value: return
	enabled = value
	last_error = ""
	if value:
		set_process(true)
		_sync()
	else:
		set_process(false)
		_restore_lut()
		hide()
		suspended_for_strata = false
	enabled_changed.emit(value)


func _process(_delta: float) -> void:
	var started := Time.get_ticks_usec()
	_sync()
	_process_usec_total += Time.get_ticks_usec() - started
	_process_calls += 1


func configure(values: Dictionary) -> void:
	if values.has("spacing") and values.spacing in [8, 16, 32, 64, 128]: grid_spacing = int(values.spacing)
	if values.has("coordinates") and values.coordinates is bool: coordinates = values.coordinates
	if values.has("boundaries") and values.boundaries is bool: boundaries = values.boundaries
	if enabled: queue_redraw()


func _sync() -> void:
	if not enabled or not is_instance_valid(host) or not is_instance_valid(host.world_view): return
	suspended_for_strata = is_instance_valid(wb.strata) and wb.strata.enabled()
	if suspended_for_strata:
		_restore_lut()
		hide()
		return
	var target: ShaderMaterial = host.world_shader
	if target == null:
		hide()
		return
	var current: Variant = target.get_shader_parameter("material_lut")
	if target != _target_material or current != _transparent_lut:
		_restore_lut()
		if not current is Texture2D:
			last_error = "The accepted material palette is unavailable."
			hide()
			return
		# This small palette copy happens only at explicit enable or palette
		# replacement. There is no per-frame texture/native readback.
		_transparent_lut = StrataPresentation.transparent_empty_lut(current)
		if _transparent_lut == null:
			last_error = "The accepted material palette cannot expose Empty."
			hide()
			return
		_target_material = target
		_source_lut = current
		target.set_shader_parameter("material_lut", _transparent_lut)
	var content: Rect2 = host.view_content_rect()
	var mapping: Transform2D = host._world_view_screen_transform().affine_inverse() \
		* host.presentation_camera_screen_transform()
	var extent: Vector2i = host.world_extent
	var cursor := Vector2i(-1, -1)
	var selection := Rect2i()
	if coordinates and is_instance_valid(wb.paint_editor):
		cursor = wb.paint_editor.cursor
		selection = wb.paint_editor.selection
	if content != _content or mapping != _mapping or extent != _world_extent 			or cursor != _cursor or selection != _selection or not visible:
		_content = content
		_mapping = mapping
		_world_extent = extent
		_cursor = cursor
		_selection = selection
		queue_redraw()
	show()


func _restore_lut() -> void:
	# An external palette replacement wins. Restore only the exact property
	# this adapter still owns, including a dormant original during Strata use.
	if _target_material != null and _target_material.get_shader_parameter("material_lut") == _transparent_lut:
		_target_material.set_shader_parameter("material_lut", _source_lut)
	_target_material = null
	_source_lut = null
	_transparent_lut = null


func _draw() -> void:
	_line_count = 0
	_labels = 0
	if not enabled or suspended_for_strata or not _content.has_area(): return
	var started := Time.get_ticks_usec()
	draw_rect(_content, Color(0.025, 0.040, 0.060, 1.0))
	if _mapping.x.x <= 0.0 or _mapping.y.y <= 0.0 \
			or absf(_mapping.x.y) > 0.0001 or absf(_mapping.y.x) > 0.0001: return
	var inverse: Transform2D = _mapping.affine_inverse()
	var world_start: Vector2 = inverse * _content.position
	var world_end: Vector2 = inverse * _content.end
	var spacing := grid_spacing
	while float(spacing) * minf(_mapping.x.x, _mapping.y.y) < 18.0 and spacing < 65536: spacing *= 2
	_effective_spacing = spacing
	var minor := PackedVector2Array()
	var major := PackedVector2Array()
	var x: int = ceili(world_start.x / spacing) * spacing
	while x <= world_end.x and _line_count < 256:
		var local: Vector2 = _mapping * Vector2(x, world_start.y)
		var points: PackedVector2Array = major if posmod(x, spacing * 4) == 0 else minor
		points.append(Vector2(roundf(local.x), _content.position.y))
		points.append(Vector2(roundf(local.x), _content.end.y))
		if posmod(x, spacing * 4) == 0: major = points
		else: minor = points
		x += spacing
		_line_count += 1
	var y: int = ceili(world_start.y / spacing) * spacing
	while y <= world_end.y and _line_count < 256:
		var local: Vector2 = _mapping * Vector2(world_start.x, y)
		var points: PackedVector2Array = major if posmod(y, spacing * 4) == 0 else minor
		points.append(Vector2(_content.position.x, roundf(local.y)))
		points.append(Vector2(_content.end.x, roundf(local.y)))
		if posmod(y, spacing * 4) == 0: major = points
		else: minor = points
		y += spacing
		_line_count += 1
	if not minor.is_empty(): draw_multiline(minor, Color(0.041, 0.072, 0.096, 1.0), 1.0)
	if not major.is_empty(): draw_multiline(major, Color(0.070, 0.125, 0.155, 1.0), 1.0)
	if boundaries: _draw_boundaries()
	if coordinates: _draw_coordinates(world_start, world_end, spacing)
	_draw_calls += 1
	_draw_usec_total += Time.get_ticks_usec() - started


func _draw_boundaries() -> void:
	var begin: Vector2 = _mapping * Vector2.ZERO
	var end: Vector2 = _mapping * Vector2(_world_extent)
	var lines := PackedVector2Array()
	for value: float in [begin.x, end.x]:
		if value >= _content.position.x and value <= _content.end.x:
			lines.append(Vector2(value, maxf(begin.y, _content.position.y)))
			lines.append(Vector2(value, minf(end.y, _content.end.y)))
	for value: float in [begin.y, end.y]:
		if value >= _content.position.y and value <= _content.end.y:
			lines.append(Vector2(maxf(begin.x, _content.position.x), value))
			lines.append(Vector2(minf(end.x, _content.end.x), value))
	if not lines.is_empty(): draw_multiline(lines, Color(0.23, 0.39, 0.48, 1.0), 1.0)


func _draw_coordinates(world_start: Vector2, world_end: Vector2, spacing: int) -> void:
	var font: Font = ThemeDB.fallback_font
	var colour := Color(0.46, 0.64, 0.72)
	var x: int = ceili(world_start.x / (spacing * 4)) * spacing * 4
	while x <= world_end.x and _labels < 24:
		var point: Vector2 = _mapping * Vector2(x, world_start.y)
		if point.x + 42.0 < _content.end.x:
			draw_string(font, Vector2(point.x + 3.0, _content.position.y + 13.0), "x%d" % x, HORIZONTAL_ALIGNMENT_LEFT, 40.0, 11, colour)
			_labels += 1
		x += spacing * 4
	var y: int = ceili(world_start.y / (spacing * 4)) * spacing * 4
	while y <= world_end.y and _labels < 32:
		var point: Vector2 = _mapping * Vector2(world_start.x, y)
		if point.y > _content.position.y + 16.0 and point.y + 12.0 < _content.end.y:
			draw_string(font, Vector2(_content.position.x + 3.0, point.y + 12.0), "y%d" % y, HORIZONTAL_ALIGNMENT_LEFT, 46.0, 11, colour)
			_labels += 1
		y += spacing * 4
	var text := "Grid %d cells · visual only" % _effective_spacing
	if _cursor.x >= 0 and _cursor.y >= 0: text += " · cell %d,%d" % [_cursor.x, _cursor.y]
	if _selection.has_area(): text += " · selection %d × %d" % [_selection.size.x, _selection.size.y]
	draw_string(font, Vector2(_content.position.x + 5.0, _content.end.y - 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, _content.size.x - 10.0), 11, colour)


func statistics() -> Dictionary:
	return {"enabled": enabled, "effective": enabled and visible,
		"suspended_for_strata": suspended_for_strata, "line_count": _line_count,
		"maximum_lines": 256, "additional_native_worlds": 0, "additional_play_uploads": 0,
		"saved_world_fields": 0, "last_error": last_error,
		"minimum_grid_spacing": grid_spacing, "effective_grid_spacing": _effective_spacing,
		"coordinates": coordinates, "boundaries": boundaries, "coordinate_labels": _labels,
		"maximum_coordinate_labels": 32, "snapping": false,
		"process_calls": _process_calls, "process_usec_total": _process_usec_total,
		"draw_calls": _draw_calls, "draw_usec_total": _draw_usec_total}


func _exit_tree() -> void:
	_restore_lut()
