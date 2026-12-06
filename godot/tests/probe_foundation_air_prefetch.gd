extends "res://tests/probe_foundation_palette_prepass.gd"
## Strict paired proof of per-draw Empty-program vertex reads. Both arms retain
## identical Q material paths, raster/cache mode, and live image resources.
## Timing in this correctness probe is deliberately not a performance result.
const BASELINE_SOURCE := "72cbe312f2dbb7b979719e94571031677084a03c"
var selected_shader: Shader

# Production correctly admits only the selected canonical palette. This paired
# diagnostic explicitly binds either immutable comparison Shader, retaining all
# cache sizing, copying, ordering and rendering logic without changing production.
class PairedCache extends "res://scripts/palette_presentation_cache.gd":
	var authorized_shader: Shader
	func _bind_shader() -> bool:
		if source.shader == null or source.shader != authorized_shader: return false
		if _shader_source != source.shader or _shader_code != source.shader.code:
			_shader_source = source.shader
			_shader_code = source.shader.code
			material.shader = source.shader
			_uniforms.clear()
			for info: Dictionary in source.shader.get_shader_uniform_list():
				var name := StringName(info.get("name", ""))
				if not str(name).is_empty() and not str(name).begins_with("palette_cache_"):
					_uniforms.append(name)
		return true

func make_target() -> Dictionary:
	var target: Dictionary = super.make_target()
	target.material.shader = selected_shader
	var cache := PairedCache.new()
	cache.authorized_shader = selected_shader
	cache.initialize(target.viewport)
	target["cache"] = cache
	return target

func admissible(metrics: Dictionary) -> bool:
	return metrics.get("valid", false) and metrics.get("exact", false)

func fixture(kind: String, phase: int = 0) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			var id := 0
			if kind == "catalogue": id = (x / 3 + (y / 3) * 59 + phase) % 198
			elif kind == "water": id = 3
			elif kind == "botanical": id = 167 + (x / 4 + (y / 4) * 44 + phase) % 31
			elif kind == "neighbours" and (y % 7 == 3 or x % 13 == 5):
				id = [7, 28, 58, 3, 167][(x / 13 + y / 7) % 5]
			var state: int = (x + y * WORLD.x + phase * 37) % 256
			result.set_pixel(x, y, Color(float(id) / 255.0, float(state) / 255.0, 0, 1))
	return result

func edit_live(row: Dictionary) -> void:
	var palette: Image = lut_image.duplicate()
	var instructions: Image = program_image.duplicate()
	var edit: int = row.get("edit", 0)
	if edit > 0:
		for column: int in range(palette.get_width()):
			palette.set_pixel(column, 0, Color(float((column * 7 + edit * 11) % 64) / 63.0,
				float((column * 13 + edit * 3) % 64) / 63.0, 0.31,
				float((column * 17 + edit * 5) % 65) / 64.0))
		var endpoints: Array[Vector2] = [Vector2.ZERO, Vector2.ONE, Vector2(0, 1),
			Vector2(1, 0), Vector2(0.13, 0.87)]
		var alpha: Vector2 = endpoints[(edit - 1) % endpoints.size()]
		instructions.set_pixel(0, 0, Color(0.13 + edit * 0.03, 0.9, 0.27, 0.85))
		instructions.set_pixel(1, 0, Color(0.2, 0.75, 0.31, 2.1))
		instructions.set_pixel(2, 0, Color(alpha.x, alpha.y, 1.1, 2.3))
		instructions.set_pixel(3, 0, Color(2.75, 1.25, 0.5, float(row.get("flair", 0))))
	if row.get("uniform_palette", false):
		if row.get("float_palette", false): palette.convert(Image.FORMAT_RGBAF)
		for column: int in range(palette.get_width()):
			palette.set_pixel(column, 0, Color(0.25 + edit * 0.125, 0.375, 0.75,
				0.25 + edit * 0.0625))
	if row.get("small_palette", false): palette.resize(32, 128, Image.INTERPOLATE_NEAREST)
	if row.get("float_program", false): instructions.convert(Image.FORMAT_RGBAF)
	if row.get("replace", false) or program.get_format() != instructions.get_format() \
		or lut.get_format() != palette.get_format() or lut.get_size() != Vector2(palette.get_size()):
		program = ImageTexture.create_from_image(instructions)
		lut = ImageTexture.create_from_image(palette)
	else:
		# Exercise update() on the very same resources, without CPU invalidation.
		program.update(instructions)
		lut.update(palette)

