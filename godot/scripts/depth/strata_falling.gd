extends MultiMeshInstance2D

## Pieces of a rear layer that came off, falling behind Play. Each shows its own part of the
## layer's picture as it was, and the shader moves them all, so they cost nothing a frame.
const Surface = preload("res://scripts/depth/depth_layer_surface.gd")
const MOTION = preload("res://shaders/strata_falling.gdshader")
const ROUND := 1024.0
const LIFE := 260
const ROOM := 1024 # Pieces in the air at once; the oldest makes way.

var _whole: CyberDepthLayerSurface
var _next := 0
var _air: Array[Vector2i] = [] # Instance and the turn it is gone.
var _paint := ShaderMaterial.new()


func mount(source: CyberDepthLayerSurface, extent: Vector2i) -> void:
	_whole = Surface.new()
	add_child(_whole)
	_whole.configure(source.layer_id,true,extent,extent)
	_whole.freeze_material_time(0.0)
	_whole.copy_of(source)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = ROOM
	for i: int in ROOM:
		multimesh.set_instance_transform_2d(i,Transform2D.IDENTITY) # New ones are all zero, and would draw nothing.
		multimesh.set_instance_custom_data(i,Color(0,0,0,0))
	_paint.shader = MOTION
	_paint.set_shader_parameter("whole",_whole.get_texture())
	_paint.set_shader_parameter("extent",Vector2(extent))
	material = _paint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Where they are drawn is up to the shader, so nothing may be left out by where they began.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,Rect2(Vector2.ZERO,Vector2(extent)))


func drop(pieces: PackedInt32Array, turn: int) -> void:
	for i: int in range(0,pieces.size(),4):
		var chance := float(hash(Vector2i(pieces[i],pieces[i+1]))&0xffff)/65535.0
		multimesh.set_instance_custom_data(_next,Color(pieces[i],pieces[i+1],pieces[i+2],pieces[i+3]))
		# Instances hold half floats: the turn goes round, and what is spent is put away in time.
		multimesh.set_instance_color(_next,Color(fposmod(turn+1.0+chance*9.0,ROUND),chance,fposmod(chance*7.13,1.0),1.0))
		_air.append(Vector2i(_next,turn+LIFE))
		_next = (_next+1)%ROOM


func advance(turn: int, scale_: Vector2, haze: float) -> void:
	scale = scale_
	while not _air.is_empty() and (_air[0].y <= turn or _air.size() > ROOM):
		var spent: Vector2i = _air.pop_front()
		if spent.y <= turn: multimesh.set_instance_custom_data(spent.x,Color(0,0,0,0))
	visible = not _air.is_empty()
	_paint.set_shader_parameter("turn",fposmod(float(turn),ROUND))
	_paint.set_shader_parameter("haze",haze)
