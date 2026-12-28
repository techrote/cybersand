extends RefCounted
## Optional exact temporal reuse of one bounded world region. The complete
## original shader renders every pixel outside it and every refused case.
const CacheScript = preload("res://scripts/palette_presentation_cache.gd")
const CertificateScript = preload("res://scripts/palette_material_domain_certificate.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Domain = preload("res://scripts/palette_material_domain_variant.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const PROGRAM_SIZE := Vector2i(Appearance.PROGRAM_WIDTH, Appearance.PROGRAM_HEIGHT)
const ATLAS_SIZE := Vector2(Appearance.ATLAS_WIDTH, Appearance.ATLAS_HEIGHT)
const PROGRAM_SHA256 := "57b6be6e0af69d8a63f624d3c66f98dedc3b2272065fe6f324523194a2be6c31"
const MAX_LOGICAL := Vector2i(1024, 512)
const HALO := 8
# These inputs only select final raster coordinates, or are unused after the
# admitted0/1 region, equal histories and zero-vapour/absent-particle predicates.
const INDEPENDENT_INPUTS := ["current_world_texture", "previous_world_texture", "material_lut", "material_program_lut",
	"presentation_time_override", "snapshot_blend", "view_size_px", "view_rect_uv", "camera_origin_px",
	"native_pixel_mapping_enabled", "content_screen_origin", "content_screen_size", "world_zero_screen",
	"world_units_per_screen_pixel", "vapour_trail_texture", "vapour_trail_origin_px", "vapour_trail_size_px"]
var reason := "not_requested"
var fills := 0
var reuse_updates := 0
var guarded_fill_returns := 0
var guarded_reuse_returns := 0
var _program: ImageTexture
var _program_rid := RID()
var _program_valid := false
var _lut: ImageTexture
var _lut_rid := RID()
var _lut_epoch := 0
var _selected: Shader
var _selected_code := ""
var _source: Shader
var _source_code := ""
var _uniforms: Array[StringName] = []
var _cache: RefCounted
var _material: ShaderMaterial
var _certificate: WeakRef
var _signature: Dictionary = {}
var _pending_draw := false
var _guarded_return_pending := false
var _fill_parameters: Dictionary = {}
var _fill_texture: Texture2D
var _fill_world: World2D


static func capture_for_extent(extent: Vector2i) -> Rect2i:
	if extent.x < 8 or extent.y < 8: return Rect2i()
	return Rect2i(Vector2i.ZERO, Vector2i(mini(extent.x, MAX_LOGICAL.x + HALO), mini(extent.y, MAX_LOGICAL.y + HALO)))


static func static_domain(domain: PackedByteArray) -> bool:
	if domain.size() != 32 or (domain[0] & 3) == 0 or (domain[0] & 252) != 0: return false
	for index: int in range(1, 32):
		if domain[index] != 0: return false
	return true


static func logical_size(extent: Vector2i, display_pixels: Vector2) -> Vector2i:
	if not display_pixels.is_finite() or display_pixels.x <= 0 or display_pixels.y <= 0: return Vector2i.ZERO
	var budget := int(floor(minf(float(CacheScript.MAX_TEXELS), display_pixels.x * display_pixels.y * 0.75 - 1.0)))
	var width := mini(MAX_LOGICAL.x, extent.x)
	if width < 8 or budget <= 0: return Vector2i.ZERO
	var height := mini(mini(MAX_LOGICAL.y, extent.y), budget / (width * 2))
	return Vector2i(width, height) if height >= 8 else Vector2i.ZERO


func create_program_texture(source: Image) -> ImageTexture:
	_leave("program_replaced")
	if _program != null and _program.changed.is_connected(_program_changed): _program.changed.disconnect(_program_changed)
	_program_valid = false
	if source == null or source.get_class() != "Image" or source.get_script() != null \
			or source.is_empty() or source.get_size() != PROGRAM_SIZE \
			or source.get_format() != Image.FORMAT_RGBAH or source.has_mipmaps():
		_program = null
		return null
	# The exact private Image is submitted before this resource is exposed.
	# No texture readback may reconstruct floating-point flair instructions.
	var payload: Image = source.duplicate()
	_program = ImageTexture.create_from_image(payload)
	_program_rid = _program.get_rid()
	_program_valid = payload.get_size() == PROGRAM_SIZE and payload.get_format() == Image.FORMAT_RGBAH \
		and not payload.has_mipmaps() and _bytes_sha256(payload.get_data()) == PROGRAM_SHA256
	_program.changed.connect(_program_changed)
	return _program


static func _bytes_sha256(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()


func _program_changed() -> void:
	_program_valid = false
	_leave("live_program_changed")


func _lut_changed() -> void:
	_lut_epoch += 1
	_leave("live_lut_changed")


func _shader_changed() -> void:
	_leave("live_shader_changed")


func _region_invalidated() -> void:
	_leave("live_region_invalidated")


func _observe_certificate(value: RefCounted) -> bool:
	var previous: RefCounted = _certificate.get_ref() as RefCounted if _certificate != null else null
	if previous != value:
		_leave("publication_owner_changed")
		if previous != null and previous.region_invalidated.is_connected(_region_invalidated):
			previous.region_invalidated.disconnect(_region_invalidated)
		_certificate = weakref(value)
		value.region_invalidated.connect(_region_invalidated)
	return value.region_invalidated.is_connected(_region_invalidated)


func _leave(why: String) -> void:
	reason = why
	if not _signature.is_empty() and _cache != null: _cache.disable(why)
	_signature.clear()
	_pending_draw = false
	_guarded_return_pending = false
	_fill_parameters.clear()
	_fill_texture = null
	_fill_world = null


func refuse(why: String) -> void:
	_leave(why)


func retire() -> void:
	_leave("retired")
	if RenderingServer.frame_post_draw.is_connected(_returned): RenderingServer.frame_post_draw.disconnect(_returned)
	if _program != null and _program.changed.is_connected(_program_changed): _program.changed.disconnect(_program_changed)
	if _lut != null and _lut.changed.is_connected(_lut_changed): _lut.changed.disconnect(_lut_changed)
	if _source != null and _source.changed.is_connected(_shader_changed): _source.changed.disconnect(_shader_changed)
	if _selected != null and _selected != _source and _selected.changed.is_connected(_shader_changed): _selected.changed.disconnect(_shader_changed)
	var certificate: RefCounted = _certificate.get_ref() as RefCounted if _certificate != null else null
	if certificate != null and certificate.region_invalidated.is_connected(_region_invalidated):
		certificate.region_invalidated.disconnect(_region_invalidated)
	_certificate = null
	_program = null
	_lut = null
	_source = null
	_selected = null
	_cache = null
	_material = null
	_program_valid = false


func _returned() -> void:
	if _signature.is_empty(): return
	if _pending_draw:
		# Pinned Godot consumes UPDATE_ONCE in RendererViewport; the Node getter
		# retains its requested enum. The in-tree, non-XR target is rendered on
		# this returned frame. Reject changed requests/inputs, then explicitly
		# freeze the Node as well. No readback or render synchronization occurs.
		if not _guarded_return_pending or not _cache_aliases_match(SubViewport.UPDATE_ONCE):
			_leave("fill_not_returned_or_changed")
			return
		_cache.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_pending_draw = false
		guarded_fill_returns += 1
		reason = "static_region_returned"
		_cache.reason = reason
	elif _guarded_return_pending and _cache.active \
			and _material.get_shader_parameter("palette_cache_enabled") == true \
			and _cache.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		guarded_reuse_returns += 1
	_guarded_return_pending = false


func _observe_shader(shader: Shader) -> bool:
	if shader == null or shader.get_script() != null: return false
	var original := Selector.source_shader(shader)
	if original.get_script() != null: return false
	if _selected == shader and _selected_code == shader.code and _source == original and _source_code == original.code \
			and shader.changed.is_connected(_shader_changed) and original.changed.is_connected(_shader_changed): return true
	if original.code.sha256_text() != Domain.SOURCE_SHA256: return false
	var identity := Selector.material_domain_identity(shader)
	if shader.code != original.code and shader.code != Selector.code_for_driver(original, Selector.ANGLE_DRIVER_NAME) \
			and identity.is_empty(): return false
	_leave("shader_binding_changed")
	if _source != null and _source.changed.is_connected(_shader_changed): _source.changed.disconnect(_shader_changed)
	if _selected != null and _selected != _source and _selected.changed.is_connected(_shader_changed): _selected.changed.disconnect(_shader_changed)
	_source = original
	_source_code = original.code
	_selected = shader
	_selected_code = shader.code
	_source.changed.connect(_shader_changed)
	if _selected != _source: _selected.changed.connect(_shader_changed)
	_uniforms.clear()
	for info: Dictionary in shader.get_shader_uniform_list():
		var name := StringName(info.get("name", ""))
		if not str(name).is_empty() and not str(name).begins_with("palette_cache_") \
				and not str(name).begins_with("palette_side_") and str(name) not in INDEPENDENT_INPUTS: _uniforms.append(name)
	return true


func _observe_lut(value: Variant) -> bool:
	if not value is ImageTexture or value.get_script() != null or value.get_class() != "ImageTexture" \
			or value.get_format() != Image.FORMAT_RGBA8 or value.get_size() != ATLAS_SIZE: return false
	if _lut != value:
		_leave("lut_binding_changed")
		if _lut != null and _lut.changed.is_connected(_lut_changed): _lut.changed.disconnect(_lut_changed)
		_lut = value
		_lut_rid = value.get_rid()
		_lut_epoch += 1
		_lut.changed.connect(_lut_changed)
	return _lut.get_rid() == _lut_rid and _lut.changed.is_connected(_lut_changed)


func _state(certificate: RefCounted, material: ShaderMaterial, drawable: TextureRect,
		current: Texture2D, previous: Texture2D, display_pixels: Vector2) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or certificate == null or certificate.get_script() != CertificateScript \
			or material == null or material.get_class() != "ShaderMaterial" or material.get_script() != null \
			or not material.changed.get_connections().is_empty() or drawable == null \
			or drawable.get_class() != "TextureRect" or drawable.get_script() != null \
			or drawable.material != material or drawable.texture != current \
			or drawable.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST \
			or material.get_shader_parameter("current_world_texture") != current \
			or material.get_shader_parameter("previous_world_texture") != previous: return {}
	if not _observe_certificate(certificate): return {}
	var region: Dictionary = certificate.pair_region(current, previous)
	if region.is_empty() or not static_domain(region.domain) \
			or material.get_shader_parameter("world_size_px") != Vector2(region.extent): return {}
	var size := logical_size(region.extent, display_pixels)
	if region.get("exact_prefix",false):
		# An entire-world crop needs no extra row beyond its clamped edge. Every
		# interior prefix retains all8 neighbour rows before its first refusal.
		var rows: int = region.region.size.y
		if region.region.end.y < region.extent.y: rows -= HALO
		size.y = mini(size.y, maxi(0, rows))
		if size.y < 8: return {}
	if size == Vector2i.ZERO or not region.region.encloses(Rect2i(Vector2i.ZERO, Vector2i(mini(region.extent.x, size.x + HALO), mini(region.extent.y, size.y + HALO)))): return {}
	var water: Variant = material.get_shader_parameter("water_presentation_mode")
	var vapour: Variant = material.get_shader_parameter("vapour_trail_strength")
	if (water != null and float(water) != 0.0) or (vapour != null and float(vapour) != 0.0) \
			or (material.get_shader_parameter("particle_sources_absent") != true \
				and material.get_shader_parameter("ambient_sources_absent") != true): return {}
	if not _program_valid or _program == null or material.get_shader_parameter("material_program_lut") != _program \
			or _program.get_script() != null or _program.get_rid() != _program_rid \
			or _program.get_size() != Vector2(PROGRAM_SIZE) or _program.get_format() != Image.FORMAT_RGBAH \
			or not _program.changed.is_connected(_program_changed): return {}
	if not _observe_shader(material.shader) or not _observe_lut(material.get_shader_parameter("material_lut")): return {}
	var parameters := {}
	for name: StringName in _uniforms:
		parameters[name] = material.get_shader_parameter(name)
	var ids: Array[int] = [current.get_instance_id(), previous.get_instance_id()]
	ids.sort()
	return {"size":size, "region":region.region, "region_revision":region.revision, "format":region.format,
		"extent":region.extent, "texture_ids":ids, "shader":material.shader, "lut":_lut,
		"lut_epoch":_lut_epoch, "parameters":parameters}


func update(cache: RefCounted, certificate: RefCounted, material: ShaderMaterial, drawable: TextureRect,
		current: Texture2D, previous: Texture2D, view: Vector2, camera: Vector2,
		display_pixels: Vector2, requested: bool) -> bool:
	# Regional retention was qualified for the literal paired-texel target only.
	# Decline before any region proof/scanning when the separate RGBA experiment
	# is requested; Main then uses its ordinary complete-grid/direct path.
	if cache != null and cache.get_script() == CacheScript and cache.rgba_payload_requested:
		_leave("rgba_layout_not_registered_for_static_region")
		return false
	if not requested or not view.is_finite() or not camera.is_finite() or view.x <= 0 or view.y <= 0 \
			or cache == null or cache.get_script() != CacheScript \
			or cache.rendering_contract != CacheScript.RenderingContract.SELECTED_SHADER \
			or not is_instance_valid(cache.viewport) or not cache.viewport.use_hdr_2d \
			or not is_instance_valid(cache._destination_viewport) or not cache._destination_viewport.use_hdr_2d \
			or drawable == null or cache._destination_viewport != drawable.get_viewport():
		_leave("owner_or_cache_unavailable")
		return false
	# Retain the existing ordinary complete-grid route whenever it is eligible.
	# This extension operates only at its proven full-view capacity/cost fallback.
	var grid := Vector2i((camera + view).ceil() - (camera.floor() - Vector2(2, 2)) + Vector2(2, 2))
	if grid.x * 2 <= CacheScript.MAX_SIDE and grid.y <= CacheScript.MAX_SIDE \
			and grid.x * grid.y * 2 <= CacheScript.MAX_TEXELS \
			and float(grid.x * grid.y * 2) < display_pixels.x * display_pixels.y * 0.75:
		_leave("ordinary_grid_eligible")
		return false
	var state := _state(certificate, material, drawable, current, previous, display_pixels)
	if state.is_empty():
		_leave("region_dependencies_unproved")
		return false
	if not _signature.is_empty() and _material != material:
		_leave("consumer_changed")
		return false
	if _signature == state and _cache == cache and _cache.active and _cache_aliases_match():
		reuse_updates += 1
		reason = "static_region_pending_draw" if _pending_draw else "static_region_reused"
		_cache.reason = reason
		return true
	_leave("region_changed")
	_cache = cache
	_material = material
	cache.update(material, current, Vector2(state.size - Vector2i(4, 4)), Vector2(2, 2), display_pixels, true)
	if not cache.active or cache.viewport.size != Vector2i(state.size.x * 2, state.size.y):
		_leave("bounded_cache_refused")
		return false
	_signature = state
	_pending_draw = true
	_guarded_return_pending = false
	_fill_texture = cache.drawable.texture
	_fill_world = cache.viewport.world_2d
	_fill_parameters.clear()
	for info: Dictionary in cache.material.shader.get_shader_uniform_list():
		var name := StringName(info.get("name", ""))
		if not str(name).is_empty(): _fill_parameters[name] = cache.material.get_shader_parameter(name)
	fills += 1
	cache.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_returned): RenderingServer.frame_post_draw.connect(_returned)
	cache.reason = "static_region_pending_draw"
	reason = "static_region_pending_draw"
	return true


func _cache_aliases_match(expected_mode: int = -1) -> bool:
	if _cache == null or _material == null or _signature.is_empty() or not is_instance_valid(_cache.viewport): return false
	if not RenderingServer.frame_post_draw.is_connected(_returned): return false
	if expected_mode == -1: expected_mode = SubViewport.UPDATE_ONCE if _pending_draw else SubViewport.UPDATE_DISABLED
	if _cache.material == null or _cache.material.get_script() != null \
			or not _cache.material.changed.get_connections().is_empty() \
			or not is_instance_valid(_cache.drawable) or _cache.drawable.get_script() != null \
			or _cache.drawable.get_class() != "TextureRect" or _cache.drawable.material != _cache.material \
			or _cache.drawable.texture != _fill_texture or _cache.drawable.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST \
			or not _cache.drawable.is_visible_in_tree() or _cache.drawable.flip_h or _cache.drawable.flip_v \
			or _cache.drawable.get_transform() != Transform2D.IDENTITY \
			or _cache.drawable.size != Vector2(_signature.size.x * 2, _signature.size.y) \
			or _cache.drawable.modulate != Color.WHITE or _cache.drawable.self_modulate != Color.WHITE \
			or _cache.viewport.world_2d != _fill_world or _cache.viewport.canvas_transform != Transform2D.IDENTITY \
			or _cache.viewport.global_canvas_transform != Transform2D.IDENTITY \
			or _cache.viewport.render_target_clear_mode != SubViewport.CLEAR_MODE_ALWAYS \
			or not _cache.viewport.disable_3d or not _cache.viewport.is_inside_tree() \
			or not _cache.viewport.get_viewport_rid().is_valid() or _cache.viewport.view_count != 1 \
			or _cache.viewport.use_xr:
		return false
	for name: StringName in _fill_parameters:
		if _cache.material.get_shader_parameter(name) != _fill_parameters[name]: return false
	return _cache.source == _material and _cache.material.shader == _material.shader \
		and is_instance_valid(_cache._destination_viewport) and _cache._destination_viewport.use_hdr_2d \
		and _cache.viewport.size == Vector2i(_signature.size.x * 2, _signature.size.y) \
		and _cache.viewport.use_hdr_2d and _cache.viewport.transparent_bg \
		and _cache.viewport.render_target_update_mode == expected_mode \
		and _material.get_shader_parameter("palette_cache_enabled") == true \
		and _material.get_shader_parameter("palette_cache_write_enabled") == false \
		and _material.get_shader_parameter("palette_cache_texture") == _cache.viewport.get_texture() \
		and _material.get_shader_parameter("palette_cache_origin_px") == Vector2.ZERO \
		and _material.get_shader_parameter("palette_cache_size_px") == Vector2(_signature.size) \
		and _material.get_shader_parameter("palette_cache_samples_per_cell") == 1.0


func guard(certificate: RefCounted, material: ShaderMaterial, drawable: TextureRect,
		current: Texture2D, previous: Texture2D, display_pixels: Vector2) -> void:
	if _signature.is_empty(): return
	var state := _state(certificate, material, drawable, current, previous, display_pixels)
	if state.is_empty() or _signature != state or not _cache_aliases_match():
		_leave("pre_draw_dependencies_changed")
	else:
		_guarded_return_pending = true


func status() -> Dictionary:
	return {"reason":reason, "active":not _signature.is_empty(), "pending_draw":_pending_draw,
		"fills":fills, "reuse_updates":reuse_updates, "halo":HALO, "max_storage_texels":CacheScript.MAX_TEXELS,
		"guarded_fill_returns":guarded_fill_returns,"guarded_reuse_returns":guarded_reuse_returns,
		"logical_size":_signature.get("size",Vector2i.ZERO), "scope":"exact current/previous immutable0/1 region plus8-cell halo; all other pixels render directly"}
