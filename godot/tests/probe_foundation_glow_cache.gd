extends "res://tests/probe_foundation_palette_prepass.gd"
## Isolated candidate. This does not qualify Main integration or owner FPS.

const Glow = preload("res://shaders/glow_composite.gdshader")
const GlowCache = preload("res://scripts/glow_presentation_cache.gd")
const SOURCE_SIZE := Vector2i(251, 146)

func emission_image(kind: String, phase: int) -> Image:
	var result := Image.create(SOURCE_SIZE.x, SOURCE_SIZE.y, false, Image.FORMAT_RGBAH)
	result.fill(Color(0, 0, 0, 1))
	for y: int in range(SOURCE_SIZE.y):
		for x: int in range(SOURCE_SIZE.x):
			var value := Color(0, 0, 0, 1)
			if kind == "dense":
				value = Color(float((x * 13 + y * 17 + phase * 5) % 61) / 19.0,
					float((x * 7 + y * 31 + phase * 11) % 43) / 31.0,
					float((x * 37 + y * 3 + phase * 19) % 97) / 17.0, 1)
			elif kind == "edge":
				if x < 2 or y < 2 or x >= SOURCE_SIZE.x - 2 or y >= SOURCE_SIZE.y - 2:
					value = Color(8.0, 0.35, 2.5, 1)
			elif kind == "sparse" and (x + phase) % 31 == 0 and (y + phase) % 19 == 0:
				value = Color(6.5, 0.9, 2.5, 1)
			result.set_pixel(x, y, value)
	return result

func source_target(input: Texture2D) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = SOURCE_SIZE
	viewport.world_2d = World2D.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var drawable := TextureRect.new()
	drawable.size = Vector2(SOURCE_SIZE)
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	drawable.texture = input
	viewport.add_child(drawable)
	return viewport

func natural(target: Dictionary, frames: int) -> Array[Dictionary]:
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Array[Dictionary] = []
	var prior_usec := Time.get_ticks_usec()
	var prior_drawn := Engine.get_frames_drawn()
	for index: int in range(frames):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var drawn := Engine.get_frames_drawn()
		check(drawn - prior_drawn == 1, "one actual natural draw")
		result.append({"usec": now - prior_usec, "drawn_delta": drawn - prior_drawn})
		prior_usec = now
		prior_drawn = drawn
	target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return result

