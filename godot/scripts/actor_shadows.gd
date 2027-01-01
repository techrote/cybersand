class_name CyberActorShadows
extends RefCounted
## What the actors of this frame cast. The overlay hands over the sprites and parts it is about to draw; this turns them into
## one outline on the lit window and, for each placed light, the stretch of every ray they stand in. It reads poses only. The
## colliders, the terrain ray maps and the field of solid ground never hear of it.
const OUTLINE := "res://shaders/actor_outline.compute.txt"
const SHADOW := "res://shaders/actor_shadow.compute.txt"
const MOST := 16                     # actors that cast at once, the nearest to the middle of the view first
const PARTS := 1024
const STREAKS := 24                 # lines of light from tools and cues, beside the actors
const ROW := 12
var error := ""
var casting := 0                     # actors in the last frame, for tests and the panel
var drawn := 0
var shining := 0                     # actors and streaks that gave off light in the last frame
var _lit := false
var textures := {}                   # outline, map
var _device: RenderingDevice
var _outline: RID
var _outline_pipeline: RID
var _shadow: RID
var _shadow_pipeline: RID
var _parts: RID
var _boxes: RID
var _before := {}                    # the rows of each body a frame ago
var _size := Vector2i.ZERO
var _bins := 0


func build(device: RenderingDevice) -> bool:
	_device = device
	for row: Array in [[OUTLINE,"_outline"],[SHADOW,"_shadow"]]:
		var source := RDShaderSource.new()
		source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
		source.source_compute = FileAccess.get_file_as_string(row[0])
		var spirv := _device.shader_compile_spirv_from_source(source)
		if not spirv.compile_error_compute.is_empty():
			error = "%s: %s" % [row[0],spirv.compile_error_compute]
			push_error(error)
			return false
		set(row[1],_device.shader_create_from_spirv(spirv))
		set(row[1]+"_pipeline",_device.compute_pipeline_create(get(row[1])))
	_parts = _device.storage_buffer_create((PARTS+STREAKS)*ROW*4)
	_boxes = _device.storage_buffer_create(MOST*16)
	return true


func _new(size_: Vector2i, format: int) -> RID:
	var f := RDTextureFormat.new()
	f.width = size_.x
	f.height = size_.y
	f.format = format
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return _device.texture_create(f,RDTextureView.new())


func outgrown(window: Vector2i) -> bool: return window.x > _size.x or window.y > _size.y or not textures.has("outline")


