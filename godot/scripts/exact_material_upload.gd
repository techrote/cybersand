extends RefCounted

## Optional exact suppression of an identical full R8/RG8 texture transfer.
## This owns only two built-in ImageTextures. It does not cache a rendered
## picture, rotate history, acknowledge a Step, or grant GPU completion.
const CompanionScript = preload("res://scripts/vapour_source_certificate.gd")
const MAX_PIXELS := 4194304
const MAX_BYTES := 16777216
const MAX_TEXTURES := 2
const ENGINE_SOURCE := "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"

var enabled := OS.get_environment("CYBERSAND_EXACT_MATERIAL_UPLOAD") == "1"
var _engine_supported := engine_is_supported()
var _records: Dictionary = {}
var _active_id := 0
var _active_epoch := 0
var _poisoned := false
var _content_revision := 0
var publications := 0
var literal_uploads := 0
var reused_uploads := 0
var avoided_bytes := 0
var comparison_usec := 0
var last_update: Dictionary = {}


static func engine_is_supported() -> bool:
	# notify_identical follows the inspected ImageTexture::update side effects.
	# Other Godot revisions use their own literal update implementation.
	return Engine.get_version_info().get("hash", "") == ENGINE_SOURCE


static func valid_plane(plane: Image) -> bool:
	if plane == null or plane.get_class() != "Image" or plane.get_script() != null \
			or plane.is_empty() or plane.has_mipmaps() \
			or plane.get_format() not in [Image.FORMAT_R8, Image.FORMAT_RG8, Image.FORMAT_RGBA8]: return false
	var extent := plane.get_size()
	if extent.x <= 0 or extent.y <= 0 or extent.x > MAX_PIXELS or extent.y > MAX_PIXELS: return false
	var channels := 1 if plane.get_format() == Image.FORMAT_R8 else 4 if plane.get_format() == Image.FORMAT_RGBA8 else 2
	return extent.x * extent.y <= MAX_PIXELS and extent.x * extent.y * channels <= MAX_BYTES


static func notifications_are_owned(value: ImageTexture, callbacks: Array[Callable]) -> bool:
	# update() sends both signals. A foreign property-list callback could draw
	# or mutate before the changed epoch is observed, so refuse it in advance.
	if value.is_blocking_signals() or not value.property_list_changed.get_connections().is_empty(): return false
	for connection: Dictionary in value.changed.get_connections():
		if int(connection.get("flags", 0)) != 0 or connection.get("callable", Callable()) not in callbacks:
			return false
	return true


static func notify_identical(value: ImageTexture) -> void:
	# Godot 4.7 ImageTexture::update enqueues bytes, then emits these two
	# notifications. Exact full byte equality makes the enqueue redundant.
	# Owned creation already set image_stored; an unchanged R8/RG8 plane cannot
	# invalidate its alpha cache. No RenderServer mutation or completion claim.
	value.notify_property_list_changed()
	value.emit_changed()


func retire() -> void:
	if _active_id != 0: _poisoned = true
	for record: Dictionary in _records.values():
		record.valid = false
		record.bytes = PackedByteArray()
		var value: ImageTexture = record.texture.get_ref() as ImageTexture
		if value != null and value.changed.is_connected(record.callback): value.changed.disconnect(record.callback)
	_records.clear()


func _changed(id: int) -> void:
	if not _records.has(id): return
	var record: Dictionary = _records[id]
	record.epoch += 1
	record.valid = false
	if _active_id != id or record.epoch != _active_epoch + 1:
		if _active_id != 0: _poisoned = true
		record.bytes = PackedByteArray()


func _known(value: Texture2D) -> Dictionary:
	if value == null or value.get_class() != "ImageTexture" or value.get_script() != null: return {}
	var record: Dictionary = _records.get(value.get_instance_id(), {})
	return record if not record.is_empty() and record.texture.get_ref() == value else {}


func _valid(value: ImageTexture, record: Dictionary) -> bool:
	return not record.is_empty() and record.valid and value.changed.is_connected(record.callback) \
		and value.get_rid() == record.rid and value.get_size() == Vector2(record.extent) \
		and value.get_format() == record.format and not record.bytes.is_empty()


