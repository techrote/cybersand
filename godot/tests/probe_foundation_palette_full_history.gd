extends "res://tests/probe_foundation_palette_crossfade_reference.gd"
## Product side targets against independently qualified float32 reference.
## Keep the established half-float cache bounds; never widen for extra passes.

var proof_output_size := OUTPUT

func make_target() -> Dictionary:
	var target: Dictionary = super.make_target()
	target.viewport.size = proof_output_size
	target.drawable.size = Vector2(proof_output_size)
	target.background.size = Vector2(proof_output_size)
	return target

func make_side(shader: Shader, previous_side: bool) -> Dictionary:
	var target := make_target()
	target.viewport.size = Vector2i(proof_output_size.x * 4, proof_output_size.y)
	target.drawable.size = Vector2(target.viewport.size)
	target.material.shader = shader
	target.material.set_shader_parameter("oracle_output_size", Vector2(proof_output_size))
	target.material.set_shader_parameter("oracle_previous_side", previous_side)
	return target

func configure(target: Dictionary, row: Dictionary) -> void:
	super.configure(target, row)
	var fitted: Vector4 = row.get("fitted", Vector4(0, 0, 1, 1))
	var origin := Vector2(fitted.x, fitted.y) * Vector2(proof_output_size)
	var pixels := Vector2(fitted.z, fitted.w) * Vector2(proof_output_size)
	var reciprocal: Vector2 = row.get("view", Vector2(WORLD)) / pixels
	var camera: Vector2 = row.get("camera", Vector2.ZERO)
	target.material.set_shader_parameter("content_screen_origin", origin)
	target.material.set_shader_parameter("content_screen_size", pixels)
	target.material.set_shader_parameter("world_zero_screen", origin - camera / reciprocal)
	target.material.set_shader_parameter("world_units_per_screen_pixel", reciprocal)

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
		outputs[label].material.set_shader_parameter("oracle_output_size", Vector2(proof_output_size))
		outputs[label].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	for label: String in outputs:
		outputs[label].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var images := {}
	for label: String in outputs:
		images[label] = await hdr_readback.read(outputs[label].viewport.get_texture(), proof_output_size)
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
	var smoke: bool = "--foundation-full-history-smoke" in OS.get_cmdline_user_args()
	var transparent: bool = "--foundation-full-history-transparent" in OS.get_cmdline_user_args()
	var wide: bool = "--foundation-full-history-wide" in OS.get_cmdline_user_args()
	if wide: proof_output_size = Vector2i(1920, 1080)
	var side_shader := Shader.new()
	side_shader.code = generated.side
	var resolve_shader := Shader.new()
	resolve_shader.code = generated.resolve
	var sides := {"Current": make_side(side_shader, false), "Previous": make_side(side_shader, true)}
	var outputs := {"Reference": make_target(), "Adverse": make_target()}
	for label: String in outputs: outputs[label].material.shader = resolve_shader
	var candidate := make_target()
	candidate.material.shader = Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var cache := Cache.new()
	cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
	cache.initialize(candidate.viewport)
	current = ImageTexture.create_from_image(transition_plane(false, false, 0, "transition"))
	previous = ImageTexture.create_from_image(transition_plane(false, true, 0, "transition"))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var cases: Array[Dictionary] = []
	for raster: bool in [false, true]:
		if wide and not raster: continue
		for entry: Dictionary in reference_cases(smoke or wide):
			if (smoke or wide) and float(entry.blend) == 0.0: continue
			var row: Dictionary = entry.duplicate(true)
			row["raster"] = raster
			row["transparent"] = transparent
			row["name"] = str(row.name) + ("_raster" if raster else "_grid")
			cases.append(row)
	var index := 0
	var adverse_rows := 0
	for row: Dictionary in cases:
		cache.disable("reference_staging")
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
		row["fitted"] = Vector4(0, 0, 1, 1) if wide else Vector4(0.035, 0.055, 0.905, 0.88)
		configure(candidate, row)
		for label: String in sides: configure(sides[label], row)
		for label: String in outputs: configure(outputs[label], row)
		outputs.Adverse.material.set_shader_parameter("player_colour", Color(0.125, 1.5, 0.875, 1.0))
		var expected: Dictionary = await reference_frames(sides, outputs)
		cache.update(candidate.material, current, Vector2(WORLD), row.camera, Vector2(proof_output_size), not row.raster)
		var state: Dictionary = cache.status()
		if float(row.blend) == 1.0:
			check(not state.side_active and state.active == (not row.raster), "settled endpoint uses original cache/direct path")
		else:
			check(state.side_active and state.side_shader_shared, "full sides must share the selected program: " + str(state))
			check(state.side_raster == row.raster, "expected side layout")
		if wide: check(state.side_size == Vector2i(2048, 2025), "full1080p row-wrap storage")
		var before: int = Engine.get_frames_drawn()
		candidate.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		var drawn: int = Engine.get_frames_drawn() - before
		candidate.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var first: Image = await hdr_readback.read(candidate.viewport.get_texture(), proof_output_size)
		var steady: Dictionary = await capture(candidate, 1 if smoke else 3)
		var first_diff := difference(expected.Reference, first)
		var steady_diff := difference(expected.Reference, steady.image)
		var adverse: bool = digest(expected.Reference) != digest(expected.Adverse)
		var stable: bool = digest(first) == digest(steady.image)
		if adverse: adverse_rows += 1
		check(drawn > 0, "candidate requires natural draw progression")
		check(admissible(first_diff), "first reference bounds: " + str(row.name))
		check(admissible(steady_diff), "steady reference bounds: " + str(row.name))
		check(stable, "first image must equal steady image: " + str(row.name))
		check(adverse, "changed-player reference control must differ")
		if not admissible(first_diff): retain_failure(str(row.name) + "-first", expected.Reference, first, first_diff)
		if not admissible(steady_diff): retain_failure(str(row.name) + "-steady", expected.Reference, steady.image, steady_diff)
		print("FOUNDATION_FULL_HISTORY_ROW ", JSON.stringify({"name": row.name,
			"snapshot_blend": float(row.blend), "requested_raster": row.raster,
			"first_draw": first_diff, "steady": steady_diff, "cache": state,
			"adverse_control_differs": adverse, "candidate_natural_draw_delta": drawn,
			"first_matches_steady": stable}))
		index += 1
	check(index == (2 if wide else (4 if smoke else 48)), "complete case population")
	print("FOUNDATION_FULL_HISTORY ", JSON.stringify({"failures": failures, "rows": index,
		"adverse_rows": adverse_rows, "smoke_only": smoke, "transparent_background": transparent,
		"wide_row_wrap_supplement": wide, "output_size": [proof_output_size.x, proof_output_size.y],
		"reference_source_sha256": source.sha256_text(),
		"side_shader_sha256": side_shader.code.sha256_text(),
		"resolve_shader_sha256": resolve_shader.code.sha256_text(),
		"candidate_source_sha256": Palette.code.sha256_text(),
		"candidate_variant_sha256": candidate.material.shader.code.sha256_text(),
		"candidate_variant_kind": Selector.provenance(candidate.material.shader).variant,
		"full_history_transport": Selector.provenance(candidate.material.shader).full_history_transport,
		"helper_sha256": FileAccess.get_sha256("res://scripts/palette_presentation_cache.gd"),
		"selector_sha256": FileAccess.get_sha256("res://scripts/palette_shader_selector.gd"),
		"forced_angle_path": true, "driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"side_transport": "production_RGBA16F_raw_RGB_alpha_pairs",
		"reference_side_transport": "float32_bits_in_byte_channels_of_RGBA16F",
		"pixel_bounds": {"rgba8_codes": 1, "relative_rgb": 1.0/512.0, "alpha": 1.0/1024.0},
		"readback": "lossless_rgba16f_via_packed_rgba8"}))
	quit(0 if failures == 0 else 1)
