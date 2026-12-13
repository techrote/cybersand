extends SceneTree

# The ordinary author/reopen fixture separately exercises actual displayed
# Strata. These source controls protect its narrow private shader adapter and
# preserve the retained offscreen writer while accepting both known layouts.
const Presentation = preload("res://scripts/depth/workbench_strata_presentation.gd")
var checks := 0
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("STRATA_PLAY_OPACITY_SEAM: " + label)

func shader(code: String) -> Shader:
	var value := Shader.new()
	value.code = code
	return value

func _initialize() -> void:
	var canonical: Shader = load("res://shaders/material_palette.gdshader")
	var before: String = canonical.code
	var output := "COLOR = colour;"
	var replacement := "COLOR = vec4(colour.rgb, colour.a * strata_play_opacity);"
	var declaration := "shader_type canvas_item;\nuniform float strata_play_opacity : hint_range(0.0, 1.0) = 1.0;"
	var display := "\t} else {\n\t\tCOLOR = colour;\n\t}\n\t}\n}\n"
	check(before.count(output) == 2 and before.ends_with(display), "retained 008 palette has writer and terminal display outputs")
	var adapted: String = Presentation._play_variant_code(canonical)
	check(not adapted.is_empty(), "retained 008 palette is admitted")
	check(adapted == before.replace("shader_type canvas_item;", declaration).replace(display, display.replace(output,replacement)),
		"only the opacity uniform and terminal display alpha change")
	check(canonical.code == before, "canonical shared shader stays byte-identical")
	check(adapted.count(output) == 1 and adapted.count(replacement) == 1,
		"one raw cache writer remains and only one display output is scaled")
	check(adapted.contains("\t\tCOLOR = colour;\n#else\n\t\tCOLOR = int(cache_storage_pixel.x) % 2 == 0"),
		"RGBA and paired offscreen payloads remain literal")
	var variant: Shader = Presentation._play_variant(canonical)
	check(variant != null and Presentation._play_source(variant) == canonical, "private variant retains validated source identity")
	check(Presentation._play_variant_code(variant).is_empty(), "private variant cannot be wrapped twice")
	# Reconstruct the earlier single-display layout by removing only the two
	# retained RGBA preprocessor additions. This is an adapter-layout control,
	# not a claim to execute a historical whole-product shader.
	var render_start := "#ifdef CYBER_RGBA_CACHE_WRITE\nrender_mode unshaded, blend_disabled;\n#else\nrender_mode unshaded;\n#endif"
	var writer_start := before.find("#ifdef CYBER_RGBA_CACHE_WRITE",before.find("void fragment()"))
	var writer_else := before.find("#else\n",writer_start)
	var writer_end := before.find("#endif\n",writer_else)
	check(writer_start >= 0 and writer_else > writer_start and writer_end > writer_else,
		"retained RGBA writer has its bounded conditional layout")
	var legacy := before.substr(0,writer_start) + before.substr(writer_else+6,writer_end-writer_else-6) + before.substr(writer_end+7)
	legacy = legacy.replace(render_start,"render_mode unshaded;")
	check(legacy.count(output) == 1 and not legacy.contains("#ifdef CYBER_RGBA_CACHE_WRITE"), "earlier layout has a single final output")
	check(Presentation._play_variant_code(shader(legacy)) == legacy.replace("shader_type canvas_item;",declaration).replace(output,replacement),
		"earlier single-output adapter remains supported")
	check(Presentation._play_variant_code(shader(before.replace("\t\tCOLOR = colour;\n#else", "\t\tCOLOR = vec4(colour.rgb,1.0);\n#else"))).is_empty(),
		"an altered RGBA writer refuses instead of falling through to the legacy route")
	check(Presentation._play_variant_code(shader(before.replace(display,"\tCOLOR = colour;\n"+display))).is_empty(),
		"an unexpected extra output refuses")
	check(Presentation._play_variant_code(shader(before+"// unknown trailing structure\n")).is_empty(),
		"an unknown terminal shader structure refuses")
	check(Presentation._play_variant_code(shader(before.replace("shader_type canvas_item;",declaration))).is_empty(),
		"an unregistered existing opacity owner refuses")
	print("STRATA_PLAY_OPACITY_SEAM ",JSON.stringify({"checks":checks,"failures":failures,"canonical_sha256":before.sha256_text(),
		"scope":"exact old/new private adapter structure; ordinary graphical execution is separately required"}))
	quit(0 if failures.is_empty() else 1)
