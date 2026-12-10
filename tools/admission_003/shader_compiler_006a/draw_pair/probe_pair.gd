extends "res://tests/probe_foundation_palette_crossfade_reference.gd"
## New architecture diagnostic. Original fixture bodies are inherited unchanged;
## this runner is not an original Main60/cold90 or original numerical admission.

const PairAdapter = preload("res://diagnostic/pair_adapter.gd")
const DomainPlane = preload("res://diagnostic/original_domain_plane.gd")
var request: Dictionary
var target: Dictionary
var graph: Array[Dictionary] = []
var cache
var pair
var records: Array[Dictionary] = []
var output_dir := ""
var entered_usec := 0
var first_return_usec := 0
var active_modes: Dictionary = {}
var readback_initialized := false
var expected_programs: Array[String] = []

func _initialize() -> void:
	entered_usec = Time.get_ticks_usec()
	run.call_deferred()

func _load_program(path: String, expected: String) -> Shader:
	var bytes := FileAccess.get_file_as_bytes(path)
	var code := bytes.get_string_from_utf8()
	check(code.sha256_text() == expected, "program source differs: " + path)
	var shader := Shader.new()
	shader.code = code
	return shader

func _program_for_domain() -> Shader:
	var domain: String = request.domain
	if domain == "native": return Palette
	return Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME) \
		if str(request.mode).begins_with("history-") else Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)

func _setup() -> void:
	target = make_target()
	target.material.shader = _program_for_domain()
	check(target.material.shader.code.sha256_text() == request.control_sha256, "B control program identity")
	graph = [{"label": "final", "viewport": target.viewport, "drawable": target.drawable, "material": target.material}]
	if request.mode != "direct":
		cache = Cache.new()
		if str(request.mode).begins_with("history-"):
			cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
		cache.initialize(target.viewport)
		graph.append({"label": "combined", "viewport": cache.viewport, "drawable": cache.drawable, "material": cache.material})
		for index: int in range(2):
			graph.append({"label": "current-side" if index == 0 else "previous-side",
				"viewport": cache._side_viewports[index], "drawable": cache._side_drawables[index],
				"material": cache._side_materials[index]})
	if request.arm == "single":
		var entry: Dictionary = request.programs[request.single_candidate]
		target.material.shader = _load_program(entry.path, entry.sha256)
		expected_programs.append(entry.sha256)
	elif request.arm == "pair" and request.domain == "complete-bounded":
		var shaders: Array[Shader] = []
		for name: String in ["draw_building", "draw_complement"]:
			var entry: Dictionary = request.programs[name]
			shaders.append(_load_program(entry.path, entry.sha256))
			expected_programs.append(entry.sha256)
		pair = PairAdapter.new()
		check(pair.initialize(shaders), pair.error)
		for entry: Dictionary in graph:
			check(pair.attach(entry.label, entry.viewport, entry.drawable, entry.material), pair.error)
	else:
		expected_programs.append(target.material.shader.code.sha256_text())

func _rows() -> Array[Dictionary]:
	var cases: Array[Dictionary] = []
	# An all-ID first frame submits both components before any reader or warmup.
	cases.append({"name": "all256_first", "plane": "all256", "phase": 0, "blend": 0.375, "water": 2.0})
	if request.smoke:
		cases.append({"name": "partition_quad_edges", "plane": "edges", "phase": 1, "blend": 0.375, "water": 2.0, "transparent": true})
		cases.append({"name": "current81_previous1_and2", "plane": "cross81", "phase": 0, "blend": 0.375, "water": 2.0})
		cases.append({"name": "all256_settled", "plane": "all256", "phase": 3, "blend": 1.0, "water": 1.0})
		cases.append({"name": "all256_swapped_r8", "plane": "all256", "phase": 5, "blend": 0.375, "channels": 1, "swap": true})
		return cases
	for transparent: bool in [false, true]:
		for original: Dictionary in reference_cases(false):
			var row: Dictionary = original.duplicate(true)
			row["transparent"] = transparent
			row["name"] = str(row.name) + ("_transparent" if transparent else "_background")
			cases.append(row)
	for channels: int in [1, 2]:
		for swap: bool in [false, true]:
			cases.append({"name": "all256_r%d_swap%s" % [channels, str(swap)], "plane": "all256",
				"phase": 5 + channels, "channels": channels, "swap": swap,
				"blend": 0.375, "water": 2.0, "transparent": swap})
	for phase: int in range(3):
		cases.append({"name": "partition_edges_%d" % phase, "plane": "edges", "phase": phase,
			"blend": [-0.25, 0.375, 1.25][phase], "water": float(phase), "transparent": phase == 1})
	for phase: int in range(2):
		cases.append({"name": "building81_cross_history_%d" % phase, "plane": "cross81", "phase": phase,
			"blend": 0.375, "water": 2.0, "transparent": phase == 1})
	return cases

