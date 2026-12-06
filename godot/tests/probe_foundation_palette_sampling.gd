extends "res://tests/probe_foundation_palette_prepass.gd"
## Exact explicit-level-zero sampling against the same P3 presentation variant.
## Native OpenGL exercises selected ANGLE source but does not qualify FXC.

const REFERENCE_SOURCE_SHA256 := "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b"

const TEMPORAL: Array[int] = [2, 3, 4, 6, 20, 21, 22, 23, 24, 25, 26, 27, 29, 30, 32, 33, 34, 36, 37]

func transition_plane(inverse: bool, previous_side: bool, phase: int, kind: String) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			var tile: int = (x / 8 + (y / 8) * 22) % 198
			var id: int = tile if previous_side != inverse else TEMPORAL[tile % TEMPORAL.size()]
			if kind == "same_identity": id = tile
			if kind == "not_temporal": id = [28, 58, 132, 165, 167, 197][(tile + int(previous_side)) % 6]
			var state: int = (x * 11 + y * 23 + phase * 71 + 29 * int(previous_side)) % 256
			result.set_pixel(x, y, Color(id / 255.0, state / 255.0, 0, 1))
	return result

func first_frames(targets: Dictionary) -> Dictionary:
	var began: int = Time.get_ticks_usec()
	for arm: String in targets: targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var elapsed: int = Time.get_ticks_usec() - began
	for arm: String in targets: targets[arm].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var images := {}
	for arm: String in targets:
		images[arm] = await hdr_readback.read(targets[arm].viewport.get_texture(), OUTPUT)
	return {"images": images, "all_arms_first_draw_usec": elapsed}

func run() -> void:
	var reference_path := OS.get_environment("CYBERSAND_FOUNDATION_FULL_PALETTE_REFERENCE")
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(reference_path):
		check(false, "actual renderer and frozen full P3 shader required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var reference_code := FileAccess.get_file_as_string(reference_path)
	check(reference_code.sha256_text() == REFERENCE_SOURCE_SHA256, "reference must be the frozen P3 canonical shader")
	if failures != 0:
		quit(1)
		return
	var full := Shader.new()
	full.code = reference_code
	var candidate: Shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var reference: Shader = Selector.palette_for_driver(full, Selector.ANGLE_DRIVER_NAME)
	# Default adverse control shares the frozen bounded program. Compiling the
	# full two-copy shader on ANGLE would recreate the known FXC startup cost.
	var full_control: bool = "--foundation-full-crossfade-control" in OS.get_cmdline_user_args()
	var targets := {"Reference": make_target(), "Candidate": make_target(), "FullControl": make_target()}
	targets.Reference.material.shader = reference
	targets.Candidate.material.shader = candidate
	targets.FullControl.material.shader = full if full_control else reference
	current = ImageTexture.create_from_image(transition_plane(false, false, 0, "transition"))
	previous = ImageTexture.create_from_image(transition_plane(false, true, 0, "transition"))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var smoke: bool = "--foundation-sampling-smoke" in OS.get_cmdline_user_args()
	var cases: Array[Dictionary] = []
	for inverse: bool in [false, true]:
		for water: int in range(3):
			for blend: float in [0.0, 0.375, 1.0]:
				if smoke and (water != 2 or blend == 1.0): continue
				cases.append({"name": "transition_%s_%d_%s" % [str(inverse), water, str(blend)],
					"inverse": inverse, "water": float(water), "blend": blend})
	if not smoke:
		for blend: float in [-0.25, 1.25]:
			cases.append({"name": "extrapolation_%s" % str(blend), "blend": blend, "water": 2.0})
		for kind: String in ["same_identity", "not_temporal"]:
			cases.append({"name": kind, "kind": kind, "blend": 0.375})
		for phase: int in range(2):
			cases.append({"name": "live_program_%d" % phase, "edit": true,
				"inverse": phase != 0, "water": 2.0, "blend": 0.375})
	var adverse_rows := 0
	var index := 0
	for row: Dictionary in cases:
		var kind: String = row.get("kind", "transition")
		current.update(transition_plane(row.get("inverse", false), false, index, kind))
		previous.update(transition_plane(row.get("inverse", false), true, index, kind))
		var edited: Image = program_image.duplicate()
		if row.get("edit", false):
			edited.set_pixel(2, 28, Color(0.125, 0.875, 0.75, 2.5))
			edited.set_pixel(3, 28, Color(1.75, 0.65, 0.25, 41))
			edited.set_pixel(2, 165, Color(0.375, 0.625, 0.25, 1.25))
		program.update(edited)
		row["time"] = 1.25 + index * 0.375
		row["camera"] = Vector2(-0.375, 0.625)
		row["native_mapping"] = true
		row["fitted"] = Vector4(0.035, 0.055, 0.905, 0.88)
		for arm: String in targets: configure(targets[arm], row)
		if not full_control:
			targets.FullControl.material.set_shader_parameter("player_colour", Color(0.13, 2.5, 0.07, 1.0))
		var first: Dictionary = await first_frames(targets)
		var first_comparison := difference(first.images.Reference, first.images.Candidate)
		var observed := {}
		for arm: String in targets: observed[arm] = await capture(targets[arm], 1 if smoke else 3)
		var comparison := difference(observed.Reference.image, observed.Candidate.image)
		var legacy_exact: bool = digest(observed.Reference.image) == digest(observed.FullControl.image)
		if not legacy_exact: adverse_rows += 1
		check(first_comparison.get("exact", false), "first explicit LOD differs: " + str(row.name))
		check(comparison.get("exact", false), "explicit LOD differs: " + str(row.name))
		for arm: String in targets:
			check(digest(first.images[arm]) == digest(observed[arm].image), "stale first frame: " + arm)
		if not first_comparison.get("exact", false):
			retain_failure(str(row.name) + "-first", first.images.Reference, first.images.Candidate, first_comparison)
		if not comparison.get("exact", false):
			retain_failure(str(row.name) + "-steady", observed.Reference.image, observed.Candidate.image, comparison)
		comparison.merge({"name": row.name, "first_draw": first_comparison,
			"adverse_control_exact": legacy_exact,
			"all_arms_first_draw_usec": first.all_arms_first_draw_usec,
			"reference_draw_sync_usec": observed.Reference.draw_sync_usec,
			"candidate_draw_sync_usec": observed.Candidate.draw_sync_usec})
		print("FOUNDATION_PALETTE_SAMPLING_ROW ", JSON.stringify(comparison))
		index += 1
	check(adverse_rows > 0, "fixture did not distinguish the explicitly changed adverse control")
	print("FOUNDATION_PALETTE_SAMPLING ", JSON.stringify({"failures": failures, "rows": index,
		"adverse_control_rows": adverse_rows,
		"control_kind": "full_previous_finish" if full_control else "changed_player_colour",
		"control_shader_sha256": targets.FullControl.material.shader.code.sha256_text(), "smoke_only": smoke,
		"reference_sha256": full.code.sha256_text(), "candidate_sha256": Palette.code.sha256_text(),
		"selected_variant_sha256": candidate.code.sha256_text(), "forced_angle_path": true,
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Explicit LOD against frozen P3 bounded variant; no FXC or owner claim on native OpenGL"}))
	quit(0 if failures == 0 else 1)
