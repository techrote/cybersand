extends "res://tests/probe_foundation_full_history_natural.gd"
## Additive full-HD component experiment. Original B fixture and HDR reader
## methods remain inherited byte-for-byte; this is not a Main/FPS admission.

const PairAdapter = preload("res://diagnostic/pair_adapter.gd")
const ExtraFixtures = preload("res://diagnostic/execution_fixtures.gd")
var request: Dictionary
var arms: Dictionary = {}
var display: TextureRect
var row: Dictionary
var output_dir := ""
var snapshots: Dictionary = {}
var inputs: Dictionary = {}

func _load_shader(path: String, expected: String) -> Shader:
	var code := FileAccess.get_file_as_string(path)
	check(code.sha256_text() == expected, "registered shader bytes: " + path)
	var shader := Shader.new()
	shader.code = code
	return shader

func _save_image(image: Image, name: String) -> Dictionary:
	check(image != null and not image.is_empty(), "nonempty raw image: " + name)
	if image == null or image.is_empty(): return {}
	var raw := image.get_data()
	var file := FileAccess.open(output_dir.path_join(name), FileAccess.WRITE)
	check(file != null, "raw image custody: " + name)
	if file == null: return {}
	file.store_buffer(raw)
	file.close()
	return {"path": name, "sha256": digest(image), "bytes": raw.size(),
		"format": image.get_format(), "size": [image.get_width(), image.get_height()]}

func _control_program() -> Shader:
	if request.driver == "opengl3": return Palette
	if request.history == "ordinary":
		return Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	return Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)

func _setup_arm(label: String, shaders: Array[Shader]) -> Dictionary:
	var target := make_target()
	target.material.shader = _control_program()
	check(target.material.shader.code.sha256_text() == request.control_sha256, "original control source")
	configure(target, row)
	var graph: Array[Dictionary] = [{"label": "final", "viewport": target.viewport,
		"drawable": target.drawable, "control": target.material}]
	var original_cache = null
	if request.history != "ordinary":
		original_cache = Cache.new()
		original_cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
		original_cache.initialize(target.viewport)
		original_cache.update(target.material, current, row.view, row.camera,
			Vector2(proof_output_size), request.history == "full-grid")
		graph.append({"label": "combined", "viewport": original_cache.viewport,
			"drawable": original_cache.drawable, "control": original_cache.material})
		for index: int in range(2):
			graph.append({"label": "current-side" if index == 0 else "previous-side",
				"viewport": original_cache._side_viewports[index],
				"drawable": original_cache._side_drawables[index],
				"control": original_cache._side_materials[index]})
		var state: Dictionary = original_cache.status()
		check(state.side_active and state.side_raster == (request.history == "full-raster"),
			"requested original full-history graph must actually be admitted")
	var pair = null
	if shaders.size() == 2:
		pair = PairAdapter.new()
		check(pair.initialize(shaders), pair.error)
	for entry: Dictionary in graph:
		if entry.control.shader == null: entry.control.shader = target.material.shader
		if pair != null:
			check(pair.attach(entry.label, entry.viewport, entry.drawable, entry.control), pair.error)
		else:
			var material := ShaderMaterial.new()
			material.shader = shaders[0]
			entry["actual"] = material
			entry.drawable.material = material
			check(material.shader.get_shader_uniform_list() == entry.control.shader.get_shader_uniform_list(),
				"identical original shader uniform ABI")
			for info: Dictionary in entry.control.shader.get_shader_uniform_list():
				var uniform := StringName(info.get("name", ""))
				if not str(uniform).is_empty():
					material.set_shader_parameter(uniform, entry.control.get_shader_parameter(uniform))
		if entry.label == "final": entry.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		entry["active_mode"] = entry.viewport.render_target_update_mode
		RenderingServer.viewport_set_measure_render_time(entry.viewport.get_viewport_rid(), true)
	if pair != null: check(pair.synchronize(), pair.error)
	var arm := {"label": label, "target": target, "graph": graph, "cache": original_cache,
		"pair": pair, "shaders": shaders}
	_stop(arm)
	return arm

func _stop(arm: Dictionary) -> void:
	for entry: Dictionary in arm.graph:
		entry.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _activate(arm: Dictionary) -> void:
	for other: Dictionary in arms.values(): _stop(other)
	display.texture = arm.target.viewport.get_texture()
	for entry: Dictionary in arm.graph:
		entry.viewport.render_target_update_mode = entry.active_mode

