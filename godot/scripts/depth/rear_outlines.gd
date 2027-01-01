extends SubViewport
## Where loose parts of the rear layers are drawn this frame, on the cells of the lit window. The light pass reads it so that a
## falling panel is lit, hazed and shaded as the panel it is, and not as the wall it passes. Red: half for the dressing, full
## for the wall. It copies the poses the picture already has, asks the solver nothing, and is drawn again only when one moves.
const OWNED = preload("res://shaders/strata_owned.gdshader")
const END := "COLOR = vec4(colour*tint.rgb,1.0) * (c.a*tint.a);"
static var _outline: Shader
var draws := 0
var _twins := {}                     # [layer, id] -> Sprite2D
var _root := Node2D.new()
var _seen := 0


static func outline() -> Shader:
	if _outline == null:
		assert(OWNED.code.count(END) == 1)
		_outline = Shader.new()
		_outline.code = OWNED.code.replace(END,"COLOR = vec4(mark,1.0,1.0,1.0);").replace("uniform float strength = 0.0;","uniform float mark = 1.0;\nuniform float strength = 0.0;")
	return _outline


func _init() -> void:
	name = "RearOutlines"
	world_2d = World2D.new()
	disable_3d = true
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_root)


## True while there is anything to show.
func follow(sections: Array[Node2D], origin: Vector2i, size_: Vector2i) -> bool:
	var live := {}
	var mark := [origin,size_]
	for layer: Node2D in sections:
		if not is_instance_valid(layer) or not layer.is_visible_in_tree(): continue
		for id: int in layer._members:
			if id < 0 or not layer._members[id].has("last"): continue
			var node: Sprite2D = layer._members[id].node
			var key := [layer.get_instance_id(),id]
			live[key] = true
			var twin: Sprite2D = _twins.get(key)
			if twin == null:
				twin = Sprite2D.new()
				twin.centered = false
				twin.region_enabled = true
				twin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				var ink: ShaderMaterial = node.material.duplicate()
				ink.shader = outline()
				for plain: Array in [["strength",0.0],["shadows",false],["mark",1.0 if layer.rear else 0.5]]: ink.set_shader_parameter(plain[0],plain[1])
				twin.material = ink
				twin.z_index = 0 if layer.rear else 1
				_root.add_child(twin)
				_twins[key] = twin
			twin.texture = node.texture
			twin.region_rect = node.region_rect
			twin.transform = node.transform.translated(layer._shift)
			for shared: String in ["slot","pose"]: twin.material.set_shader_parameter(shared,node.material.get_shader_parameter(shared))
			mark.append([key,twin.transform,twin.region_rect])
	for key: Array in _twins.keys():
		if live.has(key): continue
		_twins[key].queue_free()
		_twins.erase(key)
	var now := hash(mark)
	if now != _seen:
		_seen = now
		if size != size_: size = size_
		_root.position = -Vector2(origin)
		render_target_update_mode = SubViewport.UPDATE_ONCE
		draws += 1
	return not live.is_empty()
