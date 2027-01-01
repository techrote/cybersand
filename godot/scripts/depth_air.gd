class_name CyberDepthAir
extends RefCounted
## Runs depth_air.compute.txt: the blurred picture of what blocks a player, and the lit air. Render thread only.
const SOURCE := "res://shaders/depth_air.compute.txt"
const GRAINS := [4,2,2]              # cells a texel, by volume quality
var error := ""
var grain := 2
var sight_runs := 0
var textures := {}                   # sight0 and its scratch, air0 and last frame's copy
var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _size := Vector2i.ZERO
var _origin := Vector2i.ZERO
var _fresh := true


func build(device: RenderingDevice) -> bool:
	_device = device
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = FileAccess.get_file_as_string(SOURCE)
	var spirv := _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		error = "%s: %s" % [SOURCE,spirv.compile_error_compute]
		push_error(error)
		return false
	_shader = _device.shader_create_from_spirv(spirv)
	_pipeline = _device.compute_pipeline_create(_shader)
	return true


func size() -> Vector2i: return (_size+Vector2i.ONE*(grain-1))/grain
func air() -> RID: return textures.get("air0",RID())
func sight() -> RID: return textures.get("sight0",RID())


## Whoever shows these textures lets go of them first.
func outgrown(size_: Vector2i, tier: int) -> bool:
	return textures.is_empty() or size_.x > _size.x or size_.y > _size.y or GRAINS[clampi(tier,0,2)] != grain


func fit(size_: Vector2i, tier: int) -> bool:
	if not outgrown(size_,tier): return false
	var want: int = GRAINS[clampi(tier,0,2)]
	for rid: RID in textures.values(): _device.free_rid(rid)
	textures.clear()
	_size = size_ if want != grain else size_.max(_size)
	grain = want
	for name_: String in ["sight0","sight1","air0","air1"]:
		var f := RDTextureFormat.new()
		f.width = (_size.x+grain-1)/grain
		f.height = (_size.y+grain-1)/grain
		f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		textures[name_] = _device.texture_create(f,RDTextureView.new())
		_device.texture_clear(textures[name_],Color(0,0,0,0),0,1,0,1)
	_fresh = true
	return true


func _dispatch(stage: int, from_: RID, to_: RID, before: RID, inputs: Dictionary, push: Dictionary) -> void:
	var near: RID = inputs.nearest
	var set_ := CyberRadianceField.bind([[0,inputs.ground,near],[1,inputs.pieces,near],[2,inputs.passage,near],[3,from_,near],[4,to_],
		[5,inputs.beam,inputs.linear],[6,inputs.glow,near],[7,inputs.field,inputs.linear],[8,before,near],[9,inputs.rear,inputs.linear]])
	var bytes := PackedInt32Array([push.origin.x,push.origin.y,push.size.x,push.size.y,push.world.x,push.world.y,stage,grain,
		push.moved.x,push.moved.y,push.loose,push.medium,push.probe]).to_byte_array()
	bytes.append_array(PackedFloat32Array([push.clock,0.0 if _fresh else push.keep,push.aim,push.noise,push.settle,push.lit,float(inputs.rear_probe)*inputs.layered]).to_byte_array())
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_pipeline)
	_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_shader,0,set_),0)
	_device.compute_list_set_push_constant(list,bytes,bytes.size())
	var n: Vector2i = (push.size+Vector2i.ONE*(grain-1))/grain
	_device.compute_list_dispatch(list,(n.x+7)/8,(n.y+7)/8,1)
	_device.compute_list_end()


## Only when a collider, a loose piece or the window moved. Otherwise the last one stands.
func look(inputs: Dictionary, push: Dictionary) -> void:
	sight_runs += 1
	push.moved = Vector2i.ZERO
	_dispatch(0,textures.air1,textures.sight0,textures.air1,inputs,push)
	_dispatch(1,textures.sight0,textures.sight1,textures.air1,inputs,push)
	_dispatch(2,textures.sight1,textures.sight0,textures.air1,inputs,push)


func breathe(inputs: Dictionary, push: Dictionary) -> void:
	push.moved = (push.origin-_origin)/grain
	_origin = push.origin
	_dispatch(3,textures.sight0,textures.air0,textures.air1,inputs,push)
	var n: Vector2i = (push.size+Vector2i.ONE*(grain-1))/grain
	_device.texture_copy(textures.air0,textures.air1,Vector3.ZERO,Vector3.ZERO,Vector3(n.x,n.y,1),0,0,0,0)
	_fresh = false


func free_all() -> void:
	for rid: RID in textures.values()+[_pipeline,_shader]: if rid.is_valid(): _device.free_rid(rid)
	textures.clear()
