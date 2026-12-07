class_name CyberPaletteShader
extends RefCounted

# ANGLE compiles GL shaders through D3DCompile, whose time grows faster than
# linearly with emitted code. Two inlined material_colour copies cost minutes on
# that path, so it alone selects the single-copy crossfade. Native OpenGL keeps
# the full previous-side finish and the unmodified shader resource.
const BOUNDED_CROSSFADE_DEFINE: String = "#define CYBER_BOUNDED_CROSSFADE\n"
const FULL_HISTORY_TRANSPORT_DEFINE: String = "#define CYBER_FULL_HISTORY_TRANSPORT\n"
const ANGLE_DRIVER_NAME: String = "opengl3_angle"
const SOURCE_META: StringName = &"cyber_palette_source"

static var _bounded_by_source: Dictionary = {}
static var _transport_by_source: Dictionary = {}


static func uses_bounded_crossfade(driver_name: String = "") -> bool:
	if driver_name.is_empty():
		driver_name = RenderingServer.get_current_rendering_driver_name()
	return driver_name == ANGLE_DRIVER_NAME


static func for_current_renderer(palette: Shader) -> Shader:
	return palette_for_driver(palette, RenderingServer.get_current_rendering_driver_name())


static func palette_for_driver(palette: Shader, driver_name: String) -> Shader:
	return _variant_for_driver(palette, driver_name, false)


static func full_history_for_driver(palette: Shader, driver_name: String) -> Shader:
	# Explicit experimental request only. Native OpenGL already retains the
	# complete previous finish and continues using its original source resource.
	# ANGLE callers pair this transport ABI with CANONICAL_FULL_HISTORY helper.
	return _variant_for_driver(palette, driver_name, true)


static func code_for_driver(palette: Shader, driver_name: String, full_history: bool = false) -> String:
	var source: Shader = source_shader(palette)
	if not uses_bounded_crossfade(driver_name):
		return source.code
	return BOUNDED_CROSSFADE_DEFINE + (FULL_HISTORY_TRANSPORT_DEFINE if full_history else "") + source.code


static func _variant_for_driver(palette: Shader, driver_name: String, full_history: bool) -> Shader:
	# Main's scene material is shared across instances, so a recreated Main can
	# pass in the variant it already selected. Always resolve from the source.
	var source: Shader = source_shader(palette)
	if not uses_bounded_crossfade(driver_name):
		return source
	# A selected program whose caller removed/corrupted its source metadata
	# cannot be reconstructed safely. Preserve it for explicit refusal instead
	# of stacking another backend prefix or assigning a different source.
	if source == palette and palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE):
		return palette
	# One shared Shader per source/contract keeps consumers on one program.
	# Keep one current entry per source resource, including during live editing.
	# The code comparison below invalidates source revisions without retaining
	# a compiled variant for every old revision of that same resource.
	var key: int = source.get_instance_id()
	var expected_code: String = code_for_driver(source, driver_name, full_history)
	var variants: Dictionary = _transport_by_source if full_history else _bounded_by_source
	var bounded: Shader = variants.get(key) as Shader
	var bound_source: Variant = bounded.get_meta(SOURCE_META) if bounded != null and bounded.has_meta(SOURCE_META) else null
	var source_matches: bool = bound_source is Shader and (bound_source as Shader) == source
	# A shader resource may be edited/reloaded in the editor. Neither a stale
	# source nor a caller-mutated variant may silently reuse old compiled bytes.
	if bounded == null or bounded.code != expected_code or not source_matches:
		bounded = Shader.new()
		bounded.code = expected_code
		bounded.set_meta(SOURCE_META, source)
		variants[key] = bounded
	return bounded


static func source_shader(palette: Shader) -> Shader:
	var original: Variant = palette.get_meta(SOURCE_META, palette)
	return original as Shader if original is Shader else palette


static func provenance(palette: Shader) -> Dictionary:
	var source: Shader = source_shader(palette)
	var bounded: bool = palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE)
	var transport: bool = palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE + FULL_HISTORY_TRANSPORT_DEFINE)
	var expected: String = code_for_driver(source, ANGLE_DRIVER_NAME, transport) if bounded else source.code
	var file_hash: String = FileAccess.get_sha256(source.resource_path) if not source.resource_path.is_empty() else ""
	return {
		"source_path":source.resource_path,
		"source_sha256":source.code.sha256_text(),
		"source_file_sha256":file_hash,
		"source_file_bound":not file_hash.is_empty() and file_hash == source.code.sha256_text(),
		"variant_sha256":palette.code.sha256_text(),
		"variant":"angle_full_history_transport" if transport else ("angle_bounded_crossfade" if bounded else "full_crossfade"),
		"full_history_transport":transport and palette.code == expected,
		"source_bound":palette.code == expected,
	}
