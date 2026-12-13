extends RefCounted
## Experimental, explicit opt-in: retain a returned literal emission target.
## All shader arithmetic and the live composite remain unchanged. No public
## texture is adopted: program bytes and the sole target are created here.
## 006C extends the retained predecessor with exact full-content identities and
## zero-emission endpoint proofs. Publication serials still belong to Main; this
## helper only avoids recomputing an already returned identical emission image.
const CertificateScript = preload("res://scripts/palette_material_domain_certificate.gd")
const RegionalScript = preload("res://scripts/palette_static_region_cache.gd")
const SHADER_PATH := "res://shaders/material_emission.gdshader"
const SHADER_SHA256 := "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
const ENGINE_SOURCE := "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
const ANIMATED_FLAIRS := [27, 28, 30, 31, 32, 41, 42, 50]
const MAX_COORD := 1048576.0
const DEFAULTS := {
	"world_size_px": Vector2(1024, 1024), "view_size_px": Vector2(320, 180),
	"camera_origin_px": Vector2.ZERO, "condition_projection_enabled": 0.0,
	"ambient_sources_absent": false, "ambient_bounds_valid": false,
	"ambient_source_bounds": Vector4.ZERO, "sample_radius_px": 4.0,
}
var reason := "disabled"
var fills := 0
var guarded_reuses := 0
var invalidations := 0
var _enabled := false
var _retired := false
var _supported := false
var _program: ImageTexture
var _program_rid := RID()
var _program_valid := false
var _animated := PackedByteArray()
var _zero_emission := PackedByteArray()
var _regional: RefCounted
var _viewport: SubViewport
var _source: ColorRect
var _material: ShaderMaterial
var _world: World2D
var _shader: Shader
var _shader_code := ""
var _certificate: RefCounted
var _current: Texture2D
var _previous: Texture2D
var _companion: RefCounted
var _frame_owner: Object
var _material_drawable: TextureRect
var _signature: Array = []
var _pending_draw := false
var _guarded_return := false
var _target_epoch := 0
var _guarding := false
var _poisoned := false
var _state_failure := ""
var _world_generation := -1
var _content_strategy := "publication_identity"
var exact_content_reuses := 0
var zero_emission_reuses := 0

func _main_thread() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()

func create_program_texture(source: Image, regional: RefCounted = null) -> ImageTexture:
	if _retired or not _main_thread(): return null
	refuse("program_replaced")
	if _program != null and _program.changed.is_connected(_program_changed):
		_program.changed.disconnect(_program_changed)
	_program = null
	_program_valid = false
	_regional = null
	_animated.resize(32)
	_animated.fill(0)
	_zero_emission.resize(32)
	_zero_emission.fill(0)
	if source == null or source.get_class() != "Image" or source.get_script() != null \
			or source.is_empty() or source.has_mipmaps() or source.get_size() != Vector2i(4, 256) \
			or source.get_format() != Image.FORMAT_RGBAH:
		return null
	if regional != null and regional.get_script() != RegionalScript: return null
	# This exact private copy is submitted; no GPU readback, caller annotation,
	# digest-only certificate or mutable Image is admitted as source authority.
	var payload: Image = source.duplicate()
	_program_valid = true
	var program_bytes := payload.get_data()
	for material_id: int in range(256):
		for column: int in range(4):
			var value: Color = payload.get_pixel(column, material_id)
			for component: int in range(4):
				if not is_finite(value[component]): _program_valid = false
		var curve: Color = payload.get_pixel(1, material_id)
		# Equal/reversed smoothstep edges are outside the defined static proof.
		# They still execute the complete original shader through fallback.
		if not curve.r < curve.g: _program_valid = false
		var flair_value: float = payload.get_pixel(3, material_id).a
		var animated: bool = material_id == 127
		if is_finite(flair_value):
			animated = animated or int(floor(flair_value + 0.5)) in ANIMATED_FLAIRS
		else:
			animated = true
		if animated: _animated[material_id >> 3] |= 1 << (material_id & 7)
		# The literal program multiplies its finite emission colour by the mix
		# of these two endpoints. Both exact zeros prove every condition emits
		# zero; a colour-only zero would not prove undefined/nonfinite arithmetic.
		var row_offset := material_id * 4 * 8 # four RGBA16F texels per row
		var positive_zero_endpoints := program_bytes.decode_u16(row_offset + 20) == 0 \
			and program_bytes.decode_u16(row_offset + 22) == 0
		var nonnegative_colour := true
		for component: int in range(3):
			nonnegative_colour = nonnegative_colour and (program_bytes.decode_u16(row_offset + 24 + component * 2) & 0x8000) == 0
		# Signed zero is significant to the native raw-HDR oracle. Negative
		# emission colours or -0 endpoints retain exact-content/literal behavior.
		if positive_zero_endpoints and nonnegative_colour:
			_zero_emission[material_id >> 3] |= 1 << (material_id & 7)
	_regional = regional
	_program = regional.create_program_texture(payload) if regional != null \
		else ImageTexture.create_from_image(payload)
	if _program == null:
		_program_valid = false
		return null
	_program_rid = _program.get_rid()
	_program.changed.connect(_program_changed)
	return _program

