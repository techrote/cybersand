class_name CyberPaletteShader
extends RefCounted

# ANGLE compiles GL shaders through D3DCompile, whose time grows faster than
# linearly with emitted code. Two inlined material_colour copies cost minutes on
# that path, so it alone selects the single-copy crossfade. Native OpenGL keeps
# the full previous-side finish and the unmodified shader resource.
const BOUNDED_CROSSFADE_DEFINE: String = "#define CYBER_BOUNDED_CROSSFADE\n"
const FULL_HISTORY_TRANSPORT_DEFINE: String = "#define CYBER_FULL_HISTORY_TRANSPORT\n"
const WATER_NEIGHBOUR_REUSE_DEFINE: String = "#define CYBER_WATER_NEIGHBOUR_REUSE_006A\n"
const ANGLE_DRIVER_NAME: String = "opengl3_angle"
const SOURCE_META: StringName = &"cyber_palette_source"
const MATERIAL_DOMAIN_META: StringName = &"cyber_palette_absent_families"
const CONSTRUCTION_META: StringName = &"cyber_palette_construction"
const MaterialDomain = preload("res://scripts/palette_material_domain_variant.gd")
const CompactProgram = preload("res://scripts/palette_compact_program.gd")
const MAX_MATERIAL_DOMAIN_SOURCES := 4

static var _bounded_by_source: Dictionary = {}
static var _transport_by_source: Dictionary = {}
static var _domain_by_source: Dictionary = {}
# An isolated comparison arm. The OFF shader preprocesses to the literal path.
static var water_neighbour_reuse_requested := OS.get_environment("CYBERSAND_WATER_NEIGHBOUR_REUSE_006A") == "1"


static func water_neighbour_reuse_for_driver(driver_name: String) -> bool:
	return water_neighbour_reuse_requested and uses_bounded_crossfade(driver_name)


static func _water_define(driver_name: String) -> String:
	return WATER_NEIGHBOUR_REUSE_DEFINE if water_neighbour_reuse_for_driver(driver_name) else ""


static func material_domain_for_driver(palette: Shader, driver_name: String, absent: int, construction: String = "") -> Shader:
	# Only an owned current/previous plane certificate may request this variant.
	# It has no mutable uniform that can disable a missing family. Other drivers,
	# edited resources and invalid masks retain the complete original programme.
	var source: Shader = source_shader(palette)
	if not uses_bounded_crossfade(driver_name) or absent == 0:
		return palette_for_driver(source, driver_name)
	if absent < 0 or absent >= (1 << MaterialDomain.FAMILY_COUNT) \
			or source.code.sha256_text() != MaterialDomain.SOURCE_SHA256:
		return palette_for_driver(source, driver_name)
	if construction not in ["", CompactProgram.CONSTRUCTION] or (not construction.is_empty() and absent != 30):
		return palette_for_driver(source, driver_name)
	var key := source.get_instance_id()
	if not _domain_by_source.has(key) and _domain_by_source.size() >= MAX_MATERIAL_DOMAIN_SOURCES:
		return palette_for_driver(source, driver_name)
	var entry: Dictionary = _domain_by_source.get(key, {})
	if entry.get("source") != source or entry.get("code") != source.code \
			or entry.get("water_reuse") != water_neighbour_reuse_requested:
		entry = {"source":source, "code":source.code, "variants":{}, "water_reuse":water_neighbour_reuse_requested}
		_domain_by_source[key] = entry
	# Five absent-family bits permit 31 original variants, plus one separately
	# sealed compact30 construction per exact source. This extends existing
	# source-resource custody; it is not a shader-text cache.
	var variant_key: Variant = absent if construction.is_empty() else construction + ":" + str(absent)
	var selected: Dictionary = entry.variants.get(variant_key, {})
	var variant: Shader = selected.get("shader") as Shader
	var stored_construction: Variant = variant.get_meta(CONSTRUCTION_META, "") if variant != null else null
	var construction_matches: bool = stored_construction is String and stored_construction == construction
	if variant == null or variant.code != selected.get("code", "") or source_shader(variant) != source \
			or variant.get_meta(MATERIAL_DOMAIN_META, 0) != absent \
			or not construction_matches:
		var transformed: String = MaterialDomain.transform(source.code, absent) if construction.is_empty() \
			else CompactProgram.transform(source.code, absent)
		if transformed.is_empty(): return palette_for_driver(source, driver_name)
		var expected := BOUNDED_CROSSFADE_DEFINE + _water_define(driver_name) + transformed
		variant = Shader.new()
		variant.code = expected
		variant.set_meta(SOURCE_META, source)
		variant.set_meta(MATERIAL_DOMAIN_META, absent)
		if not construction.is_empty(): variant.set_meta(CONSTRUCTION_META, construction)
		entry.variants[variant_key] = {"shader":variant, "code":expected, "sha256":expected.sha256_text()}
	return variant


