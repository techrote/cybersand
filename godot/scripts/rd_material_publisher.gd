extends RefCounted

## The World's picture on Vulkan, by changed tiles. The whole of a great World is sixteen
## million bytes, and sending all of them for every turn took a third of a frame. Here the
## changed tiles go into one small staging texture, and the graphics card copies each into
## its place. Two pictures take turns, as the shader blends from the last one to this one;
## each remembers which tiles it has missed while the other was being written.
const TILE := 64
const ACROSS := 16                 # Tiles in a row of the staging texture.
const CAPACITIES: Array[int] = [4,16,64] # Rows of it: 64, 256 or 1024 tiles.
const WHOLE := 0.45                # Beyond this share of the tiles the whole picture is quicker.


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
var _size := Vector2i.ZERO
var _tiles := Vector2i.ZERO
var _format := Image.FORMAT_RG8
var _staging := {}                 # rows of tiles -> {rid, image}


static func supported() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_rendering_device() != null and RenderingServer.is_on_render_thread()


static func create_pair(now: Image, before: Image) -> RefCounted:
	if not supported() or now == null or before == null or now.get_size() != before.get_size() or now.get_format() != before.get_format() \
			or now.has_mipmaps() or before.has_mipmaps() or now.get_format() not in [Image.FORMAT_R8,Image.FORMAT_RG8] \
			or now.get_width()%TILE != 0 or now.get_height()%TILE != 0: return null
	var made: RefCounted = load("res://scripts/rd_material_publisher.gd").new()
	return made if made._setup(now,before) else null


func _setup(now: Image, before: Image) -> bool:
	_size = now.get_size(); _tiles = _size/TILE; _format = now.get_format()
	current = _plane(now); previous = _plane(before)
	return current != null and previous != null


func _kind(size: Vector2i, usage: int) -> RDTextureFormat:
	var kind := RDTextureFormat.new()
	kind.width = size.x; kind.height = size.y
	kind.format = RenderingDevice.DATA_FORMAT_R8_UNORM if _format == Image.FORMAT_R8 else RenderingDevice.DATA_FORMAT_R8G8_UNORM
	kind.usage_bits = usage
	return kind


func _plane(image: Image) -> Picture:
	var held: RID = RenderingServer.get_rendering_device().texture_create(_kind(_size,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | \
		RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT),
		RDTextureView.new(),[image.get_data()])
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
			previous.missed[y*_tiles.x+x] = 1
	var target := previous
	previous = current
	current = target
	var due: int = target.missed.count(1)
	var device := RenderingServer.get_rendering_device()
	var bytes := 0
	var runs := 0
	if due > _tiles.x*_tiles.y*WHOLE or due > ACROSS*CAPACITIES[-1]:
		bytes = _size.x*_size.y*(1 if _format == Image.FORMAT_R8 else 2)
		if device.texture_update(target.held,0,image.get_data()) != OK: return false
	elif due > 0:
		var stage := _stage(due)
		if stage.is_empty(): return false
		var copies: Array = [] # From, to and size of each run, in cells.
		var free := 0
		var at := target.missed.find(1)
		while at >= 0:
			# As many as follow in this row of the World and fit into this row of the staging texture.
			var length := 1
			while (at+length)%_tiles.x != 0 and length < ACROSS-free%ACROSS and target.missed[at+length] == 1: length += 1
			var to := Vector2i(at%_tiles.x,at/_tiles.x)*TILE
			var from := Vector2i(free%ACROSS,free/ACROSS)*TILE
			stage.image.blit_rect(image,Rect2i(to,Vector2i(length*TILE,TILE)),from)
			copies.append([from,to,Vector2i(length*TILE,TILE)])
			free += length
			at = target.missed.find(1,at+length)
		var data: PackedByteArray = stage.image.get_data()
		bytes = data.size(); runs = copies.size()
		if device.texture_update(stage.rid,0,data) != OK: return false
		for copy: Array in copies:
			if device.texture_copy(stage.rid,target.held,Vector3(copy[0].x,copy[0].y,0),Vector3(copy[1].x,copy[1].y,0),
					Vector3(copy[2].x,copy[2].y,1),0,0,0,0) != OK: return false
	target.missed.fill(0)
	last_update = {"mode":"tiles","submitted_bytes":bytes,"candidate_tiles":_tiles.x*_tiles.y,"updated_tiles":due,"tile_count":_tiles.x*_tiles.y,
		"copy_run_count":runs,"tile_assembly_usec":0,"backend_submit_usec":Time.get_ticks_usec()-started}
	return true


func _stage(due: int) -> Dictionary:
	# A run that would cross the edge of a row starts the next, so a row may stay part empty.
	for rows: int in CAPACITIES:
		if due > rows*ACROSS: continue
		if not _staging.has(rows):
			var size := Vector2i(ACROSS,rows)*TILE
			var rid: RID = RenderingServer.get_rendering_device().texture_create(_kind(size,RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | \
				RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT),RDTextureView.new())
			if not rid.is_valid(): return {}
			_staging[rows] = {"rid":rid,"image":Image.create_empty(size.x,size.y,false,_format)}
		return _staging[rows]
	return {}


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	var device := RenderingServer.get_rendering_device()
	for stage: Dictionary in _staging.values(): if device != null: device.free_rid(stage.rid)
