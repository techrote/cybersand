class_name CyberActorShadows
extends RefCounted
## What the actors of this frame cast. The overlay hands over the sprites and parts it is about to draw; this turns them into
## one outline on the lit window and, for each placed light, the stretch of every ray they stand in. It reads poses only. The
## colliders, the terrain ray maps and the field of solid ground never hear of it.
const OUTLINE := "res://shaders/actor_outline.compute.txt"
const SHADOW := "res://shaders/actor_shadow.compute.txt"
const MOST := 16                     # actors that cast at once, the nearest to the middle of the view first
const PARTS := 640
const ROW := 12
var error := ""
var casting := 0                     # actors in the last frame, for tests and the panel
var drawn := 0
var textures := {}                   # outline, map
var _device: RenderingDevice
var _outline: RID
var _outline_pipeline: RID
var _shadow: RID
var _shadow_pipeline: RID
var _parts: RID
var _boxes: RID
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
	_parts = _device.storage_buffer_create(PARTS*ROW*4)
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
		_device.texture_clear(textures.outline,Color(0,0,0,0),0,1,0,1)
		drawn = 0
	if bins != _bins:
		if textures.has("map"): _device.free_rid(textures.map)
		_bins = bins
		textures.map = _new(Vector2i(bins,slots),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT)
		_device.texture_clear(textures.map,Color(1e6,1e6,0,0),0,1,0,1)


## casters: [{box, rows, count}], rows as actor_outline.compute.txt reads them. Render thread.
func run(casters: Array, sheet: RID, origin: Vector2i, lights: RID, points: int, sampler: RID) -> void:
	casting = casters.size()
	if casting == 0 and drawn == 0: return          # the empty outline and the open rays still stand
	drawn = casting
	_device.texture_clear(textures.outline,Color(0,0,0,0),0,1,0,1)
	if casting == 0:
		_device.texture_clear(textures.map,Color(1e6,1e6,0,0),0,1,0,1)
		return
	var rows := PackedFloat32Array()
	var boxes := PackedFloat32Array()
	for caster: Dictionary in casters:
		rows.append_array(caster.rows)
		var box: Rect2 = caster.box
		boxes.append_array([box.position.x,box.position.y,box.end.x,box.end.y])
	var bytes := rows.to_byte_array()
	_device.buffer_update(_parts,0,bytes.size(),bytes)
	bytes = boxes.to_byte_array()
	_device.buffer_update(_boxes,0,bytes.size(),bytes)
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_outline_pipeline)
	var set_ := CyberRadianceField.bind([[0,sheet,sampler],[2,textures.outline]])
	set_.append(_buffer(1,_parts))
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_outline,0,set_),0)
	var first := 0
	for i: int in casting:
		var box: Rect2 = casters[i].box
		var corner := Vector2i(((box.position-Vector2(origin))*2.0).floor())
		var size_ := Vector2i((box.size*2.0).ceil())+Vector2i.ONE*2
		var push := PackedInt32Array([corner.x,corner.y,size_.x,size_.y]).to_byte_array()
		push.append_array(PackedFloat32Array([origin.x,origin.y]).to_byte_array())
		push.append_array(PackedInt32Array([first,casters[i].count]).to_byte_array())
		push.append_array(PackedFloat32Array([float(i+1)/255.0,0,0,0]).to_byte_array())
		_device.compute_list_set_push_constant(list,push,push.size())
		_device.compute_list_dispatch(list,(size_.x+7)/8,(size_.y+7)/8,1)
		first += casters[i].count
	_device.compute_list_end()
	if points == 0: return
	list = _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_shadow_pipeline)
	set_ = CyberRadianceField.bind([[0,textures.outline,sampler],[3,textures.map]])
	set_.append(_buffer(1,lights))
	set_.append(_buffer(2,_boxes))
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_shadow,0,set_),0)
	var reach := PackedInt32Array([origin.x,origin.y,_bins,casting,points,0,0,0]).to_byte_array()
	_device.compute_list_set_push_constant(list,reach,reach.size())
	_device.compute_list_dispatch(list,(_bins+63)/64,points,1)
	_device.compute_list_end()


func _buffer(binding: int, rid: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(rid)
	return u


## The three rows of one sprite, box or disc. size_ may be mirrored, as a sprite that faces left is.
static func part(rows: PackedFloat32Array, pose: Transform2D, size_: Vector2, kind: int, region: Rect2 = Rect2()) -> void:
	if absf(size_.x) < 0.01 or absf(size_.y) < 0.01: return
	var back := Transform2D(pose.x*size_.x,pose.y*size_.y,pose.origin).affine_inverse()
	rows.append_array([back.x.x,back.y.x,back.x.y,back.y.y,pose.origin.x,pose.origin.y,float(kind),0.0,
		region.position.x,region.position.y,region.size.x,region.size.y])


func free_all() -> void:
	for rid: RID in textures.values()+[_parts,_boxes,_outline_pipeline,_outline,_shadow_pipeline,_shadow]: if rid.is_valid(): _device.free_rid(rid)
	textures.clear()
