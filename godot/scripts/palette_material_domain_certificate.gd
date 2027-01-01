extends RefCounted

## Main-thread certificate for two full, owned immutable ImageTexture uploads.
## The full-plane domain includes every neighbour coordinate, not only a camera
## crop. CPU payloads remain private through submission; no GPU readback occurs.
## Unknown publishers, malformed data, custom textures and source edits fall back.
const VariantSource = preload("res://scripts/palette_material_domain_variant.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const CompanionScript = preload("res://scripts/vapour_source_certificate.gd")
const ExactUpload = preload("res://scripts/exact_material_upload.gd")
const MAX_PIXELS := 4194304
const MAX_BYTES := 8388608
# The ANGLE blank-opening proof and Web family classifier share the
# existing 16 MiB RGBA8 cap. Neither creates a decoded ID plane.
const MAX_OPENING_BYTES := MAX_PIXELS * 4
const MAX_TEXTURES := 2
const MAX_REGION_EXTENT := Vector2i(1040, 528)
const MAX_REGION_PIXELS := 549120
const OWNED_FRAME_CALLBACKS := ["_guard_palette_material_domain", "_launcher_first_render_submission",
	"_initial_workbench_frame_submitted"]

signal revoked
signal region_invalidated

# Wide Web proofs apply only to the five hash-qualified palette families.
# Desktop's opening proof and region/particle contracts are unchanged.
var _wide_families := OS.has_feature("web")
var _records: Dictionary = {}
var _active_id := 0
var _active_epoch := 0
var _active_poisoned := false
var _restoring := false
var _notifying_region := false
var _bound_material: WeakRef
var _bound_drawable: WeakRef
var _bound_policy := ""
var _bound_exact_absent := 0
var retained_publications := 0
var _bound_variant: WeakRef
var _bound_source: WeakRef
var _bound_variant_code := ""
var _bound_driver := ""
var _bound_strata_opacity := false
var reason := "uninitialized"
var classification_usec := 0
var publication_count := 0
var classified_bytes := 0
var _capture_region := Rect2i()
var _region_exact_prefix := false
var region_capture_usec := 0
var _region_revision := 0
var _prefix_pair_key: Array[int] = []
var _prefix_pair: Dictionary = {}
var region_prefix_predicates := 0
var region_prefix_elapsed_usec := 0
var exact_upload_enabled := OS.get_environment("CYBERSAND_EXACT_MATERIAL_UPLOAD") == "1"
var _exact_upload_engine_supported := ExactUpload.engine_is_supported()
var exact_upload_reuses := 0
var exact_upload_avoided_bytes := 0
var exact_upload_comparison_usec := 0
var last_exact_upload_reused := false
var _content_revision := 0
var _content_generation := 0
## Opt-in CPU wall-call diagnostics, never GPU execution timing.
var _profile_publication := OS.get_environment("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES") == "1"
var _profile_last: Dictionary = {}
var _profile_texture_callback_usec := 0
var _profile_texture_callback_count := 0


func publication_boundary_profile() -> Dictionary:
	return _profile_last.duplicate(true)


static func valid_plane(plane: Image, opening: bool = false) -> bool:
	if plane == null or plane.get_class() != "Image" or plane.get_script() != null \
			or plane.is_empty() or plane.has_mipmaps(): return false
	var size := plane.get_size()
	if opening and plane.get_format() == Image.FORMAT_RGBA8:
		return size.x * size.y <= MAX_PIXELS and plane.get_data_size() <= MAX_OPENING_BYTES
	if plane.get_format() not in [Image.FORMAT_R8, Image.FORMAT_RG8]: return false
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


# The ordinary blank Workbench uses a wide ID (R + 256*B). The legacy
# classifier cannot read this format. Only a completely zero payload proves
# Empty on both bytes, including in cells with zero alpha. Inspect the very
# same private Image passed to set_image/update, never a World or a preview.
static func _opening_domain(plane: Image) -> PackedByteArray:
	var bytes := plane.get_data()
	if bytes.size() != plane.get_width() * plane.get_height() * 4 or bytes.count(0) != bytes.size():
		return PackedByteArray()
	var empty := PackedByteArray()
	empty.resize(VariantSource.MASK_BYTES)
	empty[0] = 1
	return empty


static func classify(plane: Image, wide_families: bool = false) -> PackedByteArray:
	if not valid_plane(plane, wide_families) or not ClassDB.class_exists("CyberNativeCellWorld") \
			or not ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain"):
		return PackedByteArray()
	var size := plane.get_size()
	if plane.get_format() == Image.FORMAT_RGBA8:
		# An RG8 scan of the same bytes visits R and B, skipping G and A.
		# Every real member of a shader family (81..197) necessarily has
		# that value in R. Wide aliases can retain extra code, never prove
		# false absence. This mask must not be used as an ID inventory.
		if size.x * size.y > MAX_PIXELS / 2: return PackedByteArray()
		size.x *= 2
	var channels := 1 if plane.get_format() == Image.FORMAT_R8 else 2
	var result: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain",
		plane.get_data(), size, channels)
	return result if result is PackedByteArray and result.size() == VariantSource.MASK_BYTES else PackedByteArray()


