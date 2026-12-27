extends RefCounted

## The World's picture on Vulkan, by changed tiles. The whole of a great World is sixteen
## million bytes, and sending all of them for every turn took a third of a frame. Here the
## changed tiles go into one small staging texture, and the graphics card writes each into
## its place. Two pictures take turns, as the shader blends from the last one to this one;
## each remembers which tiles it has missed while the other was being written.
##
## Red and blue carry the low and high material bytes, green the state.
## Legacy RG8 (low byte and state) expands to the same RGBA8 device image.
## Strata has one current plane and keeps all four bytes, including alpha.
const TILE := 64
const ACROSS := 16                 # Tiles in a row of the staging texture.
const CAPACITIES: Array[int] = [4,16,64] # Rows of it: 64, 256 or 1024 tiles.
const PLACE := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D staging;
layout(set = 0, binding = 1, rgba8) uniform restrict writeonly image2D picture;
layout(push_constant) uniform Run { ivec2 from; ivec2 to; ivec2 size; int keep_alpha; int spare; } run;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, run.size))) return;
	vec4 cell = texelFetch(staging, run.from + at, 0);
	if (run.keep_alpha == 0) cell.a = 1.0;
	imageStore(picture, run.to + at, cell);
}
"""


class Picture extends Texture2DRD:
	var held := RID()
	var missed := PackedByteArray()
	func _notification(what: int) -> void:
		if what != NOTIFICATION_PREDELETE or not held.is_valid(): return
		texture_rd_rid = RID()
		var device := RenderingServer.get_rendering_device()
		if device != null: device.free_rid(held)


var current: Picture
var previous: Picture
var last_update := {}
var _format := Image.FORMAT_RG8
var _size := Vector2i.ZERO
var _tiles := Vector2i.ZERO
var _shader := RID()
var _pipeline := RID()
var _sampler := RID()
var _staging := {}                 # rows of tiles -> {rid, image}


static func supported() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_rendering_device() != null and RenderingServer.is_on_render_thread()


static func create_pair(now: Image, before: Image) -> RefCounted:
	if not supported() or now == null or before == null or now.get_size() != before.get_size() or now.get_format() != before.get_format() \
			or now.has_mipmaps() or before.has_mipmaps() or now.get_format() not in [Image.FORMAT_RG8,Image.FORMAT_RGBA8] \
			or now.get_width()%TILE != 0 or now.get_height()%TILE != 0: return null
	var made: RefCounted = load("res://scripts/rd_material_publisher.gd").new()
	return made if made._setup(now,before) else null


# A wearing Strata surface is sampled at one instant. Its old picture is
# already held by the fracture renderer. Publish only this plane's dirty
# cells, without allocating a second interpolation history.
static func create_surface(image: Image) -> RefCounted:
	if not supported() or image == null or image.has_mipmaps() or image.get_format() != Image.FORMAT_RGBA8 \
			or image.get_width()%TILE != 0 or image.get_height()%TILE != 0: return null
	var made: RefCounted = load("res://scripts/rd_material_publisher.gd").new()
	return made if made._setup(image,null) else null


func _setup(now: Image, before: Image) -> bool:
	_format = now.get_format()
	_size = now.get_size(); _tiles = _size/TILE
	var device := RenderingServer.get_rendering_device()
	var source := RDShaderSource.new()
	source.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	source.source_compute = PLACE
	var spirv := device.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty(): return false
	_shader = device.shader_create_from_spirv(spirv)
	_pipeline = device.compute_pipeline_create(_shader)
	_sampler = device.sampler_create(RDSamplerState.new())
	current = _plane(now)
	previous = _plane(before) if before != null else current
	return _pipeline.is_valid() and current != null and previous != null


func _kind(size: Vector2i, format: int, usage: int) -> RDTextureFormat:
	var kind := RDTextureFormat.new()
	kind.width = size.x; kind.height = size.y
	kind.format = format
	kind.usage_bits = usage
	return kind


func _plane(image: Image) -> Picture:
	var wide: Image = image.duplicate()
	wide.convert(Image.FORMAT_RGBA8)
	var held: RID = RenderingServer.get_rendering_device().texture_create(_kind(_size,RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,
		RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT),
		RDTextureView.new(),[wide.get_data()])
	if not held.is_valid(): return null
	var plane := Picture.new()
	plane.held = held
	plane.texture_rd_rid = held
	plane.missed.resize(_tiles.x*_tiles.y)
	return plane


# `rectangles` are Main's render patches, six numbers each: x, y, width, height first. The
# older picture takes everything it has missed and becomes the current one.
func publish(image: Image, rectangles: PackedInt32Array) -> bool:
	if image == null or image.get_size() != _size or image.get_format() != _format or image.has_mipmaps(): return false
	var started := Time.get_ticks_usec()
	for at: int in range(0,rectangles.size(),6):
		var first := Vector2i(clampi(rectangles[at],0,_size.x-1),clampi(rectangles[at+1],0,_size.y-1))/TILE
		var last := Vector2i(clampi(rectangles[at]+rectangles[at+2]-1,0,_size.x-1),clampi(rectangles[at+1]+rectangles[at+3]-1,0,_size.y-1))/TILE
		for y: int in range(first.y,last.y+1): for x: int in range(first.x,last.x+1):
			current.missed[y*_tiles.x+x] = 1
			if previous != current: previous.missed[y*_tiles.x+x] = 1
	var target := previous
	previous = current
	current = target
	var due: int = target.missed.count(1)
	var bytes := 0
	var runs := 0
	var at := target.missed.find(1)
	while at >= 0: # One staging texture holds a thousand tiles; a whole World takes a few of them.
		var stage := _stage(target.missed.count(1))
		if stage.is_empty(): return false
		var copies: Array = [] # From, to and size of each run, in cells.
		var free := 0
		while at >= 0 and free < ACROSS*int(stage.rows):
			# As many as follow in this row of the World and fit into this row of the staging texture.
			var length := 1
			while (at+length)%_tiles.x != 0 and length < ACROSS-free%ACROSS and target.missed[at+length] == 1: length += 1
			var to := Vector2i(at%_tiles.x,at/_tiles.x)*TILE
			var from := Vector2i(free%ACROSS,free/ACROSS)*TILE
			stage.image.blit_rect(image,Rect2i(to,Vector2i(length*TILE,TILE)),from)
			copies.append([from,to,Vector2i(length*TILE,TILE)])
			for tile: int in range(at,at+length): target.missed[tile] = 0
			free += length
			at = target.missed.find(1,at+length)
		var data: PackedByteArray = stage.image.get_data()
		bytes += data.size(); runs += copies.size()
		if not _place(stage.rid,data,target.held,copies): return false
	last_update = {"mode":"tiles","submitted_bytes":bytes,"candidate_tiles":_tiles.x*_tiles.y,"updated_tiles":due,"tile_count":_tiles.x*_tiles.y,
		"copy_run_count":runs,"tile_assembly_usec":0,"backend_submit_usec":Time.get_ticks_usec()-started}
	return true


func _place(staging: RID, data: PackedByteArray, picture: RID, copies: Array) -> bool:
	var device := RenderingServer.get_rendering_device()
	if device.texture_update(staging,0,data) != OK: return false
	var from := RDUniform.new()
	from.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; from.binding = 0
	from.add_id(_sampler); from.add_id(staging)
	var to := RDUniform.new()
	to.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; to.binding = 1
	to.add_id(picture)
	var bound := UniformSetCacheRD.get_cache(_shader,0,[from,to] as Array[RDUniform])
	if not bound.is_valid(): return false
	var list := device.compute_list_begin()
	device.compute_list_bind_compute_pipeline(list,_pipeline)
	device.compute_list_bind_uniform_set(list,bound,0)
	for copy: Array in copies:
		var push := PackedInt32Array([copy[0].x,copy[0].y,copy[1].x,copy[1].y,copy[2].x,copy[2].y,int(current == previous),0]).to_byte_array()
		device.compute_list_set_push_constant(list,push,push.size())
		device.compute_list_dispatch(list,copy[2].x/8,copy[2].y/8,1)
	device.compute_list_end()
	return true


func _stage(due: int) -> Dictionary:
	for rows: int in CAPACITIES:
		if due > rows*ACROSS and rows != CAPACITIES[-1]: continue
		if not _staging.has(rows):
			var size := Vector2i(ACROSS,rows)*TILE
			var rid: RID = RenderingServer.get_rendering_device().texture_create(_kind(size,RenderingDevice.DATA_FORMAT_R8G8_UNORM if _format == Image.FORMAT_RG8 else RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,
				RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT),RDTextureView.new())
			if not rid.is_valid(): return {}
			_staging[rows] = {"rid":rid,"rows":rows,"image":Image.create_empty(size.x,size.y,false,_format)}
		return _staging[rows]
	return {}


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	var device := RenderingServer.get_rendering_device()
	if device == null: return
	for rid: RID in _staging.values().map(func(stage: Dictionary) -> RID: return stage.rid)+[_shader,_sampler]: # The pipeline goes with its shader.
		if rid.is_valid(): device.free_rid(rid)
