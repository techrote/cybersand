extends RefCounted

## Main-thread certificate for two full, owned immutable ImageTexture uploads.
## The full-plane domain includes every neighbour coordinate, not only a camera
## crop. CPU payloads remain private through submission; no GPU readback occurs.
## Unknown publishers, malformed data, custom textures and source edits fall back.
const VariantSource = preload("res://scripts/palette_material_domain_variant.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const CompanionScript = preload("res://scripts/vapour_source_certificate.gd")
const MAX_PIXELS := 4194304
const MAX_BYTES := 8388608
const MAX_TEXTURES := 2
const MAX_REGION_EXTENT := Vector2i(1040, 528)
const MAX_REGION_PIXELS := 549120
const OWNED_FRAME_CALLBACKS := ["_guard_palette_material_domain", "_launcher_first_render_submission",
	"_initial_workbench_frame_submitted"]

signal revoked
signal region_invalidated

var _records: Dictionary = {}
var _active_id := 0
var _active_epoch := 0
var _active_poisoned := false
var _restoring := false
var _notifying_region := false
var _bound_material: WeakRef
var _bound_variant: WeakRef
var _bound_source: WeakRef
var _bound_variant_code := ""
var _bound_driver := ""
var reason := "uninitialized"
var classification_usec := 0
var publication_count := 0
var classified_bytes := 0
var _capture_region := Rect2i()
var region_capture_usec := 0
var _region_revision := 0


static func valid_plane(plane: Image) -> bool:
	if plane == null or plane.get_class() != "Image" or plane.get_script() != null \
			or plane.is_empty() or plane.has_mipmaps() \
			or plane.get_format() not in [Image.FORMAT_R8, Image.FORMAT_RG8]: return false
	var size := plane.get_size()
	if size.x <= 0 or size.y <= 0 or size.x > MAX_PIXELS or size.y > MAX_PIXELS: return false
	var channels := 1 if plane.get_format() == Image.FORMAT_R8 else 2
	return size.x * size.y <= MAX_PIXELS and size.x * size.y * channels <= MAX_BYTES


static func frame_callbacks_are_owned(owner: Object, connections: Array) -> bool:
	if owner == null: return false
	for connection: Dictionary in connections:
		if int(connection.get("flags", 0)) & Object.CONNECT_DEFERRED: return false
		var callback: Callable = connection.get("callable", Callable())
		var known := false
		for method: String in OWNED_FRAME_CALLBACKS:
			if callback == Callable(owner, method):
				known = true
				break
		if not known: return false
	return true


static func classify(plane: Image) -> PackedByteArray:
	if not valid_plane(plane) or not ClassDB.class_exists("CyberNativeCellWorld") \
			or not ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain"):
		return PackedByteArray()
	var channels := 1 if plane.get_format() == Image.FORMAT_R8 else 2
	var result: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain",
		plane.get_data(), plane.get_size(), channels)
	return result if result is PackedByteArray and result.size() == VariantSource.MASK_BYTES else PackedByteArray()


func retire() -> void:
	for record: Dictionary in _records.values(): record.valid = false
	_invalidate_region_consumers()
	_restore("retired")
	for record: Dictionary in _records.values():
		var value: ImageTexture = record.texture.get_ref() as ImageTexture
		if value != null and value.changed.is_connected(record.callback): value.changed.disconnect(record.callback)
	_records.clear()
	_active_id = 0
	_active_poisoned = false
	_capture_region = Rect2i()
	region_capture_usec = 0


func set_region_capture(region: Rect2i) -> bool:
	# Optional bounded CPU crop of the SAME private upload payload. The geometry
	# is fixed for both owned slots until retirement, never changed on live data.
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _records.is_empty() \
			or _active_id != 0 or _restoring or not region.has_area() \
			or region.position.x < 0 or region.position.y < 0 \
			or region.size.x > MAX_REGION_EXTENT.x or region.size.y > MAX_REGION_EXTENT.y \
			or region.position.x > MAX_PIXELS - region.size.x or region.position.y > MAX_PIXELS - region.size.y \
			or region.get_area() > MAX_REGION_PIXELS:
		return false
	_capture_region = region
	return true


func refuse(why: String) -> void:
	_restore(why)


func _invalidate_region_consumers() -> void:
	if not _capture_region.has_area() or _notifying_region: return
	# This separate signal does not change ordinary cache/domain refusal. A
	# generic shader may own a regional cache even when no variant was bound.
	# Listeners may retire their consumer, but cannot admit/publish reentrantly.
	var was_restoring := _restoring
	_notifying_region = true
	_restoring = true
	_region_revision += 1
	region_invalidated.emit()
	_restoring = was_restoring
	_notifying_region = false


