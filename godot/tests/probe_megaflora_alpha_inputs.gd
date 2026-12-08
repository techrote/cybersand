extends SceneTree
## Additive exact input-dependency proof, independent of original106/212.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const REFERENCE_SOURCE := "42a4b55a0b338343828af2b3d6aa4424dd03cacb"
const REFERENCE_SHA := "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
const OUTPUT := Vector2i(512, 62)
const LOGICAL_SAMPLES := 31 * 256
const ROWS := ["authored", "live_alpha", "custom_flair_hdr", "reversed_curve", "equal_curve", "nonfinite_dead_rgb", "nonfinite_alpha_curve"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("MEGA_ALPHA_INPUTS: " + message)

func bits_shader(code: String, adverse: bool) -> Shader:
	var cut := code.find("void fragment() {\n")
	check(cut > 0 and code.count("void fragment() {\n") == 1, "unique original fragment")
	var rewritten := code.substr(0, cut).replace("render_mode unshaded;", "render_mode unshaded, blend_disabled;")
	rewritten += "void fragment() {\n"
	rewritten += " int physical_index = int(floor(UV.y * 62.0)) * 512 + int(floor(UV.x * 512.0));\n"
	rewritten += " int sample_index = physical_index / 4;\n"
	rewritten += " int component = physical_index % 4;\n"
	rewritten += " int material_id = 167 + sample_index / 256;\n"
	rewritten += " float condition = float(sample_index % 256) / 255.0;\n"
	rewritten += " vec2 world_pixel = vec2(float(sample_index % 193) - 31.0, float(sample_index / 193) - 17.0);\n"
	rewritten += " vec4 value = material_colour(material_id, condition, world_pixel, (sample_index % 2) == 1);\n"
	rewritten += " float scalar = component == 0 ? value.r : component == 1 ? value.g : component == 2 ? value.b : value.a;\n"
	rewritten += " uint bits = floatBitsToUint(scalar);\n"
	if adverse:
		rewritten += " bits = bits ^ uint(1);\n"
	rewritten += " COLOR = vec4(float(bits & uint(255)), float((bits >> uint(8)) & uint(255)), float((bits >> uint(16)) & uint(255)), float((bits >> uint(24)) & uint(255))) / 255.0;\n}\n"
	var shader := Shader.new()
	shader.code = rewritten
	return Selector.palette_for_driver(shader, Selector.ANGLE_DRIVER_NAME)

func target(shader: Shader) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = OUTPUT
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.size = Vector2(OUTPUT)
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	viewport.add_child(rect)
	return {"viewport":viewport, "material":material, "shader":shader}

func frames(targets: Dictionary) -> Dictionary:
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var result := {}
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var image: Image = targets[arm].viewport.get_texture().get_image()
		check(image != null and not image.is_empty() and image.get_format() == Image.FORMAT_RGBA8 and image.get_size() == OUTPUT,
			"literal packed float32 readback: " + arm)
		result[arm] = image.get_data() if image != null else PackedByteArray()
	return result

func comparison(values: Dictionary) -> Dictionary:
	var a: PackedByteArray = values.Reference
	var b: PackedByteArray = values.Candidate
	var c: PackedByteArray = values.Adverse
	var complete := a.size() == LOGICAL_SAMPLES * 16 and b.size() == a.size() and c.size() == a.size()
	var mismatch := 0
	var adverse := 0
	if complete:
		for offset: int in range(0, a.size(), 4):
			var expected := a.decode_u32(offset)
			if b.decode_u32(offset) != expected: mismatch += 1
			if c.decode_u32(offset) == (expected ^ 1): adverse += 1
	return {"complete":complete, "float32_components":a.size() / 4, "mismatches":mismatch, "adverse_bits":adverse,
		"reference_sha256":digest(a), "candidate_sha256":digest(b)}

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func retain(name: String, phase: String, values: Dictionary) -> Dictionary:
	var directory := OS.get_environment("CYBERSAND_MEGA_ALPHA_RAW_DIR")
	check(not directory.is_empty() and DirAccess.make_dir_recursive_absolute(directory) == OK, "raw return directory")
	var paths := {}
	for arm: String in values:
		var relative := name + "-" + phase + "-" + arm + ".rgba32-bits"
		var output := FileAccess.open(directory.path_join(relative), FileAccess.WRITE)
		check(output != null, "raw returned frame retention: " + relative)
		if output != null:
			output.store_buffer(values[arm])
			output.close()
		paths[arm] = {"path":relative, "bytes":values[arm].size(), "sha256":digest(values[arm])}
	return paths

func mutate(name: String, lut: Image, program: Image) -> void:
	if name == "authored": return
	for id: int in range(167, 198):
		for x: int in range(lut.get_width()):
			var value := lut.get_pixel(x, id)
			value.a = [-0.5, 0.0, 0.125, 0.625, 1.0, 1.5][(x + id) % 6]
			if name == "nonfinite_dead_rgb":
				value.r = NAN
				value.g = INF
				value.b = -INF
			if name == "nonfinite_alpha_curve" and id % 4 == 0: value.a = NAN
			lut.set_pixel(x, id, value)
		var curve := Color(0.25, 0.75, -4.0, 8.0)
		if name == "reversed_curve": curve = Color(0.75, 0.25, -4.0, 8.0)
		if name == "equal_curve": curve = Color(0.5, 0.5, -4.0, 8.0)
		if name == "nonfinite_alpha_curve":
			curve.r = NAN if id % 3 == 0 else (-INF if id % 3 == 1 else 0.25)
			curve.g = INF if id % 3 == 2 else 0.75
		if name == "nonfinite_dead_rgb":
			curve.b = NAN
			curve.a = INF
		program.set_pixel(0, id, Color(NAN, INF, -INF, 1.0) if name == "nonfinite_dead_rgb" else Color(32.0, -64.0, 128.0, 0.75))
		program.set_pixel(1, id, curve)
		program.set_pixel(2, id, Color(0.125, 1.625, -INF if name == "nonfinite_dead_rgb" else -3.0, INF if name == "nonfinite_dead_rgb" else 9.0))
		program.set_pixel(3, id, Color(NAN, INF, -INF, float(id % 33)) if name == "nonfinite_dead_rgb" else Color(64.0, -128.0, 256.0, float(id % 33)))

func run() -> void:
	var path := OS.get_environment("CYBERSAND_MEGA_ALPHA_REFERENCE")
	check(DisplayServer.get_name() != "headless" and FileAccess.file_exists(path), "actual renderer and frozen G source")
	if failures:
		quit(1)
		return
	var frozen := FileAccess.get_file_as_string(path)
	check(frozen.sha256_text() == REFERENCE_SHA, "authenticated independent G source")
	var targets := {"Reference":target(bits_shader(frozen, false)), "Candidate":target(bits_shader(Palette.code, false)), "Adverse":target(bits_shader(frozen, true))}
	var palette_texture := Appearance.create_texture()
	var baseline_lut := palette_texture.get_image()
	baseline_lut.convert(Image.FORMAT_RGBAF)
	var baseline_program := Appearance.create_program_image()
	baseline_program.convert(Image.FORMAT_RGBAF)
	var live_lut := ImageTexture.create_from_image(baseline_lut)
	var live_program := ImageTexture.create_from_image(baseline_program)
	for arm: String in targets:
		targets[arm].material.set_shader_parameter("material_lut", live_lut)
		targets[arm].material.set_shader_parameter("material_lut_size", Vector2(baseline_lut.get_size()))
		targets[arm].material.set_shader_parameter("material_program_lut", live_program)
		targets[arm].material.set_shader_parameter("presentation_time_override", 1.625)
	for name: String in ROWS:
		var lut := baseline_lut.duplicate()
		var program := baseline_program.duplicate()
		mutate(name, lut, program)
		live_lut.update(lut)
		live_program.update(program)
		var first_values := await frames(targets)
		var first := comparison(first_values)
		first["raw"] = retain(name, "first", first_values)
		var steady_values := await frames(targets)
		var steady := comparison(steady_values)
		steady["raw"] = retain(name, "steady", steady_values)
		for value: Dictionary in [first, steady]:
			check(value.complete and value.mismatches == 0 and value.adverse_bits == LOGICAL_SAMPLES * 4,
				"all31 IDs x256 conditions, exact RGBA32 and one-bit adverse: " + name)
		check(first.reference_sha256 == steady.reference_sha256, "first/steady identity: " + name)
		print("MEGA_ALPHA_INPUTS_ROW ", JSON.stringify({"name":name, "first":first, "steady":steady}))
	print("MEGA_ALPHA_INPUTS_RESULT ", JSON.stringify({"rows":ROWS.size(), "logical_samples_per_row":LOGICAL_SAMPLES,
		"float32_components_per_row":LOGICAL_SAMPLES * 4, "failures":failures,
		"reference_source":REFERENCE_SOURCE, "reference_sha256":REFERENCE_SHA,
		"candidate_sha256":Palette.code.sha256_text(), "driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_video_adapter_name(), "physical_acceptance":false, "performance_qualified":false}))
	quit(0 if failures == 0 else 1)
