extends "res://tests/probe_foundation_palette_prepass.gd"
## Additive live body controls; original strict rows and reference stay intact.
const BODY_REFERENCE_SHA256 := "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
const BODY_REFERENCE_SOURCE := "c877383205797aab4408250f6c942867d93e702b"
const BODY_WORLD := Vector2i(64, 48)
const BODY_ABSENT := Vector4(-1000.0, -1000.0, 8.0, 14.0)

func body_float32(bits: int) -> float:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, bits)
	return bytes.decode_float(0)

func body_float32_bits(value: float) -> int:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_float(0, value)
	return bytes.decode_u32(0)

func body_target(shader: Shader) -> Dictionary:
	var value: Dictionary = make_target()
	value.viewport.size = BODY_WORLD
	value.background.size = Vector2(BODY_WORLD)
	value.drawable.size = Vector2(BODY_WORLD)
	value.material.shader = shader
	return value

func body_configuration(target: Dictionary, row: Dictionary, adverse: bool) -> Dictionary:
	configure(target, {"view": Vector2(BODY_WORLD), "time": 3.25,
		"player": Vector2(-1000.0, -1000.0), "transparent": true})
	var material: ShaderMaterial = target.material
	material.set_shader_parameter("world_size_px", Vector2(BODY_WORLD))
	material.set_shader_parameter("vapour_trail_size_px", Vector2(BODY_WORLD))
	material.set_shader_parameter("vapour_trail_strength", 0.0)
	material.set_shader_parameter("rigid_body_colour",
		Color(0.125, 1.75, 0.25, 1.0) if adverse else Color(1.75, 0.25, 0.625, 1.0))
	var bodies: Array[Vector4] = [BODY_ABSENT, BODY_ABSENT, BODY_ABSENT]
	var angles: Array[float] = [0.0, 0.0, 0.0]
	if row.has("data"):
		var slot: int = row.get("slot", 0)
		bodies[slot] = row.data
		angles[slot] = row.get("rotation", 0.0)
	if row.get("all_slots", false):
		bodies = [Vector4(13.5, 12.5, 12.0, 4.0), Vector4(31.5, 22.5, 8.0, 14.0),
			Vector4(51.5, 34.5, 14.0, 6.0)]
		angles = [0.0, body_float32(0x80000000), 0.375]
	var body_bits: Array = []
	var angle_bits: Array[int] = []
	for slot: int in range(3):
		material.set_shader_parameter("rigid_body_data_%d" % slot, bodies[slot])
		material.set_shader_parameter("rigid_body_rotation_%d" % slot, angles[slot])
		body_bits.append([body_float32_bits(bodies[slot].x), body_float32_bits(bodies[slot].y),
			body_float32_bits(bodies[slot].z), body_float32_bits(bodies[slot].w)])
		angle_bits.append(body_float32_bits(angles[slot]))
	return {"data_float32_bits": body_bits, "rotation_float32_bits": angle_bits}

func body_first_frames(targets: Dictionary) -> Dictionary:
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	# Freeze all actual first frames before any diagnostic encoding draws.
	for arm: String in targets:
		targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var images := {}
	for arm: String in targets:
		images[arm] = await hdr_readback.read(targets[arm].viewport.get_texture(), BODY_WORLD)
	return images

func body_finite(frame: Image) -> bool:
	if frame == null or frame.is_empty() or frame.get_format() != Image.FORMAT_RGBAF:
		return false
	var bytes := frame.get_data()
	for offset: int in range(0, bytes.size(), 4):
		if not is_finite(bytes.decode_float(offset)):
			return false
	return true

