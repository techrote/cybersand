extends RefCounted
## World-grid shading reuse. The final screen still selects every physical pixel.
## Water coverage modes retain all four half-cell samples; ordinary mode uses
## the one cell-constant colour. No screen resolution or effect is reduced.

const CanonicalPalette = preload("res://shaders/material_palette.gdshader")
const ShaderSelector = preload("res://scripts/palette_shader_selector.gd")
const MAX_SIDE := 2048
const MAX_TEXELS := 1048576
const RGBA_WRITER_DEFINE := "#define CYBER_RGBA_CACHE_WRITE\n"
const RGBA_SOURCE_SHA256 := "5c9235de94958dfd1e9d806fff9362892873a91d9ddfc371071a2a0ffaf954c5"
# Default remains the literal paired-texel programme pending owner acceptance.
var rgba_payload_requested := OS.get_environment("CYBERSAND_PALETTE_RGBA_CACHE") == "1"
var _rgba_payload_active := false
var _rgba_writer: Shader
var _rgba_writer_code := ""
# Full-resolution side transport: at most two 32 MiB RGBA16F targets.
# The physical raster, authoritative world and rectangle budgets are unchanged.
const MAX_SIDE_TEXELS := 4194304

enum RenderingContract { SELECTED_SHADER, CANONICAL_FULL_HISTORY }

# Reuse preserves the selected program unless a caller explicitly requests the
# experimental complete previous-finish contract. Driver/blend are not consent
# to change the picture being compared or presented.
var rendering_contract: RenderingContract = RenderingContract.SELECTED_SHADER
var _retirement_shader: Shader
var _retirement_code := ""
var _retirement_flags: Array[StringName] = []

static func contract_for_environment(value: String) -> RenderingContract:
	return RenderingContract.CANONICAL_FULL_HISTORY if value == "1" else RenderingContract.SELECTED_SHADER


func shader_for_contract(palette: Shader) -> Shader:
	if palette == null:
		return palette
	var transport_prefix: String = ShaderSelector.BOUNDED_CROSSFADE_DEFINE + ShaderSelector.FULL_HISTORY_TRANSPORT_DEFINE
	var transport: bool = palette.code.begins_with(transport_prefix)
	if rendering_contract == RenderingContract.SELECTED_SHADER:
		# Ordinary updates neither create nor parse the experimental Shader.
		if not transport:
			return palette
		if palette.code == ShaderSelector.code_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME, true):
			var original: Shader = ShaderSelector.source_shader(palette)
			# Preserve a caller's edited source even when this selected resource
			# still contains old canonical bytes. Cache admission may then refuse
			# the edited program; replacing it with the global source would hide it.
			return ShaderSelector.palette_for_driver(palette, ShaderSelector.ANGLE_DRIVER_NAME) if original != palette else palette
	elif not transport and (palette.code == ShaderSelector.code_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME) \
			or not ShaderSelector.material_domain_identity(palette).is_empty()):
		var original: Shader = ShaderSelector.source_shader(palette)
		return ShaderSelector.full_history_for_driver(palette, ShaderSelector.ANGLE_DRIVER_NAME) if original != palette else palette
	return palette


func _has_transport(destination: ShaderMaterial) -> bool:
	return destination != null and destination.shader != null \
		and destination.shader.code.begins_with(ShaderSelector.BOUNDED_CROSSFADE_DEFINE + ShaderSelector.FULL_HISTORY_TRANSPORT_DEFINE) \
		and ShaderSelector.source_shader(destination.shader) != destination.shader \
		and ShaderSelector.source_shader(destination.shader).code == CanonicalPalette.code \
		and destination.shader.code == ShaderSelector.code_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME, true)


