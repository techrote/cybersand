extends "res://tests/probe_graphical_006c_emission_reuse.gd"
## Presentation-component fixed-work ABBA; no native simulation benchmark claim.
const BENCH_WORLD := Vector2i(1024, 576)
const BENCH_OUTPUT := Vector2i(512, 288)
const UPDATES := 64

func fixture(phase: int, zero: bool = false, animated: bool = false) -> Image:
	var value := Image.create(BENCH_WORLD.x, BENCH_WORLD.y, false, image_format)
	value.fill(Color(0, 0, 0, 1))
	var ids: Array[int] = []
	ids.assign([0, 2, 167, 168] if zero else [0, 7, 7, 58])
	if animated: ids.assign([0, 9, 9, 58])
	for index: int in range(4):
		value.fill_rect(Rect2i(index * 256, 0, 256, BENCH_WORLD.y),
			Color(float(ids[(index + phase) % 4]) / 255.0, float((index * 63 + phase * 57) % 256) / 255.0, 0, 1))
	return value

func configure() -> void:
	super.configure()
	for target: Dictionary in [reference, candidate]:
		target.material.set_shader_parameter("world_size_px", Vector2(BENCH_WORLD))
		target.material.set_shader_parameter("view_size_px", Vector2(BENCH_WORLD))

func run() -> void:
	output = OS.get_environment("CYBERSAND_006C_EMISSION_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name() == "headless":
		check(false, "actual graphical renderer required")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	hdr.initialize(root)
	var control: Dictionary = await hdr.self_test()
	check(control.ok, "original raw HDR transport")
	print("GRAPHICAL_006C_EMISSION_BENCH_HDR_CONTROL ", JSON.stringify(control))
	RenderingServer.frame_pre_draw.connect(_guard_palette_material_domain)
	image_format = Image.FORMAT_RG8
	var all_results: Array[Dictionary] = []
	for scenario: String in ["static_repeat", "zero_changing", "static_changing", "animated_refusal"]:
		setup()
		for target: Dictionary in [reference, candidate]:
			target.viewport.size = BENCH_OUTPUT
			target.source.size = Vector2(BENCH_OUTPUT)
		var zero := scenario == "zero_changing"
		var animated := scenario == "animated_refusal"
		var tape: Array[Image] = [fixture(0, zero, animated), fixture(1, zero, animated)]
		var tape_hashes: Array[String] = [digest(tape[0]), digest(tape[1])]
		var order: Array[bool] = [false, true, true, false]
		for block: int in range(order.size()):
			supported = order[block]
			helper.refuse("fixed_work_arm_boundary")
			publish(tape[0])
			publish(tape[0])
			reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			for index: int in range(4): await RenderingServer.frame_post_draw
			var publication_before: int = certificate.publication_count
			var frame_before := Engine.get_frames_drawn()
			var fill_before: int = helper.fills
			var reuse_before: int = helper.guarded_reuses
			var memory_before := OS.get_static_memory_usage()
			var times: Array[int] = []
			var input_hashes: Array[String] = []
			for index: int in range(UPDATES):
				var tape_index := index % 2 if scenario in ["zero_changing", "static_changing"] else 0
				input_hashes.append(tape_hashes[tape_index])
				var started := Time.get_ticks_usec()
				publish(tape[tape_index])
				await RenderingServer.frame_post_draw
				times.append(Time.get_ticks_usec() - started)
			var frame_delta := Engine.get_frames_drawn() - frame_before
			var publication_delta: int = certificate.publication_count - publication_before
			var memory_after := OS.get_static_memory_usage()
			var status: Dictionary = helper.status()
			check(publication_delta == UPDATES and frame_delta == UPDATES, "fixed identical publication/frame work")
			# Capture is outside the timed interval. The same literal source draw
			# and returned candidate are compared in the next original frame.
			reference.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			await RenderingServer.frame_post_draw
			var frames: Dictionary = await capture_returned("bench-%s-%d" % [scenario, block])
			reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var result := {"scenario":scenario,"block":block,"arm":"reuse" if supported else "literal",
				"updates":UPDATES,"publication_delta":publication_delta,"drawn_frame_delta":frame_delta,
				"frame_wall_usec":times,"input_sha256":input_hashes,
				"fill_delta":helper.fills-fill_before,"guarded_reuse_delta":helper.guarded_reuses-reuse_before,
				"status_at_end":status,"memory_before":memory_before,"memory_after":memory_after,
				"memory_peak":OS.get_static_memory_peak_usage(),"raw_hdr":frames,
				"scope":"natural frame wall intervals including CPU/upload/render/wait; no GPU execution attribution"}
			all_results.append(result)
			print("GRAPHICAL_006C_EMISSION_BENCH_ROW ", JSON.stringify(result))
		await cleanup()
	RenderingServer.frame_pre_draw.disconnect(_guard_palette_material_domain)
	print("GRAPHICAL_006C_EMISSION_BENCH_RESULT ", JSON.stringify({"schema":"cybersand.006c.emission-fixedwork.v1",
		"checks":checks,"failures":failures,"rows":all_results.size(),"engine":Engine.get_version_info(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_video_adapter_name(),
		"source_size":[BENCH_WORLD.x,BENCH_WORLD.y],"target_size":[BENCH_OUTPUT.x,BENCH_OUTPUT.y],
		"helper_sha256":FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"emission_sha256":Emission.code.sha256_text(),"natural_shutdown":true,
		"scope":"same-process balanced fixed presentation work; no simulation or full-application admission"}))
	quit(1 if failures else 0)
