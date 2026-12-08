extends "res://tests/test_megaflora_performance_app.gd"
## Additive actual Main lifetime/HDR witness. Reuses only the original seed
## installation, never labels this as the32768-tick Mature qualification.
const EmissionReuse = preload("res://scripts/emission_presentation_reuse.gd")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const Emission = preload("res://shaders/material_emission.gdshader")
var hdr = HdrReadback.new()
var emission_rows: Array[Dictionary] = []
var helper_retained: RefCounted
var reference: Dictionary = {}

func identity() -> Dictionary:
	var result: Dictionary = super.identity()
	result.emission_reuse_fixture_sha256 = FileAccess.get_sha256("res://tests/probe_emission_target_main.gd")
	result.emission_reuse_helper_sha256 = FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd")
	result.emission_shader_sha256 = FileAccess.get_sha256("res://shaders/material_emission.gdshader")
	result.emission_main_sha256 = FileAccess.get_sha256("res://scripts/main.gd")
	return result

func literal_target() -> void:
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var shader := Shader.new()
	shader.code = Emission.code
	var material := ShaderMaterial.new()
	material.shader = shader
	var drawable := ColorRect.new()
	drawable.material = material
	viewport.add_child(drawable)
	reference = {"viewport":viewport, "source":drawable, "material":material}

