extends RefCounted

## The picture you will get, before you paint it. While the World is paused, a copy of its cell and look textures gets the
## stamp or dab and the World's own shaders draw the copy: same palette, looks, lamps, shadows, relief and water.
## Nothing is written to the World, a file or Undo. The real textures go back the moment the preview ends.
## Not on Windows' ANGLE fallback: the World's short palette there is proved for the World's own textures only, and
## lending it another picture makes the driver compile the whole palette, up to a minute inside one frame.
var on := true
var _shader: ShaderMaterial
var _view: TextureRect              # the node that carries the same picture
var _glow: ShaderMaterial           # the glow pass has its own binding and skips areas it knows are dark
var _glow_held := {}
var _art_composite: ShaderMaterial
var _composite_absent: Variant
var _held := {}                   # parameter -> the real texture
var _shown := {}                  # parameter -> the copy on screen
var _cells: Image
var _looks: Image
var _key: Array = []
var updates := 0
var last_usec := 0

func active() -> bool:
	return not _held.is_empty()

func end() -> void:
	if _shader != null:
		for name: String in _held:
			# Only take back what is still ours: a new World may have bound its own texture meanwhile.
			if _shader.get_shader_parameter(name) == _shown.get(name): _shader.set_shader_parameter(name,_held[name])
	if is_instance_valid(_view) and _held.has("current_world_texture") and _view.texture == _shown.get("current_world_texture"): _view.texture = _held.current_world_texture
	if _glow != null and not _glow_held.is_empty() and _glow.get_shader_parameter("world_texture") == _shown.get("current_world_texture"):
		for name: String in _glow_held: _glow.set_shader_parameter(name,_glow_held[name])
		if _art_composite != null and _art_composite.get_shader_parameter("ambient_sources_absent") == false:
			_art_composite.set_shader_parameter("ambient_sources_absent",_composite_absent)
	_art_composite = null
	_composite_absent = null
	_glow_held.clear()
	_held.clear()
	_shown.clear()
	_cells = null
	_looks = null
	_key.clear()

func _begin(shader: ShaderMaterial) -> bool:
	var cells: Variant = shader.get_shader_parameter("current_world_texture")
	if not cells is Texture2D: return false
	# Large Vulkan maps use rd_material_publisher.Picture (RGBA8). Red and
	# green have exactly the same material + state contract as the RG8 path.
	_cells = cells.get_image()
	if _cells == null or _cells.is_empty() or _cells.get_format() not in [Image.FORMAT_RG8,Image.FORMAT_R8,Image.FORMAT_RGBA8]: return false
	_shader = shader
	_held = {"current_world_texture":cells,"previous_world_texture":shader.get_shader_parameter("previous_world_texture"),
		"finish_texture":shader.get_shader_parameter("finish_texture"),"finish_enabled":shader.get_shader_parameter("finish_enabled")}
	var looks: Variant = _held.finish_texture
	_looks = looks.get_image() if looks is Texture2D and bool(_held.finish_enabled) else null
	if _looks == null or _looks.get_size() != _cells.get_size(): _looks = Image.create(_cells.get_width(),_cells.get_height(),false,Image.FORMAT_R8)
	return true

# RG8 leaves the high ID byte implicitly zero. Promote only the temporary
# preview when a wide dab reaches an otherwise narrow map.
static func stamp(picture: Image, dress: Image, p: Vector2i, value: int) -> void:
	var material := CyberMaterialFinish.material_of(value)
	if material > 255 and picture.get_format() != Image.FORMAT_RGBA8: picture.convert(Image.FORMAT_RGBA8)
	picture.set_pixelv(p,Color8(material & 255,0,material >> 8))
	dress.set_pixelv(p,Color8(CyberMaterialFinish.finish_of(value),0,0))


func _uncull_art_glow() -> void:
	# Main can reapply the live World's empty-source bounds each frame. The
	# temporary texture can introduce a lamp outside that proof at any time.
	if _art_composite == null or _glow == null or _glow.get_shader_parameter("world_texture") != _shown.current_world_texture: return
	for name: String in ["ambient_sources_absent","ambient_bounds_valid"]:
		if _glow.get_shader_parameter(name) == true: _glow.set_shader_parameter(name,false)
	if _art_composite.get_shader_parameter("ambient_sources_absent") == true:
		_art_composite.set_shader_parameter("ambient_sources_absent",false)


