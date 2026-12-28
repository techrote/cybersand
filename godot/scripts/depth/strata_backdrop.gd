extends TextureRect

## One backdrop sheet on screen. See strata_backdrops.gd for what the list may hold.
const Rows = preload("res://scripts/depth/strata_backdrops.gd")
var row := {}
var _city: SubViewport
var _camera: Camera3D
var _seen := Vector4.INF
var _made := []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/strata_backdrop.gdshader")

func configure(next: Dictionary) -> void:
	row = next
	name = "Backdrop_"+str(row.kind)
	modulate = Color(1,1,1,row.opacity)
	material.set_shader_parameter("kind",Rows.KINDS.find(row.kind))
	material.set_shader_parameter("ink",Color.html(row.colour))
	for key: String in ["depth","density","drift"]: material.set_shader_parameter(key,float(row[key]))
	material.set_shader_parameter("seed",float(row.seed))
	if row.kind == "picture":
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/horizons/%s.png" % row.source)) == OK: texture = ImageTexture.create_from_image(image)
	elif row.kind == "city3d":
		if _made != [row.seed,row.density,row.colour]: _build_city()
	else: texture = PlaceholderTexture2D.new()
	_seen = Vector4.INF

# The same camera and the same whole-pixel rule as the drawn planes.
func align(world: Vector2, origin: Vector2, view: Vector2, panel: Vector2, pixels: Vector2, strength: float) -> void:
	position = Vector2.ZERO
	size = panel
	var follow := clampf(float(row.depth)*strength*float(row.parallax),0.0,0.98)      # 0 moves with Play, 1 never moves
	var middle := origin+view*0.5
	var centre := world*0.5+(middle-world*0.5)*(1.0-follow)
	centre = (centre*pixels).round()/pixels
	material.set_shader_parameter("view_cells",view)
	material.set_shader_parameter("corner",centre-view*0.5)
	material.set_shader_parameter("world",world)
	material.set_shader_parameter("scale",float(row.scale))
	material.set_shader_parameter("ground",world.y*(0.62-0.5*float(row.height)))
	if _city == null: return
	# One cell of travel is one unit across the plane the towers start on; what stands deeper slides less by itself.
	var where := Vector4(centre.x-world.x*0.5,centre.y-world.y*0.5,view.x,view.y)
	if where.is_equal_approx(_seen): return
	_seen = where
	var fit := (panel*get_global_transform_with_canvas().get_scale().abs()/2.0).ceil()
	_city.size = Vector2i(clampi(int(fit.x),64,1280),clampi(int(fit.y),64,720))
	_camera.position = Vector3(where.x,-where.y+world.y*(0.12+0.4*float(row.height)),view.y*0.5/tan(deg_to_rad(22.5))/float(row.scale)+40.0)
	_camera.far = _camera.position.z+9000.0
	_city.render_target_update_mode = SubViewport.UPDATE_ONCE

# Blocks in rows that go back, with lit windows. Drawn only when the camera moves.
func _build_city() -> void:
	_made = [row.seed,row.density,row.colour]
	if _city != null: _city.queue_free()
	_city = SubViewport.new()
	_city.own_world_3d = true
	_city.transparent_bg = true
	_city.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_city.positional_shadow_atlas_size = 0
	add_child(_city)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_city.add_child(_camera)
	var dice := RandomNumberGenerator.new()
	dice.seed = int(row.seed)*7919+17
	var places: Array[Transform3D] = []
	for rank: int in 9:
		var x := -5200.0
		while x < 5200.0:
			var wide := dice.randf_range(70.0,230.0)*(1.0+rank*0.12)
			if dice.randf() < 0.35+0.6*float(row.density):
				var high := dice.randf_range(160.0,620.0)*(1.0+rank*0.22)*(1.7 if dice.randf() < 0.12 else 1.0)
				places.append(Transform3D(Basis.from_scale(Vector3(wide,high,dice.randf_range(90.0,240.0))),Vector3(x+wide*0.5,high*0.5-520.0,-120.0-rank*430.0+dice.randf_range(-90.0,90.0))))
			x += wide+dice.randf_range(12.0,150.0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = BoxMesh.new()
	many.instance_count = places.size()
	for i: int in places.size(): many.set_instance_transform(i,places[i])
	var towers := MultiMeshInstance3D.new()
	towers.multimesh = many
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/strata_city.gdshader")
	paint.set_shader_parameter("ink",Color.html(row.colour))
	towers.material_override = paint
	_city.add_child(towers)
	texture = _city.get_texture()