func run() -> void:
	var reference_path := OS.get_environment("CYBERSAND_FOUNDATION_GLOW_REFERENCE")
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(reference_path):
		check(false, "actual renderer and frozen glow reference required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	check(control.ok, "lossless HDR transport")
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	var reference := Shader.new()
	reference.code = FileAccess.get_file_as_string(reference_path)
	check(reference.code.sha256_text() == "3bf74ea8efbfa90469da2885f8953f3c33d4293e33ad1b8a1ac41b844821a208", "frozen P3 glow source")
	var input := ImageTexture.create_from_image(emission_image("quiet", 0))
	var emission := source_target(input)
	var direct := make_target()
	var cached := make_target()
	emission.reparent(cached.viewport)
	direct.material.shader = reference
	cached.material.shader = Glow
	for target: Dictionary in [direct, cached]:
		target.drawable.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		target.drawable.texture = emission.get_texture()
	var helper = GlowCache.new()
	helper.initialize(cached.viewport, emission)
	var smoke := "--foundation-glow-smoke" in OS.get_cmdline_user_args()
	var phases: int = 1 if smoke else 4
	var program_pixels := Appearance.create_program_image()
	var program_texture := ImageTexture.create_from_image(program_pixels)
	for kind: String in ["quiet", "sparse", "dense", "edge"]:
		for phase: int in range(phases):
			input.update(emission_image(kind, phase))
			var strength: float = [0.62, 0.0, 1.35, 2.0][phase]
			var offset: Vector2 = [Vector2.ZERO, Vector2(0.013, 0.027), Vector2(0.125, 0.15), Vector2(-0.02, -0.01)][phase]
			var scale: Vector2 = [Vector2.ONE, Vector2(0.95, 0.93), Vector2(0.62, 0.78), Vector2(1.05, 1.03)][phase]
			for material: ShaderMaterial in [direct.material, cached.material]:
				material.set_shader_parameter("source_uv_offset", offset)
				material.set_shader_parameter("source_uv_scale", scale)
				material.set_shader_parameter("glow_strength", strength)
				material.set_shader_parameter("material_program_lut", program_texture)
				material.set_shader_parameter("ambient_sources_absent", false)
			helper.update(cached.material, emission, Vector2(OUTPUT))
			check(helper.active and helper.material.shader == cached.material.shader, "eligible shared shader")
			var name := kind + str(phase)
			var first: Dictionary = await capture_first_pair(direct, cached, name)
			check(admissible(first), "first glow " + name)
			helper.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var a: Dictionary = await capture(direct, 1 if smoke else 3)
			helper.update(cached.material, emission, Vector2(OUTPUT))
			var b: Dictionary = await capture(cached, 1 if smoke else 3)
			var metrics := difference(a.image, b.image)
			check(admissible(metrics), "steady glow " + name)
			if not admissible(metrics): retain_failure(name + "-steady", a.image, b.image, metrics)
			metrics.merge({"kind": kind, "phase": phase, "first": first,
				"cache": helper.status(), "direct_draw_sync_usec": a.draw_sync_usec,
				"cached_draw_sync_usec": b.draw_sync_usec}, true)
			print("FOUNDATION_GLOW_CACHE_ROW ", JSON.stringify(metrics))
			rows += 1
			if phase == 0:
				for enabled: bool in [true, false, false, true]:
					helper.update(cached.material, emission, Vector2(OUTPUT), enabled)
					var samples := await natural(cached if enabled else direct, 3 if smoke else 60)
					print("FOUNDATION_GLOW_CACHE_NATURAL ", JSON.stringify({"kind": kind, "cached": enabled, "frames": samples}))
	# An in-place live LUT edit must invalidate the same endpoint proof in both arms.
	input.update(emission_image("sparse", 0))
	for phase: int in range(3):
		var pixels: Image = program_pixels.duplicate()
		if phase == 1: pixels.set_pixel(2, 0, Color(1, 1, 1.5, 0.75))
		program_texture.update(pixels)
		for material: ShaderMaterial in [direct.material, cached.material]:
			material.set_shader_parameter("ambient_sources_absent", true)
			material.set_shader_parameter("source_uv_offset", Vector2.ZERO)
			material.set_shader_parameter("source_uv_scale", Vector2.ONE)
			material.set_shader_parameter("glow_strength", 0.62)
		helper.update(cached.material, emission, Vector2(OUTPUT))
		var first: Dictionary = await capture_first_pair(direct, cached, "live_program_" + str(phase))
		check(admissible(first), "live program glow " + str(phase))
		print("FOUNDATION_GLOW_CACHE_PROGRAM ", JSON.stringify({"phase": phase, "first": first}))
	# Unsupported destinations and direct controls must not change the selected shader.
	cached.viewport.use_hdr_2d = false
	helper.update(cached.material, emission, Vector2(OUTPUT))
	check(not helper.active and helper.reason == "hdr_required", "LDR destination falls back")
	cached.viewport.use_hdr_2d = true
	helper.update(cached.material, emission, Vector2(80, 45))
	check(not helper.active and helper.reason == "direct_path_cheaper_or_capacity", "small display falls back")
	helper.update(cached.material, emission, Vector2(OUTPUT), false)
	check(not helper.active and not bool(cached.material.get_shader_parameter("glow_cache_enabled")), "disabled control falls back")
	check(cached.material.shader == Glow, "selected shader identity preserved")
	print("FOUNDATION_GLOW_CACHE ", JSON.stringify({"rows": rows, "program_rows": 3,
		"failures": failures, "smoke": smoke, "reference_sha256": reference.code.sha256_text(),
		"candidate_sha256": Glow.code.sha256_text(), "scope": "isolated HDR source viewport; no Main or owner qualification",
		"renderer": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name()}))
	quit(1 if failures else 0)