func _clear_side_parameters(destination: ShaderMaterial) -> void:
	# Retirement is independent of current canonical admission. A live-edited
	# source or caller-mutated transport must stop sampling its old side targets
	# even when _has_transport correctly refuses its new bytes for cache reuse.
	# Inspect the actual ABI: even a semantically equivalent macro-header edit
	# may no longer have the admitted literal prefix. Never add unknown side
	# parameters to the ordinary shader, which does not compile that ABI.
	if destination == null or destination.shader == null:
		return
	# One bounded inspection slot, not a reflection/allocation per frame. Code
	# edits invalidate it even when the Shader resource identity is unchanged.
	if _retirement_shader != destination.shader or _retirement_code != destination.shader.code:
		_retirement_shader = destination.shader
		_retirement_code = destination.shader.code
		_retirement_flags.clear()
		for info: Dictionary in destination.shader.get_shader_uniform_list():
			var name := StringName(info.get("name", ""))
			if name == &"palette_side_read_enabled" or name == &"palette_side_write_enabled":
				_retirement_flags.append(name)
	for name: StringName in _retirement_flags:
		destination.set_shader_parameter(name, false)

var viewport: SubViewport
var drawable: TextureRect
var material: ShaderMaterial
var source: ShaderMaterial
var _destination_viewport: Viewport
var _shader_source: Shader
var _shader_code := ""
var _uniforms: Array[StringName] = []
var _logical_size := Vector2i()
var _side_viewports: Array[SubViewport] = []
var _side_drawables: Array[TextureRect] = []
var _side_materials: Array[ShaderMaterial] = []
var _side_white: ImageTexture
var _sides_active := false
var _side_raster := false
var active := false
var reason := "not_initialized"


func initialize(owner: Node) -> void:
	_destination_viewport = owner.get_viewport()
	if DisplayServer.get_name() == "headless":
		reason = "headless"
		return
	# Sibling activation order is the dependency order: production vapour,
	# current/previous material sides, combined cache, then the root canvas.
	var white := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	_side_white = ImageTexture.create_from_image(white)
	for name: String in ["CurrentMaterialFinish", "PreviousMaterialFinish"]:
		var target := SubViewport.new()
		target.name = name
		target.disable_3d = true
		target.transparent_bg = true
		target.use_hdr_2d = true
		target.world_2d = World2D.new()
		target.render_target_update_mode = SubViewport.UPDATE_DISABLED
		owner.add_child(target)
		var side_material := ShaderMaterial.new()
		var side_drawable := TextureRect.new()
		side_drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		side_drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		side_drawable.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side_drawable.material = side_material
		target.add_child(side_drawable)
		_side_viewports.append(target)
		_side_drawables.append(side_drawable)
		_side_materials.append(side_material)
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
		source.set_shader_parameter("palette_cache_rgba_payload", false)
		_clear_side_parameters(source)
	_disable_sides()
	_disable_combined()


func _disable_combined() -> void:
	# An inactive TextureRect still observes ImageTexture.changed. Detach only
	# after its sampling flags and target have retired, so a former cache cannot
	# remain a live consumer of Main's recycled publication slot. update() binds
	# the exact current plane again before enabling the next cache draw.
	if material != null:
		material.set_shader_parameter("palette_cache_enabled", false)
		material.set_shader_parameter("palette_cache_write_enabled", false)
		material.set_shader_parameter("palette_cache_rgba_payload", false)
	if is_instance_valid(viewport):
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(drawable) and drawable.texture != null:
		drawable.texture = null