func create_target(shader: Shader) -> Dictionary:
	if _retired or not _main_thread() or is_instance_valid(_viewport) or shader == null \
			or shader.get_script() != null or shader.resource_path != SHADER_PATH \
			or shader.code.sha256_text() != SHADER_SHA256:
		return {}
	# The returned nodes retain the same sole-owner contract as Main's other
	# private presentation targets. Sharing this private World2D or mutating its
	# RenderingServer RID outside Main is not a certified external interface.
	_shader = shader
	_shader_code = shader.code
	_shader.changed.connect(_shader_changed)
	_world = World2D.new()
	_viewport = SubViewport.new()
	_viewport.name = "MaterialGlowViewport"
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
	_viewport.use_hdr_2d = true
	_viewport.world_2d = _world
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.size_changed.connect(_target_changed)
	_material = ShaderMaterial.new()
	_material.shader = shader
	_source = ColorRect.new()
	_source.name = "MaterialEmissionSource"
	_source.color = Color.WHITE
	_source.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_source.material = _material
	_viewport.add_child(_source)
	return {"viewport":_viewport, "source":_source, "material":_material}

func _program_changed() -> void:
	if _retired: return
	_program_valid = false
	refuse("live_program_changed")

func _shader_changed() -> void:
	if _retired: return
	_shader_code = ""
	refuse("live_shader_changed")

func _target_changed() -> void:
	if _retired: return
	_target_epoch += 1
	refuse("target_resized")

func set_enabled(enabled: bool) -> void:
	if _retired: return
	_enabled = enabled
	refuse("enable_changed")

func refuse(why: String) -> void:
	if _retired: return
	reason = why
	if not _signature.is_empty() or _pending_draw: invalidations += 1
	_signature.clear()
	_pending_draw = false
	_guarded_return = false
	if is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _enabled \
			else SubViewport.UPDATE_DISABLED

func retire() -> void:
	if _retired: return
	_enabled = false
	refuse("retired")
	# Terminal before any disconnect can re-enter through another owner.
	_retired = true
	_supported = false
	_guarding = false
	_poisoned = true
	if RenderingServer.frame_post_draw.is_connected(_returned):
		RenderingServer.frame_post_draw.disconnect(_returned)
	if _program != null and _program.changed.is_connected(_program_changed):
		_program.changed.disconnect(_program_changed)
	if _shader != null and _shader.changed.is_connected(_shader_changed):
		_shader.changed.disconnect(_shader_changed)
	if is_instance_valid(_viewport) and _viewport.size_changed.is_connected(_target_changed):
		_viewport.size_changed.disconnect(_target_changed)
	_program = null
	_program_valid = false
	_regional = null
	_shader = null
	_material = null
	_source = null
	_viewport = null
	_world = null
	_certificate = null
	_current = null
	_previous = null
	_companion = null
	_frame_owner = null
	_material_drawable = null