func _edge_plane(phase: int) -> Image:
	var image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	var ids: Array[int] = [0, 80, 81, 82, 130, 131, 132, 197, 198, 255, 3, 4, 6, 28, 67, 97]
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			var id: int = ids[(x + y * 7 + phase) % ids.size()]
			image.set_pixel(x, y, Color(float(id) / 255.0, float((x * 13 + y * 17 + phase * 71) % 256) / 255.0, 0, 1))
	return image

func _set_inputs(row: Dictionary, index: int) -> void:
	var kind: String = row.get("kind", "transition")
	var current_image: Image
	var previous_image: Image
	if row.get("plane", "") == "all256":
		var maker := DomainPlane.new()
		current_image = maker.domain_plane("mask_0", row.get("phase", index))
		previous_image = maker.domain_plane("mask_0", row.get("phase", index) + 83)
	elif row.get("plane", "") == "cross81":
		current_image = Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
		previous_image = Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
		for y: int in range(WORLD.y):
			for x: int in range(WORLD.x):
				var building: bool = ((x / 3 + y / 3 + int(row.phase)) % 2) == 0
				var other := 1.0 if ((x / 6 + y / 6) % 2) == 0 else 2.0
				current_image.set_pixel(x, y, Color((81.0 if building else other) / 255.0, 0.5, 0, 1))
				previous_image.set_pixel(x, y, Color((other if building else 81.0) / 255.0, 0.5, 0, 1))
	elif row.get("plane", "") == "edges":
		current_image = _edge_plane(row.get("phase", index))
		previous_image = _edge_plane(row.get("phase", index) + 5)
	else:
		current_image = transition_plane(row.get("inverse", false), false, index, kind)
		previous_image = transition_plane(row.get("inverse", false), true, index, kind)
	if int(row.get("channels", 2)) == 1:
		current_image.convert(Image.FORMAT_R8)
		previous_image.convert(Image.FORMAT_R8)
	# New immutable publications, then the literal current/previous aliases.
	current = ImageTexture.create_from_image(current_image)
	previous = ImageTexture.create_from_image(previous_image)
	if row.get("swap", false):
		var old_current := current
		current = previous
		previous = old_current
	var edited := program_image.duplicate()
	if row.get("edit", false):
		edited.set_pixel(2, 28, Color(0.125, 0.875, 0.75, 2.5))
		edited.set_pixel(3, 28, Color(1.75, 0.65, 0.25, 41))
		edited.set_pixel(2, 165, Color(0.375, 0.625, 0.25, 1.25))
	program.update(edited)
	row["time"] = 1.25 + index * 0.375
	row["camera"] = Vector2(-0.375, 0.625)
	row["native_mapping"] = true
	row["fitted"] = Vector4(0.035, 0.055, 0.905, 0.88)
	configure(target, row)
	if cache != null:
		cache.update(target.material, current, Vector2(WORLD), row.camera, Vector2(OUTPUT), request.mode != "history-raster")
	# Inactive original targets can have no assigned source yet. They are never
	# drawn, but need the same ABI before the diagnostic mirror is inspected.
	for entry: Dictionary in graph:
		if entry.material.shader == null: entry.material.shader = target.material.shader
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if pair != null:
		check(pair.synchronize(), pair.error)
	active_modes.clear()
	for entry: Dictionary in graph:
		active_modes[entry.label] = entry.viewport.render_target_update_mode
	row["current_sha256"] = digest(current.get_image())
	row["previous_sha256"] = digest(previous.get_image())
	row["program_sha256"] = digest(program.get_image())
	row["input_planes"] = {}
	for label: String in ["current", "previous"]:
		var image: Image = current.get_image() if label == "current" else previous.get_image()
		var name := "row-%03d-input-%s.raw" % [index, label]
		var file := FileAccess.open(output_dir.path_join(name), FileAccess.WRITE)
		check(file != null, "input plane custody")
		if file != null:
			file.store_buffer(image.get_data())
			file.close()
		row.input_planes[label] = {"path": name, "sha256": digest(image),
			"format": image.get_format(), "size": [image.get_width(), image.get_height()],
			"bytes": image.get_data().size()}
	row["physical_mapping"] = {}
	for uniform: String in ["content_screen_origin", "content_screen_size", "world_zero_screen", "world_units_per_screen_pixel"]:
		var value: Vector2 = target.material.get_shader_parameter(uniform)
		row.physical_mapping[uniform] = [value.x, value.y]

