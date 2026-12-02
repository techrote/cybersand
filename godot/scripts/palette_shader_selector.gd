class_name CyberPaletteShader
extends RefCounted

# ANGLE compiles GL shaders through D3DCompile, whose time grows faster than
# linearly with emitted code. Two inlined material_colour copies cost minutes on
# that path. WebGL2 also translates through browser/driver compilers while Godot
# reports "opengl3", so select its bounded variant explicitly. Native OpenGL
# keeps the full previous-side finish and the unmodified shader resource.
const BOUNDED_CROSSFADE_DEFINE: String = "#define CYBER_BOUNDED_CROSSFADE\n"
const WEB_CROSSFADE_DEFINE: String = "#define CYBER_WEB_PALETTE\n" + BOUNDED_CROSSFADE_DEFINE
const ANGLE_DRIVER_NAME: String = "opengl3_angle"
const WEB_DRIVER_NAME: String = "webgl2"
const EFFICIENT_DEFINE: String = "#define CYBER_EFFICIENT_PALETTE\n"
const QUALITY_SETTING: String = "cybersand/material_presentation_quality"
const SOURCE_META: StringName = &"cyber_palette_source"

static var _bounded_by_source: Dictionary = {}
static var _web_query_read: bool = false


static func requested_quality() -> String:
	if OS.has_feature("web") and not _web_query_read:
		_web_query_read = true
		var requested: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('render_quality')")
		if requested is String and requested in ["detailed", "efficient"]:
			ProjectSettings.set_setting(QUALITY_SETTING, requested)
	# Software WebGL implementations measured multi-second input stalls with
	# the full finish. Keep the explicit shared choice, but start browsers in
	# the bounded appearance mode. The accepted desktop default is unchanged.
	var default_quality: String = "efficient" if OS.has_feature("web") else "detailed"
	var selected: String = str(ProjectSettings.get_setting(QUALITY_SETTING, default_quality))
	return selected if selected in ["detailed", "efficient"] else default_quality


static func set_quality(quality: String) -> bool:
	if quality not in ["detailed", "efficient"]: return false
	ProjectSettings.set_setting(QUALITY_SETTING, quality)
	return true


static func uses_bounded_crossfade(driver_name: String = "") -> bool:
	if driver_name.is_empty():
		driver_name = RenderingServer.get_current_rendering_driver_name()
	return driver_name == ANGLE_DRIVER_NAME or driver_name == WEB_DRIVER_NAME


static func for_current_renderer(palette: Shader) -> Shader:
	return palette_for_driver(palette, WEB_DRIVER_NAME if OS.has_feature("web")
		else RenderingServer.get_current_rendering_driver_name(), requested_quality())


static func palette_for_driver(palette: Shader, driver_name: String, quality: String = "detailed") -> Shader:
	# Main's scene material is shared across instances, so a recreated Main can
	# pass in the variant it already selected. Always resolve from the source.
	var source: Shader = source_shader(palette)
	var efficient: bool = quality == "efficient"
	if not uses_bounded_crossfade(driver_name) and not efficient:
		return source
	# One shared Shader per source keeps every consumer on one compiled program.
	# Keep one current entry per source resource, including during live editing.
	# The code comparison below invalidates source revisions without retaining
	# a compiled variant for every old revision of that same resource.
	var key: String = "%s:%s:%s" % [source.get_instance_id(), driver_name, "efficient" if efficient else "detailed"]
	var prefix: String = EFFICIENT_DEFINE if efficient else ""
	if uses_bounded_crossfade(driver_name):
		prefix += WEB_CROSSFADE_DEFINE if driver_name == WEB_DRIVER_NAME else BOUNDED_CROSSFADE_DEFINE
	var expected_code: String = prefix + source.code
	var bounded: Shader = _bounded_by_source.get(key) as Shader
	# A shader resource may be edited/reloaded in the editor. Neither a stale
	# source nor a caller-mutated variant may silently reuse old compiled bytes.
	if bounded == null or bounded.code != expected_code:
		bounded = Shader.new()
		bounded.code = expected_code
		bounded.set_meta(SOURCE_META, source)
		_bounded_by_source[key] = bounded
	return bounded


static func source_shader(palette: Shader) -> Shader:
	return palette.get_meta(SOURCE_META, palette) as Shader


# Diagnostic hashes depend only on exact code bytes. Keep two current snapshots
# without retaining any Shader or body identity. File contents are always read
# fresh below, so editor changes and mutable user:// paths remain observable.
static var _provenance_digest_cache: Array[Dictionary] = []


static func _provenance_code_sha256(code: String) -> String:
	for entry: Dictionary in _provenance_digest_cache:
		if entry.code == code: return str(entry.sha256)
	var digest: String = code.sha256_text()
	if _provenance_digest_cache.size() == 2: _provenance_digest_cache.pop_front()
	_provenance_digest_cache.append({"code":code,"sha256":digest})
	return digest


static func provenance(palette: Shader) -> Dictionary:
	var source: Shader = source_shader(palette)
	var efficient: bool = palette.code.begins_with(EFFICIENT_DEFINE)
	var code: String = palette.code.trim_prefix(EFFICIENT_DEFINE) if efficient else palette.code
	var web_bounded: bool = code.begins_with(WEB_CROSSFADE_DEFINE)
	var bounded: bool = web_bounded or code.begins_with(BOUNDED_CROSSFADE_DEFINE)
	var prefix: String = EFFICIENT_DEFINE if efficient else ""
	if bounded: prefix += WEB_CROSSFADE_DEFINE if web_bounded else BOUNDED_CROSSFADE_DEFINE
	var expected: String = prefix + source.code
	var file_hash: String = FileAccess.get_sha256(source.resource_path) if not source.resource_path.is_empty() else ""
	var source_hash: String = _provenance_code_sha256(source.code)
	var variant_hash: String = _provenance_code_sha256(palette.code)
	return {
		"source_path":source.resource_path,
		"source_sha256":source_hash,
		"source_file_sha256":file_hash,
		"source_file_bound":not file_hash.is_empty() and file_hash == source_hash,
		"variant_sha256":variant_hash,
		"variant":("web_bounded_crossfade" if web_bounded else ("angle_bounded_crossfade" if bounded else "full_crossfade"))
			+ ("_efficient" if efficient else ""),
		"quality":"efficient" if efficient else "detailed",
		"procedural_finishes":not efficient,
		"source_bound":palette.code == expected,
	}
