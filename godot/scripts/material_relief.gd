class_name CyberMaterialRelief
extends ColorRect

## Opt-in material relief and local light, Vulkan only. It adds one compute pass and one drawable over the
## finished World picture. Off by default; turning it off removes it. The Compatibility renderer has no
## RenderingDevice, so there it reports itself unavailable and changes nothing.
const SOURCE := "res://shaders/material_relief.compute.txt"
const MARGIN := 80                         # cells beyond the view, so light arrives from just off screen
const MAX_CELLS := 900000                  # zoomed out further than this a groove is below a pixel
const TILES := 128                         # 2048 cells at 16 a tile; larger canvases are refused
const SOLID := [1, 5, 7, 9, 11, 18, 28, 31, 35, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 136, 137, 141, 143, 145, 146, 147, 148, 150, 151, 152, 153, 154, 155, 162, 163, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 204, 205, 206, 208, 209, 210, 212, 214, 215, 216, 217, 218, 220, 221, 222, 223, 224, 225, 226, 227, 228, 229, 230, 231, 232, 234]
# Ordinary materials that shine without a look: light colour and strength a cell.
const SHINES := {6:Color(1.0,0.46,0.12,0.9),8:Color(1.0,0.34,0.08,0.8),34:Color(1.0,0.9,0.5,1.0),36:Color(1.0,0.55,0.2,0.8),77:Color(0.2,1.0,0.95,1.0),
	78:Color(1.0,0.2,0.75,1.0),79:Color(1.0,0.72,0.2,1.0),80:Color(0.92,0.97,1.0,0.8),123:Color(0.5,1.0,0.3,0.22),154:Color(0.4,0.95,0.9,0.35)}
var host: Node
var settings := {"relief":1.0,"light":1.0,"shadow":0.0,"torch":0.0}
var error := ""
var frames := 0
var _device: RenderingDevice
var _shader: RID
var _pipeline: RID
var _sampler: RID
var _kinds: RID
var _blank: RID
var _targets := {}
var _views := {}
var _window := Vector2i.ZERO
var _tiles_ready := false

static func available() -> String:
	if RenderingServer.get_rendering_device() == null: return "Material relief needs the Mobile or Forward+ renderer (Vulkan). Compatibility is unchanged."
	return ""

func mount(owner_host: Node) -> bool:
	host = owner_host
	error = available()
	if not error.is_empty(): return false
	name = "MaterialRelief"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/material_relief.gdshader")
	for name_: String in ["cue","lit","way"]: _views[name_] = Texture2DRD.new()
	host.world_view.add_child(self)
	RenderingServer.call_on_render_thread(_build)
	return true

func _build() -> void:
	_device = RenderingServer.get_rendering_device()
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = FileAccess.get_file_as_string(SOURCE)
	var spirv := _device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		error = "Relief compute shader: "+spirv.compile_error_compute
		push_error(error)
		return
	_shader = _device.shader_create_from_spirv(spirv)
	_pipeline = _device.compute_pipeline_create(_shader)
	_sampler = _device.sampler_create(RDSamplerState.new())
	var kinds := Image.create(256,1,false,Image.FORMAT_RGBAF)
	for id: int in SOLID: kinds.set_pixel(id,0,Color(0,0,0,1))
	for id: int in SHINES:
		var c: Color = SHINES[id]
		kinds.set_pixel(id,0,Color(c.r*c.a,c.g*c.a,c.b*c.a,kinds.get_pixel(id,0).a))
	_kinds = _texture(Vector2i(256,1),RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT,kinds.get_data())
	var none := PackedByteArray()
	none.resize(1)
	_blank = _texture(Vector2i.ONE,RenderingDevice.DATA_FORMAT_R8_UNORM,none)

func _texture(size_: Vector2i, format: int, data := PackedByteArray()) -> RID:
	var f := RDTextureFormat.new()
	f.width = size_.x; f.height = size_.y; f.format = format
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if data.is_empty(): f.usage_bits |= RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	return _device.texture_create(f,RDTextureView.new(),[data] if not data.is_empty() else [])

func _exit_tree() -> void:
	for view: Texture2DRD in _views.values(): view.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(_free.bind(_targets.values()+[_kinds,_blank,_sampler,_pipeline,_shader]))

func _free(rids: Array) -> void:
	for rid: RID in rids:
		if rid.is_valid(): _device.free_rid(rid)

