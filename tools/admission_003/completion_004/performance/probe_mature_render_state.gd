extends "res://tests/test_megaflora_performance_app.gd"

# Additive read-only observer. The inherited original fixture owns all work,
# checks, clocks, screenshots, shutdown and the unchanged external1200 deadline.
# No renderer profiling mode, texture/image readback, cache, effect or live
# parameter is changed. These observations confer no original acceptance credit.
const OBSERVED_PHASES: Array[String] = ["mature-before-cut", "mature-after-cut"]
const MAX_OBSERVED_NODES := 4096
const MAX_OBSERVED_VIEWPORTS := 128
const MAX_OBSERVED_MATERIALS := 128
const OBSERVED_PARAMETERS: Array[StringName] = [
	&"ambient_sources_absent", &"ambient_bounds_valid", &"ambient_source_bounds",
	&"particle_sources_absent", &"particle_bounds_valid", &"particle_source_bounds",
	&"vapour_trail_strength", &"vapour_trail_origin_px", &"vapour_trail_size_px",
	&"vapour_trail_texture", &"current_world_texture", &"previous_world_texture",
	&"material_lut", &"material_program_lut", &"material_lut_size",
	&"palette_cache_enabled", &"palette_cache_write_enabled", &"palette_cache_texture",
	&"palette_cache_size_px", &"palette_cache_origin_px", &"palette_cache_samples_per_cell",
	&"palette_side_read_enabled", &"palette_side_write_enabled", &"palette_side_previous_pass",
	&"world_size_px", &"view_size_px", &"camera_origin_px", &"view_rect_uv",
	&"snapshot_blend", &"condition_projection_enabled", &"water_presentation_mode",
	&"presentation_time_override", &"structured_detail", &"growth_decor",
]
var _render_observer_seen: Dictionary = {}