func activate_pair(reference: Dictionary, candidate: Dictionary, row: Dictionary, cached: bool) -> void:
	for target: Dictionary in [reference, candidate]:
		configure(target, row)
		target.cache.update(target.material, current, row.get("view", Vector2(WORLD)),
			row.get("camera", Vector2.ZERO), Vector2(OUTPUT), cached)
		check(target.cache.active == cached, "requested rendering path admitted: " + str(row.name))
		target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func pair_frame(reference: Dictionary, candidate: Dictionary, name: String, count: int) -> Dictionary:
	for index: int in range(count): await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	# Freeze outputs before any encoder draw; do not accidentally warm away a
	# stale first frame. Cache writes are frozen too, with source uniforms intact.
	for target: Dictionary in [reference, candidate]:
		target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		target.cache.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var before: Image = await hdr_readback.read(reference.viewport.get_texture(), OUTPUT)
	var after: Image = await hdr_readback.read(candidate.viewport.get_texture(), OUTPUT)
	var metrics: Dictionary = difference(before, after)
	if not admissible(metrics): retain_failure("air-" + name, before, after, metrics)
	return metrics

func benchmark(baseline_code: String, candidate_code: String) -> void:
	var bounded: bool = Selector.uses_bounded_crossfade()
	var define: String = Selector.BOUNDED_CROSSFADE_DEFINE if bounded else ""
	var baseline := Shader.new()
	baseline.code = define + baseline_code
	var candidate := Shader.new()
	candidate.code = define + candidate_code
	selected_shader = baseline
	var reference := make_target()
	selected_shader = candidate
	var changed := make_target()
	var performance_rows := 0
	for kind: String in ["neighbours", "catalogue"]:
		current.update(fixture(kind, 0))
		previous.update(fixture(kind, 1))
		edit_live({"edit": 0})
		var row := {"name": kind, "water": 2.0, "blend": 1.0, "time": 1.25}
		for arm: String in ["Q", "Candidate", "Candidate", "Q"]:
			var target: Dictionary = reference if arm == "Q" else changed
			configure(target, row)
			target.cache.disable("direct_performance_arm")
			var preparation_started: int = Time.get_ticks_usec()
			target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			for warm: int in range(24): await RenderingServer.frame_post_draw
			var preparation_usec: int = Time.get_ticks_usec() - preparation_started
			var previous_usec: int = Time.get_ticks_usec()
			var previous_drawn: int = Engine.get_frames_drawn()
			var intervals: Array[int] = []
			var deltas: Array[int] = []
			for sample: int in range(144):
				await RenderingServer.frame_post_draw
				var now: int = Time.get_ticks_usec()
				var drawn: int = Engine.get_frames_drawn()
				intervals.append(now - previous_usec)
				deltas.append(drawn - previous_drawn)
				previous_usec = now
				previous_drawn = drawn
			target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			check(deltas.all(func(delta: int) -> bool: return delta == 1), "one actual draw per benchmark interval")
			performance_rows += 1
			print("FOUNDATION_AIR_BENCHMARK_ROW ", JSON.stringify({"kind": kind, "arm": arm,
				"bounded": bounded, "cached": false, "preparation_usec": preparation_usec,
				"natural_frame_intervals_usec": intervals, "drawn_deltas": deltas,
				"window": [OUTPUT.x, OUTPUT.y], "world": [WORLD.x, WORLD.y]}))
	print("FOUNDATION_AIR_BENCHMARK ", JSON.stringify({"rows": performance_rows, "failures": failures,
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"baseline_shader_sha256": baseline_code.sha256_text(), "candidate_shader_sha256": candidate_code.sha256_text(),
		"scope": "Same-process ABBA direct-shader natural actual-frame discriminator; preparation separate. No forced draw/sync/readback in timed windows. Not Main, owner FPS or full application qualification."}))
	quit(0 if failures == 0 and performance_rows == 8 else 1)

