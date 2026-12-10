extends RefCounted

# One owned full ImageTexture publication; never a texture/GPU readback.
# False includes unknown. Patches can revoke a complete-plane proof, not grant it.
const TRAIL_PATH := "res://shaders/material_vapour_trail.gdshader"
const TRAIL_SHA256 := "a823c6d8b0561c769006e8bd0aa873725d5e919abeeddedff5f1c8ee54314aa3"
const MAX_PIXELS := 4194304
const MAX_SOURCE_BYTES := 8388608
const NATIVE_SCAN_MIN_PIXELS := 4096
const PaletteSelector = preload("res://scripts/palette_shader_selector.gd")
# All three exact K palette programs return before sampling trail texture
# when strength is zero. Source edits fail closed until this proof is renewed.
const PALETTE_PROGRAMS := [
	"884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673",
	"6b9ec844787f8595339ce8067f5addd9b58baaf1aa5387030e82cfae36f5dea4",
	"a06aabf219f616083c35887e2031000a2b7993a194d5094536e7ec99f4c4a8e5",
]
var _sources_absent := false
var _certified := false
var _plane: WeakRef
var _extent := Vector2i.ZERO
var _format := -1
var _plane_epoch := 0
var _texture: WeakRef
var _texture_rid := RID()
var _texture_epoch := 0
var _serial := 0
var _active := 0
var _begin_texture_epoch := 0
var _begin_plane_epoch := 0
var _poisoned := false
var _expected_bytes := PackedByteArray()
var _payload: WeakRef
var _expected_shader_code := ""
var _owned_textures: Dictionary = {}
var _initializing := false
var _palette_shader: WeakRef
var _palette_code := ""
var _palette_accepted := false
var _native_scan_requested := OS.get_environment("CYBERSAND_VAPOUR_NATIVE_SCAN") in ["", "1"]
var _native_scan_count := 0
var _literal_scan_count := 0
var _native_scan_bytes := 0


func invalidate() -> void:
	_certified = false
	_sources_absent = false
	if _active != 0: _poisoned = true


func retire() -> void:
	invalidate()
	var previous: ImageTexture = _texture.get_ref() as ImageTexture if _texture != null else null
	if previous != null and previous.changed.is_connected(_texture_changed):
		previous.changed.disconnect(_texture_changed)
	_texture = null
	_plane = null
	_active = 0
	_expected_bytes.clear()
	_payload = null
	_owned_textures.clear()
	_palette_shader = null
	_palette_code = ""
	_palette_accepted = false


func register_created(value: ImageTexture) -> void:
	# Main calls only for its new, built-in factory/set_image results. This
	# grants ownership provenance, never source absence or certification.
	if _owned_texture(value): _owned_textures[value.get_instance_id()] = weakref(value)


func _known_texture(value: Texture2D) -> bool:
	if not _owned_texture(value): return false
	var ref: WeakRef = _owned_textures.get(value.get_instance_id())
	return ref != null and ref.get_ref() == value


func _valid_plane(plane: Image) -> bool:
	return plane != null and plane.get_class() == "Image" and plane.get_script() == null \
		and not plane.is_empty() and not plane.has_mipmaps() \
		and plane.get_format() in [Image.FORMAT_R8, Image.FORMAT_RG8] \
		and within_budget(plane.get_size(), 1 if plane.get_format() == Image.FORMAT_R8 else 2)


static func within_budget(extent: Vector2i, channels: int) -> bool:
	# Check each dimension before multiplication, including hostile oversized
	# dimension-only queries. This is a proof budget, never a World limit.
	if extent.x <= 0 or extent.y <= 0 or extent.x > MAX_PIXELS or extent.y > MAX_PIXELS \
			or channels not in [1, 2]: return false
	var pixels: int = extent.x * extent.y
	return pixels <= MAX_PIXELS and pixels * channels <= MAX_SOURCE_BYTES


func _no_seed(plane: Image) -> bool:
	# The published native value helper reads the material lane of the exact
	# complete detached plane. It does not construct a World or retain a pointer.
	# Large RG8 images otherwise allocate/convert a full R8 image for every
	# source-absence check. R8 and small patches keep the literal short path;
	# their measured tradeoff is different. Unknown support retains that path.
	if _native_scan_requested and _valid_plane(plane) and plane.get_format() == Image.FORMAT_RG8 \
			and plane.get_width() * plane.get_height() >= NATIVE_SCAN_MIN_PIXELS \
			and ClassDB.class_exists("CyberNativeCellWorld") \
			and ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain"):
		var domain: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain",
			plane.get_data(), plane.get_size(), 2)
		if domain is PackedByteArray and domain.size() == 32:
			_native_scan_count += 1
			_native_scan_bytes += plane.get_data_size()
			# Bitmap byte id/8, bit id%8. The condition lane is never an ID.
			return (domain[0] & 16) == 0 and (domain[2] & 64) == 0
	_literal_scan_count += 1
	return _literal_no_seed(plane)


func source_scan_status() -> Dictionary:
	return {"native_requested":_native_scan_requested,"native_scans":_native_scan_count,
		"literal_scans":_literal_scan_count,"native_bytes":_native_scan_bytes,
		"minimum_native_pixels":NATIVE_SCAN_MIN_PIXELS}


func _literal_no_seed(plane: Image) -> bool:
	var ids := plane
	if plane.get_format() == Image.FORMAT_RG8:
		ids = plane.duplicate()
		ids.convert(Image.FORMAT_R8)
	var bytes := ids.get_data()
	return bytes.count(4) == 0 and bytes.count(22) == 0