func run() -> void:
	var reference_path := OS.get_environment("CYBERSAND_BODY_ZERO_REFERENCE")
	if DisplayServer.get_name() == "headless" or reference_path.is_empty() or not FileAccess.file_exists(reference_path):
		check(false, "actual renderer and frozen E palette required")
		quit(1)
		return
	var reference_code := FileAccess.get_file_as_string(reference_path)
	check(reference_code.sha256_text() == BODY_REFERENCE_SHA256, "frozen E palette identity")
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("BODY_ZERO_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback self-test")
	if not control.ok:
		quit(1)
		return
	var frozen := Shader.new()
	frozen.code = reference_code
	var reference: Shader = Selector.palette_for_driver(frozen, Selector.ANGLE_DRIVER_NAME)
	var candidate: Shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var targets := {"Reference": body_target(reference), "Candidate": body_target(candidate),
		"Adverse": body_target(reference)}
	var plane := Image.create(BODY_WORLD.x, BODY_WORLD.y, false, Image.FORMAT_RG8)
	plane.fill(Color(0.0, 0.0, 0.0, 1.0))
	current = ImageTexture.create_from_image(plane)
	previous = ImageTexture.create_from_image(plane)
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(BODY_WORLD.x, BODY_WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.0, 0.0, 0.0, 1.0))
	trail = ImageTexture.create_from_image(trail_image)
	var body_rows: Array[Dictionary] = [
		{"name": "default_absent", "visible": false},
		{"name": "slot0_zero", "data": Vector4(16.5, 14.5, 12.0, 4.0)},
		{"name": "slot1_negative_zero", "slot": 1, "data": Vector4(28.5, 14.5, 12.0, 6.0),
			"rotation": body_float32(0x80000000)},
		{"name": "slot2_zero", "slot": 2, "data": Vector4(40.5, 28.5, 8.0, 12.0)},
		{"name": "slot0_subnormal_angle", "data": Vector4(16.5, 14.5, 12.0, 4.0),
			"rotation": body_float32(0x00000001)},
		{"name": "slot0_near_zero_angle", "data": Vector4(16.5, 14.5, 12.0, 4.0),
			"rotation": 0.00000095367431640625},
		{"name": "slot0_rotated", "data": Vector4(16.5, 14.5, 12.0, 4.0), "rotation": 0.375},
		{"name": "live_move", "data": Vector4(22.5, 18.5, 12.0, 4.0)},
		{"name": "live_resize", "data": Vector4(22.5, 18.5, 20.0, 10.0)},
		{"name": "three_live_slots", "all_slots": true},
		{"name": "lower_guard_below", "data": Vector4(20.500003814697266, 20.500003814697266, 2.0, 2.0)},
		{"name": "lower_guard_exact", "data": Vector4(20.5, 20.5, 2.0, 2.0)},
		{"name": "lower_guard_above", "data": Vector4(20.499996185302734, 20.499996185302734, 2.0, 2.0)},
		{"name": "inclusive_size_below", "data": Vector4(20.5, 20.5, 1.999, 1.999)},
		{"name": "upper_guard_below", "slot": 1,
			"data": Vector4(-1048575.25, -1048575.25, 2097151.5, 2097151.5)},
		{"name": "upper_guard_exact", "slot": 1,
			"data": Vector4(-1048575.5, -1048575.5, 2097152.0, 2097152.0)},
		{"name": "upper_guard_above", "slot": 1,
			"data": Vector4(-1048575.75, -1048575.75, 2097152.5, 2097152.5)},
		{"name": "negative_upper_guard", "slot": 2,
			"data": Vector4(1048576.5, 1048576.5, 2097152.0, 2097152.0)},
		{"name": "negative_size", "data": Vector4(20.5, 20.5, -2.0, 2.0), "visible": false},
		{"name": "infinite_width", "slot": 2, "data": Vector4(20.5, 20.5, INF, 6.0)},
		{"name": "nan_width", "data": Vector4(20.5, 20.5, body_float32(0x7fc00001), 6.0), "visible": false},
		{"name": "infinite_position", "data": Vector4(INF, INF, 8.0, 6.0), "visible": false},
		{"name": "restore_absent", "visible": false},
	]
	var reference_hashes := {}
	var visible_controls := 0
	for row: Dictionary in body_rows:
		var inputs := {}
		for arm: String in targets:
			inputs = body_configuration(targets[arm], row, arm == "Adverse")
		var first: Dictionary = await body_first_frames(targets)
		var first_metrics: Dictionary = difference(first.Reference, first.Candidate)
		var adverse_changed: bool = digest(first.Reference) != digest(first.Adverse)
		var visible: bool = row.get("visible", true)
		check(adverse_changed == visible, "actual body-colour control: " + str(row.name))
		if adverse_changed:
			visible_controls += 1
		var a: Dictionary = await capture(targets.Reference, 1)
		var b: Dictionary = await capture(targets.Candidate, 1)
		var steady_metrics: Dictionary = difference(a.image, b.image)
		check(first_metrics.get("exact", false), "exact first-returned body frame: " + str(row.name))
		check(steady_metrics.get("exact", false), "exact steady body frame: " + str(row.name))
		check(digest(first.Reference) == digest(a.image) and digest(first.Candidate) == digest(b.image),
			"live body change reaches the actual first frame: " + str(row.name))
		check(body_finite(first.Reference) and body_finite(first.Candidate)
			and body_finite(a.image) and body_finite(b.image), "finite HDR body output: " + str(row.name))
		if not first_metrics.get("exact", false):
			retain_failure(str(row.name) + "-body-first", first.Reference, first.Candidate, first_metrics)
		if not steady_metrics.get("exact", false):
			retain_failure(str(row.name) + "-body-steady", a.image, b.image, steady_metrics)
		reference_hashes[row.name] = digest(a.image)
		print("BODY_ZERO_INPUT_ROW ", JSON.stringify({"name": row.name, "inputs": inputs,
			"first": first_metrics, "steady": steady_metrics, "adverse_changed": adverse_changed,
			"expected_visible": visible, "reference_first_sha256": digest(first.Reference),
			"candidate_first_sha256": digest(first.Candidate), "reference_steady_sha256": digest(a.image),
			"candidate_steady_sha256": digest(b.image), "finite": body_finite(a.image) and body_finite(b.image)}))
	check(reference_hashes.default_absent == reference_hashes.restore_absent, "all three body bindings restore")
	check(reference_hashes.slot0_zero != reference_hashes.slot0_rotated, "live rotation changes coverage")
	check(reference_hashes.slot0_zero != reference_hashes.live_move, "live position changes coverage")
	check(reference_hashes.live_move != reference_hashes.live_resize, "live size changes coverage")
	check(reference_hashes.lower_guard_exact != reference_hashes.inclusive_size_below,
		"closed body edge distinguishes the smaller custom size")
	print("BODY_ZERO_INPUTS ", JSON.stringify({"rows": body_rows.size(), "failures": failures,
		"visible_adverse_controls": visible_controls, "reference_source": BODY_REFERENCE_SOURCE,
		"reference_sha256": BODY_REFERENCE_SHA256, "candidate_sha256": Palette.code.sha256_text(),
		"reference_variant_sha256": reference.code.sha256_text(), "candidate_variant_sha256": candidate.code.sha256_text(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(), "forced_angle_path": true,
		"readback": "lossless_rgba16f_via_packed_rgba8", "physical_acceptance": false,
		"scope": "Additive same-renderer body coverage and actual first-returned HDR frames; no performance or application admission"}))
	quit(0 if failures == 0 else 1)