func run() -> void:
	var baseline_path := OS.get_environment("CYBERSAND_AIR_PREFETCH_BASELINE")
	if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(baseline_path):
		check(false, "graphical display and exact frozen Q baseline required")
		quit(1)
		return
	var baseline_code := FileAccess.get_file_as_string(baseline_path)
	var expected_hash := OS.get_environment("CYBERSAND_AIR_PREFETCH_BASELINE_SHA256")
	check(not expected_hash.is_empty() and baseline_code.sha256_text() == expected_hash,
		"independently supplied baseline SHA256")
	var candidate_code := FileAccess.get_file_as_string("res://shaders/material_palette.gdshader")
	check(baseline_code != candidate_code, "candidate differs from baseline")
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_AIR_HDR_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless float framebuffer encoder self-test")
	if not control.ok:
		quit(1)
		return
	current = ImageTexture.create_from_image(fixture("air"))
	previous = ImageTexture.create_from_image(fixture("neighbours", 1))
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
	var cases: Array[Dictionary] = [
		{"name": "stock_all_air_conditions", "current": "air", "previous": "air"},
		{"name": "stock_neighbour_relief", "current": "neighbours", "previous": "neighbours"},
		{"name": "nonair_catalogue_control", "current": "catalogue", "previous": "catalogue", "blend": 0.375},
	]
	for edit: int in range(1, 6):
		cases.append({"name": "inplace_alpha_program_variation_%d" % edit, "current": "neighbours",
			"previous": "air", "edit": edit, "flair": [0, 10, 29, 41, 50][edit - 1],
			"transparent": true, "water": 2.0, "blend": 1.0,
			"camera": Vector2(0.375, 0.625), "native_mapping": true})
	for blend: float in [0.0, 0.375, 1.0]:
		cases.append({"name": "current_air_previous_water_%s" % str(blend), "current": "air",
			"previous": "water", "edit": 5, "flair": 255, "water": 2.0, "blend": blend})
		cases.append({"name": "current_flora_previous_air_%s" % str(blend), "current": "botanical",
			"previous": "air", "edit": 5, "flair": 41, "water": 2.0, "blend": blend})
	cases.append({"name": "replace_float_program", "current": "neighbours", "previous": "water",
		"edit": 3, "flair": 29, "float_program": true, "replace": true, "water": 2.0, "blend": 0.375})
	cases.append({"name": "inplace_float_program", "current": "neighbours", "previous": "air",
		"edit": 4, "flair": 50, "float_program": true, "water": 1.0, "blend": 0.875})
	cases.append({"name": "live_uniform_rgba8_palette", "current": "air", "previous": "air",
		"edit": 2, "uniform_palette": true, "transparent": true})
	cases.append({"name": "replace_uniform_float_palette", "current": "air", "previous": "air",
		"edit": 3, "uniform_palette": true, "float_palette": true, "replace": true, "transparent": true})
	cases.append({"name": "inplace_uniform_float_palette", "current": "air", "previous": "air",
		"edit": 4, "uniform_palette": true, "float_palette": true, "transparent": true})
	cases.append({"name": "smaller_texture_shape_fallback", "current": "air", "previous": "air",
		"edit": 5, "small_palette": true, "replace": true, "transparent": true})
	if "--foundation-air-benchmark" in OS.get_cmdline_user_args():
		await benchmark(baseline_code, candidate_code)
		return
	var smoke: bool = "--foundation-air-smoke" in OS.get_cmdline_user_args()
	if smoke: cases = [cases[0], cases[7]]
	var variants: Array[bool] = [false, true]
	if "--foundation-air-production-backend" in OS.get_cmdline_user_args():
		variants = [Selector.uses_bounded_crossfade()]
	for bounded: bool in variants:
		var define: String = Selector.BOUNDED_CROSSFADE_DEFINE if bounded else ""
		var baseline := Shader.new()
		baseline.code = define + baseline_code
		var candidate := Shader.new()
		candidate.code = define + candidate_code
		selected_shader = baseline
		var reference := make_target()
		selected_shader = candidate
		var changed := make_target()
		for row: Dictionary in cases:
			for cached: bool in [false, true]:
				# Mutate immediately before BOTH first-draw arms, including the
				# cache variant, so every retained row proves live publication.
				var phase: int = rows + 1
				current.update(fixture(str(row.current), phase))
				previous.update(fixture(str(row.previous), phase + 1))
				row["time"] = 1.25 + float(rows) * 0.125
				edit_live(row)
				activate_pair(reference, changed, row, cached)
				var first: Dictionary = await pair_frame(reference, changed, str(row.name) + "-first", 1)
				activate_pair(reference, changed, row, cached)
				var steady: Dictionary = await pair_frame(reference, changed, str(row.name) + "-steady", 3)
				check(admissible(first) and admissible(steady), "strict first/steady float bytes: " + str(row.name))
				rows += 1
				print("FOUNDATION_AIR_PREFETCH_ROW ", JSON.stringify({"name": row.name,
					"bounded": bounded, "cached": cached, "first": first, "steady": steady,
					"cache_reference": reference.cache.status(), "cache_candidate": changed.cache.status(),
					"program_format": program.get_format(), "program_instance": program.get_instance_id(),
					"lut_instance": lut.get_instance_id(), "phase": phase, "time": row.time}))
			reference.cache.disable("between_rows")
			changed.cache.disable("between_rows")
		reference.viewport.queue_free()
		changed.viewport.queue_free()
		await process_frame
	check(rows == cases.size() * variants.size() * 2, "complete declared direct/cache/backend population")
	print("FOUNDATION_AIR_PREFETCH ", JSON.stringify({"failures": failures, "rows": rows,
		"baseline_source": BASELINE_SOURCE, "baseline_shader_sha256": baseline_code.sha256_text(),
		"candidate_shader_sha256": candidate_code.sha256_text(),
		"renderer": RenderingServer.get_video_adapter_name(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"scope": "Strict first/steady RGBAF bytes against frozen Q; live program, palette, condition and history edits. Forced bounded on OpenGL is not ANGLE qualification."}))
	quit(0 if failures == 0 else 1)
