extends "res://tests/probe_foundation_emission_hotpath.gd"
## Additive first-frame HDR controls for live Empty-row input reuse.
## The original emission population and its frozen oracle remain unchanged.
const REFERENCE_SHA256 := "35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d"
const REFERENCE_SOURCE := "3eaefc2ce57816832a5d9854bb4e7adf1126b1f3"
const SMALL_WORLD := Vector2i(96, 64)
const SMALL_OUTPUT := Vector2i(48, 32)

func small_target(shader: Shader) -> Dictionary:
	var value: Dictionary = target(shader)
	value.viewport.size = SMALL_OUTPUT
	value.viewport.get_child(0).size = Vector2(SMALL_OUTPUT)
	return value

func float32(bits: int) -> float:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, bits)
	return bytes.decode_float(0)

func small_plane(luminous: bool) -> Image:
	var result := Image.create(SMALL_WORLD.x, SMALL_WORLD.y, false, Image.FORMAT_RG8)
	for y: int in range(SMALL_WORLD.y):
		for x: int in range(SMALL_WORLD.x):
			var id := 172 if luminous and x >= SMALL_WORLD.x / 2 else 0
			var conditions: Array[int] = [0, 1, 127, 254, 255]
			result.set_pixel(x, y, Color(id / 255.0, conditions[(x + y) % conditions.size()] / 255.0, 0, 1))
	return result

func edited_program(original: Image, kind: String) -> Image:
	var value: Image = original.duplicate()
	if kind == "default":
		return value
	# Finite HDR emission makes every live Empty-row edit observable.
	value.set_pixel(1, 0, Color(0.0, 1.0, 0.25, 0.75))
	value.set_pixel(2, 0, Color(1.0, 1.0, 0.35, 1.75))
	value.set_pixel(3, 0, Color(1.25, 0.7, 2.5, 0.0))
	if kind == "curve":
		value.set_pixel(1, 0, Color(0.125, 0.875, 0.25, 0.75))
	elif kind == "flair":
		value.set_pixel(3, 0, Color(1.25, 0.7, 2.5, 27.0))
	elif kind == "replacement":
		value.set_pixel(2, 0, Color(1.0, 1.0, 0.125, 2.25))
		value.set_pixel(3, 0, Color(0.625, 2.75, 0.3125, 28.0))
	elif kind == "negative_zero":
		var negative_zero := float32(0x80000000)
		value.set_pixel(1, 0, Color(negative_zero, 1.0, 0.25, 0.75))
		value.set_pixel(2, 0, Color(1.0, 1.0, negative_zero, negative_zero))
		value.set_pixel(3, 0, Color(negative_zero, negative_zero, negative_zero, 0.0))
	elif kind == "nonfinite_unused":
		# These source components do not enter emission arithmetic. Their raw
		# payload is transported, while the compared framebuffer stays finite.
		value.set_pixel(1, 0, Color(0.0, 1.0, float32(0x7fc00001), INF))
		value.set_pixel(2, 0, Color(-INF, float32(0x7fc00002), 0.35, 1.75))
	elif kind == "infinite_curve_edge":
		# A normalized finite condition divided by the +infinite upper edge
		# produces zero response; record actual finite output on this renderer.
		value.set_pixel(1, 0, Color(0.0, INF, 0.25, 0.75))
	# Keep the non-Empty luminous control explicitly active and editable.
	value.set_pixel(2, 172, Color(1.0, 1.0, 1.125, 2.5))
	value.set_pixel(3, 172, Color(0.375, 1.75, 2.25, 41.0))
	if kind == "wrong_size":
		value.resize(8, 512, Image.INTERPOLATE_NEAREST)
	return value

func finite_frame(frame: Image) -> bool:
	if frame == null:
		return false
	var bytes := frame.get_data()
	for offset: int in range(0, bytes.size(), 4):
		if not is_finite(bytes.decode_float(offset)):
			return false
	return true