static func material_domain_identity(palette: Shader) -> Dictionary:
	if palette == null or not palette.has_meta(MATERIAL_DOMAIN_META): return {}
	var absent: Variant = palette.get_meta(MATERIAL_DOMAIN_META)
	var construction: Variant = palette.get_meta(CONSTRUCTION_META, "")
	var source: Shader = source_shader(palette)
	if not absent is int or source == palette: return {}
	if not construction is String or construction not in ["", CompactProgram.CONSTRUCTION] \
			or (not construction.is_empty() and absent != 30): return {}
	var entry: Dictionary = _domain_by_source.get(source.get_instance_id(), {})
	if entry.get("source") != source or entry.get("code") != source.code \
			or entry.get("water_reuse") != water_neighbour_reuse_requested: return {}
	var variant_key: Variant = absent if construction.is_empty() else construction + ":" + str(absent)
	var selected: Dictionary = entry.variants.get(variant_key, {})
	if selected.get("shader") != palette or selected.get("code") != palette.code: return {}
	var result := {"absent_families":absent, "source":source, "source_sha256":MaterialDomain.SOURCE_SHA256,
		"water_neighbour_reuse_006a":water_neighbour_reuse_requested,
		"variant_sha256":selected.sha256}
	if not construction.is_empty(): result["construction"] = construction
	return result


static func uses_bounded_crossfade(driver_name: String = "") -> bool:
	if driver_name.is_empty():
		driver_name = RenderingServer.get_current_rendering_driver_name()
	return driver_name == ANGLE_DRIVER_NAME


static func for_current_renderer(palette: Shader) -> Shader:
	# Standalone desktop art tools package this selector without any
	# browser adapters. Resolve those scripts only on the selected path.
	if OS.has_feature("web"):
		return palette_for_driver(palette, load("res://scripts/web_presentation_policy.gd").capture().effective_driver)
	return palette_for_driver(palette, RenderingServer.get_current_rendering_driver_name())


static func palette_for_driver(palette: Shader, driver_name: String) -> Shader:
	if driver_name in ["web-balanced","web-fast"]:
		return load("res://scripts/web_palette.gd").select(source_shader(palette),driver_name == "web-fast")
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
	return BOUNDED_CROSSFADE_DEFINE + (FULL_HISTORY_TRANSPORT_DEFINE if full_history else "") \
		+ _water_define(driver_name) + source.code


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
	var domain: Dictionary = material_domain_identity(palette)
	var bounded: bool = palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE)
	var transport: bool = palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE + FULL_HISTORY_TRANSPORT_DEFINE)
	var water_reuse: bool = palette.code.begins_with(BOUNDED_CROSSFADE_DEFINE \
		+ (FULL_HISTORY_TRANSPORT_DEFINE if transport else "") + WATER_NEIGHBOUR_REUSE_DEFINE)
	var expected: String = code_for_driver(source, ANGLE_DRIVER_NAME, transport) if bounded else source.code
	var file_hash: String = FileAccess.get_sha256(source.resource_path) if not source.resource_path.is_empty() else ""
	var balanced := palette.has_meta(&"cyber_web_balanced")
	var fast := palette.has_meta(&"cyber_web_fast")
	if balanced: expected = palette.get_meta(&"cyber_web_balanced")
	if fast: expected = palette.get_meta(&"cyber_web_fast")
	var result := {
		"source_path":source.resource_path,
		"source_sha256":source.code.sha256_text(),
		"source_file_sha256":file_hash,
		"source_file_bound":not file_hash.is_empty() and file_hash == source.code.sha256_text(),
		"variant_sha256":palette.code.sha256_text(),
		# variant is the rendering contract retained by the original Main oracle.
		# Program construction is independently identified, including its hash.
		"variant":"web-fast" if fast else "web-balanced" if balanced else "angle_full_history_transport" if transport else ("angle_bounded_crossfade" if bounded else "full_crossfade"),
		"program_specialization":"material_domain" if not domain.is_empty() else "none",
		"absent_material_families":domain.get("absent_families", 0),
		"full_history_transport":transport and palette.code == expected,
		"water_neighbour_reuse_006a":water_reuse,
		"source_bound":palette.code == expected or not domain.is_empty(),
	}
	if domain.has("construction"): result["program_construction"] = domain.construction
	return result

