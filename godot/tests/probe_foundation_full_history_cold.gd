extends "res://tests/probe_foundation_palette_prepass.gd"
## Candidate-only production helper compile/first-return discriminator.
## This does not compile the full reference or qualify ordinary Main startup.

func run() -> void:
	var started: int = Time.get_ticks_usec()
	if DisplayServer.get_name() == "headless":
		check(false, "actual renderer required")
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
	target.material.shader = Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var cache := Cache.new()
	cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
	cache.initialize(target.viewport)
	current = ImageTexture.create_from_image(fixture("architecture"))
	previous = ImageTexture.create_from_image(fixture("architecture"))
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0, 0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var cases: Array[Dictionary] = [
		{"name": "ordinary_architecture", "kind": "architecture", "blend": 1.0},
		{"name": "grid_history", "kind": "catalogue", "water": 2.0, "blend": 0.375},
		{"name": "raster_history", "kind": "catalogue", "water": 2.0, "blend": 0.375, "raster": true},
		{"name": "raster_live_program", "kind": "catalogue", "water": 2.0, "blend": 0.375, "raster": true, "edit": true},
	]
	var hashes: Array[String] = []
	var first_return := -1
	for row: Dictionary in cases:
		current.update(fixture(row.kind))
		previous.update(fixture(row.kind, 1))
		if row.get("edit", false):
			var edited := program_image.duplicate()
			edited.set_pixel(2, 28, Color(0.25, 0.75, 0.2, 1.4))
			program.update(edited)
		row["native_mapping"] = true
		row["camera"] = Vector2(-0.375, 0.625)
		configure(target, row)
		cache.update(target.material, current, Vector2(WORLD), row.camera, Vector2(OUTPUT), not row.get("raster", false))
		var state: Dictionary = cache.status()
		check(state.shader_shared and state.side_shader_shared, "canonical shared final/cache/side program required")
		check(not state.side_active if float(row.blend) == 1.0 else state.side_active,
			"full sides only when history can be consumed")
		var before: int = Engine.get_frames_drawn()
		var submitted: int = Time.get_ticks_usec()
		print("FOUNDATION_FULL_HISTORY_COLD_SUBMIT ", JSON.stringify({"name": row.name,
			"probe_elapsed_usec": submitted - started, "cache": state}))
		target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		var returned: int = Time.get_ticks_usec()
		var drawn: int = Engine.get_frames_drawn() - before
		if first_return < 0: first_return = returned - started
		target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var frame: Image = await hdr_readback.read(target.viewport.get_texture(), OUTPUT)
		var finite := frame != null and not frame.is_empty()
		if finite:
			for y: int in range(0, OUTPUT.y, 31):
				for x: int in range(0, OUTPUT.x, 37):
					var value: Color = frame.get_pixel(x, y)
					finite = finite and absf(value.r) <= 1024.0 and absf(value.g) <= 1024.0 \
						and absf(value.b) <= 1024.0 and absf(value.a) <= 1024.0
		check(finite and drawn > 0, "finite framebuffer and natural progression")
		var hash := digest(frame) if frame != null else ""
		hashes.append(hash)
		print("FOUNDATION_FULL_HISTORY_COLD_ROW ", JSON.stringify({"name": row.name,
			"submitted_usec": submitted, "returned_usec": returned, "draw_usec": returned - submitted,
			"natural_delta": drawn, "finite": finite, "frame_sha256": hash, "cache": state}))
	check(first_return >= 0 and first_return <= 90000000, "first return within original90seconds")
	check(hashes.size() == 4 and hashes[0] != hashes[1] and hashes[2] != hashes[3],
		"ordinary/history/live-program changes must be visible")
	print("FOUNDATION_FULL_HISTORY_COLD ", JSON.stringify({"failures": failures, "rows": hashes.size(),
		"first_return_usec": first_return, "source_sha256": Palette.code.sha256_text(),
		"selected_variant_sha256": target.material.shader.code.sha256_text(),
		"selected_variant_kind": Selector.provenance(target.material.shader).variant,
		"full_history_transport": Selector.provenance(target.material.shader).full_history_transport,
		"helper_sha256": FileAccess.get_sha256("res://scripts/palette_presentation_cache.gd"),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Production shared side helper compiler discriminator; no Main or visual-equivalence acceptance"}))
	quit(0 if failures == 0 else 1)
