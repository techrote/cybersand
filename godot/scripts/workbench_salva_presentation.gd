extends Control

# Presentation only. Detached positions belong to the ordinary Workbench
# mechanical owner; this node has no World2D, timer or particle scene objects.
const MAX_PRESENTED := 8192
var host: Control
var inspect_particles := false
var last_render_usec := 0
var upload_count := 0
var presented_count := 0
var _mesh := MultiMesh.new()
var _instances := MultiMeshInstance2D.new()
var _surface_texture: ImageTexture
var _inspection_texture: ImageTexture
var _frontier: Array = []

func mount(owner: Control) -> void:
	host = owner
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_mesh.transform_format = MultiMesh.TRANSFORM_2D
	_mesh.mesh = quad
	_instances.multimesh = _mesh
	_instances.modulate = Color("367fc1")
	add_child(_instances)
	var image := Image.create(17,17,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y: int in 17:
		for x: int in 17:
			if Vector2(x-8,y-8).length_squared() <= 64.0:
				image.set_pixel(x,y,Color.WHITE)
	_surface_texture = ImageTexture.create_from_image(image)
	image = Image.create(1,1,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	_inspection_texture = ImageTexture.create_from_image(image)
	_instances.texture = _surface_texture

func set_inspection(enabled: bool) -> void:
	if inspect_particles == enabled: return
	inspect_particles = enabled
	_instances.texture = _inspection_texture if enabled else _surface_texture
	_instances.modulate = Color("83cff3") if enabled else Color("367fc1")
	_frontier.clear()

func present(snapshot: Dictionary) -> void:
	if host == null: return
	var content: Rect2 = host.view_content_rect()
	var extent: Vector2i = host.current_view_size
	if not content.has_area() or extent.x <= 0 or extent.y <= 0:
		hide()
		return
	var scale_value := content.size / Vector2(extent)
	var origin := Vector2(host.camera_origin).floor()
	_instances.transform = Transform2D(Vector2(scale_value.x,0),Vector2(0,scale_value.y),content.position-origin*scale_value)
	var positions: PackedVector2Array = snapshot.get("positions",PackedVector2Array())
	var frontier := [snapshot.get("generation",-1),snapshot.get("population_revision",-1),
		snapshot.get("steps",-1),positions.size(),inspect_particles]
	# Camera transforms do not reupload an unchanged detached population.
	if frontier == _frontier:
		visible = presented_count > 0
		return
	_frontier = frontier
	var started := Time.get_ticks_usec()
	var radius_value := maxf(0.25,float(snapshot.get("radius",1.0)))
	presented_count = mini(positions.size(),MAX_PRESENTED)
	_mesh.instance_count = presented_count
	var buffer := PackedFloat32Array()
	buffer.resize(presented_count*8)
	var diameter := maxf(1.0,radius_value*(0.7 if inspect_particles else 2.4))
	for index: int in presented_count:
		var point := positions[index]
		# Quantization is presentation-only; physics remains continuous.
		if not inspect_particles: point = point.floor()+Vector2(0.5,0.5)
		var at := index*8
		buffer[at] = diameter
		buffer[at+3] = point.x
		buffer[at+5] = diameter
		buffer[at+7] = point.y
	_mesh.buffer = buffer
	upload_count += 1
	visible = presented_count > 0
	last_render_usec = Time.get_ticks_usec()-started

func clear() -> void:
	_frontier.clear()
	presented_count = 0
	_mesh.instance_count = 0
	hide()

func world_to_local(point: Vector2) -> Vector2:
	return _instances.transform * point
