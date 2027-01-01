class_name CyberDepthField
extends RefCounted
## What stands where, in the words the pictures use. Five facts that look alike on screen and are not:
##   BLOCKING   a published terrain collider fills the cell, so a player cannot enter it. From the solver's own rectangles.
##   PASSAGE    a one-way lip or a ladder of an attached front piece. It holds a walker from above, or lets one climb.
##   optical    something visible is drawn there. It may be loose, liquid, a gas or a plant, and need not stop anyone.
##   cast       how much light it stops. See material_optics.gd. Glass blocks a player and hardly any light.
##   layer      how far behind Play a picture hangs. A rear layer covers what is behind it and never blocks.
## Only the first two are kept here. They are never guessed from a material, a colour or a layer. Loose pieces are
## colliders as well; their outlines already reach the light pass from workbench_piece_layer.gd every frame they move.
const TILE := 64
const ONE_WAY := 255
const LADDER := 128
var extent := Vector2i.ZERO
var solid: Image                     # one byte a cell, 255 where a published collider stands
var passage: Image                   # one byte a cell, see ONE_WAY and LADDER
var source := "none"                 # "structures", "bridge", or "none" when nothing has published colliders
var serial := 0                      # goes up with every change of either picture
var tiles_drawn := 0                 # work done, for tests and the panel
var full_draws := 0
var _owner_id := 0
var _seen := -1
var _drawn := {}                     # tile id -> the rectangles drawn for it
var _fronts := {}
var _dirty := {}                     # picture tiles to send, or {"all":true}
var _device: RenderingDevice
var _solid_rd: RID
var _stage: RID
var _solid_view: Texture2DRD
var _solid_plain: ImageTexture
var _passage_view: ImageTexture


## Reads the owner that has the colliders now. Returns the World areas whose blocking changed, empty most frames.
func sync(host: Node) -> Array[Rect2i]:
	var changed: Array[Rect2i] = []
	if host.world_extent != extent or solid == null:
		extent = host.world_extent
		solid = Image.create_empty(extent.x,extent.y,false,Image.FORMAT_L8)
		passage = Image.create_empty(extent.x,extent.y,false,Image.FORMAT_L8)
		_drawn.clear()
		_fronts.clear()
		_seen = -1
		_dirty = {"all":true}
		_passage_view = ImageTexture.create_from_image(passage)
		changed.append(Rect2i(Vector2i.ZERO,extent))
	var owner := _owner_of(host)
	var id: int = owner.get_instance_id() if owner != null else 0
	if id != _owner_id:
		# Another owner has the World. Nothing it has not published itself may stay in the picture.
		_owner_id = id
		_seen = -1
		if not _drawn.is_empty():
			solid.fill(Color.BLACK)
			_drawn.clear()
			_dirty = {"all":true}
			serial += 1
			changed.assign([Rect2i(Vector2i.ZERO,extent)])
	if owner == null: source = "none"
	elif owner.collision_cover.serial != _seen:
		var rows: Variant = owner.collision_cover.since(_seen) if _seen >= 0 else null
		_seen = owner.collision_cover.serial
		if rows == null:
			full_draws += 1
			rows = owner.collision_tiles()
			for old: Variant in _drawn.keys(): if old not in rows: rows.append(old)
		for tile: int in rows: _draw(tile,owner.collision_tile(tile),changed)
		source = "none" if _drawn.is_empty() else "structures" if owner.get("_material_host") != null else "bridge"
	_sync_passage(host)
	return changed


func _owner_of(host: Node) -> RefCounted:
	var ctl: Variant = host.get("workbench_mechanics")
	if is_instance_valid(ctl) and ctl.owns_world():
		var held: RefCounted = ctl.material._owner if ctl.material != null else null
		return held
	var bridge: Variant = host.get("rapier_bridge")
	return bridge if bridge is RefCounted and bridge.is_initialized() else null


func _draw(tile: int, now: PackedInt32Array, changed: Array[Rect2i]) -> void:
	var before: PackedInt32Array = _drawn.get(tile,PackedInt32Array())
	if before == now: return
	var area := Rect2i()
	for step: int in 2:
		var rows := before if step == 0 else now
		for i: int in range(0,rows.size(),4):
			var box := Rect2i(rows[i],rows[i+1],rows[i+2],rows[i+3]).intersection(Rect2i(Vector2i.ZERO,extent))
			if not box.has_area(): continue
			solid.fill_rect(box,Color.BLACK if step == 0 else Color.WHITE)
			area = box if not area.has_area() else area.merge(box)
	if now.is_empty(): _drawn.erase(tile)
	else: _drawn[tile] = now.duplicate()
	tiles_drawn += 1
	if not area.has_area(): return
	serial += 1
	changed.append(area)
	if _dirty.has("all"): return
	for y: int in range(area.position.y/TILE,(area.end.y-1)/TILE+1):
		for x: int in range(area.position.x/TILE,(area.end.x-1)/TILE+1): _dirty[Vector2i(x,y)] = true