func _owned_program() -> bool:
	if not _program_valid or _program == null or _program.get_script() != null \
			or _program.get_class() != "ImageTexture" or _program.get_rid() != _program_rid \
			or _program.get_size() != Vector2(4, 256) or _program.get_format() != Image.FORMAT_RGBAH \
			or not _program.changed.is_connected(_program_changed) \
			or not _program.property_list_changed.get_connections().is_empty() or _program.is_blocking_signals():
		return false
	# ImageTexture.update() notifies property-list observers before changed.
	# A foreign listener could force a draw before _program_changed revokes the
	# old proof, so it must fail this pre-draw guard even before that mutation.
	# Blocking and raw RenderingServer writes are outside this private owner's
	# admitted mutation interface; observable blocking always refuses reuse.
	for connection: Dictionary in _program.changed.get_connections():
		if int(connection.get("flags", 0)) != 0: return false
		var callback: Callable = connection.get("callable", Callable())
		if callback == _program_changed: continue
		if _regional != null and _regional.get_script() == RegionalScript \
				and callback == Callable(_regional, "_program_changed"): continue
		return false
	return true

func _owned_target_callbacks() -> bool:
	if not _viewport.size_changed.is_connected(_target_changed): return false
	var control_size_observer := false
	for connection: Dictionary in _viewport.size_changed.get_connections():
		if int(connection.get("flags", 0)) != 0: return false
		var callback: Callable = connection.get("callable", Callable())
		if callback == _target_changed: continue
		# Pinned 4.7 Control registers this native callback on entering canvas.
		# CallableCustomMethodPointerBase preserves its exact debug method name;
		# an unavailable name refuses reuse instead of assuming engine identity.
		if callback.is_custom() and callback.get_object() == _source \
				and callback.get_method() == &"Control::_size_changed" \
				and callback.get_bound_arguments_count() == 0 \
				and callback.get_unbound_arguments_count() == 0:
			if control_size_observer: return false
			control_size_observer = true
			continue
		return false
	if not control_size_observer: return false
	# The native resize callback may emit these before our epoch listener.
	# Unknown listeners could force an intermediate draw or add canvas work.
	for signal_name: StringName in [&"resized", &"item_rect_changed", &"draw",
			&"visibility_changed", &"tree_entered", &"tree_exiting", &"tree_exited"]:
		if not _source.get_signal_connection_list(signal_name).is_empty(): return false
	return true

func _owned_shader() -> bool:
	if _shader == null or _shader.get_script() != null or _shader.resource_path != SHADER_PATH \
			or _shader.code != _shader_code or _shader_code.is_empty() \
			or not _shader.changed.is_connected(_shader_changed):
		return false
	for connection: Dictionary in _shader.changed.get_connections():
		if int(connection.get("flags", 0)) != 0 \
				or connection.get("callable", Callable()) != _shader_changed: return false
	return true

func _owned_current_callbacks(value: ImageTexture) -> bool:
	if _certificate._publication_callbacks_are_owned(value, _companion): return true
	# This is only a read-side emission proof. The original certificate and its
	# stricter pre-upload palette-retention predicate remain byte-for-byte.
	# Main's one native current TextureRect listener only schedules redraw and
	# Control sizing; it cannot draw without the pinned pre-draw fence. During
	# any nested publication draw, pair_domain below sees the invalid record.
	if value != _current or not is_instance_valid(_material_drawable) \
			or _material_drawable.get_class() != "TextureRect" or _material_drawable.get_script() != null \
			or _material_drawable.texture != value:
		return false
	var record: Dictionary = _certificate._known(value)
	if record.is_empty() or not value.changed.is_connected(record.callback): return false
	var known_consumer := false
	for connection: Dictionary in value.changed.get_connections():
		if int(connection.get("flags", 0)) != 0: return false
		var callback: Callable = connection.get("callable", Callable())
		if callback == record.callback: continue
		if _companion != null and _companion.get_script() == CertificateScript.CompanionScript \
				and callback == Callable(_companion, "_texture_changed"): continue
		if callback.is_custom() and callback.get_object() == _material_drawable \
				and callback.get_method() == &"TextureRect::_texture_changed" \
				and callback.get_bound_arguments_count() == 0 \
				and callback.get_unbound_arguments_count() == 0:
			if known_consumer: return false
			known_consumer = true
			continue
		return false
	return known_consumer