func fit(window: Vector2i, bins: int, slots: int) -> void:
	if outgrown(window):
		if textures.has("outline"): _device.free_rid(textures.outline)
		_size = window.max(_size)
		textures.outline = _new(_size*2,RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
		if textures.has("glow"): _device.free_rid(textures.glow)
		textures.glow = _new(_size*2,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
		for key: String in ["outline","glow"]: _device.texture_clear(textures[key],Color(0,0,0,0),0,1,0,1)
		drawn = 0
		_lit = false
	if bins != _bins:
		if textures.has("map"): _device.free_rid(textures.map)
		_bins = bins
		if textures.has("brief"): _device.free_rid(textures.brief)
		textures.map = _new(Vector2i(bins,slots),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
		textures.brief = _new(Vector2i(bins/16+bins/64+bins/256,slots),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
		for key: String in ["map","brief"]: _device.texture_clear(textures[key],Color(1e6,1e6,0,0),0,1,0,1)


## Which of them moved since the frame before, a bit each, in their order; -1 when there are more or fewer. An idle body breathes by
## less than a cell can show.
func moved(casters: Array) -> int:
	var out := 0
	var now := {}
	for i: int in casters.size():
		if not casters[i].get("body",true): continue
		var id: int = casters[i].id
		now[id] = casters[i].rows
		if not _before.has(id) or not _alike(_before[id],now[id]): out |= 1 << i
	if now.size() != _before.size() or not now.has_all(_before.keys()): out = -1
	_before = now
	return out


static func _alike(was: PackedFloat32Array, now: PackedFloat32Array) -> bool:
	if was == now: return true
	if was.size() != now.size(): return false
	for i: int in was.size(): if absf(was[i]-now[i]) > (0.08 if i%ROW in [4,5] else 0.03 if i%ROW < 4 else 0.0005): return false
	return true


## casters: [{box, reach, rows, count, body}], rows as actor_outline.compute.txt reads them, bodies first. box is what stands in
## the way of light, reach what has to be drawn, flames included. Render thread.
func run(casters: Array, sheet: RID, detail: RID, origin: Vector2i, lights: RID, points: int, sampler: RID) -> void:
	var bodies := casters.filter(func(c: Dictionary) -> bool: return c.get("body",true)).size()
	casting = bodies
	shining = casters.filter(func(c: Dictionary) -> bool: return c.get("shines",false)).size()
	if _lit: _device.texture_clear(textures.glow,Color(0,0,0,0),0,1,0,1)
	_lit = shining > 0
	if casters.is_empty() and drawn == 0: return    # the empty outline and the open rays still stand
	drawn = casters.size()
	_device.texture_clear(textures.outline,Color(0,0,0,0),0,1,0,1)
	if casting == 0: for key: String in ["map","brief"]: _device.texture_clear(textures[key],Color(1e6,1e6,0,0),0,1,0,1)
	if casters.is_empty(): return
	var rows := PackedFloat32Array()
	var boxes := PackedFloat32Array()
	for caster: Dictionary in casters:
		rows.append_array(caster.rows)
		var box: Rect2 = caster.box
		if caster.get("body",true): boxes.append_array([box.position.x,box.position.y,box.end.x,box.end.y])
	var bytes := rows.to_byte_array()
	_device.buffer_update(_parts,0,bytes.size(),bytes)
	bytes = boxes.to_byte_array()
	if not bytes.is_empty(): _device.buffer_update(_boxes,0,bytes.size(),bytes)
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_outline_pipeline)
	var set_ := CyberRadianceField.bind([[0,sheet,sampler],[2,textures.outline],[3,detail,sampler],[4,textures.glow]])
	set_.append(_buffer(1,_parts))
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_outline,0,set_),0)
	var first := 0
	for i: int in casters.size():
		var box: Rect2 = casters[i].get("reach",casters[i].box)
		var corner := Vector2i(((box.position-Vector2(origin))*2.0).floor())
		var size_ := Vector2i((box.size*2.0).ceil())+Vector2i.ONE*2
		# Nothing outside the window is stored, so nothing outside it is asked for.
		var end := (corner+size_).min(_size*2)
		var start := corner.max(Vector2i.ZERO)
		if end.x > start.x and end.y > start.y:
			var push := PackedInt32Array([start.x,start.y,end.x-start.x,end.y-start.y]).to_byte_array()
			push.append_array(PackedFloat32Array([origin.x,origin.y]).to_byte_array())
			push.append_array(PackedInt32Array([first,casters[i].count]).to_byte_array())
			push.append_array(PackedFloat32Array([float(mini(i+1,255))/255.0,0,0,0]).to_byte_array())
			_device.compute_list_set_push_constant(list,push,push.size())
			_device.compute_list_dispatch(list,(end.x-start.x+7)/8,(end.y-start.y+7)/8,1)
		first += casters[i].count
	_device.compute_list_end()
	if casting == 0: return
	if points == 0: return
	list = _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_shadow_pipeline)
	set_ = CyberRadianceField.bind([[0,textures.outline,sampler],[3,textures.map],[4,textures.brief]])
	set_.append(_buffer(1,lights))
	set_.append(_buffer(2,_boxes))
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_shadow,0,set_),0)
	var reach := PackedInt32Array([origin.x,origin.y,_bins,casting,points,0,0,0]).to_byte_array()
	_device.compute_list_set_push_constant(list,reach,reach.size())
	_device.compute_list_dispatch(list,(_bins+63)/64,points,1)
	_device.compute_list_add_barrier(list)
	reach = PackedInt32Array([origin.x,origin.y,_bins,casting,points,1,0,0]).to_byte_array()
	_device.compute_list_set_push_constant(list,reach,reach.size())
	_device.compute_list_dispatch(list,(_bins/16+_bins/64+_bins/256+63)/64,points,1)
	_device.compute_list_end()


func _buffer(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(rid)
	return u


## The three rows of one sprite, box or disc. size_ may be mirrored, as a sprite that faces left is.
static func part(rows: PackedFloat32Array, pose: Transform2D, size_: Vector2, kind: int, region: Rect2 = Rect2(), shines: float = 0.0) -> void:
	if absf(size_.x) < 0.01 or absf(size_.y) < 0.01: return
	var back := Transform2D(pose.x*size_.x,pose.y*size_.y,pose.origin).affine_inverse()
	rows.append_array([back.x.x,back.y.x,back.x.y,back.y.y,pose.origin.x,pose.origin.y,float(kind),shines,
		region.position.x,region.position.y,region.size.x,region.size.y])


## A line of light, soft at its edges: an engine's glow, a beam, the mark at the end of an aim. It hides nothing.
static func streak(from: Vector2, to: Vector2, width: float, colour: Color, strength: float) -> Dictionary:
	var along := to-from
	var size_ := Vector2(along.length()+width,width*1.6)
	var pose := Transform2D(along.angle(),(from+to)*0.5)
	var rows := PackedFloat32Array()
	part(rows,pose,size_,4,Rect2(colour.r,colour.g,colour.b,0.0),strength)
	var half := pose.x.abs()*size_.x*0.5+pose.y.abs()*size_.y*0.5
	var box := Rect2(pose.origin-half,half*2.0)
	return {"id":-1,"box":box,"reach":box,"rows":rows,"count":1,"body":false,"shines":true}


func free_all() -> void:
	for rid: RID in textures.values()+[_parts,_boxes,_outline_pipeline,_outline,_shadow_pipeline,_shadow]: if rid.is_valid(): _device.free_rid(rid)
	textures.clear()