func _freeze() -> void:
	for entry: Dictionary in graph: entry.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _single_inventory() -> Dictionary:
	if request.arm != "single": return {}
	var shader_sha: String = target.material.shader.code.sha256_text()
	var world: Vector2 = target.material.get_shader_parameter("world_size_px")
	var bits: int = PackedFloat32Array([world.x]).to_byte_array().decode_u32(0)
	var drawables := 0
	for child: Node in target.viewport.get_children():
		if child is TextureRect: drawables += 1
	var record := {"shader_sha256": shader_sha, "drawable_count": drawables,
		"material_attached": target.drawable.material == target.material,
		"current_texture_same": target.drawable.texture == current,
		"current_uniform_same": target.material.get_shader_parameter("current_world_texture") == current,
		"previous_uniform_same": target.material.get_shader_parameter("previous_world_texture") == previous,
		"world_size_px": [world.x, world.y], "world_x_float_bits": bits, "result_index": bits & 1}
	check(shader_sha == expected_programs[0] and drawables == 1 and record.material_attached
		and record.current_texture_same and record.current_uniform_same and record.previous_uniform_same,
		"single-program source and immutable publications must remain attached")
	return record

func _activate() -> void:
	for entry: Dictionary in graph: entry.viewport.render_target_update_mode = active_modes[entry.label]

func _write_frame(label: String, image: Image) -> Dictionary:
	check(image != null and not image.is_empty() and image.get_format() == Image.FORMAT_RGBAF, "lossless finite HDR frame: " + label)
	if image == null or image.is_empty(): return {"valid": false}
	var raw := image.get_data()
	var path := output_dir.path_join(label + ".rgba32f")
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null, "raw frame custody: " + label)
	if file != null:
		file.store_buffer(raw)
		file.close()
	return {"valid": true, "path": label + ".rgba32f", "sha256": digest(image),
		"size": [image.get_width(), image.get_height()], "format": image.get_format(), "bytes": raw.size()}

func _read_graph(stem: String) -> Dictionary:
	var captured := {}
	for entry: Dictionary in graph:
		if active_modes[entry.label] == SubViewport.UPDATE_DISABLED: continue
		var image: Image = await hdr_readback.read(entry.viewport.get_texture(), entry.viewport.size)
		captured[entry.label] = _write_frame(stem + "-" + str(entry.label), image)
	return captured