func _binding_inventory(arm: Dictionary) -> Dictionary:
	var entries: Array[Dictionary] = []
	for entry: Dictionary in arm.graph:
		var same := true
		if arm.pair == null:
			for info: Dictionary in entry.control.shader.get_shader_uniform_list():
				var uniform := StringName(info.get("name", ""))
				if not str(uniform).is_empty() and entry.actual.get_shader_parameter(uniform) != entry.control.get_shader_parameter(uniform):
					same = false
			check(entry.drawable.material == entry.actual and entry.drawable.material != entry.control,
				"one actual candidate material, unattached original control")
		check(same, "immutable original uniform values")
		entries.append({"label": entry.label, "size": [entry.viewport.size.x, entry.viewport.size.y],
			"active_mode": entry.active_mode, "current_mode": entry.viewport.render_target_update_mode,
			"same_uniforms": same, "control_attached": entry.drawable.material == entry.control,
			"texture_bound": entry.drawable.texture != null,
			"source_sha256": entry.drawable.material.shader.code.sha256_text()})
	return {"graph": entries, "pair": arm.pair.inventory() if arm.pair != null else [],
		"cache": arm.cache.status() if arm.cache != null else {"active": false, "side_active": false},
		"current_sha256": digest(current.get_image()), "previous_sha256": digest(previous.get_image()),
		"program_sha256": digest(program.get_image()), "lut_sha256": digest(lut.get_image())}

func _snapshot(arm: Dictionary, phase: String) -> Dictionary:
	_activate(arm)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	_stop(arm)
	var image: Image = await hdr_readback.read(arm.target.viewport.get_texture(), proof_output_size)
	return _save_image(image, arm.label + "-" + phase + ".rgba32f")

func _block(arm: Dictionary, index: int) -> Dictionary:
	_activate(arm)
	var binding_before := _binding_inventory(arm)
	var intervals: Array[int] = []
	var cpu_ms: Array = []
	var gpu_ms: Array = []
	var frame_deltas: Array[int] = []
	var before: int = 0
	var last_frame: int = 0
	var last: int = 0
	var began: int = 0
	# Complete inventory/readback and allocation before the unchanged warmup.
	# The first timestamp is taken at the same post-draw boundary as every
	# subsequent timestamp, without an intervening binding inventory.
	for unused: int in range(24): await RenderingServer.frame_post_draw
	last = Time.get_ticks_usec()
	before = Engine.get_frames_drawn()
	last_frame = before
	began = last
	for unused: int in range(128):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var drawn := Engine.get_frames_drawn()
		intervals.append(now - last)
		frame_deltas.append(drawn - last_frame)
		last = now
		last_frame = drawn
		var cpu: Dictionary = {}
		var gpu: Dictionary = {}
		for entry: Dictionary in arm.graph:
			if entry.active_mode == SubViewport.UPDATE_DISABLED: continue
			var rid: RID = entry.viewport.get_viewport_rid()
			cpu[entry.label] = RenderingServer.viewport_get_measured_render_time_cpu(rid)
			gpu[entry.label] = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu_ms.append(cpu)
		gpu_ms.append(gpu)
	_stop(arm)
	check(last_frame - before == 128, "one natural draw per measured interval")
	for delta: int in frame_deltas: check(delta == 1, "individual natural draw progression")
	return {"index": index, "arm": arm.label, "warmup_frames": 24,
		"begin_boundary": "frame_post_draw",
		"interval_usec": intervals, "frame_deltas": frame_deltas,
		"begin_frame": before, "end_frame": last_frame,
		"natural_draw_delta": last_frame - before, "begin_usec": began, "end_usec": last,
		"viewport_cpu_ms": cpu_ms, "viewport_gpu_ms_raw": gpu_ms,
		"binding_before": binding_before, "binding_after": _binding_inventory(arm)}

