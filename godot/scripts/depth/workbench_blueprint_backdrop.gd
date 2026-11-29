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
	_sync()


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
	if content != _content or mapping != _mapping or not visible:
		_content = content
		_mapping = mapping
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
	if not enabled or suspended_for_strata or not _content.has_area(): return
	draw_rect(_content, Color(0.025, 0.040, 0.060, 1.0))
	if _mapping.x.x <= 0.0 or _mapping.y.y <= 0.0 \
			or absf(_mapping.x.y) > 0.0001 or absf(_mapping.y.x) > 0.0001: return
	var inverse: Transform2D = _mapping.affine_inverse()
	var world_start: Vector2 = inverse * _content.position
	var world_end: Vector2 = inverse * _content.end
	var spacing := 32
	while float(spacing) * minf(_mapping.x.x, _mapping.y.y) < 18.0 and spacing < 1024: spacing *= 2
	# A world-anchored grid with a bounded number of lines. Every fourth line
	# is slightly stronger; fine cell texture and physical bodies draw above it.
	var x: int = ceili(world_start.x / spacing) * spacing
	while x <= world_end.x and _line_count < 256:
		var local: Vector2 = _mapping * Vector2(x, world_start.y)
		var colour: Color = Color(0.070, 0.125, 0.155, 1.0) if posmod(x, spacing * 4) == 0 else Color(0.041, 0.072, 0.096, 1.0)
		draw_line(Vector2(roundf(local.x), _content.position.y), Vector2(roundf(local.x), _content.end.y), colour, 1.0)
		x += spacing
		_line_count += 1
	var y: int = ceili(world_start.y / spacing) * spacing
	while y <= world_end.y and _line_count < 256:
		var local: Vector2 = _mapping * Vector2(world_start.x, y)
		var colour: Color = Color(0.070, 0.125, 0.155, 1.0) if posmod(y, spacing * 4) == 0 else Color(0.041, 0.072, 0.096, 1.0)
		draw_line(Vector2(_content.position.x, roundf(local.y)), Vector2(_content.end.x, roundf(local.y)), colour, 1.0)
		y += spacing
		_line_count += 1


func statistics() -> Dictionary:
	return {"enabled": enabled, "effective": enabled and visible,
		"suspended_for_strata": suspended_for_strata, "line_count": _line_count,
		"maximum_lines": 256, "additional_native_worlds": 0, "additional_play_uploads": 0,
		"saved_world_fields": 0, "last_error": last_error}


func _exit_tree() -> void:
	_restore_lut()
