extends SceneTree
## Existing source-transforming consumers retain one ordinary source seam.
const Palette = preload("res://shaders/material_palette.gdshader")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Strata = preload("res://scripts/depth/workbench_strata_presentation.gd")
const Scrolling = preload("res://tests/test_native_pixel_scrolling_render.gd")
const DISPLAY_OUTPUT := "\t} else {\n\t\tCOLOR = colour;\n\t}\n\t}\n}\n"
const RAW_CACHE_OUTPUT := "#ifdef CYBER_RGBA_CACHE_WRITE\n" \
	+ "\t\t// No framebuffer blend premultiplies RGB: one RGBA16F texel carries\n" \
	+ "\t\t// the same four half-float components as the literal opaque pair.\n" \
	+ "\t\tCOLOR = colour;\n#else\n" \
	+ "\t\tCOLOR = int(cache_storage_pixel.x) % 2 == 0\n" \
	+ "\t\t\t? vec4(colour.rgb, 1.0) : vec4(colour.a, 0.0, 0.0, 1.0);\n#endif\n"
var checks := 0
var failures: Array[String] = []

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message)

func _initialize() -> void:
	var original: String = Palette.code
	var ordinary: Shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var full: Shader = Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	for source: Shader in [Palette, ordinary, full]:
		var before: String = source.code
		check(before.count("void fragment() {") == 1, "one fragment in every selected source")
		check(before.count("COLOR = colour;") == 2 and before.ends_with(DISPLAY_OUTPUT)
			and before.count(RAW_CACHE_OUTPUT) == 1, "one exact Strata display seam and one unchanged raw cache writer")
		check(before.count(Scrolling.CURRENT_COORDINATES) == 1
			and before.count(Scrolling.CURRENT_COORDINATE_SCOPE) == 1,
			"unchanged scrolling control has one exact coordinate block and scope")
		var private: Shader = Strata._play_variant(source)
		check(private != null, "existing Strata adapter accepts the selected source")
		if private != null:
			check(Strata._play_source(private) == source, "Strata preserves the caller's selected resource")
			check(private.code.count("COLOR = vec4(colour.rgb, colour.a * strata_play_opacity);") == 1
				and private.code.count("COLOR = colour;") == 1
				and private.code.count(RAW_CACHE_OUTPUT) == 1
				and private.code.ends_with(DISPLAY_OUTPUT.replace("COLOR = colour;", "COLOR = vec4(colour.rgb, colour.a * strata_play_opacity);")),
				"Strata fades only the final display output and preserves the exact raw cache transport")
			var opacity_found := false
			for uniform: Dictionary in private.get_shader_uniform_list():
				if str(uniform.get("name", "")) == "strata_play_opacity": opacity_found = true
			check(opacity_found, "actual private shader exposes the opacity uniform")
			check(Strata._play_variant(private) == null, "already wrapped private source is not wrapped twice")
		check(source.code == before, "private preparation does not edit the source shader")
	# Keep the original adapter's fail-closed source guards. These are deliberate
	# unknown-source controls, not alternate shader outputs credited as correct.
	for mutation: String in ["duplicate_output", "missing_output", "duplicate_shader_type", "already_private", "changed_cache_writer", "missing_display"]:
		var unknown := Shader.new()
		if mutation == "duplicate_output": unknown.code = original + "\n// COLOR = colour;\n"
		elif mutation == "missing_output": unknown.code = original.replace("COLOR = colour;", "COLOR = vec4(0.0);")
		elif mutation == "duplicate_shader_type": unknown.code = original + "\n// shader_type canvas_item;\n"
		elif mutation == "changed_cache_writer": unknown.code = original.replace(RAW_CACHE_OUTPUT, RAW_CACHE_OUTPUT.replace("COLOR = colour;", "COLOR = vec4(0.0);"))
		elif mutation == "missing_display": unknown.code = original.replace(DISPLAY_OUTPUT, "\t}\n}\n")
		else: unknown.code = original + "\n// strata_play_opacity\n"
		check(Strata._play_variant(unknown) == null, "unchanged Strata guard rejects " + mutation)
	check(Palette.code == original, "all source-transforming consumer checks leave the palette unchanged")
	print("PALETTE_FRAGMENT_SOURCE_CONTRACT ", JSON.stringify({"checks":checks,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