func run() -> void:
	request = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CYBERSAND_006A_STEADY_REQUEST")))
	if request.is_empty():
		quit(1)
		return
	output_dir = request.output
	check(DisplayServer.get_name() != "headless", "actual graphical renderer required")
	check(RenderingServer.get_current_rendering_driver_name() == request.driver, "requested actual backend")
	proof_output_size = Vector2i(1920, 1080)
	root.size = proof_output_size
	DisplayServer.window_set_size(proof_output_size)
	timing_world = Vector2i(2048, 1024) if request.scene == "botanical-large" else WORLD
	var a: Image
	var b: Image
	if request.scene in ExtraFixtures.SCENES:
		a = ExtraFixtures.plane(request.scene, false)
		b = ExtraFixtures.plane(request.scene, true)
	elif request.scene == "botanical-large":
		a = natural_fixture("botany", false)
		b = natural_fixture("botany", true)
	elif request.scene == "water":
		a = natural_fixture("water", false)
		b = natural_fixture("water", true)
	elif request.scene == "botanical":
		a = fixture("botanical", 0)
		b = fixture("botanical", 1)
	elif request.scene in ["mechanical", "body-coverage-control"]:
		a = natural_fixture("architecture", false)
		b = natural_fixture("architecture", true)
	else:
		a = fixture("catalogue", 0)
		b = fixture("catalogue", 1)
	current = ImageTexture.create_from_image(a)
	previous = ImageTexture.create_from_image(b)
	inputs = {"current": _save_image(a, "input-current.rg8"), "previous": _save_image(b, "input-previous.rg8")}
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(1, 1, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0, 0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	row = {"view": Vector2(timing_world), "camera": Vector2.ZERO, "native_mapping": true,
		"fitted": Vector4(0, 0, 1, 1), "water": 2.0 if request.scene == "water" else 0.0,
		"blend": 0.375, "time": 2.5}
	# A separately named adverse workload, never substituted for ordinary scenes.
	if request.scene == "body-coverage-control": row["player"] = Vector2(35, 20)
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	check(control.ok, "original finite HDR round-trip control")
	var base: Array[Shader] = [_control_program()]
	var selected: Array[Shader] = []
	for spec: Dictionary in request.programs:
		selected.append(_load_shader(spec.path, spec.sha256))
	if request.driver == "opengl3" and selected.size() == 2:
		selected = [selected[0]]
	arms.B = _setup_arm("B", base)
	arms.C = _setup_arm("C", selected)
	if request.scene == "body-coverage-control":
		for arm: Dictionary in arms.values():
			# Explicit diagnostic input; production authored player dimensions stay unchanged.
			arm.target.material.set_shader_parameter("player_size_px", Vector2(106, 56))
			for entry: Dictionary in arm.graph:
				if arm.pair == null:
					entry.actual.set_shader_parameter("player_size_px", entry.control.get_shader_parameter("player_size_px"))
			if arm.pair != null: check(arm.pair.synchronize(), arm.pair.error)
	display = TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.size = Vector2(proof_output_size)
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(display)
	if failures != 0:
		quit(1)
		return
	snapshots.B_before = await _snapshot(arms.B, "before")
	snapshots.C_before = await _snapshot(arms.C, "before")
	var blocks: Array[Dictionary] = []
	var index := 0
	for label: String in ["B", "C", "C", "B"]:
		blocks.append(await _block(arms[label], index))
		index += 1
	snapshots.B_after = await _snapshot(arms.B, "after")
	snapshots.C_after = await _snapshot(arms.C, "after")
	check(snapshots.B_before.sha256 == snapshots.B_after.sha256, "B fixed-input framebuffer stable")
	check(snapshots.C_before.sha256 == snapshots.C_after.sha256, "candidate fixed-input framebuffer stable")
	check(snapshots.B_before.sha256 == snapshots.C_before.sha256, "strict B/candidate raw framebuffer equality")
	var result := {"schema": "cybersand.006a.steady-palette-observation.v1", "failures": failures,
		"scene": request.scene, "history": request.history, "candidate": request.candidate,
		"fixture": ExtraFixtures.description(request.scene) if request.scene in ExtraFixtures.SCENES else {
			"scene": request.scene, "scope": "Original B fixed-input component fixture or explicitly enlarged-body companion"},
		"input_size": [timing_world.x, timing_world.y],
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_video_adapter_name(), "vendor": RenderingServer.get_video_adapter_vendor(),
		"engine": Engine.get_version_info(), "output_size": [1920, 1080],
		"window_size": [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"root_size": [root.size.x, root.size.y],
		"vsync_mode": DisplayServer.window_get_vsync_mode(), "engine_max_fps": Engine.max_fps,
		"control_shader_sha256": request.control_sha256, "programs": request.programs,
		"readback_control": control, "readback": "lossless_rgba16f_via_packed_rgba8_to_rgba32f",
		"inputs": inputs, "snapshots": snapshots, "blocks": blocks,
		"interval_boundary": "frame_post_draw_to_frame_post_draw_v2",
		"gpu_timing": "unavailable_on_pinned_ANGLE_GLES_path" if request.driver == "opengl3_angle" else "native_query_path_raw_observations",
		"cpu_timing": "viewport rendering-submission wall milliseconds; three-frame ring delay; not total frame or GPU duration",
		"timing": "natural frame_post_draw intervals; no forced draw, sync, readback or print inside windows",
		"scope": "Displayed full-HD fixed-input palette component experiment; not Main, owner gameplay FPS, startup, or original numerical admission"}
	var file := FileAccess.open(output_dir.path_join("observation.json"), FileAccess.WRITE)
	check(file != null, "terminal observation custody")
	if file != null:
		file.store_string(JSON.stringify(result, "  ") + "\n")
		file.close()
	print("CYBERSAND_006A_STEADY_TERMINAL ", JSON.stringify({"failures": failures,
		"blocks": blocks.size(), "natural_intervals": 512, "candidate": request.candidate,
		"scene": request.scene, "history": request.history,
		"observation_sha256": FileAccess.get_sha256(output_dir.path_join("observation.json"))}))
	quit(0 if failures == 0 else 1)