func _restore(why: String) -> void:
	reason = why
	if _restoring: return
	_restoring = true
	var material: ShaderMaterial = _bound_material.get_ref() as ShaderMaterial if _bound_material != null else null
	var variant: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	var source: Shader = _bound_source.get_ref() as Shader if _bound_source != null else null
	var had_binding := material != null and variant != null
	if variant != null and variant.changed.is_connected(_selected_shader_changed):
		variant.changed.disconnect(_selected_shader_changed)
	if source != null and source.changed.is_connected(_source_shader_changed):
		source.changed.disconnect(_source_shader_changed)
	# Only retire our generated programme. A caller's wholly replaced Shader is
	# its own resource and must not be overwritten with the global palette.
	if material != null and variant != null and material.shader == variant and source != null \
			and variant.code == _bound_variant_code:
		material.shader = Selector.palette_for_driver(source, _bound_driver)
	_bound_material = null
	_bound_variant = null
	_bound_source = null
	_bound_variant_code = ""
	# Refusing an experiment that never owned this material must not disable the
	# caller's ordinary cache or explicit full-history side passes before draw.
	if had_binding: revoked.emit()
	_restoring = false


func _selected_shader_changed() -> void:
	_restore("selected_shader_changed")


func _source_shader_changed() -> void:
	_restore("source_shader_changed")


func _changed(id: int) -> void:
	if not _records.has(id): return
	var record: Dictionary = _records[id]
	record.epoch += 1
	record.valid = false
	if _active_id != id or record.epoch != _active_epoch + 1:
		if _active_id != 0: _active_poisoned = true
		_invalidate_region_consumers()
		_restore("foreign_or_nested_texture_update")


func _known(value: Texture2D) -> Dictionary:
	if value == null or value.get_class() != "ImageTexture" or value.get_script() != null: return {}
	var record: Dictionary = _records.get(value.get_instance_id(), {})
	if record.is_empty() or record.texture.get_ref() != value: return {}
	return record


func _valid_record(value: Texture2D) -> Dictionary:
	var record := _known(value)
	if not record.is_empty() and not value.changed.is_connected(record.callback):
		record.valid = false
		_invalidate_region_consumers()
		return {}
	if record.is_empty() or not record.valid or value.get_rid() != record.rid \
			or value.get_size() != Vector2(record.extent) or (value as ImageTexture).get_format() != record.format:
		return {}
	return record


func create_texture(source: Image, companion: RefCounted = null) -> ImageTexture:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not valid_plane(source) \
			or _records.size() >= MAX_TEXTURES or _active_id != 0 or _restoring: return null
	var value := ImageTexture.new()
	var id := value.get_instance_id()
	var callback := _changed.bind(id)
	_records[id] = {"texture":weakref(value), "callback":callback, "epoch":0, "valid":false,
		"rid":RID(), "extent":source.get_size(), "format":source.get_format(), "domain":PackedByteArray(),
		"region":Rect2i(), "region_bytes":PackedByteArray(), "region_domain":PackedByteArray()}
	value.changed.connect(callback)
	return value if _publish(value, source, true, companion) else null


func publish(value: ImageTexture, source: Image, companion: RefCounted = null) -> bool:
	return _publish(value, source, false, companion)