# STRATA wrappers retain the exact selected base resource and validated opacity seam.
const STRATA_PLAY_SOURCE_META: StringName = &"strata_play_palette_source"
const PLAY_OPACITY_UNIFORM: StringName = &"strata_play_opacity"
static var _strata_opacity_variants: Dictionary = {}
const MAX_STRATA_OPACITY_VARIANTS := 36

static func strata_opacity_code(source: Shader) -> String:
	if source == null: return ""
	var output := "COLOR = colour;"
	var replacement := "COLOR = vec4(colour.rgb, colour.a * strata_play_opacity);"
	var code: String = source.code
	if not code.contains("#ifdef CYBER_RGBA_CACHE_WRITE"):
		return _opacity_variant_code(source, output, replacement)
	# The retained 008 shader also writes raw RGBA to an offscreen cache. That
	# transport output must stay untouched. Admit its exact known writer and
	# terminal display branch, rather than treating both outputs as display.
	var writer := "#ifdef CYBER_RGBA_CACHE_WRITE\n" \
		+ "\t\t// No framebuffer blend premultiplies RGB: one RGBA16F texel carries\n" \
		+ "\t\t// the same four half-float components as the literal opaque pair.\n" \
		+ "\t\tCOLOR = colour;\n#else\n" \
		+ "\t\tCOLOR = int(cache_storage_pixel.x) % 2 == 0\n" \
		+ "\t\t\t? vec4(colour.rgb, 1.0) : vec4(colour.a, 0.0, 0.0, 1.0);\n#endif\n"
	var display := "\t} else {\n\t\tCOLOR = colour;\n\t}\n\t}\n}\n"
	if code.count(output) != 2 or code.count(writer) != 1 or not code.ends_with(display):
		return ""
	return _opacity_variant_code(source, display, display.replace(output, replacement))

static func _opacity_variant_code(source: Shader, output: String, replacement: String) -> String:
	if source == null: return ""
	var code: String = source.code
	# This adapter deliberately refuses an unknown future palette seam instead
	# of editing a global shader or guessing where its final colour is produced.
	if code.count("shader_type canvas_item;") != 1 or code.count(output) != 1 \
			or code.contains(String(PLAY_OPACITY_UNIFORM)):
		return ""
	return code.replace("shader_type canvas_item;", "shader_type canvas_item;\nuniform float strata_play_opacity : hint_range(0.0, 1.0) = 1.0;").replace(
		output, replacement)

static func strata_opacity_base(palette: Shader) -> Shader:
	if palette == null or not palette.has_meta(STRATA_PLAY_SOURCE_META): return null
	var source: Variant = palette.get_meta(STRATA_PLAY_SOURCE_META)
	if not source is Shader or source == palette: return null
	# The publication guard runs before every draw. Validate the same two
	# strings cheaply instead of rebuilding a full shader for every binding.
	var entry: Dictionary = _strata_opacity_variants.get(source.get_instance_id(), {})
	if entry.get("shader") == palette:
		return source if source.code == entry.base_code and palette.code == entry.code else null
	# An active material may outlive its entry in the bounded cache.
	var expected := strata_opacity_code(source)
	return source if not expected.is_empty() and palette.code == expected else null


static func strata_opacity_for_shader(source: Shader) -> Shader:
	if source == null: return null
	var key := source.get_instance_id()
	var entry: Dictionary = _strata_opacity_variants.get(key, {})
	var selected := entry.get("shader") as Shader
	if selected != null and strata_opacity_base(selected) == source: return selected
	var code := strata_opacity_code(source)
	if code.is_empty(): return null
	# Bound the cache; live materials retain their own reference on eviction.
	if not _strata_opacity_variants.has(key) and _strata_opacity_variants.size() >= MAX_STRATA_OPACITY_VARIANTS:
		_strata_opacity_variants.erase(_strata_opacity_variants.keys()[0])
	selected = Shader.new()
	selected.code = code
	selected.set_meta(STRATA_PLAY_SOURCE_META, source)
	_strata_opacity_variants[key] = {"shader":selected, "code":code, "base_code":source.code}
	return selected
