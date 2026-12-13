extends "res://tests/probe_foundation_palette_prepass.gd"
## Actual production vapour targets, including a deliberately stale ordering arm.

const Vapour = preload("res://shaders/material_vapour_trail.gdshader")

func history_target(owner: Node) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = WORLD
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.use_hdr_2d = true
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	owner.add_child(viewport)
	var material := ShaderMaterial.new()
	material.shader = Vapour
	material.set_shader_parameter("world_size_px", Vector2(WORLD))
	material.set_shader_parameter("view_size_px", Vector2(WORLD))
	material.set_shader_parameter("condition_projection_enabled", 1.0)
	var drawable := ColorRect.new()
	drawable.size = Vector2(WORLD)
	drawable.color = Color.WHITE
	drawable.material = material
	viewport.add_child(drawable)
	return {"viewport": viewport, "material": material}

func gas_plane(phase: int) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	result.fill(Color(0, 0, 0, 1))
	if phase % 3 != 1:
		result.fill_rect(Rect2i(12 + phase * 3, 15, 19, 28), Color(22.0 / 255.0, 0.8, 0, 1))
		result.fill_rect(Rect2i(94 - phase * 2, 49, 23, 21), Color(4.0 / 255.0, 0.65, 0, 1))
	return result

func run() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "actual renderer required")
		quit(1)
		return
	var main_path := OS.get_environment("CYBERSAND_FOUNDATION_MAIN_SOURCE")
	var main_source := FileAccess.get_file_as_string(main_path)
	check(main_source.count("_palette_presentation_cache.initialize(self)") == 1,
		"one production cache initialization")
	check(main_source.find("_palette_presentation_cache.initialize(self)")
		> main_source.find("\tsetup_glow_pipeline()\n"), "production cache follows history target creation")
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	check(control.ok, "lossless HDR transport")
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	current = ImageTexture.create_from_image(gas_plane(0))
	previous = ImageTexture.create_from_image(gas_plane(0))
	lut = Appearance.create_texture()
	program = Appearance.create_program_texture()
	trail = ImageTexture.create_from_image(Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH))
	var direct := make_target()
	var cached := make_target()
	var stale := make_target()
	# All three final targets sample the same history. Only the relative
	# activation order of the two cache targets differs.
	var stale_helper = Cache.new()
	stale_helper.initialize(cached.viewport)
	var histories: Array[Dictionary] = [history_target(cached.viewport), history_target(cached.viewport)]
	for index: int in range(2):
		histories[index].material.set_shader_parameter("history_texture", histories[1 - index].viewport.get_texture())
		histories[index].material.set_shader_parameter("world_texture", current)
	var helper = Cache.new()
	helper.initialize(cached.viewport)
	check(stale_helper.viewport.get_index() < histories[0].viewport.get_index()
		and histories[1].viewport.get_index() < helper.viewport.get_index(), "controlled target order")
	var smoke := "--foundation-history-smoke" in OS.get_cmdline_user_args()
	var count: int = 3 if smoke else 12
	var adverse_rows := 0
	var dynamic_rows := 0
	var prior_digest := ""
	for phase: int in range(count):
		previous.update(current.get_image())
		current.update(gas_plane(phase))
		var active: int = phase % 2
		histories[1 - active].viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		histories[active].material.set_shader_parameter("delta_seconds", 0.0 if phase == 0 else 0.016 + phase * 0.002)
		histories[active].material.set_shader_parameter("presentation_time_override", 1.25 + phase * 0.016)
		histories[active].viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		var values := {"native_mapping": true, "time": 1.25 + phase * 0.016,
			"blend": 1.0 if phase % 2 == 0 else 0.375, "camera": Vector2(0.125, 0.375)}
		for target: Dictionary in [direct, cached, stale]:
			configure(target, values)
			target.material.set_shader_parameter("vapour_trail_texture", histories[active].viewport.get_texture())
			target.material.set_shader_parameter("vapour_trail_strength", 1.0)
		stale_helper.update(stale.material, current, Vector2(WORLD), values.camera, Vector2(OUTPUT))
		helper.update(cached.material, current, Vector2(WORLD), values.camera, Vector2(OUTPUT))
		check(helper.active and stale_helper.active, "both cache controls active")
		for target: Dictionary in [direct, cached, stale]:
			target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var before := Engine.get_frames_drawn()
		await RenderingServer.frame_post_draw
		var advanced := Engine.get_frames_drawn() - before
		RenderingServer.force_sync()
		check(advanced == 1, "one actual first drawn frame")
		for target: Dictionary in [direct, cached, stale]:
			target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		helper.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stale_helper.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var reference_image: Image = await hdr_readback.read(direct.viewport.get_texture(), OUTPUT)
		var cached_image: Image = await hdr_readback.read(cached.viewport.get_texture(), OUTPUT)
		var stale_image: Image = await hdr_readback.read(stale.viewport.get_texture(), OUTPUT)
		var metrics := difference(reference_image, cached_image)
		var adverse := difference(reference_image, stale_image)
		check(admissible(metrics), "current history on first draw " + str(phase))
		if not admissible(metrics): retain_failure("viewport-history-" + str(phase), reference_image, cached_image, metrics)
		if not admissible(adverse): adverse_rows += 1
		if not prior_digest.is_empty() and digest(reference_image) != prior_digest: dynamic_rows += 1
		prior_digest = digest(reference_image)
		print("FOUNDATION_VIEWPORT_HISTORY_ROW ", JSON.stringify({"phase": phase,
			"drawn_delta": advanced, "comparison": metrics, "old_order_control": adverse}))
	check(adverse_rows > 0, "fixture detects stale history from former target order")
	check(dynamic_rows == count - 1, "every history transition changes actual output")
	print("FOUNDATION_VIEWPORT_HISTORY ", JSON.stringify({"rows": count, "failures": failures,
		"smoke_only": smoke, "adverse_rows": adverse_rows, "dynamic_rows": dynamic_rows,
		"main_sha256": main_source.sha256_text(), "vapour_sha256": Vapour.code.sha256_text(),
		"palette_sha256": Palette.code.sha256_text(), "readback": "lossless_rgba16f_via_packed_rgba8",
		"driver": RenderingServer.get_current_rendering_driver_name(), "renderer": RenderingServer.get_video_adapter_name()}))
	quit(1 if failures else 0)