func _time_graph(samples: int) -> Array[int]:
	_activate()
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var times: Array[int] = []
	for index: int in range(samples):
		var began := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		times.append(Time.get_ticks_usec() - began)
	_freeze()
	return times

func _refresh_graph_bindings(row: Dictionary) -> void:
	if cache != null:
		cache.update(target.material, current, Vector2(WORLD), row.camera, Vector2(OUTPUT), request.mode != "history-raster")
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if pair != null: check(pair.synchronize(), pair.error)
	for entry: Dictionary in graph: active_modes[entry.label] = entry.viewport.render_target_update_mode

func _adverse_frame(stem: String) -> Dictionary:
	_activate()
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	_freeze()
	var image: Image = await hdr_readback.read(target.viewport.get_texture(), target.viewport.size)
	return _write_frame(stem, image)

func _adverse_controls(row: Dictionary, expected: Dictionary) -> Dictionary:
	# Performed only after the first and steady comparison/timing. These are
	# explicit negative controls and are never submitted as complete-pair output.
	var result := {}
	var original_colour: Variant = target.material.get_shader_parameter("player_colour")
	target.material.set_shader_parameter("player_colour", Color(0.125, 1.5, 0.875, 1.0))
	_refresh_graph_bindings(row)
	result["changed_player"] = await _adverse_frame("adverse-changed-player")
	check(result.changed_player.sha256 != expected.sha256, "changed-player negative control must differ")
	target.material.set_shader_parameter("player_colour", original_colour)
	_refresh_graph_bindings(row)
	if pair != null:
		var companion: TextureRect = pair.records[0].companion
		companion.visible = false
		result["missing_complement"] = await _adverse_frame("adverse-missing-complement")
		check(result.missing_complement.sha256 != expected.sha256, "missing component negative control must differ")
		companion.visible = true
		check(pair.synchronize(), pair.error)
	_freeze()
	return result

