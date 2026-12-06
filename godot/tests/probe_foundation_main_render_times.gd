extends "res://tests/probe_foundation_main_frames.gd"
## Separate instrumented pass: never pool these timings with the uninstrumented
## matched source/cache windows. Engine timestamp queries can themselves cost.

var measured_viewports: Dictionary = {}

func register_viewport(label: String, viewport: Viewport) -> void:
	if not is_instance_valid(viewport): return
	var rid: RID = viewport.get_viewport_rid()
	if not rid.is_valid(): return
	RenderingServer.viewport_set_measure_render_time(rid, true)
	measured_viewports[label] = viewport

func start_host() -> bool:
	if not await super.start_host(): return false
	register_viewport("root_world_composite_and_ui", root)
	register_viewport("palette_world_sample_cache", host._palette_presentation_cache.viewport)
	register_viewport("material_emission", host.glow_viewport)
	for index: int in host.vapour_trail_viewports.size():
		register_viewport("vapour_history_%d" % index, host.vapour_trail_viewports[index])
	return check(measured_viewports.size() == 5, "all five actual Main render targets measured")

func observe() -> Dictionary:
	var result: Dictionary = super.observe()
	var timings: Dictionary = {}
	for label: String in measured_viewports:
		var viewport: Viewport = measured_viewports[label]
		var rid: RID = viewport.get_viewport_rid()
		var cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		timings[label] = {"cpu_msec": cpu, "gpu_msec": gpu,
			"measurement_enabled": true, "gpu_zero_or_unavailable": gpu <= 0.0,
			"size": Witness._json(viewport.size),
			"update_mode_at_observation": viewport.render_target_update_mode if viewport is SubViewport else -1,
			"draw_calls_reported": RenderingServer.viewport_get_render_info(rid,
				RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)}
	result.render_timestamps = timings
	result.render_frame_setup_cpu_msec = RenderingServer.get_frame_setup_time_cpu()
	return result

func finish_probe() -> void:
	output["render_time_probe_sha256"] = FileAccess.get_sha256("res://tests/probe_foundation_main_render_times.gd")
	output["render_timestamp_scope"] = "Separate instrumented invocation. Godot4.7 reports CPU and GPU viewport elapsed times in milliseconds from delayed timestamp results. Values may repeat, and disabled/alternating targets can retain prior timings. Zero GPU means zero-or-unavailable, not proof of free rendering. Root timing includes world composite/UI; child targets are separately named. No forced draw, force_sync, readback, or owner-GPU claim. Frame setup CPU time is shared across viewports and must not be counted per target."
	await super.finish_probe()