# A direct ImageTexture fallback may bypass publish() after ownership
# changes. Drop the entire opening pair even if notifications are blocked.
func retire_opening(value: Texture2D) -> void:
	if _known(value).get("format") == Image.FORMAT_RGBA8:
		retire()


func retire() -> void:
	for record: Dictionary in _records.values():
		record.valid = false
		record.bytes = PackedByteArray()
	_content_generation += 1
	_restore("retired")
	_invalidate_region_consumers()
	for record: Dictionary in _records.values():
		var value: ImageTexture = record.texture.get_ref() as ImageTexture
		if value != null and value.changed.is_connected(record.callback): value.changed.disconnect(record.callback)
	_records.clear()
	_active_id = 0
	_active_poisoned = false
	_capture_region = Rect2i()
	_region_exact_prefix = false
	region_capture_usec = 0
	region_prefix_predicates = 0
	region_prefix_elapsed_usec = 0


func set_region_capture(region: Rect2i, exact_static_prefix: bool = false) -> bool:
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
	_region_exact_prefix = exact_static_prefix
	_prefix_pair_key.clear()
	_prefix_pair.clear()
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
	_prefix_pair_key.clear()
	_prefix_pair.clear()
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
		var fallback := Selector.palette_for_driver(source, _bound_driver)
		if _bound_strata_opacity:
			var wrapped := Selector.strata_opacity_for_shader(fallback)
			# Unknown edited source may no longer expose the opacity seam. Never
			# retain a family-eliding program over unproved material bytes.
			if wrapped != null: fallback = wrapped
		material.shader = fallback
	_bound_material = null
	_bound_drawable = null
	_bound_policy = ""
	_bound_exact_absent = 0
	_bound_variant = null
	_bound_source = null
	_bound_variant_code = ""
	_bound_strata_opacity = false
	# Refusing an experiment that never owned this material must not disable the
	# caller's ordinary cache or explicit full-history side passes before draw.
	if had_binding: revoked.emit()
	_restoring = false


func _selected_shader_changed() -> void:
	_restore("selected_shader_changed")


func _source_shader_changed() -> void:
	_restore("source_shader_changed")


func _changed(id: int) -> void:
	var profile_started := Time.get_ticks_usec() if _profile_publication else 0
	if not _records.has(id): return
	var record: Dictionary = _records[id]
	record.epoch += 1
	record.valid = false
	if _active_id != id or record.epoch != _active_epoch + 1:
		if _active_id != 0: _active_poisoned = true
		_restore("foreign_or_nested_texture_update")
		_invalidate_region_consumers()

	if _profile_publication:
		_profile_texture_callback_usec += Time.get_ticks_usec() - profile_started
		_profile_texture_callback_count += 1


func _known(value: Texture2D) -> Dictionary:
	if value == null or value.get_class() != "ImageTexture" or value.get_script() != null: return {}
	var record: Dictionary = _records.get(value.get_instance_id(), {})
	if record.is_empty() or record.texture.get_ref() != value: return {}
	return record


