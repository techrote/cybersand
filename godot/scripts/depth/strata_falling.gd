extends MultiMeshInstance2D

## Pieces of a rear layer that came off, falling behind Play. Each shows its own part of the
## layer's picture as it was. Movement, torn edges and impact flecks share one draw.
const Surface = preload("res://scripts/depth/depth_layer_surface.gd")
const MOTION = preload("res://shaders/strata_falling.gdshader")
const ROUND := 1024.0
const LIFE := 260
const ROOM := 1024 # Pieces in the air at once; the oldest makes way.

var _whole: CyberDepthLayerSurface
var _attached: Image
var _next := 0
var _air: Array[Vector2i] = [] # Instance and the turn it is gone.
var _paint := ShaderMaterial.new()

## UV.x carries the part number into the vertex shader. No particle pool,
## per-frame uploads or fragments with their own physics.
static func _panel() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for part: int in 4:
		for p: Vector2 in [Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),Vector2(-0.5,0.5)]:
			vertices.append(p)
			uvs.append(Vector2(part,0))
		for index: int in [0,1,2,0,2,3]: indices.append(4*part+index)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	var mesh_ := ArrayMesh.new()
	mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh_


func mount(source: CyberDepthLayerSurface, extent: Vector2i) -> void:
	_whole = Surface.new()
	add_child(_whole)
	_whole.configure(source.layer_id,true,extent,extent)
	_whole.freeze_material_time(0.0)
	_whole.copy_of(source)
	_attached = source.cell_image
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _panel()
	multimesh.instance_count = ROOM
	for i: int in ROOM:
		multimesh.set_instance_transform_2d(i,Transform2D.IDENTITY) # New ones are all zero, and would draw nothing.
		multimesh.set_instance_custom_data(i,Color(0,0,0,0))
	_paint.shader = MOTION
	_paint.set_shader_parameter("whole",_whole.get_texture())
	_paint.set_shader_parameter("attached",source.cell_texture)
	_paint.set_shader_parameter("depth",0.0 if source.layer_id == "scripted" else 0.5 if source.layer_id == "effects" else 1.0)
	_paint.set_shader_parameter("extent",Vector2(extent))
	material = _paint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Where they are drawn is up to the shader, so nothing may be left out by where they began.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,Rect2(Vector2.ZERO,Vector2(extent)))


# Find a surviving edge just once, after all the patches for this release
# have been applied. Rechecking the live attached layer in the shader would
# move the pivot in mid-flight when the next row tears away.
static func _occupied(image: Image, at: Vector2i) -> bool:
	var colour := image.get_pixelv(at)
	return colour.r8 != 0 or colour.b8 != 0


static func hinge(whole: Image, attached: Image, origin: Vector2i, size: Vector2i) -> Vector2i:
	var best := Vector2i.ZERO
	var score := 0
	var bounds := Rect2i(Vector2i.ZERO,attached.get_size())
	# Three witness positions per side. Require original paint on the panel
	# as well as retained paint immediately across the proposed fold.
	for side: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
		var count := 0
		var sum := 0
		for offset: int in [1,3,5]:
			var sample := origin + (Vector2i(size.x*offset/6,0) if side.y else Vector2i(
				0 if side.x < 0 else size.x-1,size.y*offset/6))
			if bounds.has_point(sample+side) and _occupied(attached,sample+side) and _occupied(whole,sample):
				count += 1
				sum += offset
		if count > score:
			score = count
			var along := 1+roundi(float(sum)/count)
			best = Vector2i(along,1) if side.y else Vector2i(4+3*side.x,along)
	return best


func drop(pieces: PackedInt32Array, turn: int, flights := PackedInt32Array()) -> void:
	var sampled := flights.size()*2 == pieces.size()
	# A broad direct hit can release more than a full ring in one turn.
	# Retire a reused slot before its old expiry can hide the replacement.
	for i: int in range(maxi(0,pieces.size()-4*ROOM),pieces.size(),4):
		if _air.size() == ROOM: _air.pop_front()
		# An older extension has no ledge sample. Only the bottom of the
		# canvas is known then. The first three packet fields stay compatible.
		var substrate: int = flights[i>>1] if sampled else 0
		var clearance: int = flights[(i>>1)+1] if sampled else _whole.native_size.y-pieces[i+1]-pieces[i+3]
		var origin := Vector2i(pieces[i],pieces[i+1])
		var size := Vector2i(pieces[i+2],pieces[i+3])
		var pivot := hinge(_whole.cell_image,_attached,origin,size)
		# Three low bits per axis hold 1..7 along the edge. Zero means
		# unsupported. No extra instances or per-turn motion uploads.
		multimesh.set_instance_custom_data(_next,Color(origin.x,origin.y,size.x*8+pivot.x,size.y*8+pivot.y))
		# Alpha stays available for the layer's own opacity.
		multimesh.set_instance_color(_next,Color(fposmod(turn,ROUND),substrate,clearance,1.0))
		_air.append(Vector2i(_next,turn+LIFE))
		_next = (_next+1)%ROOM
	visible = not _air.is_empty()


func advance(turn: int, scale_: Vector2, haze: float) -> void:
	scale = scale_
	while not _air.is_empty() and _air[0].y <= turn:
		var spent: Vector2i = _air.pop_front()
		multimesh.set_instance_custom_data(spent.x,Color(0,0,0,0))
	visible = not _air.is_empty()
	_paint.set_shader_parameter("turn",fposmod(float(turn),ROUND))
	_paint.set_shader_parameter("haze",haze)