## Sparse world triples or a clipboard {size, materials} at the given origin.
func show(view: TextureRect, glow: ShaderMaterial, shader: ShaderMaterial, clip: Dictionary, at: Vector2i,
		skip_empty: bool, revision: Variant, art := false, composite: ShaderMaterial = null) -> bool:
	if not on or shader == null or clip.is_empty() or CyberPaletteShader.uses_bounded_crossfade(): end(); return false
	# A real change of the World (an edit landed, another map opened) starts again from the new pictures.
	if active() and (shader != _shader or glow != _glow or composite != _art_composite \
			or _shader.get_shader_parameter("current_world_texture") != _shown.get("current_world_texture") \
			or (not _key.is_empty() and _key[3] != revision)): end()
	var key := [clip,at,skip_empty,revision,art]
	if active() and not _key.is_empty() and is_same(_key[0],clip) and _key.slice(1) == key.slice(1):
		if art: _uncull_art_glow()
		return true
	var started := Time.get_ticks_usec()
	if not active() and not _begin(shader): end(); return false
	var picture := _cells.duplicate() as Image
	var dress := _looks.duplicate() as Image
	var extent := picture.get_size()
	if clip.has("cells"):
		# Widely separated GEN strokes already have absolute PAINT triples.
		# Iterate only their changed cells, including explicit clear values.
		var cells: PackedInt32Array = clip.cells
		for i: int in range(0,cells.size(),3):
			var p := Vector2i(cells[i],cells[i+1])
			var value := cells[i+2]
			if value < 0 or (value == 0 and skip_empty) or p.x < 0 or p.y < 0 or p.x >= extent.x or p.y >= extent.y: continue
			stamp(picture,dress,p,value)
	else:
		var size: Vector2i = clip.size
		var values: PackedInt32Array = clip.materials
		for y: int in size.y:
			for x: int in size.x:
				var value := values[y*size.x+x]
				if value < 0 or (value == 0 and skip_empty): continue
				var p := at+Vector2i(x,y)
				if p.x < 0 or p.y < 0 or p.x >= extent.x or p.y >= extent.y: continue
				stamp(picture,dress,p,value)
	# New textures each time: the picture cache compares identity, not bytes.
	_shown = {"current_world_texture":ImageTexture.create_from_image(picture),"finish_texture":ImageTexture.create_from_image(dress),"finish_enabled":true}
	if art: _shown.current_world_texture.set_meta(&"workbench_art_preview",true)
	_shown["previous_world_texture"] = _shown.current_world_texture
	for name: String in _shown: shader.set_shader_parameter(name,_shown[name])
	_view = view
	view.texture = _shown.current_world_texture
	_glow = glow
	if art and composite != null and _art_composite == null:
		_art_composite = composite
		_composite_absent = composite.get_shader_parameter("ambient_sources_absent")
	if glow != null:
		if _glow_held.is_empty(): for name: String in ["world_texture","ambient_sources_absent","ambient_bounds_valid"]: _glow_held[name] = glow.get_shader_parameter(name)
		glow.set_shader_parameter("world_texture",_shown.current_world_texture)
		glow.set_shader_parameter("ambient_sources_absent",false)
		glow.set_shader_parameter("ambient_bounds_valid",false)
	if art: _uncull_art_glow()
	_key = key
	updates += 1
	last_usec = Time.get_ticks_usec()-started
	return true

## Canvas spans of one paint value as a clipboard with its corner, so brush, line and stamp share one path.
static func dab(spans: Array[Rect2i], value: int) -> Dictionary:
	if spans.is_empty(): return {}
	var box := spans[0]
	for span: Rect2i in spans: box = box.merge(span)
	var cells := PackedInt32Array()
	cells.resize(box.size.x*box.size.y)
	cells.fill(-1)
	for span: Rect2i in spans:
		for y: int in range(span.position.y,span.end.y):
			for x: int in range(span.position.x,span.end.x): cells[(y-box.position.y)*box.size.x+x-box.position.x] = value
	return {"size":box.size,"materials":cells,"at":box.position}