func _valid_record(value: Texture2D) -> Dictionary:
	var record := _known(value)
	if not record.is_empty() and not value.changed.is_connected(record.callback):
		record.valid = false
		_restore("texture_observer_missing")
		_invalidate_region_consumers()
		return {}
	if record.is_empty() or not record.valid or value.get_rid() != record.rid \
			or value.get_size() != Vector2(record.extent) or (value as ImageTexture).get_format() != record.format:
		return {}
	return record


func create_texture(source: Image, companion: RefCounted = null, opening: bool = false) -> ImageTexture:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not valid_plane(source, opening or _wide_families) \
			or _records.size() >= MAX_TEXTURES or _active_id != 0 or _restoring: return null
	var value := ImageTexture.new()
	var id := value.get_instance_id()
	var callback := _changed.bind(id)
	_records[id] = {"texture":weakref(value), "callback":callback, "epoch":0, "valid":false,
		"rid":RID(), "extent":source.get_size(), "format":source.get_format(), "domain":PackedByteArray(),
		"region":Rect2i(), "region_bytes":PackedByteArray(), "region_domain":PackedByteArray(),
		"bytes":PackedByteArray(), "content_revision":0}
	value.changed.connect(callback)
	return value if _publish(value, source, true, companion, opening) else null


func publish(value: ImageTexture, source: Image, companion: RefCounted = null, opening: bool = false) -> bool:
	return _publish(value, source, false, companion, opening)


func _publication_callbacks_are_owned(value: ImageTexture, companion: RefCounted) -> bool:
	var record := _known(value)
	if record.is_empty(): return false
	# Unknown synchronous listeners can replace aliases and force a draw before
	# update() returns. Restore before invoking them, not only after inspecting the
	# resulting state. The optional companion has a separately pinned script and
	# its callback only updates its own scalar proof epochs; it emits no signals.
	for connection: Dictionary in value.changed.get_connections():
		if int(connection.get("flags", 0)) != 0: return false
		var callback: Callable = connection.get("callable", Callable())
		if callback == record.callback: continue
		if companion != null and companion.get_script() == CompanionScript \
				and callback == Callable(companion, "_texture_changed"): continue
		return false
	return value.changed.is_connected(record.callback)


func _can_retain_publication(value: ImageTexture, domain: PackedByteArray, companion: RefCounted) -> bool:
	# A changed texture need not retire an unchanged selected program. Both the
	# old and replacement complete planes must authorize that same program under
	# the explicit policy. Every removed family must be absent from both unions.
	# Revalidate the live consumer before entering the transaction; the regular
	# pre-draw guard still checks the actual post-swap Main sampler pair.
	var material: ShaderMaterial = _bound_material.get_ref() as ShaderMaterial if _bound_material != null else null
	var drawable: TextureRect = _bound_drawable.get_ref() as TextureRect if _bound_drawable != null else null
	var selected: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	if material == null or drawable == null or selected == null or domain.size() != VariantSource.MASK_BYTES \
			or not _publication_callbacks_are_owned(value, companion):
		return false
	var current: Texture2D = material.get_shader_parameter("current_world_texture") as Texture2D
	var previous: Texture2D = material.get_shader_parameter("previous_world_texture") as Texture2D
	if value != current and value != previous: return false
	# bind refuses foreign aliases, source/code edits, missing observers, custom
	# callbacks, policy changes and invalid records before any new bytes queue.
	if not bind(material, drawable, current, previous, _bound_driver, _bound_policy, _bound_strata_opacity) or material.shader != selected:
		return false
	var a := _valid_record(current)
	var b := _valid_record(previous)
	if a.is_empty() or b.is_empty(): return false
	var next := VariantSource.union(domain if current == value else a.domain,
		domain if previous == value else b.domain)
	var identity := Selector.material_domain_identity(Selector.strata_opacity_base(selected) if _bound_strata_opacity else selected)
	var exact_absent := VariantSource.absent_families(next)
	var program_absent := VariantSource.program_absent_families(_bound_policy, exact_absent)
	return not identity.is_empty() and program_absent > 0 and (program_absent & exact_absent) == program_absent \
		and program_absent == identity.absent_families