func _publish(value: ImageTexture, source: Image, initializing: bool, companion: RefCounted) -> bool:
	var record := _known(value)
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _active_id != 0 or _restoring \
			or record.is_empty() or not valid_plane(source) \
			or (companion != null and companion.get_script() != CompanionScript) \
			or source.get_size() != record.extent or source.get_format() != record.format:
		if _active_id != 0: _active_poisoned = true
		_invalidate_region_consumers()
		_restore("publication_input_refused")
		return false
	if not initializing and (value.get_size() != Vector2(record.extent) \
			or value.get_format() != record.format or value.get_rid() != record.rid):
		_invalidate_region_consumers()
		_restore("publication_resource_changed")
		return false
	# This private Image is the exact object submitted. The caller's mutable
	# plane is never queued. Image/PackedByteArray copy-on-write owns its bytes.
	var payload: Image = source.duplicate()
	var started := Time.get_ticks_usec()
	var domain := classify(payload)
	classification_usec = Time.get_ticks_usec() - started
	classified_bytes += payload.get_data_size()
	var region_started := Time.get_ticks_usec()
	var region_bytes := PackedByteArray()
	var region_domain := PackedByteArray()
	if _capture_region.has_area() and Rect2i(Vector2i.ZERO, payload.get_size()).encloses(_capture_region):
		var region_payload := payload.get_region(_capture_region)
		region_bytes = region_payload.get_data()
		region_domain = classify(region_payload)
	region_capture_usec = Time.get_ticks_usec() - region_started if _capture_region.has_area() else 0
	var region_preserved: bool = not initializing and not _valid_record(value).is_empty() \
		and record.region == _capture_region and not region_bytes.is_empty() \
		and record.region_bytes == region_bytes and record.region_domain == region_domain
	_active_id = value.get_instance_id()
	_active_epoch = record.epoch
	_active_poisoned = false
	record.valid = false
	if not region_preserved: _invalidate_region_consumers()
	# Retire before enqueueing changed bytes, then admit the new pair only when
	# Main binds it after this call. Mark the transaction before emitting: a
	# reentrant revoked listener cannot rebind the old pair during publication.
	_restore("publication_changing")
	# The existing zero-vapour proof observes the very same immutable payload and
	# synchronous texture epoch. This preserves that independent optimization;
	# it never receives another mutable source or a substitute queued Image.
	var companion_token: int = companion.begin_publication(value, source, payload, true, initializing) if companion != null else 0
	if initializing: value.set_image(payload)
	else: value.update(payload)
	if companion != null: companion.finish_publication(companion_token, value, source, true)
	var accepted: bool = not _active_poisoned and record.epoch == _active_epoch + 1 \
		and value.get_size() == Vector2(record.extent) and value.get_format() == record.format \
		and domain.size() == VariantSource.MASK_BYTES and value.changed.is_connected(record.callback)
	_active_id = 0
	record.rid = value.get_rid()
	record.domain = domain if accepted else PackedByteArray()
	record.valid = accepted
	record.region = _capture_region if accepted and region_domain.size() == VariantSource.MASK_BYTES else Rect2i()
	record.region_bytes = region_bytes if record.region.has_area() else PackedByteArray()
	record.region_domain = region_domain if record.region.has_area() else PackedByteArray()
	publication_count += 1
	# A successful full upload remains a successful publication when the optional
	# proof is unavailable. Only the specialization loses admission.
	if not accepted:
		_invalidate_region_consumers()
		_restore("native_domain_or_texture_epoch_unavailable")
	return value.get_rid().is_valid()


func pair_domain(current: Texture2D, previous: Texture2D) -> PackedByteArray:
	var a := _valid_record(current)
	var b := _valid_record(previous)
	if a.is_empty() or b.is_empty() or a.extent != b.extent or a.format != b.format:
		return PackedByteArray()
	return VariantSource.union(a.domain, b.domain)


func pair_region(current: Texture2D, previous: Texture2D) -> Dictionary:
	var a := _valid_record(current)
	var b := _valid_record(previous)
	if a.is_empty() or b.is_empty() or a.extent != b.extent or a.format != b.format \
			or not a.region.has_area() or a.region != b.region \
			or a.region_bytes.is_empty() or a.region_bytes != b.region_bytes \
			or a.region_domain.size() != VariantSource.MASK_BYTES or a.region_domain != b.region_domain:
		return {}
	# GDScript packed arrays may share mutable aliases. Keep all submitted crop
	# bytes private; the revision changes before any non-identical/unknown write.
	# Equality above and in _publish is complete byte equality, not a digest or
	# caller-supplied dirty rectangle. Only the small domain mask is copied out.
	return {"region":a.region, "byte_count":a.region_bytes.size(), "domain":a.region_domain.duplicate(),
		"extent":a.extent, "format":a.format, "revision":_region_revision}


