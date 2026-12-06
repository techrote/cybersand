extends SceneTree
## Independent direct-versus-world-sample proof. No native simulation required.
## Timing includes submission and synchronization; it is not a GPU-only timer.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Selector = preload("res://scripts/palette_shader_selector.gd")
const Cache = preload("res://scripts/palette_presentation_cache.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const WORLD := Vector2i(176, 96)
const OUTPUT := Vector2i(960, 540)
var failures := 0
var rows := 0
var current: ImageTexture
var previous: ImageTexture
var lut: ImageTexture
var program: ImageTexture
var trail: ImageTexture
var program_image: Image
var lut_image: Image
var hdr_readback = HdrReadback.new()

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("FOUNDATION_PALETTE_PREPASS: " + message)

func fixture(kind: String, phase: int = 0) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	result.fill(Color(0, 0, 0, 1))
	if kind == "architecture":
		result.fill_rect(Rect2i(0, 77, WORLD.x, 19), Color(58.0 / 255.0, 0, 0, 1))
		for x: int in range(8, WORLD.x - 6, 24):
			result.fill_rect(Rect2i(x, 10, 4, 67), Color(28.0 / 255.0, 0, 0, 1))
			result.fill_rect(Rect2i(x, 45, mini(19, WORLD.x - x), 3), Color(7.0 / 255.0, 0, 0, 1))
		return result
	if kind == "botanical":
		for y: int in range(WORLD.y):
			for x: int in range(WORLD.x):
				var id: int = 132 + (x / 7 + (y / 6) * 25 + phase) % 66
				result.set_pixel(x, y, Color(id / 255.0, float((x * 11 + y * 23 + phase * 71) % 256) / 255.0, 0, 1))
		return result
	for id: int in range(198):
		var material_id: int = (id + phase) % 198
		result.fill_rect(Rect2i((id % 22) * 8, (id / 22) * 8, 7, 7),
			Color(material_id / 255.0, float((id * 37 + phase * 71) % 256) / 255.0, 0, 1))
	var masses: Array[int] = [0, 1, 63, 64, 127, 128, 191, 192, 255]
	for index: int in range(masses.size()):
		result.fill_rect(Rect2i(index * 12, 76, 11, 16), Color(3.0 / 255.0,
			float(masses[(index + phase) % masses.size()]) / 255.0, 0, 1))
	for index: int in range(6):
		var id: int = [11, 18, 97, 17, 28, 6][index]
		result.fill_rect(Rect2i(112 + index * 10, 88, 7, 6), Color(id / 255.0,
			float((phase * 83 + index * 31) % 256) / 255.0, 0, 1))
	return result

func make_target() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = OUTPUT
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var background := ColorRect.new()
	background.size = Vector2(OUTPUT)
	background.color = Color(0.27, 0.13, 0.39, 1.0)
	viewport.add_child(background)
	var drawable := TextureRect.new()
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.size = Vector2(OUTPUT)
	var material := ShaderMaterial.new()
	material.shader = Selector.for_current_renderer(Palette)
	drawable.material = material
	viewport.add_child(drawable)
	return {"viewport": viewport, "background": background, "drawable": drawable, "material": material}

func configure(target: Dictionary, row: Dictionary) -> void:
	var material: ShaderMaterial = target.material
	var view: Vector2 = row.get("view", Vector2(WORLD))
	var camera: Vector2 = row.get("camera", Vector2.ZERO)
	var fitted: Vector4 = row.get("fitted", Vector4(0, 0, 1, 1))
	var origin := Vector2(fitted.x, fitted.y) * Vector2(OUTPUT)
	var pixels := Vector2(fitted.z, fitted.w) * Vector2(OUTPUT)
	var reciprocal := view / pixels
	var values := {
		"current_world_texture": current, "previous_world_texture": previous,
		"material_lut": lut, "material_program_lut": program,
		"world_size_px": Vector2(WORLD), "view_size_px": view,
		"camera_origin_px": camera, "view_rect_uv": fitted,
		"native_pixel_mapping_enabled": row.get("native_mapping", false),
		"content_screen_origin": origin, "content_screen_size": pixels,
		"world_zero_screen": origin - camera / reciprocal,
		"world_units_per_screen_pixel": reciprocal,
		"condition_projection_enabled": 1.0,
		"water_presentation_mode": row.get("water", 0.0),
		"snapshot_blend": row.get("blend", 1.0),
		"presentation_time_override": row.get("time", 1.25),
		"vapour_trail_texture": trail, "vapour_trail_origin_px": Vector2.ZERO,
		"vapour_trail_size_px": Vector2(WORLD), "vapour_trail_strength": 0.65,
		"player_origin_px": row.get("player", Vector2(91.0, 21.0)),
		"player_size_px": Vector2(4, 9),
		"rigid_body_data_0": Vector4(122, 35, 9, 5),
		"rigid_body_rotation_0": row.get("rotation", 0.375),
		"palette_cache_enabled": false,
	}
	for name: String in values:
		material.set_shader_parameter(name, values[name])
	target.drawable.texture = current
	target.background.visible = not row.get("transparent", false)

func digest(image: Image) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(image.get_data())
	return hash.finish().hex_encode()

func difference(direct: Image, cached: Image) -> Dictionary:
	if direct == null or cached == null or direct.is_empty() or cached.is_empty():
		return {"valid": false}
	if direct.get_size() != cached.get_size() or direct.get_format() != cached.get_format():
		return {"valid": false, "format_mismatch": true}
	var exact: bool = direct.get_data() == cached.get_data()
	var changed_pixels := 0
	var max_linear := 0.0
	var max_relative := 0.0
	var max_alpha := 0.0
	var bounds := Rect2i()
	var first_difference: Dictionary = {}
	if not exact:
		for y: int in range(direct.get_height()):
			for x: int in range(direct.get_width()):
				var a: Color = direct.get_pixel(x, y)
				var b: Color = cached.get_pixel(x, y)
				if a != b:
					changed_pixels += 1
					var point := Rect2i(x, y, 1, 1)
					bounds = bounds.merge(point) if bounds.has_area() else point
					if first_difference.is_empty():
						first_difference = {"pixel": [x, y], "direct": [a.r, a.g, a.b, a.a],
							"cached": [b.r, b.g, b.b, b.a]}
				for channel: int in range(3):
					var delta: float = absf(a[channel] - b[channel])
					max_linear = maxf(max_linear, delta)
					max_relative = maxf(max_relative, delta / maxf(1.0, absf(a[channel])))
				max_alpha = maxf(max_alpha, absf(a.a - b.a))
	var a8: Image = direct.duplicate()
	var b8: Image = cached.duplicate()
	a8.convert(Image.FORMAT_RGBA8)
	b8.convert(Image.FORMAT_RGBA8)
	var bytes_a: PackedByteArray = a8.get_data()
	var bytes_b: PackedByteArray = b8.get_data()
	var max_u8 := 0
	var changed_channels := 0
	if bytes_a != bytes_b:
		for index: int in range(bytes_a.size()):
			var delta: int = absi(int(bytes_a[index]) - int(bytes_b[index]))
			max_u8 = maxi(max_u8, delta)
			if delta != 0: changed_channels += 1
	return {"valid": true, "exact": exact, "format": direct.get_format(),
		"changed_bounds": [bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y],
		"first_difference": first_difference,
		"changed_pixels": changed_pixels, "max_linear_rgb": max_linear,
		"max_relative_rgb": max_relative, "max_alpha": max_alpha,
		"max_rgba8_code_delta": max_u8, "changed_rgba8_channels": changed_channels,
		"direct_sha256": digest(direct), "cached_sha256": digest(cached)}

func capture(target: Dictionary, samples: int) -> Dictionary:
	var viewport: SubViewport = target.viewport
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var times: Array[int] = []
	for index: int in range(samples):
		var began: int = Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		times.append(Time.get_ticks_usec() - began)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var image: Image = await hdr_readback.read(viewport.get_texture(), viewport.size)
	return {"image": image, "draw_sync_usec": times}

func capture_first_pair(direct: Dictionary, cached: Dictionary, name: String) -> Dictionary:
	# Both targets observe the exact first draw following this row's changes.
	# Warming two frames before this assertion would hide stale cache ordering.
	direct.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cached.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	# Freeze both first-draw targets before encoder passes. Additional encoder
	# frames must not turn a stale first draw into a passing warmed comparison.
	direct.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cached.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var direct_image: Image = await hdr_readback.read(direct.viewport.get_texture(), direct.viewport.size)
	var cached_image: Image = await hdr_readback.read(cached.viewport.get_texture(), cached.viewport.size)
	var metrics: Dictionary = difference(direct_image, cached_image)
	if not admissible(metrics): retain_failure(name + "-first", direct_image, cached_image, metrics)
	return metrics

func retain_failure(name: String, direct: Image, cached: Image, metrics: Dictionary) -> void:
	var directory := OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if directory.is_empty(): return
	directory = directory.path_join("palette-cache-frames")
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "failure capture directory")
	var metadata := {"case": name, "metrics": metrics.duplicate(true), "frames": {}}
	for arm: String in ["direct", "cached"]:
		var frame: Image = direct if arm == "direct" else cached
		if frame == null or frame.is_empty(): continue
		var stem := name + "-" + arm
		var raw_path := directory.path_join(stem + ".image-data")
		var raw := FileAccess.open(raw_path, FileAccess.WRITE)
		check(raw != null, "failure raw capture")
		if raw != null:
			raw.store_buffer(frame.get_data())
			raw.close()
		var png: Image = frame.duplicate()
		png.convert(Image.FORMAT_RGBA8)
		check(png.save_png(directory.path_join(stem + ".png")) == OK, "failure PNG capture")
		metadata.frames[arm] = {"width": frame.get_width(), "height": frame.get_height(),
			"format": frame.get_format(), "sha256": digest(frame), "raw": raw_path}
	var receipt := FileAccess.open(directory.path_join(name + ".json"), FileAccess.WRITE)
	check(receipt != null, "failure capture receipt")
	if receipt != null:
		receipt.store_string(JSON.stringify(metadata, "  ") + "\n")
		receipt.close()

