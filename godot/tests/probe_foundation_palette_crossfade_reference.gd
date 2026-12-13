extends "res://tests/probe_foundation_palette_crossfade.gd"
## Packed float32 side oracle. Self-qualify against unbounded P3 on native GL
## before using this reference to assess the candidate on Windows ANGLE.
const SideReference = preload("res://tests/full_crossfade_reference.gd")

func reference_cases(smoke: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for inverse: bool in [false, true]:
		for water: int in range(3):
			for blend: float in [0.0, 0.375, 1.0]:
				if smoke and (water != 2 or blend == 1.0): continue
				result.append({"name": "transition_%s_%d_%s" % [str(inverse), water, str(blend)],
					"inverse": inverse, "water": float(water), "blend": blend})
	if not smoke:
		for blend: float in [-0.25, 1.25]:
			result.append({"name": "extrapolation_%s" % str(blend), "blend": blend, "water": 2.0})
		for kind: String in ["same_identity", "not_temporal"]:
			result.append({"name": kind, "kind": kind, "blend": 0.375})
		for phase: int in range(2):
			result.append({"name": "live_program_%d" % phase, "edit": true,
				"inverse": phase != 0, "water": 2.0, "blend": 0.375})
	return result

func make_side(shader: Shader, previous_side: bool) -> Dictionary:
	var target := make_target()
	target.viewport.size = Vector2i(OUTPUT.x * 4, OUTPUT.y)
	target.drawable.size = Vector2(target.viewport.size)
	target.material.shader = shader
	target.material.set_shader_parameter("oracle_output_size", Vector2(OUTPUT))
	target.material.set_shader_parameter("oracle_previous_side", previous_side)
	return target

func reference_frames(sides: Dictionary, outputs: Dictionary) -> Dictionary:
	for label: String in sides:
		sides[label].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	for label: String in sides:
		sides[label].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for label: String in outputs:
		outputs[label].material.set_shader_parameter("oracle_current_side", sides.Current.viewport.get_texture())
		outputs[label].material.set_shader_parameter("oracle_previous_side", sides.Previous.viewport.get_texture())
		outputs[label].material.set_shader_parameter("oracle_output_size", Vector2(OUTPUT))
		outputs[label].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	for label: String in outputs:
		outputs[label].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var images := {}
	for label: String in outputs:
		images[label] = await hdr_readback.read(outputs[label].viewport.get_texture(), OUTPUT)
	return images

func run() -> void:
	var path := OS.get_environment("CYBERSAND_FOUNDATION_FULL_PALETTE_REFERENCE")
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(path):
		check(false, "actual renderer and frozen P3 source required")
		quit(1)
		return
	var source := FileAccess.get_file_as_string(path)
	var generated: Dictionary = SideReference.generate(source)
	check(generated.error.is_empty(), generated.error)
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var self_check: bool = "--foundation-crossfade-reference-self-check" in OS.get_cmdline_user_args()
	var smoke: bool = "--foundation-crossfade-reference-smoke" in OS.get_cmdline_user_args()
	var side_shader := Shader.new()
	side_shader.code = generated.side
	var resolve_shader := Shader.new()
	resolve_shader.code = generated.resolve
	var sides := {"Current": make_side(side_shader, false), "Previous": make_side(side_shader, true)}
	var outputs := {"Reference": make_target(), "Adverse": make_target()}
	for label: String in outputs: outputs[label].material.shader = resolve_shader
	var candidate := make_target()
	if self_check:
		var frozen := Shader.new()
		frozen.code = source
		candidate.material.shader = frozen
	else:
		candidate.material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	current = ImageTexture.create_from_image(transition_plane(false, false, 0, "transition"))
	previous = ImageTexture.create_from_image(transition_plane(false, true, 0, "transition"))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var index := 0
	var adverse_rows := 0
	for row: Dictionary in reference_cases(smoke):
		var kind: String = row.get("kind", "transition")
		current.update(transition_plane(row.get("inverse", false), false, index, kind))
		previous.update(transition_plane(row.get("inverse", false), true, index, kind))
		var edited := program_image.duplicate()
		if row.get("edit", false):
			edited.set_pixel(2, 28, Color(0.125, 0.875, 0.75, 2.5))
			edited.set_pixel(3, 28, Color(1.75, 0.65, 0.25, 41))
			edited.set_pixel(2, 165, Color(0.375, 0.625, 0.25, 1.25))
		program.update(edited)
		row["time"] = 1.25 + index * 0.375
		row["camera"] = Vector2(-0.375, 0.625)
		row["native_mapping"] = true
		row["fitted"] = Vector4(0.035, 0.055, 0.905, 0.88)
		configure(candidate, row)
		for label: String in sides: configure(sides[label], row)
		for label: String in outputs: configure(outputs[label], row)
		outputs.Adverse.material.set_shader_parameter("player_colour", Color(0.125, 1.5, 0.875, 1.0))
		# Expected pixels are staged while the candidate is disabled. Inputs and
		# fixed time stay unchanged until its first and steady images are read.
		var expected: Dictionary = await reference_frames(sides, outputs)
		var before: int = Engine.get_frames_drawn()
		candidate.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		var drawn: int = Engine.get_frames_drawn() - before
		candidate.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var first: Image = await hdr_readback.read(candidate.viewport.get_texture(), OUTPUT)
		var steady: Dictionary = await capture(candidate, 1 if smoke else 3)
		var first_diff := difference(expected.Reference, first)
		var steady_diff := difference(expected.Reference, steady.image)
		var adverse: bool = expected.Reference != null and expected.Adverse != null \
			and digest(expected.Reference) != digest(expected.Adverse)
		if adverse: adverse_rows += 1
		check(drawn > 0, "candidate first image requires natural draw progression")
		check(first_diff.get("exact", false), "first reference pixels differ: " + str(row.name))
		check(steady_diff.get("exact", false), "steady reference pixels differ: " + str(row.name))
		check(adverse, "changed-player reference control must differ: " + str(row.name))
		if not first_diff.get("exact", false) and first != null and expected.Reference != null:
			retain_failure(str(row.name) + "-oracle-first", expected.Reference, first, first_diff)
		if not steady_diff.get("exact", false) and steady.image != null and expected.Reference != null:
			retain_failure(str(row.name) + "-oracle-steady", expected.Reference, steady.image, steady_diff)
		print("FOUNDATION_CROSSFADE_REFERENCE_ROW ", JSON.stringify({
			"name": row.name, "first_draw": first_diff, "steady": steady_diff,
			"adverse_control_differs": adverse, "candidate_natural_draw_delta": drawn}))
		index += 1
	check(index == (4 if smoke else 24), "complete reference case population")
	print("FOUNDATION_CROSSFADE_REFERENCE ", JSON.stringify({
		"failures": failures, "rows": index, "adverse_rows": adverse_rows,
		"self_check": self_check, "smoke_only": smoke,
		"reference_source_sha256": source.sha256_text(),
		"side_shader_sha256": side_shader.code.sha256_text(),
		"resolve_shader_sha256": resolve_shader.code.sha256_text(),
		"loaded_candidate_source_sha256": Palette.code.sha256_text(),
		"tested_shader_sha256": candidate.material.shader.code.sha256_text(),
		"forced_angle_path": not self_check,
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"side_transport": "float32_bits_in_byte_channels_of_RGBA16F",
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Staged exact reference; no performance or ordinary Main readiness claim"}))
	quit(0 if failures == 0 else 1)
