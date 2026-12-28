extends MultiMeshInstance2D

## Pieces of a rear layer that came off, falling behind Play. Each shows its own part of the
## layer's picture as it was. Movement, torn edges and impact flecks share one draw.
const Surface = preload("res://scripts/depth/depth_layer_surface.gd")
const MOTION = preload("res://shaders/strata_falling.gdshader")
const ROUND := 1024.0
const LIFE := 372 # Long falls with drag and the fading chips on sills.
const ROOM := 1024 # Pieces in the air at once; the oldest makes way.

var _whole: CyberDepthLayerSurface
var _attached: Image
var _next := 0
var _play_shift := Vector2.ZERO
var _air: Array[Vector2i] = [] # Instance and the turn it is gone.
var _rivets := {} # Slot to one observed connection and release turn.
const FREE := 31 # Longer than any tear. Low five bits store an earlier break.
var _paint := ShaderMaterial.new()

## UV.x carries the part number into the vertex shader. No particle pool,
## per-frame uploads or fragments with their own physics.
static func _panel() -> ArrayMesh:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	# Two connected skins across the same crease, then the three flecks.
	# Keep authored coordinates at every vertex. Otherwise the grain slides
	# across the bend, particularly on narrow painted beams.
	for part: int in range(-1,4):
		var spans := 4 if part <= 0 else 1
		var base := vertices.size()
		for y: int in spans+1:
			for x: int in spans+1:
				vertices.append(Vector2(x,y)/spans-Vector2(0.5,0.5))
				uvs.append(Vector2(part,0))
				if x < spans and y < spans:
					var a := base+y*(spans+1)+x
					var b := a+spans+1
					indices.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	var mesh_ := ArrayMesh.new()
	mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh_


func mount(source: CyberDepthLayerSurface, extent: Vector2i, shadow: Texture2D = null) -> void:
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
	multimesh.visible_instance_count = 1 # Warm the pipeline before any cut.
	for i: int in ROOM:
		multimesh.set_instance_transform_2d(i,Transform2D.IDENTITY) # New ones are all zero, and would draw nothing.
		multimesh.set_instance_custom_data(i,Color(0,0,0,0))
	_paint.shader = MOTION
	_paint.set_shader_parameter("whole",_whole.get_texture())
	_paint.set_shader_parameter("unbroken",_whole.cell_texture)
	_paint.set_shader_parameter("stock",source._material.get_shader_parameter("material_lut"))
	_paint.set_shader_parameter("shadows",shadow != null)
	_paint.set_shader_parameter("caster",shadow)
	attach_to(source)
	_paint.set_shader_parameter("depth",0.0 if source.layer_id == "scripted" else 0.5 if source.layer_id == "effects" else 1.0)
	_paint.set_shader_parameter("extent",Vector2(extent))
	material = _paint
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Where they are drawn is up to the shader, so nothing may be left out by where they began.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(),true,Rect2(Vector2.ZERO,Vector2(extent)))


# Direct hits may throw loose chips. A cell already travelling with a
# structural owner must never become a second independently falling fleck.
func only_unclaimed(owners: Texture2D) -> void:
	_paint.set_shader_parameter("owners",owners)
	_paint.set_shader_parameter("owned_sections",true)


func bind_damage(image: Image) -> void:
	_attached = image


func attach_to(source: CyberDepthLayerSurface) -> void:
	_paint.set_shader_parameter("attached", source.displayed_cells())


func align(scale_: Vector2, play_shift: Vector2) -> void:
	scale = scale_
	if _play_shift != play_shift:
		_play_shift = play_shift
		_paint.set_shader_parameter("play_shift",play_shift)


# The surviving cells around the cut steer the sheet. Pick an actual
# attachment, never the average of two bolts on opposite sides of a hole.
static func _occupied(image: Image, at: Vector2i) -> bool:
	var colour := image.get_pixelv(at)
	return colour.r8 != 0 or colour.b8 != 0