func _empty(why: String) -> Array:
	_state_failure = why
	return []

func _uniform(name: String) -> Variant:
	var value: Variant = _material.get_shader_parameter(name)
	return DEFAULTS[name] if value == null else value

func _finite_coord(value: Vector2) -> bool:
	return value.is_finite() and absf(value.x) <= MAX_COORD and absf(value.y) <= MAX_COORD

func _state() -> Array:
	if not _main_thread() or not _enabled or not _supported: return _empty("owner_disabled")
	if _world_generation < 0: return _empty("world_generation_unproved")
	# Only the pinned synchronous renderer can join this pre-draw request to
	# its returned frame without a separate queued-frame completion identity.
	if not RenderingServer.is_on_render_thread(): return _empty("threaded_renderer_unproved")
	if str(Engine.get_version_info().get("hash", "")) != ENGINE_SOURCE:
		return _empty("engine_source_unproved")
	if not is_instance_valid(_viewport) or not is_instance_valid(_source) or _material == null \
			or _viewport.get_class() != "SubViewport" or _viewport.get_script() != null \
			or _source.get_class() != "ColorRect" or _source.get_script() != null \
			or _material.get_class() != "ShaderMaterial" or _material.get_script() != null:
		return _empty("target_class_changed")
	if not _viewport.is_inside_tree() or not _source.is_inside_tree() or not _source.is_visible_in_tree() \
			or _viewport.get_child_count() != 1 or _viewport.get_child(0) != _source \
			or _source.get_parent() != _viewport or _source.get_child_count() != 0 \
			or _source.material != _material or _material.shader != _shader \
			or _viewport.world_2d != _world or _viewport.find_world_2d() != _world:
		return _empty("private_target_alias_changed")
	if not _material.changed.get_connections().is_empty() or _material.next_pass != null \
			or _material.render_priority != 0 or not _owned_shader() or not _owned_program() \
			or not _owned_target_callbacks():
		return _empty("resource_or_observer_changed")
	if _certificate == null or _certificate.get_script() != CertificateScript \
			or not is_instance_valid(_frame_owner) \
			or not RenderingServer.frame_pre_draw.is_connected(Callable(_frame_owner, "_guard_palette_material_domain")) \
			or not CertificateScript.frame_callbacks_are_owned(_frame_owner, RenderingServer.frame_pre_draw.get_connections()):
		return _empty("publication_or_frame_owner_unproved")
	if not _current is ImageTexture or not _previous is ImageTexture:
		return _empty("material_texture_class_changed")
	# Both source histories can notify property-list listeners before their
	# certificate's changed callback. Refuse nested draws in that interval,
	# including a previous-only mutation whose material domain is still stale.
	if not _current.property_list_changed.get_connections().is_empty() or _current.is_blocking_signals() \
			or not _previous.property_list_changed.get_connections().is_empty() or _previous.is_blocking_signals():
		return _empty("material_property_observer_changed")
	if not _owned_current_callbacks(_current) \
			or not _certificate._publication_callbacks_are_owned(_previous, _companion):
		return _empty("foreign_publication_callback")
	var domain: PackedByteArray = _certificate.pair_domain(_current, _previous)
	if domain.size() != 32: return _empty("both_immutable_histories_unproved")
	for index: int in range(32):
		if (domain[index] & _animated[index]) != 0: return _empty("time_dependent_domain")
	if _material.get_shader_parameter("world_texture") != _current \
			or _material.get_shader_parameter("material_program_lut") != _program:
		return _empty("live_sampler_changed")
	if not _viewport.use_hdr_2d or not _viewport.disable_3d or not _viewport.transparent_bg \
			or _viewport.use_xr or _viewport.render_target_clear_mode != SubViewport.CLEAR_MODE_ALWAYS \
			or _viewport.size.x <= 0 or _viewport.size.y <= 0 \
			or _viewport.size_2d_override != Vector2i.ZERO or _viewport.size_2d_override_stretch \
			or _viewport.canvas_transform != Transform2D.IDENTITY \
			or _viewport.global_canvas_transform != Transform2D.IDENTITY:
		return _empty("target_render_contract_changed")
	if _source.position != Vector2.ZERO or _source.size != Vector2(_viewport.size) \
			or _source.scale != Vector2.ONE or _source.rotation != 0.0 or _source.pivot_offset != Vector2.ZERO \
			or _source.is_set_as_top_level() or _source.get_global_transform_with_canvas() != Transform2D.IDENTITY \
			or _source.color != Color.WHITE or _source.modulate != Color.WHITE or _source.self_modulate != Color.WHITE \
			or _source.use_parent_material or _source.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED:
		return _empty("source_geometry_changed")
	var world_size: Variant = _uniform("world_size_px")
	var view_size: Variant = _uniform("view_size_px")
	var origin: Variant = _uniform("camera_origin_px")
	var projection: Variant = _uniform("condition_projection_enabled")
	var radius: Variant = _uniform("sample_radius_px")
	var absent: Variant = _uniform("ambient_sources_absent")
	var bounded: Variant = _uniform("ambient_bounds_valid")
	var bounds: Variant = _uniform("ambient_source_bounds")
	if not world_size is Vector2 or world_size != Vector2(_current.get_size()) \
			or not view_size is Vector2 or not _finite_coord(view_size) or view_size.x <= 0.0 or view_size.y <= 0.0 \
			or not origin is Vector2 or not _finite_coord(origin) \
			or typeof(projection) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(projection)) \
			or float(projection) < 0.0 or float(projection) > 1.0 \
			or typeof(radius) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(radius)) \
			or float(radius) < 0.0 or float(radius) > 64.0 \
			or not absent is bool or not bounded is bool or not bounds is Vector4:
		return _empty("uniform_contract_unproved")
	for component: int in range(4):
		if not is_finite(bounds[component]) or absf(bounds[component]) > MAX_COORD:
			return _empty("source_bounds_unproved")
	var parameters: Dictionary = {}
	for name: String in DEFAULTS: parameters[name] = _uniform(name)
	var content: Array = _content_identity(domain)
	return [_certificate, _world_generation, content, _material_drawable,
		_program, _program_rid, _shader, _shader_code, _material, parameters,
		_viewport, _world, _target_epoch, _viewport.get_texture().get_rid(), _viewport.size,
		_viewport.msaa_2d, _viewport.canvas_cull_mask, _source.visibility_layer,
		_viewport.canvas_item_default_texture_filter, _viewport.canvas_item_default_texture_repeat,
		_viewport.texture_mipmap_bias, _viewport.snap_2d_transforms_to_pixel, _viewport.snap_2d_vertices_to_pixel,
		_source.texture_filter, _source.texture_repeat]


