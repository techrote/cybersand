extends RefCounted

# One owned full ImageTexture publication; never a texture/GPU readback.
# False includes unknown. Patches can revoke a complete-plane proof, not grant it.
const TRAIL_PATH := "res://shaders/material_vapour_trail.gdshader"
const TRAIL_SHA256 := "a823c6d8b0561c769006e8bd0aa873725d5e919abeeddedff5f1c8ee54314aa3"
const MAX_PIXELS := 4194304
const MAX_SOURCE_BYTES := 8388608
const PaletteSelector = preload("res://scripts/palette_shader_selector.gd")
# The exact 007 palette programs retain B's apply_vapour_trail body unchanged:
# strength zero returns before any history sample. Cache packing and the
# opt-in 006A Water-neighbour transport do not change this body.
# Source edits fail closed until this proof is renewed.
const PALETTE_PROGRAMS := [
	# Stock 318..328 joins the state looks, with louvre slats and shade glass (28 December 2026).
	# apply_vapour_trail is unchanged from district.
	"b642c0cad45649f5717975d4874ca3adb8eec50658f0b0d865b9208accfe8476", # reaction canonical
	"409f334f24f82d4e1cc6320583a09817a3d47acb60392db3272e95c5468524d0", # reaction angle_literal
	"9d611efcfc93add82aa787da965087e7902424dd254bacb28ed2aaa5fea0b0ee", # reaction angle_full_history_literal
	"ee619651ade756387b9509cb376fb4f77b0cbeb0accbb3365c108520914913de", # reaction angle_006a
	"260b32f4b5ddca1366c931419bfdc85fa65961ce520f0d889de0e047d4fd3289", # reaction angle_full_history_006a
	# Material District decodes the full material ID and adds finish families.
	# The complete apply_vapour_trail function is unchanged from rubble.
	"05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1", # district canonical
	"3da5e0d9df1ac7d195ddd4b1cf722876936c2f579c82727bc3f77e484ac494a3", # district angle_literal
	"0953b05930bf1939ea03f991eebc6087b51b8dee87836a6858271363dffef8ad", # district angle_full_history_literal
	"2ed51bd59fceb7d26c04c2b59072ad4cc6b18a780a9bb19d5303c838a97f873e", # district angle_006a
	"30859c5eac9ec5ab3dbc21082ce5a3a156b467110b1f6846e6b5fa196868a209", # district angle_full_history_006a
	# Stone is drawn as broken rock (24 December 2026). apply_vapour_trail is unchanged.
	"a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63", # rubble canonical
	"efc6c0fdcadfd6e9f8e4740fb2988e2dad0e7d1bdd2191e9e17f4f346ade44c2", # rubble angle_literal
	"162e416c57b103bb154154514ca64ee97fb70c5559509b90c4d5840c7a5e1795", # rubble angle_full_history_literal
	"78b4321fb8129ecef63f17b732f0adf94df770ff30812b243b55da50dd339d0f", # rubble angle_006a
	"d462bfb8fdfa451890ac132fa2d7f54f331935b4af9285e92d634ce8b57e9541", # rubble angle_full_history_006a
	# MATERIAL-EXPANSION-23 changes burning and adds authored looks. apply_vapour_trail is unchanged.
	"a8a48da3f14ab31a13be5e44eacbc31e73803eb172f37f1129553d62027a1939", # expansion canonical
	"2746915a3eca481c995dfb6116259a4f47d0e5fadc90c815c6ae30a1a95eaac5", # expansion angle_literal
	"b3a1d37d4d732b70a659868ebc4adbebdeacdb94b858d43f0ea8409676794a13", # expansion angle_full_history_literal
	"c77d086e16a2a7e3915e5a9b7f98042efa2335bea29b42a68fe64c03a79e3aeb", # expansion angle_006a
	"ee673ab87c2903aacf07557be75323ec6c8ccd19a90f0a8ebd566c693cefb26a", # expansion angle_full_history_006a
	# Q9 adds absorption tint and retains the exact zero-strength early return
	# in apply_vapour_trail. Registration changes no shader or sampling law.
	"919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396", # cumulative canonical
	"d1f7f3d73424e6a34e99195c8bf5781ec49edf1b33b619bff887993a6369afb2", # cumulative angle_literal
	"553bf191107e035886bbdf3db626e52127409d6040e39414f687e63623dfa8e3", # cumulative angle_full_history_literal
	"4f28b787b8cc10c11769d0a6f76dcb9bc6ae51550242d9db67a76b1343b63380", # cumulative angle_006a
	"0d74adc828094e150155de74ee135dbefa3a110059d942056d0148c75bb8e162", # cumulative angle_full_history_006a
	"250f59c5bfe619f701d3c2b0c1ff985ba15c6dbbd0e9dc58a2912ac8b377e840", # canonical
	"f5af16183b1c8e3a7639534f52496440f2d80d447c4ea2ee49b04e4dd898816b", # angle_literal
	"02605ed8c53e9cd38dabe9a11ae3f432d6b1ede45c4ee1e9877db45f450371ee", # angle_full_history_literal
	"594cde86058047c29d5dc0905a7c0545ad8d7d0aba6cef88e91928b7f637369a", # angle_006a
	"ed331b7a1cbdc7b84d388999c5de005e0952e0a3e1f808bfeedb054107121509", # angle_full_history_006a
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
# The literal conversion remains available for comparative owner evaluation.
# Old native runtimes also keep that path; no runtime is relabelled or rebuilt.
var _native_seed_scan := OS.get_environment("CYBERSAND_VAPOUR_SEED_SCAN") != "literal"
# Optional diagnostic counters only. Publication/certification state is unchanged.
var _profile_publication := OS.get_environment("CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES") == "1"
var _profile_texture_callback_usec := 0
var _profile_texture_callback_count := 0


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
	# The existing native helper classifies every first-channel byte in this
	# complete detached plane. Conditions are ignored, and all 256 material
	# identities are represented. It avoids allocating and converting another
	# world-sized RG8 image merely to ask whether Smoke or Steam occurs.
	# This changes only the scan: all publication ownership, immutable-payload,
	# source, shape, byte-equality and synchronous epoch checks remain below.
	if _native_seed_scan and plane.get_format() == Image.FORMAT_RG8 \
			and ClassDB.class_exists("CyberNativeCellWorld") \
			and ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain"):
		var domain: Variant = ClassDB.class_call_static("CyberNativeCellWorld", "presentation_material_domain",
			plane.get_data(), plane.get_size(), 2)
		if domain is PackedByteArray and domain.size() == 32:
			return (domain[0] & (1 << 4)) == 0 and (domain[2] & (1 << 6)) == 0
	# R8 needs no conversion. It and unavailable/refused native helpers keep
	# the exact original scan.
	return _no_seed_literal(plane)


func _no_seed_literal(plane: Image) -> bool:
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
	var profile_started := Time.get_ticks_usec() if _profile_publication else 0
	_texture_epoch += 1
	_certified = false
	# Exactly one synchronous emit_changed belongs to the held set_image/update.
	# A nested update contributes another epoch, regardless of signal order.
	if _active == 0 or _texture_epoch != _begin_texture_epoch + 1:
		invalidate()
	if _profile_publication:
		_profile_texture_callback_usec += Time.get_ticks_usec() - profile_started
		_profile_texture_callback_count += 1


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