static func connection(whole: Image, attached: Image, origin: Vector2i, size: Vector2i) -> Dictionary:
	# Five bits per edge retain exact contacts without allocating three
	# lists of points for every piece in a large release. Ties favour the
	# left, then right, as before.
	var count := 0
	var contacts := 0
	var edge := Vector2i.ZERO
	var bounds := Rect2i(Vector2i.ZERO,attached.get_size())
	for side: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP]:
		var pins := 0
		var mask := 0
		for offset: int in range(1,6):
			var sample := edge_sample(origin,size,side,offset)
			if bounds.has_point(sample+side) and _occupied(attached,sample+side) and _occupied(whole,sample):
				mask |= 1<<offset
				pins += 1
		if pins > count:
			edge = side
			contacts = mask
			count = pins
			if count == 5: break
	var pivot := Vector2i.ZERO
	var anchor := Vector2i.ZERO
	if count > 0:
		var skip := count/2
		for offset: int in range(1,6):
			if (contacts & (1<<offset)) == 0: continue
			if skip > 0:
				skip -= 1
				continue
			anchor = edge_sample(origin,size,edge,offset)+edge
			pivot = Vector2i(offset+1,1) if edge.y else Vector2i(4+3*edge.x,offset+1)
			break
	return {"pivot":pivot,"anchor":anchor,"width":count}


static func edge_sample(origin: Vector2i, size: Vector2i, side: Vector2i, offset: int) -> Vector2i:
	return origin + (Vector2i(size.x*offset/6,0) if side.y else Vector2i(
		0 if side.x < 0 else size.x-1,size.y*offset/6))


static func hinge(whole: Image, attached: Image, origin: Vector2i, size: Vector2i) -> Vector2i:
	return connection(whole,attached,origin,size).pivot


# Native pieces are whole 8×8 blocks. Pack one measured seam width and
# one event time beside the pivot. All values remain exact even at half
# precision. The vertex shader still integrates all in-flight poses.
static func panel_data(origin: Vector2i, size: Vector2i, joint: Dictionary) -> Color:
	var pivot: Vector2i = joint.pivot
	return Color(origin.x,origin.y,size.x*8+pivot.x*8+joint.width,size.y*32+pivot.y*32+FREE)


static func sever(data: Color, age: int) -> Color:
	data.a += age-FREE
	return data


func _release_cut_rivets(turn: int) -> void:
	for slot: int in _rivets.keys():
		var joint: Vector3i = _rivets[slot][0]
		var age := turn-joint.z
		if age < FREE:
			if _occupied(_attached,Vector2i(joint.x,joint.y)): continue
			# Keep the pivot and initial acceleration. Only the end of the
			# swing changes when another cut takes the last connection.
			multimesh.set_instance_custom_data(slot,sever(_rivets[slot][1],age))
		_rivets.erase(slot)


func drop(pieces: PackedInt32Array, turn: int, flights := PackedInt32Array()) -> void:
	_release_cut_rivets(turn)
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
		var joint := connection(_whole.cell_image,_attached,origin,size)
		_rivets.erase(_next)
		var data := panel_data(origin,size,joint)
		if joint.width and clearance > 3:
			_rivets[_next] = [Vector3i(joint.anchor.x,joint.anchor.y,turn),data]
		multimesh.set_instance_custom_data(_next,data)
		# Alpha stays available for the layer's own opacity.
		multimesh.set_instance_color(_next,Color(fposmod(turn,ROUND),substrate,clearance,1.0))
		_air.append(Vector2i(_next,turn+LIFE))
		_next = (_next+1)%ROOM
	# Unoccupied slots need no vertices. This does not change the ring,
	# including a full lap or re-use while an older slot is still in air.
	if not _air.is_empty():
		multimesh.visible_instance_count = ROOM if _next < _air.size() else _next
	visible = not _air.is_empty()


func advance(turn: int, scale_: Vector2, haze: float) -> void:
	scale = scale_
	while not _air.is_empty() and _air[0].y <= turn:
		var spent: Vector2i = _air.pop_front()
		_rivets.erase(spent.x)
		multimesh.set_instance_custom_data(spent.x,Color(0,0,0,0))
	visible = not _air.is_empty()
	if not visible and multimesh.visible_instance_count != 0:
		_next = 0
		multimesh.visible_instance_count = 0
	_paint.set_shader_parameter("turn",fposmod(float(turn),ROUND))
	_paint.set_shader_parameter("haze",haze)