func _content_identity(domain: PackedByteArray) -> Array:
	# All resource and immutable-record checks have already run in _state().
	# Canonicalize only the two backing slots: Main swaps them on each accepted
	# publication. Reuse never adopts a foreign resource or a different pair.
	var backing: Array = [_current, _current.get_rid(), _previous, _previous.get_rid()]
	if _current.get_instance_id() > _previous.get_instance_id():
		backing = [_previous, _previous.get_rid(), _current, _current.get_rid()]
	var zero := _zero_emission.size() == 32
	for index: int in range(32):
		zero = zero and (domain[index] & _zero_emission[index]) == domain[index]
	if zero:
		# Changing a zero-emission cell or its condition cannot alter this exact
		# returned target. Geometry, HDR, shader/program, generation, both histories
		# and all uniforms are still revalidated; animated domains still refuse.
		_content_strategy = "zero_emission_endpoints"
		return [_content_strategy, backing]
	if _certificate.has_method("pair_content_identity"):
		var exact: Dictionary = _certificate.pair_content_identity(_current, _previous)
		if not exact.is_empty():
			# Revisions come only from private exact-byte comparisons in the same
			# immutable publisher. No mutable Image, checksum or serial proxy enters.
			_content_strategy = "exact_full_content"
			return [_content_strategy, backing, exact.generation, exact.current, exact.previous]
	_content_strategy = "publication_identity"
	return [_content_strategy, _certificate.publication_count, domain.duplicate(),
		_current, _current.get_rid(), _previous, _previous.get_rid()]

