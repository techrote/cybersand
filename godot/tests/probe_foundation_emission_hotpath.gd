extends SceneTree
## Exact live-LUT emission comparison against a frozen source on one renderer.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Candidate = preload("res://shaders/material_emission.gdshader")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const WORLD := Vector2i(1024, 576)
const OUTPUT := Vector2i(512, 288)
var failures := 0
var hdr_readback = HdrReadback.new()

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("FOUNDATION_EMISSION_HOTPATH: " + message)

func fixture(kind: String, phase: int) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	result.fill(Color(0, 0, 0, 1))
	if kind == "quiet":
		for id: int in [0, 2, 3, 58]:
			var index: int = [0, 2, 3, 58].find(id)
			result.fill_rect(Rect2i(index * 256, 0, 256, WORLD.y), Color(id / 255.0,
				float((phase * 71 + index * 63) % 256) / 255.0, 0, 1))
		return result
	if kind == "architecture":
		result.fill_rect(Rect2i(0, 480, WORLD.x, 96), Color(58.0 / 255.0, 0, 0, 1))
		for x: int in range(16, WORLD.x - 16, 64):
			result.fill_rect(Rect2i(x, 32, 8, 448), Color(28.0 / 255.0, float(phase) / 255.0, 0, 1))
			result.fill_rect(Rect2i(x, 192, 48, 8), Color(7.0 / 255.0, 0, 0, 1))
		return result
	if kind == "single":
		result.set_pixel(128 + phase % 2, 128 + phase / 2, Color(34.0 / 255.0, 1, 0, 1))
		return result
	for id: int in range(198):
		result.fill_rect(Rect2i((id % 22) * 46, (id / 22) * 64, 44, 62),
			Color(id / 255.0, float((id * 37 + phase * 71) % 256) / 255.0, 0, 1))
	return result

func digest(image: Image) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(image.get_data())
	return hash.finish().hex_encode()

func target(shader: Shader) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = OUTPUT
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var drawable := ColorRect.new()
	drawable.size = Vector2(OUTPUT)
	var material := ShaderMaterial.new()
	material.shader = shader
	drawable.material = material
	viewport.add_child(drawable)
	return {"viewport": viewport, "material": material}

func capture(value: Dictionary, samples: int) -> Dictionary:
	value.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	# Freeze the actual first frame before the diagnostic encoder draws.
	value.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var first: Image = await hdr_readback.read(value.viewport.get_texture(), value.viewport.size)
	var first_hash: String = digest(first)
	value.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var before: int = Engine.get_frames_drawn()
	var times: Array[int] = []
	for index: int in range(samples):
		var start: int = Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		times.append(Time.get_ticks_usec() - start)
	var after: int = Engine.get_frames_drawn()
	value.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var frame: Image = await hdr_readback.read(value.viewport.get_texture(), value.viewport.size)
	# Explicitly separate forced draw/sync samples from actual engine frames.
	# force_draw() does not advance Engine.get_frames_drawn().
	var frame_intervals: Array[int] = []
	value.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var natural_before: int = Engine.get_frames_drawn()
	var last_frame_usec: int = Time.get_ticks_usec()
	for index: int in range(3 if samples == 1 else 8):
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		frame_intervals.append(now - last_frame_usec)
		last_frame_usec = now
	var natural_after: int = Engine.get_frames_drawn()
	check(natural_after > natural_before, "actual drawn-frame progression missing")
	value.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var hash: String = digest(frame)
	check(first_hash == hash, "first drawn frame was stale")
	return {"sha256": hash, "first_draw_sha256": first_hash,
		"draw_sync_usec": times, "engine_drawn_frame_delta": after - before,
		"natural_frame_intervals_usec": frame_intervals,
		"natural_drawn_frame_delta": natural_after - natural_before,
		"format": frame.get_format(), "_frame": frame}