func run() -> void:
	var path := OS.get_environment("CYBERSAND_EMPTY_EMISSION_REFERENCE")
	if path.is_empty():
		path = OS.get_environment("CYBERSAND_FOUNDATION_F4_EMISSION")
	if DisplayServer.get_name() == "headless" or path.is_empty() or not FileAccess.file_exists(path):
		check(false, "display and exact B emission reference required")
		quit(1)
		return
	var reference_code := FileAccess.get_file_as_string(path)
	check(reference_code.sha256_text() == REFERENCE_SHA256, "frozen B emission source identity")
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var readback_control: Dictionary = await hdr_readback.self_test()
	print("EMPTY_EMISSION_HDR_READBACK_CONTROL ", JSON.stringify(readback_control))
	check(readback_control.ok, "lossless HDR readback round trip")
	if not readback_control.ok:
		quit(1)
		return
	var reference := Shader.new()
	reference.code = reference_code
	var targets := {"reference": small_target(reference), "candidate": small_target(Candidate)}
	var original: Image = Appearance.create_program_image()
	var program := ImageTexture.create_from_image(original)
	var plane := ImageTexture.create_from_image(small_plane(false))
	var rows: Array[Dictionary] = [
		{"name": "default_empty_extremes", "edit": "default"},
		{"name": "in_place_hdr_emission", "edit": "emission"},
		{"name": "in_place_curve", "edit": "curve"},
		{"name": "in_place_live_flair", "edit": "flair"},
		{"name": "projection_disabled", "edit": "curve", "projection": 0.0},
		{"name": "fractional_projection", "edit": "curve", "projection": 0.375},
		{"name": "negative_zero_input_bits", "edit": "negative_zero"},
		{"name": "nonfinite_unused_input_bits", "edit": "nonfinite_unused"},
		{"name": "infinite_curve_finite_result", "edit": "infinite_curve_edge"},
		{"name": "replacement_texture", "edit": "replacement", "replace": true},
		{"name": "luminous_172_mixed_samples", "edit": "flair", "luminous": true},
		{"name": "wrong_size_full_path", "edit": "wrong_size", "replace": true, "luminous": true},
		{"name": "rebind_exact_size", "edit": "curve", "replace": true, "luminous": true},
		{"name": "in_place_restore", "edit": "default"},
	]
	var reference_hashes: Dictionary = {}
	for row: Dictionary in rows:
		var inputs: Image = edited_program(original, row.edit)
		var previous_rid := program.get_rid()
		if bool(row.get("replace", false)):
			program = ImageTexture.create_from_image(inputs)
			check(program.get_rid() != previous_rid, "replacement has a new texture RID")
		else:
			program.update(inputs)
			check(program.get_rid() == previous_rid, "in-place update preserves texture RID")
		var plane_image := small_plane(bool(row.get("luminous", false)))
		plane.update(plane_image)
		for name: String in targets:
			var material: ShaderMaterial = targets[name].material
			var uniforms := {"world_texture": plane, "material_program_lut": program,
				"world_size_px": Vector2(SMALL_WORLD), "view_size_px": Vector2(SMALL_WORLD),
				"camera_origin_px": Vector2(0.375, -0.625), "condition_projection_enabled": row.get("projection", 1.0),
				"presentation_time_override": 3.375, "ambient_sources_absent": false,
				"ambient_bounds_valid": false, "sample_radius_px": 4.0}
			for key: String in uniforms:
				material.set_shader_parameter(key, uniforms[key])
		var reference_result: Dictionary = await capture(targets.reference, 1)
		var candidate_result: Dictionary = await capture(targets.candidate, 1)
		var a: Image = reference_result._frame
		var b: Image = candidate_result._frame
		check(finite_frame(a) and finite_frame(b), "finite HDR output: " + str(row.name))
		check(reference_result.sha256 == candidate_result.sha256, "exact live inputs: " + str(row.name))
		check(reference_result.first_draw_sha256 == candidate_result.first_draw_sha256,
			"exact actual first returned frame: " + str(row.name))
		reference_result.erase("_frame")
		candidate_result.erase("_frame")
		reference_hashes[row.name] = reference_result.sha256
		print("EMPTY_EMISSION_INPUT_ROW ", JSON.stringify({"name": row.name,
			"program_sha256": digest(inputs), "program_size": [inputs.get_width(), inputs.get_height()],
			"plane_sha256": digest(plane_image),
			"replaced": bool(row.get("replace", false)), "reference": reference_result,
			"candidate": candidate_result, "exact": reference_result.sha256 == candidate_result.sha256,
			"finite": finite_frame(a) and finite_frame(b)}))
	check(reference_hashes.default_empty_extremes != reference_hashes.in_place_hdr_emission,
		"live Empty emission must visibly differ from the default")
	check(reference_hashes.in_place_hdr_emission != reference_hashes.in_place_curve,
		"live Empty curve must visibly change the output")
	check(reference_hashes.in_place_curve != reference_hashes.in_place_live_flair,
		"live Empty flair must visibly change the output")
	check(reference_hashes.in_place_live_flair != reference_hashes.luminous_172_mixed_samples,
		"the non-Empty luminous control must visibly change the output")
	check(reference_hashes.default_empty_extremes == reference_hashes.in_place_restore,
		"in-place restoration must return the original Empty output")
	print("EMPTY_EMISSION_INPUTS ", JSON.stringify({"failures": failures, "rows": rows.size(),
		"reference_source": REFERENCE_SOURCE, "reference_sha256": REFERENCE_SHA256,
		"candidate_sha256": Candidate.code.sha256_text(), "renderer": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8", "physical_acceptance": false,
		"scope": "Additive same-renderer live-input and first-returned-frame controls; no performance or application admission"}))
	quit(0 if failures == 0 else 1)