func owns_target(viewport: SubViewport, source: ColorRect, material: ShaderMaterial) -> bool:
	return not _retired and is_instance_valid(_viewport) and is_instance_valid(_source) \
		and viewport == _viewport and source == _source and material == _material

func guard(certificate: RefCounted, current: Texture2D, previous: Texture2D,
		enabled: bool, supported: bool, frame_owner: Object, companion: RefCounted = null,
		material_drawable: TextureRect = null, world_generation: int = -1) -> void:
	if _retired: return
	if _guarding:
		_poisoned = true
		refuse("nested_guard")
		return
	_guarding = true
	_poisoned = false
	_certificate = certificate
	_current = current
	_previous = previous
	_companion = companion
	_frame_owner = frame_owner
	_material_drawable = material_drawable
	_world_generation = world_generation
	_enabled = enabled
	_supported = supported
	var state: Array = _state()
	if _retired: return
	if state.is_empty() or _poisoned:
		refuse(_state_failure if not _poisoned else "nested_guard")
		_guarding = false
		return
	if not RenderingServer.frame_post_draw.is_connected(_returned):
		RenderingServer.frame_post_draw.connect(_returned)
	if state == _signature and not _pending_draw \
			and _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		_guarded_return = true
		reason = "immutable_emission_reuse"
	else:
		_signature = state
		_pending_draw = true
		_guarded_return = true
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		reason = "literal_emission_fill_pending"
	_guarding = false

func _returned() -> void:
	if _retired: return
	if not _guarded_return or _signature.is_empty(): return
	_guarded_return = false
	var state: Array = _state()
	if _retired: return
	if state.is_empty() or state != _signature:
		refuse("returned_inputs_changed")
		return
	if _pending_draw:
		if _viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
			refuse("fill_request_changed")
			return
		# The in-tree, non-XR, positive-sized UPDATE_ALWAYS target has returned
		# through the pinned renderer. No readback, force_draw or synchronization
		# is inserted in production; the composite still samples every frame.
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_pending_draw = false
		fills += 1
		reason = "literal_emission_returned"
	elif _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		guarded_reuses += 1
		if _content_strategy == "exact_full_content": exact_content_reuses += 1
		elif _content_strategy == "zero_emission_endpoints": zero_emission_reuses += 1
	else:
		refuse("reuse_request_changed")

func status() -> Dictionary:
	return {"reason":reason, "retired":_retired, "fills":fills, "guarded_reuses":guarded_reuses,
		"invalidations":invalidations, "pending_draw":_pending_draw,
		"active":not _signature.is_empty() and not _pending_draw,
		"program_valid":_program_valid, "default_enabled":false,
		"content_strategy":_content_strategy, "world_generation":_world_generation,
		"exact_content_reuses":exact_content_reuses, "zero_emission_reuses":zero_emission_reuses,
		"scope":"returned literal nonanimated emission; both immutable histories, exact content or zero endpoints; composite unchanged"}
