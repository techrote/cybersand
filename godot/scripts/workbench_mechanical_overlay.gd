extends Control

# Detached pixels and completed poses only. Ordinary Main owns the camera.
var host: Control
var selected_id: int = 0
var _rows: Array[Dictionary] = []
var _textures: Dictionary = {}
var _revisions: Dictionary = {}
# Optional appearance. A presentation may set this to
#   func(row: Dictionary) -> Texture2D
# and return a texture of row.width x row.height, or null to keep the flat
# native colours below. The row is a detached completed body. When known,
# row.authored_origin is the World cell its local (0,0) was authored at, so the
# start's own cells and looks give each local cell its original appearance after
# any number of cuts. It is asked once per geometry or material revision and
# cannot change a body. Mechanics never read it.
var appearance: Callable = Callable()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	z_index = 40
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func publish(rows: Array) -> void:
	_rows.clear()
	var retained: Dictionary = {}
	for value: Variant in rows:
		if not value is Dictionary or not value.get("has_body",false): continue
		var row: Dictionary = value
		var id: int = int(row.id)
		var width: int = int(row.width)
		var height: int = int(row.height)
		if width <= 0 or height <= 0 or not row.get("rgba") is PackedByteArray \
				or row.rgba.size() != width*height*4: continue
		retained[id] = true
		var revision: Array = [row.get("generation",0),row.get("material_revision",-1),width,height]
		if _revisions.get(id,[]) != revision:
			var image := Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,row.rgba)
			var dressed: Variant = appearance.call(row) if appearance.is_valid() else null
			if dressed is Texture2D and dressed.get_size() == Vector2(width,height): _textures[id] = dressed
			elif not _textures.has(id) or not _textures[id] is ImageTexture or appearance.is_valid() or _textures[id].get_size() != Vector2(width,height):
				_textures[id] = ImageTexture.create_from_image(image)
			else:
				(_textures[id] as ImageTexture).update(image)
			_revisions[id] = revision
		_rows.append({"id":id,"size":Vector2(width,height),
			"pose":Transform2D(float(row.rotation),Vector2(float(row.position_x),float(row.position_y))),
			"sleeping":bool(row.get("sleeping",false))})
	for old: Variant in _textures.keys():
		if not retained.has(old):
			_textures.erase(old)
			_revisions.erase(old)
	queue_redraw()

func clear_material() -> void:
	_rows.clear()
	_textures.clear()
	_revisions.clear()
	selected_id = 0
	queue_redraw()

func _draw() -> void:
	if host == null or not is_instance_valid(host): return
	var content: Rect2 = host.view_content_rect()
	if not content.has_area() or host.current_view_size.x <= 0 or host.current_view_size.y <= 0: return
	var scale: Vector2 = content.size / Vector2(host.current_view_size)
	var origin: Vector2 = content.position - host.presentation_camera_origin()*scale
	var mapping := Transform2D(Vector2(scale.x,0),Vector2(0,scale.y),origin)
	for row: Dictionary in _rows:
		draw_set_transform_matrix(mapping * row.pose)
		draw_texture_rect(_textures[row.id],Rect2(Vector2.ZERO,row.size),false)
		if int(row.id) == selected_id:
			draw_rect(Rect2(Vector2.ZERO,row.size),Color("f4d97c"),false,1.0/maxf(scale.x,0.001))
	draw_set_transform_matrix(Transform2D.IDENTITY)