# The attached front pieces are few and change when one is built, released or broken.
func _sync_passage(host: Node) -> void:
	var bench: Variant = host.get("shared_workbench")
	var fronts := {}
	if is_instance_valid(bench) and is_instance_valid(bench.foreground):
		for id: String in bench.foreground.traversal.surfaces:
			var row: Dictionary = bench.foreground.traversal.surfaces[id]
			fronts[id] = [row.role,Rect2i(row.box)]
	if fronts == _fronts: return
	_fronts = fronts
	passage.fill(Color.BLACK)
	for id: String in fronts:
		var box: Rect2i = fronts[id][1]
		# A deck holds a walker along its top lip alone. The body of the panel lets everything by.
		var ladder: bool = fronts[id][0] == "ladder"
		passage.fill_rect(box if ladder else Rect2i(box.position,Vector2i(box.size.x,1)),Color8(LADDER,LADDER,LADDER) if ladder else Color.WHITE)
	_passage_view.update(passage)
	serial += 1


func blocks(cell: Vector2i) -> bool:
	return solid != null and Rect2i(Vector2i.ZERO,extent).has_point(cell) and solid.get_pixelv(cell).r > 0.5


func passage_at(cell: Vector2i) -> int:
	return passage.get_pixelv(cell).r8 if passage != null and Rect2i(Vector2i.ZERO,extent).has_point(cell) else 0


## The same facts for shaders. Main thread; with a RenderingDevice only changed tiles are sent.
func send() -> void:
	if solid == null or _dirty.is_empty(): return
	var jobs := _dirty
	_dirty = {}
	if RenderingServer.get_rendering_device() == null:
		if _solid_plain == null or Vector2i(_solid_plain.get_size()) != extent: _solid_plain = ImageTexture.create_from_image(solid)
		else: _solid_plain.update(solid)
		return
	if _solid_view == null: _solid_view = Texture2DRD.new()
	# A large change is cheaper as one copy than as many.
	if jobs.has("all") or jobs.size() > 96: RenderingServer.call_on_render_thread(_send_all.bind(extent,solid.get_data()))
	else:
		var rows := []
		for tile: Vector2i in jobs:
			var cut := Image.create_empty(TILE,TILE,false,Image.FORMAT_L8)
			cut.blit_rect(solid,Rect2i(tile*TILE,Vector2i(TILE,TILE)),Vector2i.ZERO)
			rows.append([tile*TILE,(extent-tile*TILE).min(Vector2i(TILE,TILE)),cut.get_data()])
		RenderingServer.call_on_render_thread(_send_tiles.bind(rows))


func solid_texture() -> Texture2D: return _solid_view if _solid_view != null else _solid_plain
func passage_texture() -> Texture2D: return _passage_view
func solid_rid() -> RID: return _solid_rd     # render thread


func _new(size_: Vector2i, usage: int) -> RID:
	var f := RDTextureFormat.new()
	f.width = size_.x
	f.height = size_.y
	f.format = RenderingDevice.DATA_FORMAT_R8_UNORM
	f.usage_bits = usage | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	return _device.texture_create(f,RDTextureView.new())


func _send_all(size_: Vector2i, bytes: PackedByteArray) -> void:
	_device = RenderingServer.get_rendering_device()
	if not _solid_rd.is_valid() or _device.texture_get_format(_solid_rd).width != size_.x or _device.texture_get_format(_solid_rd).height != size_.y:
		var old := _solid_rd
		_solid_rd = _new(size_,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT)
		_solid_view.texture_rd_rid = _solid_rd
		if old.is_valid(): _device.free_rid(old)
	if not _stage.is_valid(): _stage = _new(Vector2i(TILE,TILE),RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT)
	_device.texture_update(_solid_rd,0,bytes)


func _send_tiles(rows: Array) -> void:
	if not _solid_rd.is_valid(): return
	for row: Array in rows:
		_device.texture_update(_stage,0,row[2])
		_device.texture_copy(_stage,_solid_rd,Vector3.ZERO,Vector3(row[0].x,row[0].y,0),Vector3(row[1].x,row[1].y,1),0,0,0,0)


func retire() -> void:
	if _solid_view != null: _solid_view.texture_rd_rid = RID()
	if _solid_rd.is_valid() or _stage.is_valid(): RenderingServer.call_on_render_thread(_free)


func _free() -> void:
	for rid: RID in [_solid_rd,_stage]: if rid.is_valid(): _device.free_rid(rid)
	_solid_rd = RID()
	_stage = RID()
