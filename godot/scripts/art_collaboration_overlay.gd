extends Control
## A copied-material difference overlay, never a World or execution authority.
var host: Control
var region := Rect2i()
var texture: ImageTexture
var enabled := false
# One index per changed cell (1 MiB maximum). The overlay never keeps
# material planes. Selection uses the preview's existing private cache.
var _indices := PackedInt32Array()
var stage_index := -1
var marker := Vector2i(-1, -1)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	z_index = 75
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

func clear() -> void:
	texture = null
	enabled = false
	_indices.clear()
	stage_index = -1
	marker = Vector2i(-1, -1)
	queue_redraw()

func change_count() -> int:
	return _indices.size()

func change_offset(ordinal: int) -> int:
	return _indices[ordinal] if ordinal >= 0 and ordinal < change_count() else -1

func mark_cell(point: Vector2i) -> void:
	marker = point
	queue_redraw()

func show_difference(bounds: Rect2i, before: PackedInt32Array, after: PackedInt32Array, stage: int = -1) -> void:
	clear()
	if not bounds.has_area() or before.size() != after.size() or after.size() != bounds.size.x*bounds.size.y or after.size() > 262144: return
	var pixels := PackedByteArray()
	pixels.resize(after.size()*4)
	pixels.fill(0)
	_indices.resize(after.size())
	var changed := 0
	for i: int in after.size():
		if before[i] == after[i]: continue
		_indices[changed] = i
		changed += 1
		var p := i*4
		# Cyan additions, amber replacements, red carving; material identity is
		# in the proposal inspector. This is a diagnostic overlay, not shading.
		var color := Color(0.2,0.9,1.0,0.65) if before[i] == 0 else Color(1.0,0.75,0.2,0.7)
		if after[i] == 0: color = Color(1.0,0.25,0.3,0.7)
		pixels[p] = color.r8; pixels[p+1] = color.g8; pixels[p+2] = color.b8; pixels[p+3] = color.a8
	texture = ImageTexture.create_from_image(Image.create_from_data(bounds.size.x,bounds.size.y,false,Image.FORMAT_RGBA8,pixels))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	region = bounds
	_indices.resize(changed)
	stage_index = stage
	enabled = true
	queue_redraw()

func _process(_delta: float) -> void:
	if visible and (enabled or marker.x >= 0): queue_redraw()

func _draw() -> void:
	if not is_instance_valid(host) or (not enabled and marker.x < 0): return
	var area: Rect2 = host.view_content_rect()
	var dimensions: Vector2 = Vector2(host.current_view_size)
	if not area.has_area() or dimensions.x <= 0 or dimensions.y <= 0: return
	var scale := area.size/dimensions
	var origin := Vector2(host.camera_origin).floor()
	if enabled and texture != null:
		var target := Rect2(area.position+(Vector2(region.position)-origin)*scale,Vector2(region.size)*scale)
		draw_texture_rect(texture,target,false)
		draw_rect(target,Color(0.5,0.95,1.0,0.95),false,1.0)
	if marker.x < 0: return
	var center := area.position + (Vector2(marker) + Vector2(0.5,0.5) - origin)*scale
	if not area.has_point(center): return
	var size := scale.max(Vector2(9,9))
	var ring := Rect2(center-size*0.5,size)
	draw_rect(ring,Color.BLACK,false,3.0)
	draw_rect(ring,Color.WHITE,false,1.0)