func digest(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func raw_frame(name: String, image: Image) -> Dictionary:
	if not check(image != null and not image.is_empty(), "actual Main HDR frame exists: " + name): return {}
	var bytes := image.get_data()
	var finite := true
	var positive := false
	for offset: int in range(0, bytes.size(), 4):
		var value := bytes.decode_float(offset)
		finite = finite and is_finite(value)
		positive = positive or value > 0.0
	check(finite, "actual Main HDR components finite")
	var path := evidence.path_join(name + ".rgbaf")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if check(file != null, "raw Main HDR receipt opens"):
		file.store_buffer(bytes)
		file.close()
		check(FileAccess.get_file_as_bytes(path) == bytes, "raw Main HDR receipt readback")
	return {"file":name + ".rgbaf", "sha256":digest(bytes), "bytes":bytes.size(),
		"size":[image.get_width(),image.get_height()], "format":image.get_format(),
		"finite":finite, "positive":positive}

func actual_main_row(name: String) -> bool:
	var began_reuse: int = int(host._emission_presentation_reuse.status().guarded_reuses)
	if not await until(func() -> bool: return bool(host._emission_presentation_reuse.status().active) \
		and int(host._emission_presentation_reuse.status().guarded_reuses) >= began_reuse + 2,
		"actual Main returns and reuses its own nonzero emission target", 60000): return false
	var before: Dictionary = host._emission_presentation_reuse.status().duplicate(true)
	var generation := int(worker.paint_state().generation)
	var tick := int(worker.paint_state().tick)
	var serial := int(host.last_uploaded_world_generation)
	var current_rid: int = host.texture.get_rid().get_id()
	var previous_rid: int = host.previous_texture.get_rid().get_id()
	var size: Vector2i = host.glow_viewport.size
	reference.viewport.size = size
	reference.source.size = Vector2(size)
	for parameter: String in EmissionReuse.DEFAULTS:
		var value: Variant = host.glow_source_shader.get_shader_parameter(parameter)
		reference.material.set_shader_parameter(parameter, value)
	reference.material.set_shader_parameter("world_texture", host.texture)
	reference.material.set_shader_parameter("material_program_lut", host.glow_source_shader.get_shader_parameter("material_program_lut"))
	reference.material.set_shader_parameter("presentation_time_override", host.glow_source_shader.get_shader_parameter("presentation_time_override"))
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await process_frame
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var literal: Image = await hdr.read(reference.viewport.get_texture(), size)
	var cached: Image = await hdr.read(host.glow_viewport.get_texture(), size)
	var a := raw_frame(name + "-literal", literal)
	var b := raw_frame(name + "-retained", cached)
	var exact: bool = not a.is_empty() and not b.is_empty() and a.sha256 == b.sha256 and a.bytes == b.bytes
	check(exact, "actual Main nonzero returned emission exactly equals literal scheduling")
	check(not a.is_empty() and bool(a.get("positive",false)), "actual172 source contributes nonzero light")
	check(host.glow_enabled and host.glow_overlay.visible \
		and host.glow_overlay.texture == host.glow_viewport.get_texture(),
		"original glow control and live composite remain active")
	check(generation == int(worker.paint_state().generation) and tick == int(worker.paint_state().tick) \
		and serial == int(host.last_uploaded_world_generation) and current_rid == host.texture.get_rid().get_id() \
		and previous_rid == host.previous_texture.get_rid().get_id(), "same immutable paused source through literal HDR comparison")
	var after: Dictionary = host._emission_presentation_reuse.status().duplicate(true)
	check(bool(after.active) and int(after.guarded_reuses) > int(before.guarded_reuses),
		"actual Main continued guarded returned reuse during readback")
	emission_rows.append({"name":name, "generation":generation, "tick":tick, "current_rid":current_rid,
		"previous_rid":previous_rid, "target_rid":host.glow_viewport.get_texture().get_rid().get_id(),
		"publication_count":host._palette_domain_certificate.publication_count,
		"domain":host._palette_domain_certificate.pair_domain(host.texture,host.previous_texture).hex_encode(),
		"retained_palette_publications":host._palette_domain_certificate.retained_publications,
		"before":before, "after":after, "literal":a, "retained":b, "exact":exact,
		"glow_enabled":host.glow_enabled, "composite_visible":host.glow_overlay.visible})
	print("EMISSION_TARGET_MAIN_ROW ",JSON.stringify(emission_rows.back()))
	return failures.is_empty()

func exercise() -> bool:
	if not check(host._emission_presentation_reuse_requested \
		and OS.get_environment("CYBERSAND_EXPERIMENTAL_EMISSION_REUSE") == "1",
		"isolated explicit opt-in active in actual Main"): return false
	if not await install_fixture(): return false
	helper_retained = host._emission_presentation_reuse
	if not await actual_main_row("original_seed_installation"): return false
	var first_generation: int = int(worker.paint_state().generation)
	var first_current: RID = host.texture.get_rid()
	var first_previous: RID = host.previous_texture.get_rid()
	var first_fills: int = int(helper_retained.status().fills)
	if not await install_fixture(): return false
	check(int(worker.paint_state().generation) > first_generation, "ordinary replacement advanced actual world generation")
	check(host.texture.get_rid() != first_current and host.previous_texture.get_rid() != first_previous,
		"replacement installed both fresh immutable histories")
	if not await actual_main_row("ordinary_world_replacement"): return false
	check(int(helper_retained.status().fills) > first_fills, "replacement required a new actual returned target fill")
	return failures.is_empty()

func run() -> void:
	root.size = Vector2i(1600,900)
	source_identity = identity()
	check(DisplayServer.get_name() != "headless", "actual graphical Main display required")
	check(expected_native_sha256.length() == 64 and source_identity.native_sha256 == expected_native_sha256,
		"genuine same-source native extension required")
	check(not evidence.is_empty(), "explicit raw evidence path required")
	check(Emission.code.sha256_text() == EmissionReuse.SHADER_SHA256, "original literal emission shader identity")
	hdr.initialize(root)
	var transport: Dictionary = await hdr.self_test()
	check(transport.get("ok",false), "original exact HDR readback transport")
	print("EMISSION_TARGET_MAIN_HDR_CONTROL ",JSON.stringify(transport))
	literal_target()
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn") == OK, "ordinary feature launcher loads")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if await until(ready,"initial ordinary native Workbench",180000):
			native_backend = int(worker.paint_state().generation) > 0
			if native_backend: await exercise()
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	var natural_shutdown := not is_instance_valid(host)
	check(natural_shutdown, "ordinary actual Main worker and targets shut down naturally")
	if helper_retained != null:
		check(bool(helper_retained.status().retired) and not bool(helper_retained.status().active) \
			and helper_retained.status().reason == "retired" \
			and not RenderingServer.frame_post_draw.is_connected(Callable(helper_retained,"_returned")),
			"actual Main shutdown retired the retained emission consumer: " + str(helper_retained.status()))
	check(identity() == source_identity, "source/runtime unchanged through actual Main lifetime")
	check(emission_rows.size() == 2, "both actual installation and replacement rows executed")
	var result := {"schema":"cybersand.emission-target-main.correctness.v1", "ok":failures.is_empty(),
		"checks":checks, "failures":failures, "source_identity":source_identity,
		"rows":emission_rows, "seed_recipe":fixture, "native_backend":native_backend,
		"natural_shutdown":natural_shutdown, "retired_status":helper_retained.status() if helper_retained != null else {},
		"original_mature_qualification":false,
		"performance_qualification":false, "physical_owner_acceptance":false,
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_video_adapter_name(),
		"scope":"actual Main original seed installation, world replacement and returned nonzero emission lifetime; no growth campaign"}
	var file := FileAccess.open(evidence.path_join("emission-target-main.json"),FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(result,"  ") + "\n")
	print("EMISSION_TARGET_MAIN_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