func _observed_value(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i:
		return {"type": type_string(typeof(value)), "xy": [value.x, value.y]}
	if value is Vector4 or value is Vector4i:
		return {"type": type_string(typeof(value)), "xyzw": [value.x, value.y, value.z, value.w]}
	if value is Rect2 or value is Rect2i:
		return {"type": type_string(typeof(value)), "xywh": [value.position.x, value.position.y, value.size.x, value.size.y]}
	if value is Texture2D:
		return {"type": value.get_class(), "instance_id": value.get_instance_id(),
			"rid": value.get_rid().get_id(), "size": [value.get_width(), value.get_height()]}
	if value is Object:
		return {"type": value.get_class(), "instance_id": value.get_instance_id()}
	return value


func _observed_material(material: ShaderMaterial) -> Dictionary:
	var result := {"instance_id": material.get_instance_id(), "shader_present": material.shader != null,
		"parameters": {}, "users": []}
	if material.shader == null:
		return result
	var code: String = material.shader.code
	result.shader_instance_id = material.shader.get_instance_id()
	result.shader_rid = material.shader.get_rid().get_id()
	result.shader_resource_path = material.shader.resource_path
	result.shader_code_sha256 = code.sha256_text()
	result.shader_code_utf8_bytes = code.to_utf8_buffer().size()
	var declared: Dictionary = {}
	for info: Dictionary in material.shader.get_shader_uniform_list():
		declared[StringName(info.get("name", ""))] = true
	for parameter: StringName in OBSERVED_PARAMETERS:
		if not declared.has(parameter):
			continue
		var bound: Variant = material.get_shader_parameter(parameter)
		var entry := {"value": _observed_value(bound), "variant_type": type_string(typeof(bound))}
		# Preserve null explicitly. A separately labelled default is a metadata
		# observation, never a guessed replacement for the recorded binding.
		if bound == null and RenderingServer.has_method("shader_get_parameter_default"):
			entry.shader_default = _observed_value(RenderingServer.call(
				"shader_get_parameter_default", material.shader.get_rid(), parameter))
		result.parameters[String(parameter)] = entry
	return result


func _observed_viewport(viewport: Viewport) -> Dictionary:
	var row := {"path": str(viewport.get_path()), "class": viewport.get_class(),
		"instance_id": viewport.get_instance_id(), "size": _observed_value(viewport.get_visible_rect().size),
		"hdr_2d": viewport.use_hdr_2d, "transparent_bg": viewport.transparent_bg,
		"canvas_draw_calls_last_frame": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"canvas_objects_last_frame": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"canvas_primitives_last_frame": viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
	if viewport is SubViewport:
		row.render_target_update_mode = viewport.render_target_update_mode
		row.render_target_clear_mode = viewport.render_target_clear_mode
		row.configured_size = _observed_value(viewport.size)
	else:
		row.render_target_update_mode = "not a SubViewport"
	return row


func _capture_render_state(phase: String) -> void:
	var began: int = Time.get_ticks_usec()
	var snapshot: Variant = host.latest_snapshot
	var row := {"schema": "cybersand.completion004.mature-render-state.v1", "phase": phase,
		"source": OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"observer_sha256": FileAccess.get_sha256(get_script().resource_path),
		"original_fixture_sha256": FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd"),
		"process_id": OS.get_process_id(), "time_usec": began,
		"process_frame": Engine.get_process_frames(), "rendered_frame": Engine.get_frames_drawn(),
		"tick": int(snapshot.tick_index), "snapshot_serial": int(snapshot.serial),
		"world_generation": int(snapshot.render_world_generation),
		"native_ms": float(snapshot.simulation_time_ms),
		"visited_cells": int(snapshot.scanned_last_tick), "scheduled_jobs": int(snapshot.scheduler_jobs_last_tick),
		"eligible_cores": int(snapshot.eligible_blocks_last_tick), "moves": int(snapshot.moves_last_tick),
		"paused": host.paused, "step_pending": bench.step_pending,
		"original_acceptance": false, "physical_acceptance": false,
		"scope": "Read-only first acknowledged Step in each original pre/post-cut rest phase; counters are last-frame observations, not GPU timings.",
		"owner": {}, "materials": {}, "viewports": [], "truncated": false}
	for property: String in ["_ambient_sources_absent", "_ambient_bounds_valid", "_ambient_source_bounds",
		"vapour_trail_enabled", "_vapour_history_possible", "vapour_trail_latest", "vapour_trail_frame",
		"vapour_trail_usec", "_material_publication_mode", "_palette_cache_requested", "_palette_static_region_requested",
		"world_extent", "current_view_size", "render_channels", "last_uploaded_world_generation", "last_uploaded_revision"]:
		row.owner[property] = _observed_value(host.get(property))
	var particle: Variant = host.get("_presentation_particle_bounds")
	row.owner.particle_certificate = {"valid": particle.valid, "sources": _observed_value(particle.sources),
		"extent": _observed_value(particle.extent), "requested": particle.requested}
	var vapour: Variant = host.get("_vapour_source_certificate")
	row.owner.vapour_certificate = {"sources_absent": vapour._sources_absent, "certified": vapour._certified,
		"poisoned": vapour._poisoned, "active_publication": vapour._active, "serial": vapour._serial}
	var cache: Variant = host.get("_palette_presentation_cache")
	row.owner.palette_cache = {"active": cache.active, "reason": cache.reason,
		"logical_size": _observed_value(cache._logical_size), "sides_active": cache._sides_active,
		"side_raster": cache._side_raster, "rendering_contract": cache.rendering_contract}
	var regional: Variant = host.get("_palette_static_region")
	row.owner.regional_cache = {"reason": regional.reason, "fills": regional.fills,
		"reuse_updates": regional.reuse_updates, "guarded_fill_returns": regional.guarded_fill_returns,
		"guarded_reuse_returns": regional.guarded_reuse_returns, "pending_draw": regional._pending_draw}
	row.owner.world_shader_material_id = host.world_shader.get_instance_id() if host.world_shader != null else 0
	if host.world_shader != null:
		var world_key := str(host.world_shader.get_instance_id())
		row.materials[world_key] = _observed_material(host.world_shader)
		row.materials[world_key].owner_role = "world_shader; actual CanvasItem users listed separately"
	row.monitors = {"time_process_seconds": Performance.get_monitor(Performance.TIME_PROCESS),
		"time_physics_seconds": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS),
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"video_memory_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"gpu_timing": "unavailable; no profiling mode enabled"}
	row.environment = {"engine": Engine.get_version_info(), "display": DisplayServer.get_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(), "cpu": OS.get_processor_name(),
		"logical_cpus": OS.get_processor_count()}
	var pending: Array[Node] = [root]
	var visited := 0
	while not pending.is_empty() and visited < MAX_OBSERVED_NODES:
		var node: Node = pending.pop_back()
		visited += 1
		if node is Viewport:
			if row.viewports.size() >= MAX_OBSERVED_VIEWPORTS:
				row.truncated = true
			else:
				row.viewports.append(_observed_viewport(node))
		if node is CanvasItem and node.material is ShaderMaterial:
			var material: ShaderMaterial = node.material
			var key := str(material.get_instance_id())
			if not row.materials.has(key):
				if row.materials.size() >= MAX_OBSERVED_MATERIALS:
					row.truncated = true
				else:
					row.materials[key] = _observed_material(material)
			if row.materials.has(key):
				var user := {"path": str(node.get_path()), "class": node.get_class(), "visible_in_tree": node.is_visible_in_tree(),
					"use_parent_material": node.use_parent_material}
				if node is TextureRect:
					user.texture = _observed_value(node.texture)
				row.materials[key].users.append(user)
		for child: Node in node.get_children():
			pending.append(child)
	row.visited_nodes = visited
	row.truncated = row.truncated or not pending.is_empty()
	for material_key: String in row.materials:
		var observed: Dictionary = row.materials[material_key]
		var direct_count := 0
		for user: Dictionary in observed.users:
			if user.visible_in_tree and not user.use_parent_material:
				direct_count += 1
		observed.visible_direct_user_count = direct_count
		observed.gpu_draw_proven = false
		observed.binding_scope = "visible direct CanvasItem references; no GPU draw proof" if direct_count > 0 \
			else "referenced material; no visible direct CanvasItem user observed"
	row.after_read = {"tick": int(host.latest_snapshot.tick_index), "snapshot_serial": int(host.latest_snapshot.serial),
		"process_frame": Engine.get_process_frames(), "rendered_frame": Engine.get_frames_drawn()}
	row.read_elapsed_usec = Time.get_ticks_usec() - began
	var encoded := JSON.stringify(row)
	print("CYBERSAND_MATURE_RENDER_STATE ", encoded)
	var output_path := evidence.path_join("render-state-" + phase + ".json")
	var file := FileAccess.open(output_path, FileAccess.WRITE) if not evidence.is_empty() else null
	if file != null:
		file.store_string(encoded + "\n")
		file.close()
	print("CYBERSAND_MATURE_RENDER_STATE_COST ", JSON.stringify({"phase": phase,
		"read_and_primary_emission_elapsed_usec": Time.get_ticks_usec() - began,
		"file_written": file != null, "observer_acceptance": false,
		"scope": "Elapsed read/JSON/log/file calls including waits; excludes this cost-line emission; not ownCPU/GPU time."}))


func progress_observation(phase: String, force: bool = false) -> void:
	super.progress_observation(phase, force)
	if phase in OBSERVED_PHASES and not _render_observer_seen.has(phase):
		_render_observer_seen[phase] = true
		_capture_render_state(phase)