func compare_frames(reference: Image, candidate: Image) -> Dictionary:
	var changed := 0
	var max_rgb := 0.0
	var max_alpha := 0.0
	for y: int in range(reference.get_height()):
		for x: int in range(reference.get_width()):
			var a: Color = reference.get_pixel(x, y)
			var b: Color = candidate.get_pixel(x, y)
			if a != b: changed += 1
			max_rgb = maxf(max_rgb, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
			max_alpha = maxf(max_alpha, absf(a.a - b.a))
	return {"changed_pixels": changed, "max_rgb": max_rgb, "max_alpha": max_alpha}

func run() -> void:
	var path: String = OS.get_environment("CYBERSAND_FOUNDATION_F4_EMISSION")
	if DisplayServer.get_name() == "headless" or path.is_empty() or not FileAccess.file_exists(path):
		check(false, "display and frozen F4 emission shader required")
		quit(1)
		return
	hdr_readback.initialize(root)
	var readback_control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(readback_control))
	check(readback_control.ok, "lossless HDR readback round trip")
	if not readback_control.ok:
		quit(1)
		return
	var reference := Shader.new()
	reference.code = FileAccess.get_file_as_string(path)
	var selected: Shader = Candidate
	var candidate_path: String = OS.get_environment("CYBERSAND_FOUNDATION_CANDIDATE_EMISSION")
	if not candidate_path.is_empty():
		selected = Shader.new()
		selected.code = FileAccess.get_file_as_string(candidate_path)
	var targets := {"F4": target(reference), "Candidate": target(selected)}
	var plane := ImageTexture.create_from_image(fixture("quiet", 0))
	var original: Image = Appearance.create_program_image()
	var program := ImageTexture.create_from_image(original)
	var smoke: bool = "--foundation-emission-smoke" in OS.get_cmdline_user_args()
	var cases: Array[Dictionary] = [
		{"name": "quiet_default", "kind": "quiet"},
		{"name": "quiet_certificate", "kind": "quiet", "absent": true},
		{"name": "architecture_cold", "kind": "architecture"},
		{"name": "catalogue", "kind": "catalogue"},
	]
	if not smoke:
		cases.append({"name": "quiet_live_emission", "kind": "quiet", "absent": true, "edit": "emission"})
		cases.append({"name": "quiet_live_zero_colour", "kind": "quiet", "absent": true, "edit": "zero_colour"})
		cases.append({"name": "quiet_restored", "kind": "quiet", "absent": true})
		for phase: int in range(4):
			cases.append({"name": "single_emitter_%d" % phase, "kind": "single", "phase": phase})
		for phase: int in range(3):
			cases.append({"name": "live_conditions_%d" % phase, "kind": "catalogue", "phase": phase + 1,
				"time": 0.375 + phase * 4.125, "camera": Vector2(0.375 + phase * 0.5, -0.625)})
		cases.append({"name": "full_resolution_footprint", "kind": "catalogue", "view": Vector2(OUTPUT), "phase": 2})
		cases.append({"name": "world_edge_clamping", "kind": "catalogue", "camera": Vector2(1007.25, 563.75), "phase": 3})
	var count := 0
	for row: Dictionary in cases:
		var selected_case: String = OS.get_environment("CYBERSAND_FOUNDATION_EMISSION_CASE")
		if not selected_case.is_empty() and row.name != selected_case: continue
		plane.update(fixture(row.kind, int(row.get("phase", 0))))
		var edited: Image = original.duplicate()
		if row.has("edit"):
			for id: int in [0, 2, 3, 58]:
				edited.set_pixel(2, id, Color(1, 1, 0.35, 1.75))
				edited.set_pixel(3, id, Color(1.25, 0.7, 2.5, 27))
				if row.edit == "zero_colour": edited.set_pixel(3, id, Color(0, 0, 0, 27))
		program.update(edited)
		for name: String in targets:
			var material: ShaderMaterial = targets[name].material
			var uniforms := {"world_texture": plane, "material_program_lut": program,
				"world_size_px": Vector2(WORLD), "view_size_px": row.get("view", Vector2(WORLD)),
				"camera_origin_px": row.get("camera", Vector2.ZERO), "condition_projection_enabled": 1.0,
				"presentation_time_override": row.get("time", 1.25),
				"ambient_sources_absent": row.get("absent", false)}
			for key: String in uniforms: material.set_shader_parameter(key, uniforms[key])
		var order: Array[String] = ["F4", "Candidate"]
		if not smoke and row.kind in ["quiet", "architecture"]:
			order.assign(["F4", "Candidate", "Candidate", "F4"])
		var reference_hash := ""
		var reference_frame: Image
		for name: String in order:
			var result: Dictionary = await capture(targets[name], 1 if smoke else 33)
			var frame: Image = result._frame
			result.erase("_frame")
			if reference_hash.is_empty():
				reference_hash = result.sha256
				reference_frame = frame
			if result.sha256 != reference_hash:
				result["difference"] = compare_frames(reference_frame, frame)
				var output: String = OS.get_environment("CYBERSAND_FOUNDATION_EMISSION_FRAME_OUTPUT")
				if not output.is_empty():
					DirAccess.make_dir_recursive_absolute(output)
					for pair: Array in [["reference", reference_frame], ["candidate", frame]]:
						var file := FileAccess.open(output.path_join(str(row.name) + "-" + str(pair[0]) + ".image-data"), FileAccess.WRITE)
						file.store_buffer(pair[1].get_data())
						file.close()
			check(result.sha256 == reference_hash, "exact framebuffer mismatch: " + str(row.name) + ":" + name)
			result.merge({"name": row.name, "arm": name, "shader_sha256": targets[name].material.shader.code.sha256_text()}, true)
			print("FOUNDATION_EMISSION_HOTPATH_ROW ", JSON.stringify(result))
			count += 1
	print("FOUNDATION_EMISSION_HOTPATH ", JSON.stringify({"failures": failures, "rows": count,
		"cases": cases.size(), "smoke_only": smoke, "renderer": RenderingServer.get_video_adapter_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"scope": "Same-host exact framebuffer and synchronized emission draw; not owner FPS or whole-application qualification"}))
	quit(0 if failures == 0 else 1)