func admissible(metrics: Dictionary) -> bool:
	return metrics.get("valid", false) \
		and int(metrics.get("max_rgba8_code_delta", 256)) <= 1 \
		and float(metrics.get("max_relative_rgb", 1.0)) <= 1.0 / 512.0 \
		and float(metrics.get("max_alpha", 1.0)) <= 1.0 / 1024.0

func run() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "actual graphical renderer required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var readback_control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(readback_control))
	check(readback_control.ok, "lossless HDR readback round trip")
	if not readback_control.ok:
		quit(1)
		return
	var smoke: bool = "--foundation-cache-smoke" in OS.get_cmdline_user_args()
	current = ImageTexture.create_from_image(fixture("architecture"))
	previous = ImageTexture.create_from_image(fixture("architecture"))
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			trail_image.set_pixel(x, y, Color(float((x * 13 + y * 7) % 23) / 31.0,
				float((x * 3 + y * 17) % 29) / 41.0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var direct := make_target()
	var cached := make_target()
	var cache := Cache.new()
	cache.initialize(cached.viewport)
	var cases: Array[Dictionary] = [
		{"name": "ordinary_architecture", "kind": "architecture"},
		{"name": "catalogue_transparent", "kind": "catalogue", "transparent": true},
		{"name": "water_fractional", "kind": "catalogue", "water": 2.0,
			"camera": Vector2(0.375, 0.625), "native_mapping": true,
			"fitted": Vector4(0.035, 0.055, 0.905, 0.88)},
	]
	if not smoke:
		cases.append({"name": "dense_botanical", "kind": "botanical"})
		for water: int in range(3):
			for blend: float in [0.0, 0.375, 1.0]:
				cases.append({"name": "snapshot_%d_%s" % [water, str(blend)],
					"kind": "catalogue", "water": float(water), "blend": blend,
					"phase": 1, "time": 7.5, "camera": Vector2(-0.375, 0.625)})
		for phase: int in range(4):
			cases.append({"name": "dynamic_live_%d" % phase, "kind": "catalogue",
				"phase": phase + 2, "edit_lut": true, "water": float(phase % 3),
				"blend": float(phase) / 3.0, "time": 3.25 + phase * 0.125,
				"camera": Vector2(13.25 + phase * 0.2, 6.375), "view": Vector2(132.5, 74.75),
				"native_mapping": true, "fitted": Vector4(0.033, 0.04, 0.91, 0.89),
				"player": Vector2(91 + phase, 21), "rotation": 0.375 + phase * 0.125})
		cases.append({"name": "wide_direct_fallback", "kind": "catalogue",
			"view": Vector2(8192, 1024), "expect_cache": false})
	for row: Dictionary in cases:
		var kind: String = row.get("kind", "catalogue")
		var phase: int = row.get("phase", 0)
		current.update(fixture(kind, phase))
		previous.update(fixture(kind, phase + 1))
		var edited_program: Image = program_image.duplicate()
		var edited_lut: Image = lut_image.duplicate()
		if row.get("edit_lut", false):
			var flair: Color = edited_program.get_pixel(3, 0)
			flair.a = 11.0
			edited_program.set_pixel(3, 0, flair)
			edited_program.set_pixel(3, 28, Color(2.75, 1.25, 0.5, 41.0))
			edited_program.set_pixel(2, 28, Color(0.43, 0.81, 0.7, 2.5))
			for index: int in range(64):
				edited_lut.set_pixel(index, 58, Color(0.17 + phase * 0.05, 0.63, 0.21, 0.73))
		program.update(edited_program)
		lut.update(edited_lut)
		configure(direct, row)
		configure(cached, row)
		cache.update(cached.material, current, row.get("view", Vector2(WORLD)),
			row.get("camera", Vector2.ZERO), Vector2(OUTPUT), true)
		var first_frame: Dictionary = await capture_first_pair(direct, cached, str(row.name))
		check(admissible(first_frame), "first drawn frame differs: " + str(row.name))
		cache.disable("direct_arm")
		var samples: int = 1 if smoke else 17
		var before: Dictionary = await capture(direct, samples)
		cache.update(cached.material, current, row.get("view", Vector2(WORLD)),
			row.get("camera", Vector2.ZERO), Vector2(OUTPUT), true)
		check(cache.active == row.get("expect_cache", true), "unexpected cache selection: " + str(row.name))
		var after: Dictionary = await capture(cached, samples)
		var metrics: Dictionary = difference(before.image, after.image)
		if not admissible(metrics): retain_failure(str(row.name) + "-steady", before.image, after.image, metrics)
		metrics.merge({"name": row.name, "cache": cache.status(),
			"first_draw_after_change": first_frame,
			"direct_draw_sync_usec": before.draw_sync_usec,
			"cached_draw_sync_usec": after.draw_sync_usec}, true)
		print("FOUNDATION_PALETTE_PREPASS_ROW ", JSON.stringify(metrics))
		check(metrics.get("valid", false), "framebuffer readback: " + str(row.name))
		# Preserve exact hashes and full discrepancy counts. The raw RGBA16F
		# intermediate can round before final alpha blending: at most one RGBA8
		# code and two half-float relative steps are permitted, with no geometry,
		# coverage, alpha or material-transition error.
		check(admissible(metrics),
			"prepass differs beyond half-float quantization: " + str(row.name))
		rows += 1
	cache.disable("completed")
	print("FOUNDATION_PALETTE_PREPASS ", JSON.stringify({"failures": failures, "rows": rows,
		"smoke_only": smoke, "renderer": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"shader_sha256": Palette.code.sha256_text(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Independent direct/cache framebuffer proof and synchronized draw timing; no owner FPS claim"}))
	quit(0 if failures == 0 else 1)