func bind(material: ShaderMaterial, drawable: TextureRect, current: Texture2D,
		previous: Texture2D, driver: String, policy: String = "all") -> bool:
	if _active_id != 0 or _restoring: return false
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or material == null \
			or material.get_class() != "ShaderMaterial" or material.get_script() != null \
			or not material.changed.get_connections().is_empty() \
			or drawable == null or drawable.get_class() != "TextureRect" or drawable.get_script() != null \
			or drawable.material != material or drawable.texture != current \
			or drawable.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST \
			or material.get_shader_parameter("current_world_texture") != current \
			or material.get_shader_parameter("previous_world_texture") != previous \
			or not Selector.uses_bounded_crossfade(driver):
		_restore("drawable_alias_or_driver_refused")
		return false
	var held_material: ShaderMaterial = _bound_material.get_ref() as ShaderMaterial if _bound_material != null else null
	if held_material != null and material != held_material:
		# One certificate observes one live consumer. Never abandon a generated
		# programme on the old material when a caller transfers the binding.
		# Revoked listeners may change the proposed inputs, so stop after restore.
		_restore("bound_material_transfer_refused")
		return false
	# Complete published masks are cheap to combine. Refuse an ineligible
	# population before repeated source hashing/variant lookups. A previous-only
	# family also selects the complete program before the next actual draw.
	var domain := pair_domain(current, previous)
	if domain.is_empty():
		_restore("current_or_previous_domain_unproved")
		return false
	var absent := VariantSource.absent_families(domain)
	if not VariantSource.policy_allows(policy, absent):
		_restore("material_domain_policy_refused")
		return false
	var shader: Shader = material.shader
	if shader == null or shader.get_script() != null \
			or shader.code.begins_with(Selector.BOUNDED_CROSSFADE_DEFINE + Selector.FULL_HISTORY_TRANSPORT_DEFINE):
		_restore("shader_contract_refused")
		return false
	var source := Selector.source_shader(shader)
	if source.get_script() != null:
		_restore("custom_or_changed_shader")
		return false
	if material.get_shader_parameter("world_size_px") != Vector2(current.get_size()):
		_restore("world_extent_alias_refused")
		return false
	var domain_identity := Selector.material_domain_identity(shader)
	# The selector retains the exact hash-qualified source and generated bytes.
	# Reuse only our still-observed binding after rechecking both live texture
	# domains, aliases, policy and extent above. Resource changes synchronously
	# revoke it; metadata/code changes also invalidate the selector's identity.
	# A new resource or missing observer must take the complete admission path.
	if not domain_identity.is_empty() and domain_identity.absent_families == absent \
			and _bound_material != null and _bound_material.get_ref() == material \
			and _bound_variant != null and _bound_variant.get_ref() == shader \
			and _bound_source != null and _bound_source.get_ref() == source \
			and _bound_driver == driver and shader.code == _bound_variant_code \
			and shader.changed.is_connected(_selected_shader_changed) \
			and source.changed.is_connected(_source_shader_changed):
		reason = "exact_current_previous_domain"
		return true
	# Editing the selected resource transfers it out of our managed programme.
	# Preserve those actual custom bytes and disable specialization/cache instead
	# of silently recreating a canonical-derived Shader over the caller's edit.
	if shader.code != source.code and shader.code != Selector.code_for_driver(source, driver) \
			and domain_identity.is_empty():
		_restore("custom_selected_shader")
		return false
	if source.code.sha256_text() != VariantSource.SOURCE_SHA256:
		_restore("custom_or_changed_shader")
		return false
	var selected := Selector.material_domain_for_driver(source, driver, absent)
	if Selector.material_domain_identity(selected).is_empty():
		_restore("variant_source_refused")
		return false
	var old_variant: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	var old_source: Shader = _bound_source.get_ref() as Shader if _bound_source != null else null
	if old_variant != null and old_variant != selected and old_variant.changed.is_connected(_selected_shader_changed):
		old_variant.changed.disconnect(_selected_shader_changed)
	if old_source != null and old_source != source and old_source.changed.is_connected(_source_shader_changed):
		old_source.changed.disconnect(_source_shader_changed)
	if material.shader != selected: material.shader = selected
	_bound_material = weakref(material)
	_bound_variant = weakref(selected)
	_bound_source = weakref(source)
	_bound_variant_code = selected.code
	_bound_driver = driver
	if not selected.changed.is_connected(_selected_shader_changed): selected.changed.connect(_selected_shader_changed)
	if not source.changed.is_connected(_source_shader_changed): source.changed.connect(_source_shader_changed)
	reason = "exact_current_previous_domain"
	return true


func status() -> Dictionary:
	var variant: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	var identity := Selector.material_domain_identity(variant)
	return {"reason":reason, "active":not identity.is_empty(),
		"absent_families":identity.get("absent_families", 0), "publication_count":publication_count,
		"classification_usec":classification_usec, "classified_bytes":classified_bytes,
		"captured_region":_capture_region, "region_capture_usec":region_capture_usec, "region_revision":_region_revision,
		"scope":"complete owned current/previous R8/RG8 planes; arbitrary live appearance LUTs retained"}
