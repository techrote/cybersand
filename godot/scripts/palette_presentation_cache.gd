extends RefCounted
## World-grid shading reuse. The final screen still selects every physical pixel.
## Water coverage modes retain all four half-cell samples; ordinary mode uses
## the one cell-constant colour. No screen resolution or effect is reduced.

const DEFINE := "#define CYBER_PALETTE_CACHE_PASS\n"
const CanonicalPalette = preload("res://shaders/material_palette.gdshader")
const ShaderSelector = preload("res://scripts/palette_shader_selector.gd")
const MAX_SIDE := 2048
const MAX_TEXELS := 1048576

var viewport: SubViewport
var drawable: TextureRect
var material: ShaderMaterial
var source: ShaderMaterial
var _shader_source: Shader
var _shader_code := ""
var _uniforms: Array[StringName] = []
var active := false
var reason := "not_initialized"


func initialize(owner: Node) -> void:
	if DisplayServer.get_name() == "headless":
		reason = "headless"
		return
	viewport = SubViewport.new()
	viewport.name = "MaterialPaletteCache"
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	owner.add_child(viewport)
	material = ShaderMaterial.new()
	drawable = TextureRect.new()
	drawable.name = "ExactMaterialSamples"
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawable.material = material
	viewport.add_child(drawable)


func disable(why: String) -> void:
	active = false
	reason = why
	if source != null:
		source.set_shader_parameter("palette_cache_enabled", false)
	if is_instance_valid(viewport):
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _bind_shader() -> bool:
	# Custom shader code may introduce continuous coordinates or other inputs.
	# Only the canonical palette and its selected backend variant have the
	# reviewed cell/subcell invariance. Other consumers keep direct rendering.
	if source.shader == null or source.shader.code != ShaderSelector.for_current_renderer(CanonicalPalette).code:
		return false
	if _shader_source != source.shader or _shader_code != source.shader.code:
		_shader_source = source.shader
		_shader_code = source.shader.code
		var shader := Shader.new()
		shader.code = DEFINE + _shader_code
		material.shader = shader
		_uniforms.clear()
		for info: Dictionary in source.shader.get_shader_uniform_list():
			var name := StringName(info.get("name", ""))
			if not str(name).is_empty() and not str(name).begins_with("palette_cache_"):
				_uniforms.append(name)
	return true


func update(final_material: ShaderMaterial, plane: Texture2D, logical_view: Vector2,
		camera: Vector2, display_pixels: Vector2, requested: bool = true) -> void:
	if source != final_material and source != null:
		source.set_shader_parameter("palette_cache_enabled", false)
	source = final_material
	if not requested or source == null or plane == null or not is_instance_valid(viewport):
		disable("disabled_or_unavailable")
		return
	if logical_view.x <= 0.0 or logical_view.y <= 0.0 or display_pixels.x <= 0.0 or display_pixels.y <= 0.0:
		disable("empty_view")
		return
	var water: Variant = source.get_shader_parameter("water_presentation_mode")
	var samples: int = 2 if water != null and float(water) >= 0.5 else 1
	# Guards retain fractional raster phase and inclusive edge samples.
	var origin := camera.floor() - Vector2(2.0, 2.0)
	var end := (camera + logical_view).ceil() + Vector2(2.0, 2.0)
	var size := Vector2i((end - origin) * float(samples))
	var texels: int = size.x * size.y
	# Wide zoom uses the original direct shader. Storage is bounded separately
	# from the world extent, material capacity and physical rectangle capacity.
	if size.x > MAX_SIDE or size.y > MAX_SIDE or texels > MAX_TEXELS \
			or float(texels) >= display_pixels.x * display_pixels.y * 0.75:
		disable("direct_path_cheaper_or_capacity")
		return
	if not _bind_shader():
		disable("shader_not_cache_compatible")
		return
	# Copy live values, including replacement textures, in-place LUT edits and
	# parameters cleared to shader defaults. No CPU framebuffer reads.
	for name: StringName in _uniforms:
		material.set_shader_parameter(name, source.get_shader_parameter(name))
	material.set_shader_parameter("palette_cache_origin_px", origin)
	material.set_shader_parameter("palette_cache_size_px", Vector2(size))
	material.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
	drawable.texture = plane
	if viewport.size != size:
		viewport.size = size
		drawable.size = Vector2(size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	source.set_shader_parameter("palette_cache_texture", viewport.get_texture())
	source.set_shader_parameter("palette_cache_origin_px", origin)
	source.set_shader_parameter("palette_cache_size_px", Vector2(size))
	source.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
	source.set_shader_parameter("palette_cache_enabled", true)
	active = true
	reason = "world_samples_reused"


func status() -> Dictionary:
	return {"active": active, "reason": reason,
		"size": viewport.size if is_instance_valid(viewport) else Vector2i.ZERO,
		"scope": "world-cell shading reuse; final physical raster and sampling preserved"}