func classify_full(plane: Image, extent: Vector2i, supported: bool) -> void:
	_plane_epoch += 1
	_certified = false
	if _active != 0:
		invalidate()
		return
	_sources_absent = supported and _valid_plane(plane) and plane.get_size() == extent
	_plane = weakref(plane) if _sources_absent else null
	_extent = extent
	_format = plane.get_format() if _sources_absent else -1
	if _sources_absent: _sources_absent = _no_seed(plane)


func observe_patch(patch: Image, supported: bool) -> void:
	_plane_epoch += 1
	_certified = false
	if _active != 0:
		invalidate()
		return
	if not _sources_absent: return
	if not supported or not _valid_plane(patch) or patch.get_format() != _format or not _no_seed(patch):
		invalidate()


func _owned_texture(value: Texture2D) -> bool:
	return value is ImageTexture and value.get_class() == "ImageTexture" and value.get_script() == null


func _same_plane(plane: Image) -> bool:
	return _plane != null and _plane.get_ref() == plane and _valid_plane(plane) \
		and plane.get_size() == _extent and plane.get_format() == _format


func _texture_shape(value: Texture2D) -> bool:
	return _owned_texture(value) and Vector2i(value.get_width(),value.get_height()) == _extent \
		and (value as ImageTexture).get_format() == _format


func _watch(value: ImageTexture) -> void:
	var previous: ImageTexture = _texture.get_ref() as ImageTexture if _texture != null else null
	if previous == value: return
	if previous != null and previous.changed.is_connected(_texture_changed):
		previous.changed.disconnect(_texture_changed)
	_texture = weakref(value)
	_texture_epoch += 1
	_texture_rid = RID()
	value.changed.connect(_texture_changed)


func _texture_changed() -> void:
	_texture_epoch += 1
	_certified = false
	# Exactly one synchronous emit_changed belongs to the held set_image/update.
	# A nested update contributes another epoch, regardless of signal order.
	if _active == 0 or _texture_epoch != _begin_texture_epoch + 1:
		invalidate()


func begin_publication(value: Texture2D, plane: Image, payload: Image, supported: bool,
		initializing: bool = false) -> int:
	if _active != 0:
		invalidate()
		return 0
	_certified = false
	if not supported or not _sources_absent or not _same_plane(plane) or not _owned_texture(value) \
			or payload == plane or not _valid_plane(payload) \
			or payload.get_size() != _extent or payload.get_format() != _format:
		invalidate()
		return 0
	if initializing:
		if value.get_width() != 0 or value.get_height() != 0:
			invalidate()
			return 0
	elif not _texture_shape(value):
		invalidate()
		return 0
	elif not _known_texture(value):
		invalidate()
		return 0
	_expected_bytes = payload.get_data()
	_payload = weakref(payload)
	# Revalidate the actual immutable upload too. A foreign CPU-image edit is
	# not an admitted patch and cannot hide behind a previously absent plane.
	if plane.get_data() != _expected_bytes or not _no_seed(payload):
		_expected_bytes.clear()
		_payload = null
		invalidate()
		return 0
	_watch(value as ImageTexture)
	_serial += 1
	_active = _serial
	_begin_texture_epoch = _texture_epoch
	_begin_plane_epoch = _plane_epoch
	_poisoned = false
	_initializing = initializing
	return _active


func finish_publication(token: int, value: Texture2D, plane: Image, supported: bool) -> bool:
	if token == 0: return false
	if token != _active:
		invalidate()
		return false
	var payload: Image = _payload.get_ref() as Image if _payload != null else null
	var accepted: bool = supported and not _poisoned and _sources_absent \
		and _plane_epoch == _begin_plane_epoch and _texture_epoch == _begin_texture_epoch + 1 \
		and _texture != null and _texture.get_ref() == value and _same_plane(plane) \
		and _texture_shape(value) and plane.get_data() == _expected_bytes \
		and _valid_plane(payload) and payload != plane and payload.get_size() == _extent \
		and payload.get_format() == _format and payload.get_data() == _expected_bytes
	_active = 0
	_expected_bytes.clear()
	_payload = null
	_certified = accepted
	if accepted:
		_texture_rid = value.get_rid()
		if _initializing: register_created(value as ImageTexture)
	else:
		invalidate()
	return accepted


func certified_for(value: Texture2D, plane: Image) -> bool:
	if not _certified: return false
	if _texture == null or _texture.get_ref() != value or not _same_plane(plane) \
			or not _known_texture(value) or not _texture_shape(value) or value.get_rid() != _texture_rid:
		invalidate()
		return false
	return true


func original_shader(shader: Shader) -> bool:
	if shader == null or shader.get_script() != null or shader.resource_path != TRAIL_PATH:
		invalidate()
		return false
	var code := shader.code
	if _expected_shader_code.is_empty():
		if code.sha256_text() != TRAIL_SHA256:
			invalidate()
			return false
		_expected_shader_code = code
	if code != _expected_shader_code:
		invalidate()
		return false
	return true


func palette_ignores_zero_history(shader: Shader) -> bool:
	if shader == null or shader.get_script() != null: return false
	var code := shader.code
	if _palette_shader == null or _palette_shader.get_ref() != shader or _palette_code != code:
		_palette_shader = weakref(shader)
		_palette_code = code
		_palette_accepted = code.sha256_text() in PALETTE_PROGRAMS \
			or not PaletteSelector.material_domain_identity(shader).is_empty()
	return _palette_accepted
