extends "res://tests/probe_foundation_palette_prepass.gd"
## Candidate-only compilation/readiness discriminator. No full reference shader.
## This does not replace ordinary Main's cold-start or gameplay qualification.

func run() -> void:
	var probe_started: int = Time.get_ticks_usec()
	if DisplayServer.get_name() == "headless":
		check(false, "actual graphical renderer required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var target := make_target()
	target.material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	current = ImageTexture.create_from_image(fixture("architecture"))
	previous = ImageTexture.create_from_image(fixture("architecture"))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0, 0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var cases: Array[Dictionary] = [
		{"name": "ordinary_architecture", "kind": "architecture", "blend": 1.0},
		{"name": "settled_catalogue", "kind": "catalogue", "blend": 1.0},
		{"name": "full_history_water", "kind": "catalogue", "blend": 0.375, "water": 2.0},
		{"name": "live_program_after_history", "kind": "catalogue", "blend": 0.375, "water": 2.0, "edit": true},
	]
	var first_return_usec := -1
	var hashes: Array[String] = []
	for row: Dictionary in cases:
		current.update(fixture(row.kind))
		previous.update(fixture(row.kind, 1))
		if row.get("edit", false):
			var edited := program_image.duplicate()
			edited.set_pixel(2, 28, Color(0.25, 0.75, 0.2, 1.4))
			program.update(edited)
		configure(target, row)
		target.material.set_shader_parameter("player_colour", Color(0.25, 0.5, 0.75, 1.0))
		var before: int = Engine.get_frames_drawn()
		var submitted: int = Time.get_ticks_usec()
		print("FOUNDATION_FULL_CROSSFADE_COLD_SUBMIT ", JSON.stringify({
			"name": row.name, "probe_elapsed_usec": submitted - probe_started,
			"frames_drawn": before}))
		target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		var returned: int = Time.get_ticks_usec()
		var after: int = Engine.get_frames_drawn()
		target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if first_return_usec < 0: first_return_usec = returned - probe_started
		var frame: Image = await hdr_readback.read(target.viewport.get_texture(), OUTPUT)
		check(frame != null and not frame.is_empty(), "candidate framebuffer returned")
		check(after > before, "candidate requires natural drawn-frame progression")
		var hash := digest(frame) if frame != null else ""
		if frame != null:
			# An opaque shader-owned player pixel rejects blank/error fallbacks.
			var pixel := Vector2i(Vector2(92.5, 25.5) * Vector2(OUTPUT) / Vector2(WORLD))
			check(frame.get_pixelv(pixel) == Color(0.25, 0.5, 0.75, 1.0), "shader-owned player witness")
		hashes.append(hash)
		print("FOUNDATION_FULL_CROSSFADE_COLD_ROW ", JSON.stringify({
			"name": row.name, "draw_return_usec": returned - submitted,
			"probe_elapsed_usec": returned - probe_started,
			"natural_draw_delta": after - before, "frame_sha256": hash}))
	check(first_return_usec >= 0 and first_return_usec <= 90000000, "isolated first return within90seconds")
	check(hashes.size() == 4 and hashes[0] != hashes[1] and hashes[1] != hashes[2]
		and hashes[2] != hashes[3], "scene/history/live-program changes must be visible")
	print("FOUNDATION_FULL_CROSSFADE_COLD ", JSON.stringify({
		"failures": failures, "rows": hashes.size(), "first_return_usec": first_return_usec,
		"source_sha256": Palette.code.sha256_text(),
		"selected_variant_sha256": target.material.shader.code.sha256_text(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Candidate-only shader cold discriminator; ordinary Main and owner acceptance remain separate"}))
	quit(0 if failures == 0 else 1)
