extends "res://tests/probe_foundation_palette_full_history.gd"
## Fixed-input natural ABBA component timing. No draw/sync calls in the measured
## windows. Nonendpoint Q/candidate images intentionally have different history.
const Q_SHADER_SHA := "03a49d5316f232281b479da516aba544826e03e5cc2d5f8176229984e6f7500f"
const Q_HELPER_SHA := "1d50c661d8119fcf643394b979b2fe42e7fdaf8e6bdc2868fc49d024e6667e5d"
var timing_world := WORLD

func configure(target: Dictionary, row: Dictionary) -> void:
	super.configure(target, row)
	target.material.set_shader_parameter("world_size_px", Vector2(timing_world))

func natural_fixture(kind: String, previous_side: bool) -> Image:
	if kind == "botany":
		var result := Image.create(2048, 1024, false, Image.FORMAT_RG8)
		for y: int in range(0, 1024, 16):
			for x: int in range(0, 2048, 16):
				var id: int = 167 + (x / 16 + (y / 16) * 11) % 31
				var condition: int = (x / 16 * 7 + y / 16 * 13 + 31 * int(previous_side)) % 256
				result.fill_rect(Rect2i(x, y, 16, 16), Color(id / 255.0, condition / 255.0, 0, 1))
		return result
	var result := fixture("architecture")
	if kind == "water":
		for y: int in range(20, 76, 7):
			for x: int in range(12, 156, 8):
				var condition: int = (x * 13 + y * 7 + 73 * int(previous_side)) % 256
				result.fill_rect(Rect2i(x, y, 8, 7), Color(3.0 / 255.0, condition / 255.0, 0, 1))
	elif previous_side:
		result.fill_rect(Rect2i(30, 58, 20, 14), Color(3.0 / 255.0, 128.0 / 255.0, 0, 1))
	return result

func statistics(samples: Array[int]) -> Dictionary:
	var ordered: Array[int] = samples.duplicate()
	ordered.sort()
	var count := ordered.size()
	return {"count": count, "median_usec": (ordered[count / 2 - 1] + ordered[count / 2]) / 2.0,
		"p95_usec": ordered[ceili(count * 0.95) - 1], "p99_usec": ordered[ceili(count * 0.99) - 1],
		"min_usec": ordered[0], "max_usec": ordered[-1]}

func activate(arm: Dictionary, row: Dictionary) -> void:
	configure(arm.target, row)
	arm.cache.update(arm.target.material, current, row.view, row.camera, Vector2(proof_output_size), true)
	var state: Dictionary = arm.cache.status()
	if arm.get("full_history_expected", false):
		if float(row.blend) == 1.0:
			check(not state.side_active and state.active == (row.view.x < 1000.0), "settled endpoint uses original cache/direct path")
		else:
			check(state.side_active and state.shader_shared and state.side_shader_shared, "full side pipeline must share the selected program")
			check(state.side_raster == (row.view.x > 1000.0), "expected grid/raster admission")
	else:
		check(state.active == (row.view.x < 1000.0), "frozen Q cache/direct admission")
	arm.target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func stop_arm(arm: Dictionary) -> void:
	arm.target.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	arm.cache.disable("timing_arm_inactive")

func frozen_image(arm: Dictionary, row: Dictionary) -> Image:
	activate(arm, row)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	stop_arm(arm)
	return await hdr_readback.read(arm.target.viewport.get_texture(), proof_output_size)

func natural_block(arm: Dictionary, row: Dictionary, count: int) -> Dictionary:
	activate(arm, row)
	for unused: int in range(6): await RenderingServer.frame_post_draw
	var state: Dictionary = arm.cache.status()
	var times: Array[int] = []
	var before: int = Engine.get_frames_drawn()
	var last: int = Time.get_ticks_usec()
	for unused: int in range(count):
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		times.append(now - last)
		last = now
	var progressed: int = Engine.get_frames_drawn() - before
	stop_arm(arm)
	check(progressed == count, "each measured interval requires one natural draw")
	return {"interval_usec": times, "natural_draw_delta": progressed, "cache": state}