func run() -> void:
	var request_path := OS.get_environment("CYBERSAND_006A_PAIR_REQUEST")
	request = JSON.parse_string(FileAccess.get_file_as_string(request_path))
	if DisplayServer.get_name() == "headless" or request.is_empty():
		check(false, "actual display and explicit standalone request required")
		quit(2)
		return
	output_dir = request.output
	DirAccess.make_dir_recursive_absolute(output_dir)
	check(request.arm in ["baseline", "pair", "single"], "registered arm")
	check(request.domain in ["complete-bounded", "native"], "explicit shader domain")
	check(request.pair_representation in ["discard", "guarded", "guarded_zero"], "explicit pair representation")
	check(request.pair_representation == "discard" or (request.arm == "pair" and request.domain == "complete-bounded"),
		"guarded ownership is bounded pair only")
	if request.arm == "single":
		check(request.mode == "direct" and request.domain == "complete-bounded" and request.driver == "opengl3_angle"
			and request.single_candidate in ["indexed_result", "neighbor_consumers", "overlay_override", "particle_density_guard", "cell_owner_final", "corrosion_contribution_guard", "neighbor_complement", "water_byte_shift", "water_oriented_rank", "water_neighbour_reuse"], "registered direct single-program source")
	else:
		check(request.single_candidate == null, "unexpected single-program source")
	check(RenderingServer.get_current_rendering_driver_name() == request.driver, "actual requested backend")
	check(Palette.code.sha256_text() == request.baseline_sha256, "exact B canonical control source")
	_setup()
	lut = Appearance.create_texture()
	lut_image = lut.get_image()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var index := 0
	for row: Dictionary in _rows():
		_set_inputs(row, index)
		if failures != 0: break
		var graph_before: Array = pair.inventory() if pair != null else []
		var single_before := _single_inventory()
		var began := Time.get_ticks_usec()
		var before := Engine.get_frames_drawn()
		print("CYBERSAND_006A_PAIR_SUBMIT ", JSON.stringify({"row": index, "name": row.name,
			"monotonic_usec": began, "arm": request.arm, "required_programs": expected_programs}))
		await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		var returned_usec := Time.get_ticks_usec()
		var elapsed := returned_usec - began
		if index == 0: first_return_usec = returned_usec - entered_usec
		var counter_at_return := Engine.get_frames_drawn()
		_freeze()
		print("CYBERSAND_006A_PAIR_RETURN ", JSON.stringify({"row": index, "first_frame_wait_usec": elapsed,
			"fixture_first_return_usec": first_return_usec, "returned_usec": returned_usec,
			"counter_before": before, "counter_at_return": counter_at_return}))
		# Pinned4.7 increments Engine.frames_drawn after the synchronous draw()
		# returns, after this post-draw coroutine. Preserve the first framebuffer
		# and its clock, then observe that bookkeeping at the next CPU frame.
		# The complete candidate graph remains disabled throughout this witness.
		await process_frame
		var counter_after_witness := Engine.get_frames_drawn()
		var counter_observed_usec := Time.get_ticks_usec()
		var frozen := true
		for entry: Dictionary in graph:
			frozen = frozen and entry.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED
		var drawn := counter_after_witness - before
		check(frozen and drawn > 0, "natural draw counter must advance while first target images remain frozen")
		var counter_witness := {"before": before, "at_return": counter_at_return,
			"after_cpu_frame": counter_after_witness, "returned_usec": returned_usec,
			"observed_usec": counter_observed_usec, "all_targets_frozen": frozen}
		print("CYBERSAND_006A_PAIR_COUNTER_WITNESS ", JSON.stringify({"row": index, "witness": counter_witness}))
		if not readback_initialized:
			hdr_readback.initialize(root)
			var control: Dictionary = await hdr_readback.self_test()
			print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
			check(control.ok, "unchanged finite HDR encoder self-test")
			readback_initialized = true
		var first := await _read_graph("row-%03d-first" % index)
		var times: Array[int] = await _time_graph(3)
		var steady := await _read_graph("row-%03d-steady" % index)
		var state: Dictionary = cache.status() if cache != null else {}
		var adverse: Dictionary = await _adverse_controls(row, steady.final) if index == 0 else {}
		var record := {"index": index, "row": row, "first": first, "steady": steady,
			"first_frame_wait_usec": elapsed, "draw_sync_usec": times, "cache": state,
			"graph": graph_before, "active_targets": active_modes.duplicate(), "natural_draw_delta": drawn,
			"adverse_controls": adverse, "counter_witness": counter_witness, "single_inventory": single_before}
		records.append(record)
		print("CYBERSAND_006A_PAIR_ROW ", JSON.stringify(record))
		index += 1
	check(index == (5 if request.smoke else 58), "registered standalone case population")
	var result := {"schema": "cybersand.006a.draw-pair-runtime.v1", "arm": request.arm,
		"domain": request.domain, "mode": request.mode, "smoke": request.smoke,
		"pair_representation": request.pair_representation,
		"single_candidate": request.single_candidate,
		"failures": failures, "rows": records, "fixture_first_return_usec": first_return_usec,
		"expected_drawn_programs": expected_programs, "baseline_source_sha256": Palette.code.sha256_text(),
		"godot": Engine.get_version_info(), "driver": RenderingServer.get_current_rendering_driver_name(),
		"display": DisplayServer.get_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"whole_graph_timing": "force_draw plus force_sync, encoder disabled; not a GPU-only timer",
		"readback": "unchanged lossless finite RGBA16F via packed RGBA8 encoder",
		"control_only_resources": "B source/control ShaderMaterials may parse but are never attached to an active pair drawable; any compiler work remains inside process timing",
		"admission": "standalone architecture diagnostic; no original Main60/cold90 or numerical gate credit"}
	print("CYBERSAND_006A_PAIR_RESULT ", JSON.stringify(result))
	var file := FileAccess.open(output_dir.path_join("runtime.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "  ") + "\n")
		file.close()
	else: failures += 1
	quit(0 if failures == 0 else 1)
