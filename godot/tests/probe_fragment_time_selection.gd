extends SceneTree
## Additive exact scalar transport; original whole-palette controls stay intact.
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const REFERENCE_SHA := "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
const REFERENCE_SOURCE := "c877383205797aab4408250f6c942867d93e702b"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FRAGMENT_TIME: " + message)

func from_bits(bits: int) -> float:
	var data := PackedByteArray()
	data.resize(4)
	data.encode_u32(0, bits)
	return data.decode_float(0)

func scalar_shader(code: String, adverse: bool) -> Shader:
	# Keep every original helper and the candidate's exact entry assignment.
	# Only this diagnostic replaces the final output with an RGBA8 bit encoder.
	var beginning := code.find("void fragment() {\n")
	var first_original := code.find("\tbool inside_view;", beginning)
	check(beginning > 0 and first_original > beginning, "exact fragment entry shape")
	var rewritten := code.substr(0, first_original)
	rewritten = rewritten.replace("render_mode unshaded;", "render_mode unshaded, blend_disabled;")
	rewritten += "\tuint bits = floatBitsToUint(presentation_time());\n"
	if adverse:
		rewritten += "\tbits = bits ^ uint(1);\n"
	rewritten += "\tCOLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)), float((bits >> uint(16)) & uint(255)), float((bits >> uint(24)) & uint(255))) / 255.0;\n}\n"
	var shader := Shader.new()
	shader.code = rewritten
	return Selector.palette_for_driver(shader, Selector.ANGLE_DRIVER_NAME)

func target(shader: Shader) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2, 2)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	viewport.add_child(rect)
	return {"viewport": viewport, "material": material, "shader": shader}

func frames(targets: Dictionary) -> Dictionary:
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var values := {}
	for arm: String in targets:
		var image: Image = targets[arm].viewport.get_texture().get_image()
		check(image != null and not image.is_empty(), "actual returned scalar image")
		if image == null or image.is_empty():
			values[arm] = -1
			continue
		check(image.get_format() == Image.FORMAT_RGBA8 and image.get_size() == Vector2i(2, 2), "literal RGBA8 scalar transport")
		var bytes := image.get_data()
		var bits := bytes.decode_u32(0)
		for pixel: int in range(1, 4):
			check(bytes.decode_u32(pixel * 4) == bits, "uniform scalar reaches every fragment")
		values[arm] = bits
	return values

func run() -> void:
	var path := OS.get_environment("CYBERSAND_FRAGMENT_TIME_REFERENCE")
	check(DisplayServer.get_name() != "headless" and FileAccess.file_exists(path), "actual renderer and frozen E source")
	if failures:
		quit(1)
		return
	var frozen := FileAccess.get_file_as_string(path)
	check(frozen.sha256_text() == REFERENCE_SHA, "frozen E reference identity")
	check(Palette.code.count("fragment_presentation_time = presentation_time_override >= 0.0 ? presentation_time_override : TIME;") == 1,
		"candidate retains exactly one original entry ternary")
	if failures:
		quit(1)
		return
	var targets := {"Reference": target(scalar_shader(frozen, false)),
		"Candidate": target(scalar_shader(Palette.code, false)), "Adverse": target(scalar_shader(frozen, true))}
	var rows: Array[Dictionary] = [
		{"name": "engine_time", "bits": 0xbf800000},
		{"name": "positive_zero", "bits": 0x00000000, "literal": true},
		{"name": "negative_zero", "bits": 0x80000000, "literal": true},
		{"name": "positive_subnormal", "bits": 0x00000001, "literal": true},
		{"name": "positive_min_normal", "bits": 0x00800000, "literal": true},
		{"name": "positive_small", "bits": 0x33800000, "literal": true},
		{"name": "authored_phase", "bits": 0x3fa00000, "literal": true},
		{"name": "large_phase", "bits": 0x45e10000, "literal": true},
		{"name": "positive_infinity", "bits": 0x7f800000, "literal": true},
		{"name": "negative_infinity", "bits": 0xff800000},
		{"name": "nan_override", "bits": 0x7fc00001},
		{"name": "edited_phase", "bits": 0x40f00000, "literal": true},
		{"name": "restore_engine_time", "bits": 0xbf800000},
	]
	for row: Dictionary in rows:
		for arm: String in targets:
			targets[arm].material.set_shader_parameter("presentation_time_override", from_bits(row.bits))
		var first: Dictionary = await frames(targets)
		var steady: Dictionary = await frames(targets)
		for sample: Dictionary in [first, steady]:
			check(sample.Reference == sample.Candidate, "same original scalar bits: " + row.name)
			check((sample.Reference ^ 1) == sample.Adverse, "actual one-bit adverse transport: " + row.name)
			if row.get("literal", false):
				check(sample.Reference == row.bits, "live literal override: " + row.name)
			else:
				check(is_finite(from_bits(sample.Reference)) and from_bits(sample.Reference) >= 0.0,
					"fallback reads actual engine time: " + row.name)
		if not row.get("literal", false):
			check(first.Reference != steady.Reference, "live engine time advances: " + row.name)
		print("FRAGMENT_TIME_ROW ", JSON.stringify({"name": row.name, "input_bits": row.bits,
			"literal": row.get("literal", false), "first": first, "steady": steady}))
	print("FRAGMENT_TIME_RESULT ", JSON.stringify({"rows": rows.size(), "failures": failures,
		"reference_source": REFERENCE_SOURCE, "reference_sha256": REFERENCE_SHA,
		"candidate_sha256": Palette.code.sha256_text(),
		"candidate_variant_sha256": Selector.code_for_driver(Palette, Selector.ANGLE_DRIVER_NAME).sha256_text(),
		"scalar_candidate_shader_sha256": targets.Candidate.shader.code.sha256_text(),
		"scalar_reference_shader_sha256": targets.Reference.shader.code.sha256_text(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "renderer": RenderingServer.get_video_adapter_name(),
		"forced_angle_path": true, "physical_acceptance": false,
		"scope": "Additive scalar-bit transport and live controls only; original full-palette HDR and startup remain independent"}))
	quit(0 if failures == 0 else 1)