func run() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "actual graphical renderer required")
		quit(1)
		return
	proof_output_size = Vector2i(1600, 900)
	var helper_path := OS.get_environment("CYBERSAND_FOUNDATION_Q_CACHE_REFERENCE")
	var q_source: Shader = load("res://shaders/frozen_q_palette.gdshader")
	check(q_source != null and q_source.code.sha256_text() == Q_SHADER_SHA, "frozen Q shader")
	check(FileAccess.file_exists(helper_path), "frozen Q helper required")
	if failures != 0:
		quit(1)
		return
	var helper_code := FileAccess.get_file_as_string(helper_path)
	check(helper_code.sha256_text() == Q_HELPER_SHA, "frozen Q helper identity")
	check(helper_code.count("res://shaders/material_palette.gdshader") == 1, "one canonical resource binding")
	check(helper_code.count("ShaderSelector.for_current_renderer(CanonicalPalette).code") == 1, "one canonical admission")
	if failures != 0:
		quit(1)
		return
	var helper_script := GDScript.new()
	helper_script.source_code = helper_code.replace("res://shaders/material_palette.gdshader", "res://shaders/frozen_q_palette.gdshader").replace(
		"ShaderSelector.for_current_renderer(CanonicalPalette).code",
		"ShaderSelector.palette_for_driver(CanonicalPalette, ShaderSelector.ANGLE_DRIVER_NAME).code")
	check(helper_script.reload() == OK, "isolated Q helper binding")
	if failures != 0:
		quit(1)
		return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	print("FOUNDATION_HDR_READBACK_CONTROL ", JSON.stringify(control))
	check(control.ok, "lossless HDR readback control")
	if not control.ok:
		quit(1)
		return
	var q_target := make_target()
	q_target.material.shader = Selector.palette_for_driver(q_source, Selector.ANGLE_DRIVER_NAME)
	var candidate := make_target()
	candidate.material.shader = Selector.full_history_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	var q_cache = helper_script.new()
	q_cache.initialize(q_target.viewport)
	var candidate_cache := Cache.new()
	candidate_cache.rendering_contract = Cache.RenderingContract.CANONICAL_FULL_HISTORY
	candidate_cache.initialize(candidate.viewport)
	var arms := {"Q": {"target": q_target, "cache": q_cache},
		"Candidate": {"target": candidate, "cache": candidate_cache, "full_history_expected": true}}
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(1, 1, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0, 0, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var smoke: bool = "--foundation-history-natural-smoke" in OS.get_cmdline_user_args()
	var samples: int = 4 if smoke else 64
	var rows := 0
	var measured := 0
	for kind: String in ["architecture", "water", "botany"]:
		if smoke and kind == "water": continue
		timing_world = Vector2i(2048, 1024) if kind == "botany" else WORLD
		current = ImageTexture.create_from_image(natural_fixture(kind, false))
		previous = ImageTexture.create_from_image(natural_fixture(kind, true))
		for blend: float in [1.0, 0.375]:
			if smoke and blend != 1.0: continue
			var row := {"name": kind + "_" + str(blend), "view": Vector2(timing_world),
				"camera": Vector2.ZERO, "native_mapping": true, "fitted": Vector4(0, 0, 1, 1),
				"water": 2.0 if kind == "water" else 0.0, "blend": blend, "time": 2.5}
			var q_frame: Image = await frozen_image(arms.Q, row)
			var candidate_frame: Image = await frozen_image(arms.Candidate, row)
			var pixels := difference(q_frame, candidate_frame)
			if blend == 1.0:
				check(admissible(pixels), "settled endpoint pixel bounds: " + row.name)
				if not admissible(pixels): retain_failure(row.name, q_frame, candidate_frame, pixels)
			var all_samples := {"Q": [], "Candidate": []}
			var blocks: Array[Dictionary] = []
			for label: String in ["Q", "Candidate", "Candidate", "Q"]:
				var block: Dictionary = await natural_block(arms[label], row, samples)
				block["arm"] = label
				blocks.append(block)
				all_samples[label].append_array(block.interval_usec)
				measured += block.natural_draw_delta
			var q_times: Array[int] = []
			var candidate_times: Array[int] = []
			q_times.assign(all_samples.Q)
			candidate_times.assign(all_samples.Candidate)
			print("FOUNDATION_FULL_HISTORY_NATURAL_ROW ", JSON.stringify({"name": row.name,
				"snapshot_blend": blend, "pixels": pixels, "endpoint_equivalence_required": blend == 1.0,
				"Q": statistics(q_times), "Candidate": statistics(candidate_times), "blocks": blocks,
				"comparison_scope": "matched settled visual contract" if blend == 1.0 else "cost of restored full history; Q uses bounded previous finish"}))
			rows += 1
	check(rows == (2 if smoke else 6), "complete scene and blend population")
	check(measured == rows * 4 * samples, "complete natural frame population")
	print("FOUNDATION_FULL_HISTORY_NATURAL ", JSON.stringify({"failures": failures, "rows": rows,
		"smoke_only": smoke, "measured_natural_frames": measured, "samples_per_arm_per_case": 2 * samples,
		"Q_source_sha256": q_source.code.sha256_text(), "Q_helper_sha256": helper_code.sha256_text(),
		"Q_variant_sha256": q_target.material.shader.code.sha256_text(),
		"Q_helper_binding_sha256": helper_script.source_code.sha256_text(),
		"candidate_source_sha256": Palette.code.sha256_text(),
		"candidate_variant_sha256": candidate.material.shader.code.sha256_text(),
		"candidate_variant_kind": Selector.provenance(candidate.material.shader).variant,
		"full_history_transport": Selector.provenance(candidate.material.shader).full_history_transport,
		"candidate_helper_sha256": FileAccess.get_sha256("res://scripts/palette_presentation_cache.gd"),
		"output_size": [proof_output_size.x, proof_output_size.y],
		"driver": RenderingServer.get_current_rendering_driver_name(), "renderer": RenderingServer.get_video_adapter_name(),
		"readback": "lossless_rgba16f_via_packed_rgba8",
		"timing": "natural frame_post_draw intervals; no force_draw or force_sync in timed windows",
		"scope": "Fixed synthetic palette component scenes; no Main, owner FPS or cold startup acceptance"}))
	quit(0 if failures == 0 else 1)