func _bind_shader() -> bool:
	# Custom shader code may introduce continuous coordinates or other inputs.
	# Only the canonical palette and its selected backend variant have the
	# reviewed cell/subcell invariance. Other consumers keep direct rendering.
	if rendering_contract == RenderingContract.CANONICAL_FULL_HISTORY \
			and source.shader != null and ShaderSelector.source_shader(source.shader) == source.shader \
			and source.shader.code == ShaderSelector.code_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME):
		return false # An unbound selected program cannot supply experimental custody.
	if source.shader == null or (source.shader.code != CanonicalPalette.code \
			and source.shader.code != ShaderSelector.code_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME) \
			and ShaderSelector.material_domain_identity(source.shader).is_empty() \
			and not _has_transport(source)):
		return false
	var use_rgba := rgba_payload_requested and rendering_contract == RenderingContract.SELECTED_SHADER
	# Refuse mutation of our private writer before consuming its target. Only
	# a source/contract transition may construct another exact writer.
	if use_rgba and _rgba_writer != null and (_rgba_writer.code != _rgba_writer_code \
			or _rgba_writer.get_script() != null \
			or (_rgba_payload_active and material.shader != _rgba_writer)):
		return false
	if _shader_source != source.shader or _shader_code != source.shader.code or _rgba_payload_active != use_rgba:
		if use_rgba and ShaderSelector.source_shader(source.shader).code.sha256_text() != RGBA_SOURCE_SHA256:
			return false
		# Commit the admitted identity only after every source check succeeds.
		# A refused edit must be refused again on the next frame.
		_shader_source = source.shader
		_shader_code = source.shader.code
		_rgba_payload_active = use_rgba
		if use_rgba:
			_rgba_writer_code = RGBA_WRITER_DEFINE + source.shader.code
			_rgba_writer = Shader.new()
			_rgba_writer.code = _rgba_writer_code
			material.shader = _rgba_writer
		else:
			# The literal comparison retains its original shared programme.
			material.shader = source.shader
		for side: ShaderMaterial in _side_materials:
			side.shader = source.shader if _has_transport(source) else null
		_uniforms.clear()
		for info: Dictionary in source.shader.get_shader_uniform_list():
			var name := StringName(info.get("name", ""))
			if not str(name).is_empty() and not str(name).begins_with("palette_cache_") \
					and not str(name).begins_with("palette_side_"):
				_uniforms.append(name)
	return true