func _process(_delta: float) -> void:
	var world: ShaderMaterial = host.world_shader
	if world == null or not error.is_empty(): visible = false; return
	var extent := Vector2i(world.get_shader_parameter("world_size_px"))
	var cells := Vector2(world.get_shader_parameter("view_size_px"))
	var camera: Vector2 = world.get_shader_parameter("camera_origin_px")
	var source: Texture2D = world.get_shader_parameter("current_world_texture")
	var looks: Texture2D = world.get_shader_parameter("finish_texture")
	var lut: Texture2D = world.get_shader_parameter("finish_lut")
	visible = source != null and lut != null and cells.x*cells.y <= MAX_CELLS and maxi(extent.x,extent.y) <= TILES*16
	if not visible: return
	var origin := (Vector2i(camera.floor())-Vector2i.ONE*MARGIN).max(Vector2i.ZERO)/16*16
	var size_ := (Vector2i(cells.ceil())+Vector2i.ONE*(MARGIN*2+32)).min(extent-origin)
	var dressed := bool(world.get_shader_parameter("finish_enabled")) and looks != null
	material.set_shader_parameter("view_rect_uv",world.get_shader_parameter("view_rect_uv"))
	material.set_shader_parameter("camera",camera)
	material.set_shader_parameter("view_cells",cells)
	material.set_shader_parameter("window_origin",Vector2(origin))
	material.set_shader_parameter("window_size",Vector2(size_))
	material.set_shader_parameter("relief",float(settings.relief))
	material.set_shader_parameter("light",float(settings.light))
	var torch := Vector2.ZERO
	if float(settings.torch) > 0.0: torch = camera+(host.world_view.get_local_mouse_position()-host.view_content_rect().position)/host.view_content_rect().size*cells
	RenderingServer.call_on_render_thread(_compute.bind(source.get_rid(),looks.get_rid() if dressed else RID(),lut.get_rid(),origin,size_,extent,dressed,torch,settings.duplicate()))
	frames += 1

func _compute(source: RID, looks: RID, lut: RID, origin: Vector2i, size_: Vector2i, extent: Vector2i, dressed: bool, torch: Vector2, how: Dictionary) -> void:
	if not _pipeline.is_valid(): return
	var need := Vector2i(maxi(size_.x,_window.x),maxi(size_.y,_window.y))
	if need != _window or _targets.is_empty():
		for key: String in ["cue","lit","way"]:
			if _targets.has(key): _device.free_rid(_targets[key])
			_targets[key] = _texture(need,RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
			_views[key].texture_rd_rid = _targets[key]
			material.set_shader_parameter(key,_views[key])
		_window = need
	if not _tiles_ready:
		for key: String in ["tile_colour","tile_place"]:
			_targets[key] = _texture(Vector2i(TILES,TILES),RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
			_device.texture_clear(_targets[key],Color(0,0,0,0),0,1,0,1)
		_tiles_ready = true
	var set_: Array[RDUniform] = []
	var inputs := [RenderingServer.texture_get_rd_texture(source),RenderingServer.texture_get_rd_texture(looks) if dressed else _blank,RenderingServer.texture_get_rd_texture(lut),_kinds]
	for i: int in 4:
		if not (inputs[i] as RID).is_valid(): return
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = i
		u.add_id(_sampler); u.add_id(inputs[i]); set_.append(u)
	for i: int in 5:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = 4+i
		u.add_id(_targets[["cue","lit","way","tile_colour","tile_place"][i]]); set_.append(u)
	var bound := UniformSetCacheRD.get_cache(_shader,0,set_)
	var list := _device.compute_list_begin()
	_device.compute_list_bind_compute_pipeline(list,_pipeline)
	_device.compute_list_bind_uniform_set(list,bound,0)
	for stage: int in ([0,1,2] if float(how.light) > 0.0 else [0]):
		var push := PackedInt32Array([origin.x,origin.y,size_.x,size_.y,extent.x,extent.y,stage,int(dressed)]).to_byte_array()
		push.append_array(PackedFloat32Array([torch.x,torch.y,float(how.torch),float(how.shadow),0.12 if frames > 3 else 1.0,0,0,0]).to_byte_array())
		_device.compute_list_set_push_constant(list,push,push.size())
		var across := size_/16+Vector2i.ONE*2 if stage == 1 else size_
		_device.compute_list_dispatch(list,(across.x+7)/8,(across.y+7)/8,1)
		_device.compute_list_add_barrier(list)
	_device.compute_list_end()
