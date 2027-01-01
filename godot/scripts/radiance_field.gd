class_name CyberRadianceField
extends RefCounted
## Runs radiance_field.compute.txt on the medium the relief pass laid out. Render thread only, apart from the constructor.
## The result is two small textures on the World's grid: light in the plane of play, and where it comes from.
const SOURCE := "res://shaders/radiance_field.compute.txt"
const SHRINK := "res://shaders/radiance_shrink.compute.txt"
# Cells between probes, cells a texel of the medium, cascades. By volume quality.
const TIERS := [[8,2,3],[4,2,4],[2,1,5]]
const HALVES := 3                     # a stretch of ray four times as long is walked in steps twice as long
const FORMAT := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
var error := ""
var probe := 4
var medium := 2
var levels := 4
var runs := 0                        # fields worked out, for tests and the panel
var held := 0                        # frames that kept the last one
var textures := {}                   # glow, veil and their halves, c1.., field0, way0 and blue0 with last frame's copies
var _device: RenderingDevice
var _field: RID
var _field_pipeline: RID
var _shrink: RID
var _shrink_pipeline: RID
var _linear: RID
var _nearest: RID
var _size := Vector2i.ZERO
var _origin := Vector2i.ZERO
var _fresh := true


func build(device: RenderingDevice, nearest: RID) -> bool:
	_device = device
	_nearest = nearest
	for row: Array in [[SOURCE,"_field"],[SHRINK,"_shrink"]]:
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
	var smooth_ := RDSamplerState.new()
	smooth_.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	smooth_.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_linear = _device.sampler_create(smooth_)
	return true


func linear() -> RID: return _linear
func field() -> RID: return textures.get("field0",RID())
func way() -> RID: return textures.get("way0",RID())
func blue() -> RID: return textures.get("blue0",RID())


## Makes room for a window of this size. True when the textures are new, so that views and sets must be bound again.
func fit(size_: Vector2i, tier: int) -> bool:
	var want: Array = TIERS[clampi(tier,0,2)]
	if size_.x <= _size.x and size_.y <= _size.y and want == [probe,medium,levels] and not textures.is_empty(): return false
	for rid: RID in textures.values(): _device.free_rid(rid)
	textures.clear()
	_size = size_ if want != [probe,medium,levels] else size_.max(_size)
	probe = want[0]; medium = want[1]; levels = want[2]
	var laid := (_size+Vector2i.ONE*(medium-1))/medium
	for half: int in HALVES+1:
		textures["glow%d" % half] = _new(laid)
		textures["veil%d" % half] = _new(laid)
		laid = (laid+Vector2i.ONE)/2
	for level: int in range(1,levels): textures["c%d" % level] = _new(_count(_size,level)*(2 << level))
	for i: int in 2:
		textures["field%d" % i] = _new(_count(_size,0))
		textures["way%d" % i] = _new(_count(_size,0))
		textures["blue%d" % i] = _new(_count(_size,0))
	_fresh = true
	return true


func _count(size_: Vector2i, level: int) -> Vector2i:
	var s := probe << level
	return (size_+Vector2i.ONE*(s-1))/s+Vector2i.ONE*2


func _new(size_: Vector2i) -> RID:
	var f := RDTextureFormat.new()
	f.width = size_.x
	f.height = size_.y
	f.format = FORMAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var made := _device.texture_create(f,RDTextureView.new())
	_device.texture_clear(made,Color(0,0,0,0),0,1,0,1)
	return made


static func bind(rows: Array) -> Array[RDUniform]:
	var set_: Array[RDUniform] = []
	for row: Array in rows:          # [binding, texture] is an image, [binding, texture, sampler] is read through it
		var u := RDUniform.new()
		u.binding = row[0]
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if row.size() == 2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		if row.size() > 2: u.add_id(row[2])
		u.add_id(row[1])
		set_.append(u)
	return set_


## keep: how much of the last frame stays, 0 to 1. reach: cells over which clear air takes two thirds of the light.
## round_glow, round_veil: the coarse medium about the window, or nothing when light from off screen is not wanted.
func run(origin: Vector2i, size_: Vector2i, keep: float, reach: float, reset: bool, round_glow: RID, round_veil: RID) -> void:
	runs += 1
	var moved := (origin-_origin)/probe
	_origin = origin
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_shrink_pipeline)
	for half: int in mini(HALVES,levels-1):
		_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_shrink,0,bind([[0,textures["glow%d" % half],_nearest],[1,textures["veil%d" % half],_nearest],
			[2,textures["glow%d" % (half+1)]],[3,textures["veil%d" % (half+1)]]])),0)
		var laid := (size_/(medium << (half+1))+Vector2i.ONE*8)/8
		_device.compute_list_dispatch(list,laid.x,laid.y,1)
		_device.compute_list_end()              # the halves are read by the next list, so each has its own
		list = _device.compute_list_begin()
		_device.compute_list_bind_compute_pipeline(list,_shrink_pipeline)
	_device.compute_list_bind_compute_pipeline(list,_field_pipeline)
	for level: int in range(levels-1,-1,-1):
		var half := mini(level,HALVES)
		var near := float(probe)*((1 << (2*level))-1)/3.0
		var far := float(probe)*((1 << (2*level+2))-1)/3.0
		# A little overlap hides the seam where the next cascade's probes stand between these.
		if level < levels-1: far += float(probe << level)*0.5
		var step_ := float(medium << half)*(2.0 if level > 3 else 1.0)
		var out_ := "field0" if level == 0 else "c%d" % level
		_device.compute_list_bind_uniform_set(list,UniformSetCacheRD.get_cache(_field,0,bind([[0,textures["glow%d" % half],_nearest],[1,textures["veil%d" % half],_nearest],
			[2,textures["c%d" % mini(level+1,levels-1)] if level < levels-1 else textures.veil0,_linear],[3,textures[out_]],[4,textures.way0],
			[5,textures.field1,_nearest],[6,textures.way1,_nearest],[7,round_glow,_nearest],[8,round_veil,_nearest],[9,textures.blue0],[10,textures.blue1,_nearest]])),0)
		var push := PackedInt32Array([origin.x,origin.y,size_.x,size_.y,level,levels-1,probe,medium << half,moved.x,moved.y]).to_byte_array()
		push.append_array(PackedFloat32Array([1.0/maxf(reach,8.0),0.0 if reset or _fresh else keep,near,far,step_]).to_byte_array())
		push.append_array(PackedInt32Array([int(level >= 1)]).to_byte_array())
		_device.compute_list_set_push_constant(list,push,push.size())
		var across := _count(size_,level)*(1 if level == 0 else 2 << level)
		_device.compute_list_dispatch(list,(across.x+7)/8,(across.y+7)/8,1)
		if level > 0:
			_device.compute_list_end()
			list = _device.compute_list_begin()
			_device.compute_list_bind_compute_pipeline(list,_field_pipeline)
	_device.compute_list_end()
	for name_: String in ["field","way","blue"]:
		var n := Vector3(_count(size_,0).x,_count(size_,0).y,1)
		_device.texture_copy(textures[name_+"0"],textures[name_+"1"],Vector3.ZERO,Vector3.ZERO,n,0,0,0,0)
	_fresh = false


func free_all() -> void:
	for rid: RID in textures.values()+[_linear,_field_pipeline,_field,_shrink_pipeline,_shrink]: if rid.is_valid(): _device.free_rid(rid)
	textures.clear()
