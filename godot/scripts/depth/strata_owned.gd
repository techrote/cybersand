extends Node2D

## A section is the cut-out of an existing rear plane carried by a Play body.
## The slot atlas is shared between planes, and only changes with geometry.
## No per-fitting instances, captures, simulations or sprite texture uploads.
const OWNED = preload("res://shaders/strata_owned.gdshader")

var _stock := ShaderMaterial.new()
var _sheet: Texture2D
var _members: Dictionary = {}
var _shift := Vector2.ZERO
var _haze := 0.0
var _strength := 0.0
var rear := false                    # the wall, behind the dressing


static func fixture_lamps(whole: CyberDepthLayerSurface) -> SubViewport:
	var lamps := SubViewport.new()
	lamps.world_2d = World2D.new()
	lamps.disable_3d = true
	lamps.transparent_bg = true
	lamps.use_hdr_2d = true
	lamps.size = whole.native_size/16
	lamps.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sample := ColorRect.new()
	sample.size = lamps.size
	var measure := ShaderMaterial.new()
	measure.shader = preload("res://shaders/strata_fixture_lamps.gdshader")
	measure.set_shader_parameter("cells",whole.cell_texture)
	measure.set_shader_parameter("shading",ImageTexture.create_from_image(CyberMaterialShading.create_image()))
	measure.set_shader_parameter("look_lut",whole._material.get_shader_parameter("finish_lut"))
	measure.set_shader_parameter("dressed",whole._material.get_shader_parameter("finish_enabled"))
	measure.set_shader_parameter("finishes",whole._material.get_shader_parameter("finish_texture"))
	sample.material = measure
	lamps.add_child(sample)
	return lamps


func carry_lights(tiles: Texture2D) -> void:
	_stock.set_shader_parameter("lamps",tiles)
	for face: Dictionary in _members.values(): face.node.material.set_shader_parameter("lamps",tiles)


func light(strength: float) -> void:
	if _strength == strength: return
	_strength = strength
	_stock.set_shader_parameter("strength",strength)
	for face: Dictionary in _members.values(): face.node.material.set_shader_parameter("strength",strength)


func mount(whole: CyberDepthLayerSurface, shadow: Texture2D, owners: Texture2D) -> void:
	_sheet = whole.get_texture()
	rear = whole.layer_id != "scripted"
	_stock.shader = OWNED
	_stock.set_shader_parameter("owners",owners)
	_stock.set_shader_parameter("unbroken",whole.cell_texture)
	_stock.set_shader_parameter("stock",whole._material.get_shader_parameter("material_lut"))
	_stock.set_shader_parameter("caster",shadow)
	_stock.set_shader_parameter("shadows",shadow != null)
	_stock.set_shader_parameter("depth",0.0 if whole.layer_id=="scripted" else 0.5)
	_stock.set_shader_parameter("extent",Vector2(whole.native_size))
	# Compile at installation, before any actual beam breaks. Negative slot
	# never matches a real surface. Reuse this rect on the first release.
	var warm := _new_face()
	warm.region_rect = Rect2(0,0,2,2)
	RenderingServer.canvas_item_set_custom_rect(warm.get_canvas_item(),true,Rect2(Vector2.ZERO,Vector2(whole.native_size)))
	_members[-1] = {"node":warm}


func align(scale_: Vector2, shift: Vector2, haze: float) -> void:
	scale = scale_
	if _shift == shift and _haze == haze: return
	_shift = shift
	_haze = haze
	_stock.set_shader_parameter("play_shift",shift)
	_stock.set_shader_parameter("haze",haze)
	for face: Dictionary in _members.values():
		face.node.material.set_shader_parameter("play_shift",shift)
		face.node.material.set_shader_parameter("haze",haze)


func _new_face() -> Sprite2D:
	var face := Sprite2D.new()
	face.texture = _sheet
	face.centered = false
	face.region_enabled = true
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.material = _stock.duplicate()
	add_child(face)
	return face


func bind(rows: Array, slots: Dictionary, bounds: Dictionary) -> void:
	var taken := {}
	for row: Dictionary in rows:
		var id := int(row.id)
		if not slots.has(id) or not bounds.has(id) or not row.has("authored_origin"): continue
		var box: Rect2i = bounds[id]
		if not box.has_area(): continue
		var face: Dictionary = _members.get(id,{})
		if face.is_empty():
			if _members.has(-1):
				face = _members[-1]
				_members.erase(-1)
				RenderingServer.canvas_item_set_custom_rect(face.node.get_canvas_item(),false,Rect2())
			else:
				face = {"node":_new_face()}
			_members[id] = face
		var sprite: Sprite2D = face.node
		# Match the maximum source-space offset in split_offset().
		box = box.grow(16).intersection(Rect2i(Vector2i.ZERO,_sheet.get_size()))
		sprite.region_rect = Rect2(box)
		sprite.material.set_shader_parameter("slot",float(slots[id]))
		face.origin = Vector2(row.authored_origin)
		face.start = Vector2(box.position)
		face.erase("last")
		taken[id] = true
	for id: int in _members.keys():
		if id == -1 or taken.has(id): continue
		_members[id].node.hide()
		_members[id].node.queue_free()
		_members.erase(id)


func follow(id: int, pose: Transform2D) -> void:
	var face: Dictionary = _members.get(id,{})
	if face.is_empty() or face.get("last") == pose: return
	# The node draws only its source rectangle. Lighting wants the mapping of
	# any original world cell, so use the same pose about the body's lattice.
	var to := pose.translated_local(-Vector2(face.origin))
	face.node.transform = to.translated_local(face.start)
	face.node.material.set_shader_parameter("pose",Vector4(to.origin.x,to.origin.y,to.x.x,to.x.y))
	face.last = pose