func update(final_material: ShaderMaterial, plane: Texture2D, logical_view: Vector2,
		camera: Vector2, display_pixels: Vector2, requested: bool = true) -> void:
	if source != final_material and source != null:
		source.set_shader_parameter("palette_cache_enabled", false)
		_clear_side_parameters(source)
	source = final_material
	if source == null or plane == null or not is_instance_valid(viewport):
		disable("disabled_or_unavailable")
		return
	var contract_shader: Shader = shader_for_contract(source.shader)
	if source.shader != contract_shader:
		# ShaderMaterial retains its parameter cache across shader replacement.
		# Retire the old ABI while it is still available, before ordinary code
		# removes those uniforms from the live program.
		_clear_side_parameters(source)
		source.shader = contract_shader
	# Main enables HDR after constructing this helper. Check the live destination
	# at each update so LDR consumers retain their original conversion and blend.
	if not is_instance_valid(_destination_viewport) or not _destination_viewport.use_hdr_2d:
		disable("destination_not_hdr")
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
	var use_rgba := rgba_payload_requested and rendering_contract == RenderingContract.SELECTED_SHADER
	var storage_size := Vector2i(size.x * (1 if use_rgba else 2), size.y)
	var texels: int = storage_size.x * storage_size.y
	var reuse_grid: bool = requested and storage_size.x <= MAX_SIDE and storage_size.y <= MAX_SIDE \
		and texels <= MAX_TEXELS and float(texels) < display_pixels.x * display_pixels.y * 0.75
	# Follow the actual admitted program. Standalone consumers may explicitly
	# select the known ANGLE variant on native OpenGL; no custom code is admitted.
	var full_side_history: bool = rendering_contract == RenderingContract.CANONICAL_FULL_HISTORY \
		and _has_transport(source)
	var blend_value: Variant = source.get_shader_parameter("snapshot_blend")
	# At the exact endpoint the original fragment never reads previous colour.
	# Keep its established combined-cache/direct path and quantization there.
	if blend_value == null or float(blend_value) == 1.0:
		full_side_history = false
	if not reuse_grid and not full_side_history:
		disable("direct_path_cheaper_or_capacity")
		return
	if not _bind_shader():
		disable("shader_not_cache_compatible")
		return
	if full_side_history:
		if not _update_sides(plane, origin, size, samples, not reuse_grid):
			disable("side_transport_unavailable")
			return
		# Resolve the full sides at the physical raster. Writing their blend into
		# another half-float target introduces a third quantization and exceeded
		# the established HDR bound in the controlled grid-side experiment.
		source.set_shader_parameter("palette_cache_enabled", false)
		source.set_shader_parameter("palette_cache_write_enabled", false)
		_disable_combined()
		source.set_shader_parameter("palette_cache_origin_px", origin)
		source.set_shader_parameter("palette_cache_size_px", Vector2(size))
		source.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
		_logical_size = size
		active = reuse_grid
		reason = "full_history_world_samples_reused" if reuse_grid else "full_history_at_physical_samples"
		return
	else:
		_disable_sides()
	if not reuse_grid:
		source.set_shader_parameter("palette_cache_enabled", false)
		source.set_shader_parameter("palette_cache_write_enabled", false)
		_disable_combined()
		active = false
		reason = "full_history_at_physical_samples"
		return
	# Copy live values, including replacement textures, in-place LUT edits and
	# parameters cleared to shader defaults. No CPU framebuffer reads.
	for name: StringName in _uniforms:
		material.set_shader_parameter(name, source.get_shader_parameter(name))
	_bind_sides(material, full_side_history)
	material.set_shader_parameter("palette_cache_enabled", false)
	material.set_shader_parameter("palette_cache_write_enabled", true)
	material.set_shader_parameter("palette_cache_rgba_payload", _rgba_payload_active)
	material.set_shader_parameter("palette_cache_origin_px", origin)
	material.set_shader_parameter("palette_cache_size_px", Vector2(size))
	material.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
	drawable.texture = plane
	_logical_size = size
	if viewport.size != storage_size:
		viewport.size = storage_size
		drawable.size = Vector2(storage_size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	source.set_shader_parameter("palette_cache_texture", viewport.get_texture())
	source.set_shader_parameter("palette_cache_rgba_payload", _rgba_payload_active)
	source.set_shader_parameter("palette_cache_origin_px", origin)
	source.set_shader_parameter("palette_cache_size_px", Vector2(size))
	source.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
	source.set_shader_parameter("palette_cache_write_enabled", false)
	source.set_shader_parameter("palette_cache_enabled", true)
	active = true
	reason = "world_samples_reused"


func status() -> Dictionary:
	var sides_shared: bool = source != null and source.shader != null and _side_materials.size() == 2
	for side: ShaderMaterial in _side_materials:
		sides_shared = sides_shared and side.shader == source.shader
	return {"active": active, "reason": reason,
		"rgba_payload_requested":rgba_payload_requested, "rgba_payload_active":active and _rgba_payload_active,
		"rgba_writer_source_bound":_rgba_writer != null and _rgba_writer.code == _rgba_writer_code \
			and _rgba_writer_code == RGBA_WRITER_DEFINE + _shader_code,
		"rgba_writer_sha256":_rgba_writer_code.sha256_text() if _rgba_writer != null else "",
		"rendering_contract": "canonical_full_history" if rendering_contract == RenderingContract.CANONICAL_FULL_HISTORY else "selected_shader",
		"experimental_full_history": rendering_contract == RenderingContract.CANONICAL_FULL_HISTORY,
		"size": viewport.size if is_instance_valid(viewport) else Vector2i.ZERO,
		"logical_size": _logical_size, "shader_shared": material != null and source != null and material.shader == source.shader,
		"side_shader_shared": sides_shared,
		"side_active": _sides_active, "side_raster": _side_raster,
		"side_size": _side_viewports[0].size if not _side_viewports.is_empty() else Vector2i.ZERO,
		"scope": "world-cell shading reuse or full physical side samples; no raster reduction"}


func _disable_sides() -> void:
	_sides_active = false
	_clear_side_parameters(source)
	_clear_side_parameters(material)
	for side: ShaderMaterial in _side_materials:
		_clear_side_parameters(side)
	for target: SubViewport in _side_viewports:
		if is_instance_valid(target): target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for side: TextureRect in _side_drawables:
		if is_instance_valid(side) and side.texture != null: side.texture = null


func _bind_sides(destination: ShaderMaterial, enabled: bool) -> void:
	if not _has_transport(destination): return
	destination.set_shader_parameter("palette_side_write_enabled", false)
	destination.set_shader_parameter("palette_side_read_enabled", enabled)
	if not enabled: return
	for name: StringName in [&"palette_side_raster", &"palette_side_logical_size_px", &"palette_side_storage_size_px"]:
		destination.set_shader_parameter(name, _side_materials[0].get_shader_parameter(name))
	destination.set_shader_parameter("palette_side_current_texture", _side_viewports[0].get_texture())
	destination.set_shader_parameter("palette_side_previous_texture", _side_viewports[1].get_texture())


func _update_sides(plane: Texture2D, origin: Vector2, grid_size: Vector2i,
		samples: int, raster: bool) -> bool:
	if _side_viewports.size() != 2: return false
	var logical := grid_size
	if raster:
		var mapped: Variant = source.get_shader_parameter("native_pixel_mapping_enabled")
		var screen_origin: Variant = source.get_shader_parameter("content_screen_origin")
		var screen_size: Variant = source.get_shader_parameter("content_screen_size")
		if mapped != true or not screen_origin is Vector2 or not screen_size is Vector2:
			return false
		logical = Vector2i((screen_origin + screen_size).ceil() - screen_origin.floor())
	if logical.x <= 0 or logical.y <= 0: return false
	var cells: int = logical.x * logical.y
	if cells > MAX_SIDE_TEXELS / 2: return false
	var width: int = mini(logical.x * 2, MAX_SIDE)
	var storage := Vector2i(width, ceili(float(cells * 2) / float(width)))
	if storage.y > MAX_SIDE or storage.x * storage.y > MAX_SIDE_TEXELS: return false
	var previous: Variant = source.get_shader_parameter("previous_world_texture")
	var original_current: Variant = source.get_shader_parameter("current_world_texture")
	var blend: Variant = source.get_shader_parameter("snapshot_blend")
	for index: int in range(2):
		var side: ShaderMaterial = _side_materials[index]
		for name: StringName in _uniforms: side.set_shader_parameter(name, source.get_shader_parameter(name))
		var side_plane: Texture2D = plane if index == 0 else (previous as Texture2D)
		_side_drawables[index].texture = side_plane if side_plane != null else _side_white
		# Relative finish reads select this publication. Literal-current reads
		# keep a distinct alias to the current publication, including the old
		# canonical Ice path and sampled_cell helpers.
		side.set_shader_parameter("current_world_texture", original_current if index == 0 else previous)
		side.set_shader_parameter("previous_world_texture", previous)
		side.set_shader_parameter("palette_cache_texture", original_current)
		side.set_shader_parameter("palette_cache_enabled", false)
		side.set_shader_parameter("palette_cache_write_enabled", false)
		side.set_shader_parameter("palette_side_read_enabled", false)
		side.set_shader_parameter("palette_side_write_enabled", true)
		side.set_shader_parameter("palette_side_previous_pass", index == 1)
		# The original current ID is read through palette_cache_texture. A
		# nonstandard drawable/current binding retains the complete previous pass.
		side.set_shader_parameter("palette_side_prune_enabled", plane == original_current)
		side.set_shader_parameter("palette_side_raster", raster)
		side.set_shader_parameter("palette_side_logical_size_px", Vector2(logical))
		side.set_shader_parameter("palette_side_storage_size_px", Vector2(storage))
		side.set_shader_parameter("palette_cache_origin_px", origin)
		side.set_shader_parameter("palette_cache_size_px", Vector2(grid_size))
		side.set_shader_parameter("palette_cache_samples_per_cell", float(samples))
		if _side_viewports[index].size != storage:
			_side_viewports[index].size = storage
			_side_drawables[index].size = Vector2(storage)
		# At physical raster resolution, the final fragment evaluates current
		# colour once. Its one material_colour call is shared with side writes.
		var needed: bool = not raster if index == 0 else blend == null or float(blend) != 1.0
		_side_viewports[index].render_target_update_mode = SubViewport.UPDATE_ALWAYS \
			if needed else SubViewport.UPDATE_DISABLED
	_sides_active = true
	_side_raster = raster
	_bind_sides(source, true)
	return true