func _publish(value: ImageTexture, source: Image, initializing: bool, companion: RefCounted, opening: bool) -> bool:
	var profile_started := Time.get_ticks_usec() if _profile_publication else 0
	var profile_mark := profile_started
	var profile: Dictionary = _profile_last
	if _profile_publication:
		profile = {"stage":"preflight", "complete":false}
		_profile_last = profile
	last_exact_upload_reused = false
	var record := _known(value)
	# A refused update normally falls through to a direct upload. Invalidate
	# the opening proof before that write, even if signals will be blocked.
	if not initializing and not opening and not _wide_families and record.get("format") == Image.FORMAT_RGBA8:
		record.valid = false
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _active_id != 0 or _restoring \
			or record.is_empty() or not valid_plane(source, opening or _wide_families) \
			or (companion != null and companion.get_script() != CompanionScript) \
			or source.get_size() != record.extent or source.get_format() != record.format:
		if _active_id != 0: _active_poisoned = true
		_restore("publication_input_refused")
		_invalidate_region_consumers()
		return false
	if not initializing and (value.get_size() != Vector2(record.extent) \
			or value.get_format() != record.format or value.get_rid() != record.rid):
		_restore("publication_resource_changed")
		_invalidate_region_consumers()
		return false
	# This private Image is the exact object submitted. The caller's mutable
	# plane is never queued. Image/PackedByteArray copy-on-write owns its bytes.
	if _profile_publication:
		profile["preflight_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	var payload: Image = source.duplicate()
	if _profile_publication:
		profile["payload_duplicate_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	var bytes := payload.get_data() if exact_upload_enabled and _exact_upload_engine_supported else PackedByteArray()
	var compared := Time.get_ticks_usec()
	var exact_epoch: int = record.epoch
	var identical: bool = exact_upload_enabled and _exact_upload_engine_supported and not initializing and not _valid_record(value).is_empty() \
		and _publication_callbacks_are_owned(value, companion) \
		and value.property_list_changed.get_connections().is_empty() and not value.is_blocking_signals() \
		and not record.bytes.is_empty() and record.bytes == bytes
	exact_upload_comparison_usec = Time.get_ticks_usec() - compared if exact_upload_enabled else 0
	var content_revision: int = record.content_revision if identical else 0
	if _profile_publication:
		profile["exact_upload_precheck_usec"] = Time.get_ticks_usec() - profile_mark
	var started := Time.get_ticks_usec()
	var domain: PackedByteArray = record.domain if identical else (
		_opening_domain(payload) if not _wide_families and payload.get_format() == Image.FORMAT_RGBA8 else classify(payload, _wide_families))
	classification_usec = Time.get_ticks_usec() - started
	if not identical: classified_bytes += payload.get_data_size()
	var region_started := Time.get_ticks_usec()
	var region_bytes := PackedByteArray()
	var region_domain := PackedByteArray()
	if identical and record.region == _capture_region:
		region_bytes = record.region_bytes
		region_domain = record.region_domain
	elif payload.get_format() != Image.FORMAT_RGBA8 and _capture_region.has_area() and Rect2i(Vector2i.ZERO, payload.get_size()).encloses(_capture_region):
		var region_payload := payload.get_region(_capture_region)
		region_bytes = region_payload.get_data()
		region_domain = classify(region_payload)
	region_capture_usec = Time.get_ticks_usec() - region_started if _capture_region.has_area() else 0
	if _profile_publication:
		profile["domain_classification_usec"] = classification_usec
		profile["region_capture_usec"] = Time.get_ticks_usec() - region_started
		profile_mark = Time.get_ticks_usec()
	var region_preserved: bool = not initializing and not _valid_record(value).is_empty() \
		and record.region == _capture_region and not region_bytes.is_empty() \
		and record.region_bytes == region_bytes and record.region_domain == region_domain
	var retain_binding := not initializing and (not _capture_region.has_area() or region_preserved) \
		and _can_retain_publication(value, domain, companion)
	if _profile_publication:
		profile["retain_binding_precheck_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	_active_id = value.get_instance_id()
	_active_epoch = record.epoch
	_active_poisoned = false
	record.valid = false
	# Retire before enqueueing any bytes that could enter a removed family.
	# Compatible exact domains keep the SAME already observed program; no
	# different selected mask, policy or source is admitted here. The transaction still
	# invalidates the record and blocks reentrant binding. Nested/foreign writes
	# synchronously revoke through _changed, even when their bytes happen to match.
	if not retain_binding: _restore("publication_changing")
	if not region_preserved: _invalidate_region_consumers()
	if _profile_publication:
		profile["retirement_and_invalidation_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	# The existing zero-vapour proof observes the very same immutable payload and
	# synchronous texture epoch. This preserves that independent optimization;
	# it never receives another mutable source or a substitute queued Image.
	var companion_token: int = companion.begin_publication(value, source, payload, true, initializing) if companion != null else 0
	if _profile_publication:
		profile["companion_begin_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
	# Binding/refusal callbacks above are observable. Recheck the exact old
	# epoch and callback ownership immediately before retaining its backing.
	identical = identical and _active_id == value.get_instance_id() and not _active_poisoned \
		and _active_epoch == exact_epoch and record.epoch == exact_epoch \
		and not _known(value).is_empty() and value.get_rid() == record.rid \
		and _publication_callbacks_are_owned(value, companion) \
		and value.property_list_changed.get_connections().is_empty() and not value.is_blocking_signals()
	if _profile_publication:
		profile["exact_upload_final_check_usec"] = Time.get_ticks_usec() - profile_mark
		profile["domain_callback_before_usec"] = _profile_texture_callback_usec
		profile["domain_callback_before_count"] = _profile_texture_callback_count
		profile["companion_callback_before_usec"] = int(companion.get("_profile_texture_callback_usec")) if companion != null else 0
		profile["companion_callback_before_count"] = int(companion.get("_profile_texture_callback_count")) if companion != null else 0
		profile_mark = Time.get_ticks_usec()
	if initializing: value.set_image(payload)
	elif identical: ExactUpload.notify_identical(value)
	else: value.update(payload)
	if _profile_publication:
		profile["texture_call_inclusive_usec"] = Time.get_ticks_usec() - profile_mark
		profile["publication_call_kind"] = "set_image" if initializing else ("exact_notify" if identical else "update")
		profile["image_texture_update_usec"] = profile.texture_call_inclusive_usec if not initializing and not identical else 0
		profile["image_texture_set_image_usec"] = profile.texture_call_inclusive_usec if initializing else 0
		profile["identical_notify_usec"] = profile.texture_call_inclusive_usec if not initializing and identical else 0
		profile["domain_callback_usec"] = _profile_texture_callback_usec - int(profile.domain_callback_before_usec)
		profile["domain_callback_count"] = _profile_texture_callback_count - int(profile.domain_callback_before_count)
		profile["companion_callback_usec"] = (int(companion.get("_profile_texture_callback_usec")) if companion != null else 0) - int(profile.companion_callback_before_usec)
		profile["companion_callback_count"] = (int(companion.get("_profile_texture_callback_count")) if companion != null else 0) - int(profile.companion_callback_before_count)
		profile_mark = Time.get_ticks_usec()
	if companion != null: companion.finish_publication(companion_token, value, source, true)
	if _profile_publication:
		profile["companion_finish_usec"] = Time.get_ticks_usec() - profile_mark
		profile_mark = Time.get_ticks_usec()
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
	if accepted and exact_upload_enabled and _exact_upload_engine_supported:
		if content_revision == 0:
			# Two private slots may hold the exact same complete input. Sharing an
			# identity requires byte equality, never just a publication serial/hash.
			for other: Dictionary in _records.values():
				if other != record and other.valid and other.extent == record.extent \
						and other.format == record.format and not other.bytes.is_empty() and other.bytes == bytes:
					content_revision = other.content_revision
					break
			if content_revision == 0:
				_content_revision += 1
				content_revision = _content_revision
		record.bytes = bytes
		record.content_revision = content_revision
	else:
		record.bytes = PackedByteArray()
		record.content_revision = 0
	last_exact_upload_reused = identical
	if identical:
		exact_upload_reuses += 1
		exact_upload_avoided_bytes += bytes.size()
	publication_count += 1
	# A successful full upload remains a successful publication when the optional
	# proof is unavailable. Only the specialization loses admission.
	if not accepted:
		_restore("native_domain_or_texture_epoch_unavailable")
		_invalidate_region_consumers()
	elif retain_binding:
		# A publication callback may change a sampler, drawable or policy without
		# writing another ImageTexture. Revalidate before retaining that binding.
		if _can_retain_publication(value, domain, companion):
			retained_publications += 1
		else:
			_restore("publication_binding_changed")
	if _profile_publication:
		profile["postcheck_and_retention_usec"] = Time.get_ticks_usec() - profile_mark
		profile["total_usec"] = Time.get_ticks_usec() - profile_started
		profile["complete"] = true
		profile["initializing"] = initializing
		profile["publication_count"] = publication_count
		profile["retained_binding"] = retain_binding
		profile["accepted"] = accepted
		profile["stage"] = "complete"
		profile["scope"] = "Elapsed CPU wall calls including possible waits/descheduling, not GPU execution. Texture call includes synchronous notifications. Known-callback durations are inclusive sums and can overlap under reentry; do not subtract them to infer engine or GPU work."
		_profile_last = profile
	return value.get_rid().is_valid()


func pair_content_identity(current: Texture2D, previous: Texture2D) -> Dictionary:
	# These are copied scalar input identities, not a final-render certificate.
	# Time, LUTs, camera, bodies and targets still belong to their consumer.
	if not exact_upload_enabled or not _exact_upload_engine_supported: return {}
	var a := _valid_record(current)
	var b := _valid_record(previous)
	if a.is_empty() or b.is_empty() or a.extent != b.extent or a.format != b.format \
			or a.bytes.is_empty() or b.bytes.is_empty() or a.content_revision <= 0 or b.content_revision <= 0:
		return {}
	return {"current":a.content_revision, "previous":b.content_revision, "generation":_content_generation}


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
			or not a.region.has_area() or a.region != b.region or a.region_bytes.is_empty():
		return {}
	if _region_exact_prefix:
		return _exact_prefix_pair(current, previous, a, b)
	if a.region_bytes != b.region_bytes \
			or a.region_domain.size() != VariantSource.MASK_BYTES or a.region_domain != b.region_domain:
		return {}
	# GDScript packed arrays may share mutable aliases. Keep all submitted crop
	# bytes private; the revision changes before any non-identical/unknown write.
	# Equality above and in _publish is complete byte equality, not a digest or
	# caller-supplied dirty rectangle. Only the small domain mask is copied out.
	return {"region":a.region, "byte_count":a.region_bytes.size(), "domain":a.region_domain.duplicate(),
		"extent":a.extent, "format":a.format, "revision":_region_revision}


static func _static_mask(domain: PackedByteArray) -> bool:
	if domain.size() != VariantSource.MASK_BYTES or (domain[0] & 3) == 0 or (domain[0] & 252) != 0: return false
	for index: int in range(1, VariantSource.MASK_BYTES):
		if domain[index] != 0: return false
	return true


func _exact_prefix_pair(current: Texture2D, previous: Texture2D, a: Dictionary, b: Dictionary) -> Dictionary:
	# Main opts into a smaller rectangle when growth enters the maximal crop.
	# Whole-row prefix validity is monotone: both immutable histories must have
	# identical complete bytes, and every material byte must be0 or1. The x halo
	# is never shortened. The consumer independently retains its8-cell y halo.
	# This is a bounded native byte scan, not GPU readback or a dirty-rect claim.
	var ids: Array[int] = [current.get_instance_id(), previous.get_instance_id()]
	ids.sort()
	var key: Array[int] = [_region_revision, ids[0], ids[1]]
	if key != _prefix_pair_key:
		var began := Time.get_ticks_usec()
		region_prefix_predicates = 0
		_prefix_pair_key = key
		_prefix_pair.clear()
		var width: int = a.region.size.x
		var height: int = a.region.size.y
		var channels := 1 if a.format == Image.FORMAT_R8 else 2
		var stride := width * channels
		var low := 0
		var high := height
		var mask := PackedByteArray()
		if a.region_bytes == b.region_bytes and a.region_domain == b.region_domain and _static_mask(a.region_domain):
			low = height
			mask = a.region_domain
		else:
			# MAX_REGION_EXTENT.y is528; at most10 prefix predicates. No scan or
			# allocation repeats on unchanged publication revisions before draw.
			while low < high:
				region_prefix_predicates += 1
				var middle: int = (low + high + 1) / 2
				var bytes: PackedByteArray = a.region_bytes.slice(0, middle * stride)
				var other: PackedByteArray = b.region_bytes.slice(0, middle * stride)
				var domain := PackedByteArray()
				if bytes == other:
					var found: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain",
						bytes, Vector2i(width, middle), channels)
					if found is PackedByteArray: domain = found
				if _static_mask(domain):
					low = middle
					mask = domain
				else:
					high = middle - 1
		if low > 0:
			_prefix_pair = {"region":Rect2i(a.region.position, Vector2i(width, low)),
				"byte_count":low * stride, "domain":mask.duplicate(), "extent":a.extent,
				"format":a.format, "revision":_region_revision, "exact_prefix":true}
		region_prefix_elapsed_usec = Time.get_ticks_usec() - began
	if _prefix_pair.is_empty(): return {}
	# Neither the retained proof dictionary nor its packed mask escapes mutable.
	var result := _prefix_pair.duplicate()
	result.domain = _prefix_pair.domain.duplicate()
	return result


func bind(material: ShaderMaterial, drawable: TextureRect, current: Texture2D,
		previous: Texture2D, driver: String, policy: String = "all", strata_opacity: bool = false) -> bool:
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
	var exact_absent := VariantSource.absent_families(domain)
	var absent := VariantSource.program_absent_families(policy, exact_absent)
	var construction := VariantSource.program_construction(policy, absent)
	if absent <= 0 or (absent & exact_absent) != absent:
		_restore("material_domain_policy_refused")
		return false
	var shader: Shader = material.shader
	if shader == null or shader.get_script() != null \
			or shader.code.begins_with(Selector.BOUNDED_CROSSFADE_DEFINE + Selector.FULL_HISTORY_TRANSPORT_DEFINE):
		_restore("shader_contract_refused")
		return false
	var base: Shader = Selector.strata_opacity_base(shader) if strata_opacity else shader
	if base == null or base.get_script() != null:
		_restore("strata_opacity_seam_refused")
		return false
	var source := Selector.source_shader(base)
	if source.get_script() != null:
		_restore("custom_or_changed_shader")
		return false
	if material.get_shader_parameter("world_size_px") != Vector2(current.get_size()):
		_restore("world_extent_alias_refused")
		return false
	var domain_identity := Selector.material_domain_identity(base)
	# The selector retains the exact hash-qualified source and generated bytes.
	# Reuse only our still-observed binding after rechecking both live texture
	# domains, aliases, policy and extent above. Resource changes synchronously
	# revoke it; metadata/code changes also invalidate the selector's identity.
	# A new resource or missing observer must take the complete admission path.
	if not domain_identity.is_empty() and domain_identity.absent_families == absent \
			and domain_identity.get("construction", "") == construction \
			and _bound_material != null and _bound_material.get_ref() == material \
			and _bound_variant != null and _bound_variant.get_ref() == shader \
			and _bound_source != null and _bound_source.get_ref() == source \
			and _bound_driver == driver and _bound_strata_opacity == strata_opacity and shader.code == _bound_variant_code \
			and shader.changed.is_connected(_selected_shader_changed) \
			and source.changed.is_connected(_source_shader_changed):
		if _bound_drawable == null or _bound_drawable.get_ref() != drawable:
			_bound_drawable = weakref(drawable)
		_bound_policy = policy
		_bound_exact_absent = exact_absent
		reason = "exact_current_previous_domain"
		return true
	# Editing the selected resource transfers it out of our managed programme.
	# Preserve those actual custom bytes and disable specialization/cache instead
	# of silently recreating a canonical-derived Shader over the caller's edit.
	if base.code != source.code and base.code != Selector.code_for_driver(source, driver) \
			and domain_identity.is_empty():
		_restore("custom_selected_shader")
		return false
	if source.code.sha256_text() != VariantSource.SOURCE_SHA256:
		_restore("custom_or_changed_shader")
		return false
	var selected := Selector.material_domain_for_driver(source, driver, absent, construction)
	if Selector.material_domain_identity(selected).is_empty():
		_restore("variant_source_refused")
		return false
	if strata_opacity:
		selected = Selector.strata_opacity_for_shader(selected)
		if selected == null:
			_restore("strata_opacity_seam_refused")
			return false
	var old_variant: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	var old_source: Shader = _bound_source.get_ref() as Shader if _bound_source != null else null
	if old_variant != null and old_variant != selected and old_variant.changed.is_connected(_selected_shader_changed):
		old_variant.changed.disconnect(_selected_shader_changed)
	if old_source != null and old_source != source and old_source.changed.is_connected(_source_shader_changed):
		old_source.changed.disconnect(_source_shader_changed)
	if material.shader != selected: material.shader = selected
	_bound_material = weakref(material)
	_bound_drawable = weakref(drawable)
	_bound_policy = policy
	_bound_exact_absent = exact_absent
	_bound_variant = weakref(selected)
	_bound_source = weakref(source)
	_bound_variant_code = selected.code
	_bound_driver = driver
	_bound_strata_opacity = strata_opacity
	if not selected.changed.is_connected(_selected_shader_changed): selected.changed.connect(_selected_shader_changed)
	if not source.changed.is_connected(_source_shader_changed): source.changed.connect(_source_shader_changed)
	reason = "exact_current_previous_domain"
	return true


func status() -> Dictionary:
	var variant: Shader = _bound_variant.get_ref() as Shader if _bound_variant != null else null
	var identity := Selector.material_domain_identity(Selector.strata_opacity_base(variant) if _bound_strata_opacity else variant)
	var result := {"reason":reason, "active":not identity.is_empty(),
		"absent_families":identity.get("absent_families", 0), "publication_count":publication_count,
		"exact_absent_families":_bound_exact_absent, "strata_opacity":_bound_strata_opacity,
		"retained_publications":retained_publications,
		"classification_usec":classification_usec, "classified_bytes":classified_bytes,
		"captured_region":_capture_region, "region_capture_usec":region_capture_usec, "region_revision":_region_revision,
		"region_exact_prefix":_region_exact_prefix, "proved_prefix_region":_prefix_pair.get("region",Rect2i()),
		"region_prefix_predicates":region_prefix_predicates, "region_prefix_elapsed_usec":region_prefix_elapsed_usec,
		"exact_upload_enabled":exact_upload_enabled, "exact_upload_reuses":exact_upload_reuses,
		"exact_upload_engine_supported":_exact_upload_engine_supported,
		"exact_upload_avoided_bytes":exact_upload_avoided_bytes, "exact_upload_comparison_usec":exact_upload_comparison_usec,
		"last_exact_upload_reused":last_exact_upload_reused,
		"scope":"complete owned R8/RG8 or all-zero opening RGBA8 planes, live appearance LUTs retained"}
	if identity.has("construction"):
		result["program_construction"] = identity.construction
		result["program_sha256"] = identity.variant_sha256
	if _profile_publication: result["publication_boundaries"] = publication_boundary_profile()
	return result
