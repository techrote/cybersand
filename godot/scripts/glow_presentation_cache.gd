extends RefCounted
## Reuse the original glow stencil at all of its bilinear interpolation knots.
## Physical resolution, source emission, halo offsets and weights stay unchanged.

const CanonicalGlow = preload("res://shaders/glow_composite.gdshader")
const MAX_SIDE := 2048
const MAX_TEXELS := 1048576

var viewport: SubViewport
var drawable: TextureRect
var material: ShaderMaterial
var source: ShaderMaterial
var destination: Viewport
var active := false
var reason := "not_initialized"
var _shader: Shader
var _code := ""
var _uniforms: Array[StringName] = []
var _emission: SubViewport
var _filter_phase: ImageTexture

func initialize(owner: Node, emission: SubViewport) -> void:
	destination = owner.get_viewport()
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		reason = "unsupported_display"
		return
	# Godot renders child targets first and siblings in activation order. The
	# source must already be active under this same owner before this target is
	# added; a deeper cache would otherwise read last frame's source texture.
	if not is_instance_valid(emission) or not emission.is_inside_tree() or emission.get_parent() != owner:
		reason = "source_order_unsupported"
		return
	_emission = emission
	viewport = SubViewport.new()
	viewport.name = "MaterialGlowSamples"
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	owner.add_child(viewport)
	material = ShaderMaterial.new()
	var phase := Image.create(2, 2, false, Image.FORMAT_RGBAH)
	for y: int in range(2):
		for x: int in range(2):
			phase.set_pixel(x, y, Color(float(x), float(y), 0.0, 1.0))
	_filter_phase = ImageTexture.create_from_image(phase)
	drawable = TextureRect.new()
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	drawable.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawable.material = material
	viewport.add_child(drawable)

func disable(why: String) -> void:
	active = false
	reason = why
	if source != null: source.set_shader_parameter("glow_cache_enabled", false)
	if is_instance_valid(viewport):
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func update(final_material: ShaderMaterial, emission: SubViewport,
		display_pixels: Vector2, requested: bool = true) -> void:
	if source != final_material and source != null:
		source.set_shader_parameter("glow_cache_enabled", false)
	source = final_material
	if is_instance_valid(viewport) and (emission != _emission or not is_instance_valid(emission)
			or emission.get_parent() != viewport.get_parent()):
		disable("source_order_unsupported")
		return
	if not requested or source == null or not is_instance_valid(emission) \
			or not is_instance_valid(viewport):
		disable("disabled_or_unavailable")
		return
	if not is_instance_valid(destination) or not destination.use_hdr_2d or not emission.use_hdr_2d:
		disable("hdr_required")
		return
	var size := emission.size * 2 + Vector2i(19, 19)
	var texels: int = size.x * size.y
	if emission.size.x <= 0 or emission.size.y <= 0 \
			or size.x > MAX_SIDE or size.y > MAX_SIDE or texels > MAX_TEXELS \
			or float(texels) >= display_pixels.x * display_pixels.y * 0.75:
		disable("direct_path_cheaper_or_capacity")
		return
	if source.shader == null or source.shader.code != CanonicalGlow.code:
		disable("shader_not_cache_compatible")
		return
	if _shader != source.shader or _code != source.shader.code:
		_shader = source.shader
		_code = source.shader.code
		material.shader = source.shader
		_uniforms.clear()
		for info: Dictionary in source.shader.get_shader_uniform_list():
			var name := StringName(info.get("name", ""))
			if not str(name).is_empty() and not str(name).begins_with("glow_cache_"):
				_uniforms.append(name)
	for name: StringName in _uniforms:
		material.set_shader_parameter(name, source.get_shader_parameter(name))
	material.set_shader_parameter("glow_cache_enabled", false)
	material.set_shader_parameter("glow_cache_write_enabled", true)
	material.set_shader_parameter("glow_cache_size_px", Vector2(size))
	drawable.texture = emission.get_texture()
	if viewport.size != size:
		viewport.size = size
		drawable.size = Vector2(size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	source.set_shader_parameter("glow_cache_texture", viewport.get_texture())
	source.set_shader_parameter("glow_filter_phase_texture", _filter_phase)
	source.set_shader_parameter("glow_cache_size_px", Vector2(size))
	source.set_shader_parameter("glow_cache_write_enabled", false)
	source.set_shader_parameter("glow_cache_enabled", true)
	active = true
	reason = "glow_stencil_reused"

func status() -> Dictionary:
	return {"active":active, "reason":reason,
		"size":viewport.size if is_instance_valid(viewport) else Vector2i.ZERO,
		"shader_shared":material != null and source != null and material.shader == source.shader}