func _callbacks(value: ImageTexture, record: Dictionary, companion: RefCounted) -> bool:
	var owned: Array[Callable] = [record.callback]
	if companion != null and companion.get_script() == CompanionScript:
		owned.append(Callable(companion, "_texture_changed"))
	return value.changed.is_connected(record.callback) and notifications_are_owned(value, owned)


func create_texture(source: Image, companion: RefCounted = null, supported: bool = true) -> ImageTexture:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _active_id != 0 \
			or _records.size() >= MAX_TEXTURES or not valid_plane(source) \
			or (companion != null and companion.get_script() != CompanionScript): return null
	var value := ImageTexture.new()
	var id := value.get_instance_id()
	var callback := _changed.bind(id)
	_records[id] = {"texture":weakref(value), "callback":callback, "epoch":0, "valid":false,
		"rid":RID(), "extent":source.get_size(), "format":source.get_format(),
		"bytes":PackedByteArray(), "content_revision":0}
	value.changed.connect(callback)
	return value if _publish(value, source, companion, supported, true) else null


func publish(value: ImageTexture, source: Image, companion: RefCounted = null, supported: bool = true) -> bool:
	return _publish(value, source, companion, supported, false)


func _publish(value: ImageTexture, source: Image, companion: RefCounted, supported: bool, initializing: bool) -> bool:
	var started := Time.get_ticks_usec()
	var record := _known(value)
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or _active_id != 0 \
			or record.is_empty() or not valid_plane(source) \
			or source.get_size() != record.extent or source.get_format() != record.format \
			or (companion != null and companion.get_script() != CompanionScript):
		if _active_id != 0: _poisoned = true
		return false
	if not initializing and (value.get_size() != Vector2(record.extent) or value.get_format() != record.format \
			or value.get_rid() != record.rid): return false
	# This Image and its packed bytes remain private; caller mutations detach.
	var payload: Image = source.duplicate()
	var bytes := payload.get_data()
	var compared := Time.get_ticks_usec()
	var identical: bool = enabled and _engine_supported and not initializing and _valid(value, record) \
		and _callbacks(value, record, companion) and record.bytes == bytes
	comparison_usec = Time.get_ticks_usec() - compared
	var revision: int = record.content_revision if identical else 0
	_active_id = value.get_instance_id()
	_active_epoch = record.epoch
	_poisoned = false
	record.valid = false
	var token: int = companion.begin_publication(value, source, payload, supported, initializing) if companion != null else 0
	if initializing: value.set_image(payload)
	elif identical: notify_identical(value)
	else: value.update(payload)
	if companion != null: companion.finish_publication(token, value, source, supported)
	var accepted: bool = not _poisoned and _records.get(value.get_instance_id(), {}) == record \
		and record.epoch == _active_epoch + 1 and value.changed.is_connected(record.callback) \
		and value.get_size() == Vector2(record.extent) and value.get_format() == record.format
	_active_id = 0
	record.rid = value.get_rid()
	record.valid = accepted
	if accepted and enabled and _engine_supported:
		record.bytes = bytes
		if revision == 0:
			_content_revision += 1
			revision = _content_revision
		record.content_revision = revision
	else:
		record.bytes = PackedByteArray()
		record.content_revision = 0
	publications += 1
	if identical:
		reused_uploads += 1
		avoided_bytes += bytes.size()
	else: literal_uploads += 1
	last_update = {"mode":"full", "exact_upload_reused":identical, "proof_accepted":accepted,
		"submitted_bytes":0 if identical else bytes.size(), "authoritative_bytes":bytes.size(),
		"candidate_tiles":1,"updated_tiles":0 if identical else 1,"tile_count":1,
		"tile_assembly_usec":0,"backend_submit_usec":Time.get_ticks_usec()-started,
		"comparison_usec":comparison_usec,"content_revision":record.content_revision}
	return value.get_rid().is_valid()


func status() -> Dictionary:
	var retained := 0
	for record: Dictionary in _records.values(): retained += record.bytes.size()
	return {"enabled":enabled,"engine_supported":_engine_supported,"textures":_records.size(),"publications":publications,
		"literal_uploads":literal_uploads,"reused_uploads":reused_uploads,
		"avoided_bytes":avoided_bytes,"retained_bytes":retained,
		"scope":"identical full input transfer only; all rendering and completion authority retained"}
