extends SceneTree
## Additive 006C differential controls. Both arms use the literal emission shader.
## The original application, numerical atlas and Step fixtures are unchanged.
const Reuse = preload("res://scripts/emission_presentation_reuse.gd")
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Emission = preload("res://shaders/material_emission.gdshader")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const WORLD := Vector2i(64, 32)
const OUTPUT := Vector2i(32, 16)
var failures := 0
var checks := 0
var rows: Array[Dictionary] = []
var helper: RefCounted
var certificate: RefCounted
var candidate: Dictionary
var reference: Dictionary
var current: ImageTexture
var previous: ImageTexture
var consumer: TextureRect
var program: ImageTexture
var program_image: Image
var world_generation := 1
var image_format := Image.FORMAT_RG8
var guard_paused := false
var requested := true
var supported := true
var hdr = HdrReadback.new()
var output := ""
var previous_reference := ""
var property_force_calls := 0
var property_force_before := ""
var property_force_prior: Dictionary = {}
var property_force_records: Array[Dictionary] = []
var property_force_subject := "program"
var property_force_expect_change := true

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("GRAPHICAL_006C_EMISSION: " + message)

func digest(value: Image) -> String:
	if value == null: return ""
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(value.get_data())
	return hash.finish().hex_encode()

func fixture(phase: int, zero: bool = false, animated: bool = false) -> Image:
	var value := Image.create(WORLD.x, WORLD.y, false, image_format)
	var ids: Array[int] = []
	ids.assign([0, 2, 167, 168] if zero else [0, 7, 7, 58])
	if animated: ids.assign([0, 9, 9, 58])
	for y: int in range(WORLD.y):
		for x: int in range(WORLD.x):
			value.set_pixel(x, y, Color(float(ids[(x / 8 + y / 8 + phase) % ids.size()]) / 255.0,
				float((x * 11 + y * 23 + phase * 57) % 256) / 255.0, 0, 1))
	return value

func make_program() -> Image:
	var value := Image.create(4, 256, false, Image.FORMAT_RGBAH)
	for id: int in range(256):
		value.set_pixel(0, id, Color(1, 1, 1, 1))
		value.set_pixel(1, id, Color(0, 1, 1, 1))
		value.set_pixel(2, id, Color(1, 1, 0, 0))
		value.set_pixel(3, id, Color(1.5, 0.7, 2.5, 0))
	value.set_pixel(2, 7, Color(1, 1, 1.1, 1.7))
	value.set_pixel(2, 9, Color(1, 1, 1.1, 1.7))
	value.set_pixel(3, 9, Color(1.5, 0.7, 2.5, 27))
	return value

func make_reference() -> Dictionary:
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.size = OUTPUT
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var shader := Shader.new()
	shader.code = Emission.code
	var material := ShaderMaterial.new()
	material.shader = shader
	var source := ColorRect.new()
	source.color = Color.WHITE
	source.material = material
	source.size = Vector2(OUTPUT)
	viewport.add_child(source)
	root.add_child(viewport)
	return {"viewport": viewport, "material": material, "source": source}

func configure() -> void:
	consumer.texture = current
	for target: Dictionary in [reference, candidate]:
		target.material.set_shader_parameter("world_texture", current)
		target.material.set_shader_parameter("material_program_lut", program)
		target.material.set_shader_parameter("world_size_px", Vector2(WORLD))
		target.material.set_shader_parameter("view_size_px", Vector2(WORLD))
		target.material.set_shader_parameter("camera_origin_px", Vector2.ZERO)
		target.material.set_shader_parameter("condition_projection_enabled", 1.0 if image_format == Image.FORMAT_RG8 else 0.0)
		target.material.set_shader_parameter("presentation_time_override", 1.25)
		target.material.set_shader_parameter("ambient_sources_absent", false)
		target.material.set_shader_parameter("ambient_bounds_valid", false)
		target.material.set_shader_parameter("ambient_source_bounds", Vector4.ZERO)
		target.material.set_shader_parameter("sample_radius_px", 4.0)

func parameter(name: String, value: Variant) -> void:
	for target: Dictionary in [reference, candidate]: target.material.set_shader_parameter(name, value)

func publish(value: Image, swap: bool = true) -> void:
	check(certificate.publish(previous if swap else current, value), "actual immutable publication")
	if swap:
		var old := current
		current = previous
		previous = old
	configure()

func _guard_palette_material_domain() -> void:
	if guard_paused or helper == null: return
	helper.guard(certificate, current, previous, requested, supported, self, null, consumer, world_generation)

func _foreign_frame() -> void:
	pass

func _foreign_texture() -> void:
	pass

func retain_nested_frame(value: Image, arm: String) -> Dictionary:
	var name := "%s-property-forced-r%d-%s.image-data" % [property_force_subject, image_format, arm]
	var raw := value.get_data()
	if not output.is_empty():
		var stream := FileAccess.open(output.path_join(name), FileAccess.WRITE)
		if stream != null: stream.store_buffer(raw)
	return {"file":name,"sha256":digest(value),"bytes":raw.size(),"format":value.get_format(),
		"size":[value.get_width(),value.get_height()]}

func _program_property_force() -> void:
	# This notification precedes ImageTexture.changed. A nested actual draw
	# must revoke the old returned target before it can consume the new LUT.
	property_force_calls += 1
	var material_records_still_valid: bool = not certificate._valid_record(current).is_empty() \
		and not certificate._valid_record(previous).is_empty()
	check(material_records_still_valid, "property-list callback precedes material certificate invalidation")
	RenderingServer.force_draw(false)
	var status: Dictionary = helper.status()
	check(not status.active and not status.pending_draw, "property-list nested draw refuses retained program")
	check(candidate.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"property-list nested draw restores literal target synchronously")
	var literal: Image = reference.viewport.get_texture().get_image()
	var retained: Image = candidate.viewport.get_texture().get_image()
	check(literal.get_data() == retained.get_data(), "property-list nested draw immediate framebuffer equality")
	check((digest(literal) != property_force_before) == property_force_expect_change,
		"property-list nested draw respects actual current-image dependency")
	property_force_records.append({"image_format":image_format,"literal_sha256":digest(literal),
		"candidate_sha256":digest(retained),"prior_literal_sha256":property_force_before,
		"subject":property_force_subject,"expected_change":property_force_expect_change,
		"material_records_still_valid":material_records_still_valid,
		"prior":property_force_prior,"literal":retain_nested_frame(literal,"literal"),
		"candidate":retain_nested_frame(retained,"candidate"),
		"status":status,"mode":candidate.viewport.render_target_update_mode})

func frame_record(name: String, arm: String, value: Image) -> Dictionary:
	if value == null: return {}
	var filename := "%s-r%d-%s.image-data" % [name, image_format, arm]
	var raw := value.get_data()
	if not output.is_empty():
		var stream := FileAccess.open(output.path_join(filename), FileAccess.WRITE)
		if stream != null: stream.store_buffer(raw)
	var nonzero := false
	var hdr_pixel := false
	var finite := true
	for offset: int in range(0, raw.size(), 4):
		var sample := raw.decode_float(offset)
		finite = finite and is_finite(sample)
		nonzero = nonzero or sample != 0.0
		hdr_pixel = hdr_pixel or sample > 1.0
	check(finite, "finite raw HDR framebuffer")
	return {"file": filename, "sha256": digest(value), "bytes": raw.size(), "nonzero": nonzero,
		"hdr": hdr_pixel, "format": value.get_format(), "size": [value.get_width(), value.get_height()]}

func capture_returned(name: String) -> Dictionary:
	RenderingServer.force_sync()
	var mode: int = candidate.viewport.render_target_update_mode
	guard_paused = true
	candidate.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var expected: Image = await hdr.read(reference.viewport.get_texture(), reference.viewport.size)
	var actual: Image = await hdr.read(candidate.viewport.get_texture(), candidate.viewport.size)
	check(expected != null and actual != null and expected.get_data() == actual.get_data(), name + " literal raw HDR equality")
	var result := {"exact": expected != null and actual != null and expected.get_data() == actual.get_data(),
		"reference": frame_record(name, "literal", expected), "candidate": frame_record(name, "reuse", actual)}
	guard_paused = false
	candidate.viewport.render_target_update_mode = mode
	reference.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return result

func observe(name: String, reuse: bool, strategy: String = "", should_change: bool = false) -> Dictionary:
	# First actual returned frame is captured before a second source draw. This
	# catches stale-first-frame defects that later steady equality could conceal.
	await RenderingServer.frame_post_draw
	var first_status: Dictionary = helper.status()
	var first: Dictionary = await capture_returned(name + "-first")
	for index: int in range(2): await RenderingServer.frame_post_draw
	var status: Dictionary = helper.status()
	var mode: int = candidate.viewport.render_target_update_mode
	# The coroutine can resume earlier in the same frame_post_draw signal
	# than the helper's first connected return observer. Raw first-frame bytes
	# are already available; the steady check below requires completed return.
	check((first_status.active or first_status.pending_draw) == reuse, name + " first-frame eligibility")
	check(status.active == reuse and not status.pending_draw, name + " exact eligibility")
	check(mode == (SubViewport.UPDATE_DISABLED if reuse or not requested else SubViewport.UPDATE_ALWAYS), name + " render mode")
	if not strategy.is_empty() and reuse: check(status.content_strategy == strategy, name + " exact content mechanism")
	var steady: Dictionary = await capture_returned(name + "-steady")
	var expected_hash: String = first.reference.sha256
	check(first.reference.sha256 == steady.reference.sha256, name + " first/steady literal identity")
	check(first.candidate.sha256 == steady.candidate.sha256, name + " first/steady reused identity")
	if should_change and not previous_reference.is_empty(): check(expected_hash != previous_reference, name + " stale-target adverse control")
	previous_reference = expected_hash
	var row := {"name": name, "image_format": image_format, "expected_reuse": reuse, "mode": mode,
		"status": status, "first_status": first_status, "publication_count": certificate.publication_count, "world_generation": world_generation,
		"current_id": current.get_instance_id(), "previous_id": previous.get_instance_id(),
		"current_rid": current.get_rid().get_id(), "previous_rid": previous.get_rid().get_id(),
		"exact": first.exact and steady.exact, "first": first, "steady": steady,
		"reference": steady.reference, "candidate": steady.candidate}
	rows.append(row)
	print("GRAPHICAL_006C_EMISSION_ROW ", JSON.stringify(row))
	return row

func setup() -> void:
	helper = Reuse.new()
	certificate = Certificate.new()
	current = certificate.create_texture(fixture(0))
	previous = certificate.create_texture(fixture(0))
	check(current != null and previous != null, "real native full-plane certificate")
	check(certificate.has_method("pair_content_identity"), "006C exact publication dependency exists")
	program_image = make_program()
	program = helper.create_program_texture(program_image)
	candidate = helper.create_target(Emission)
	check(not candidate.is_empty(), "original pinned emission target created")
	candidate.viewport.size = OUTPUT
	candidate.source.size = Vector2(OUTPUT)
	root.add_child(candidate.viewport)
	reference = make_reference()
	consumer = TextureRect.new()
	consumer.visible = false
	root.add_child(consumer)
	requested = true
	supported = true
	world_generation += 1
	previous_reference = ""
	helper.set_enabled(true)
	configure()

func cleanup() -> void:
	guard_paused = true
	helper.retire()
	certificate.retire()
	consumer.texture = null
	consumer.queue_free()
	candidate.viewport.queue_free()
	reference.viewport.queue_free()
	helper = null
	await process_frame
	guard_paused = false

func run_controls() -> void:
	for fmt: int in [Image.FORMAT_R8, Image.FORMAT_RG8]:
		image_format = fmt
		setup()
		var first := await observe("static_nonzero", true, "exact_full_content")
		check(first.reference.hdr and first.reference.nonzero, "nonzero HDR literal witness")
		var fills: int = helper.fills
		publish(fixture(0))
		await observe("identical_publication_swap", true, "exact_full_content")
		check(helper.fills == fills, "identical publication swap reuses returned target")
		publish(fixture(1))
		await observe("changed_publication", true, "exact_full_content", true)
		check(helper.fills > fills, "changed publication refills before sampling")
		publish(fixture(2, true))
		publish(fixture(3, true))
		await observe("zero_emission", true, "zero_emission_endpoints", true)
		fills = helper.fills
		publish(fixture(4, true))
		await observe("changed_zero_emission", true, "zero_emission_endpoints")
		check(helper.fills == fills, "different zero-emission material bytes reuse exact target")
		parameter("camera_origin_px", Vector2(0.375, -0.625))
		await observe("camera_changed", true, "zero_emission_endpoints")
		check(helper.fills > fills, "camera dependency conservatively refills")
		fills = helper.fills
		world_generation += 1
		await observe("world_generation_changed", true)
		check(helper.fills > fills, "world generation independently invalidates")
		publish(fixture(0))
		publish(fixture(0))
		await observe("restored_nonzero", true, "exact_full_content", true)
		var extra := TextureRect.new()
		extra.texture = current
		await observe("foreign_texture_consumer", false)
		extra.texture = null
		extra.free()
		await observe("foreign_consumer_retired", true)
		current.changed.connect(_foreign_texture)
		await observe("foreign_texture_callback", false)
		current.changed.disconnect(_foreign_texture)
		await observe("foreign_callback_retired", true)
		RenderingServer.frame_pre_draw.connect(_foreign_frame)
		await observe("foreign_frame_callback", false)
		RenderingServer.frame_pre_draw.disconnect(_foreign_frame)
		await observe("foreign_frame_retired", true)
		publish(fixture(0, false, true))
		await observe("animated_current", false, "", true)
		parameter("presentation_time_override", 3.625)
		await observe("animated_time_changed", false, "", true)
		publish(fixture(0))
		await observe("animated_previous", false, "", true)
		publish(fixture(0))
		await observe("both_histories_restored", true)
		parameter("sample_radius_px", 7.5)
		parameter("camera_origin_px", Vector2(-1.125, 0.375))
		await observe("authored_parameters_changed", true, "", true)
		for target: Dictionary in [reference, candidate]:
			target.viewport.size = Vector2i(36, 18)
			target.source.size = Vector2(36, 18)
		await observe("target_resized", true, "", true)
		var edited := program_image.duplicate()
		edited.set_pixel(3, 7, Color(2.5, 0.3, 1.2, 0))
		program.update(edited)
		await observe("program_in_place_edit", false, "", true)
		program = helper.create_program_texture(edited)
		configure()
		await observe("owned_program_recreated", true)
		program.set_block_signals(true)
		await observe("program_signals_blocked", false)
		program.set_block_signals(false)
		await observe("program_signals_restored", true)
		property_force_subject = "program"
		property_force_expect_change = true
		var prior_image: Image = reference.viewport.get_texture().get_image()
		property_force_before = digest(prior_image)
		property_force_prior = retain_nested_frame(prior_image,"prior")
		var force_before := property_force_calls
		program.property_list_changed.connect(_program_property_force)
		var property_edited := program_image.duplicate()
		property_edited.set_pixel(3, 7, Color(0.2, 3.2, 1.0, 0))
		program.update(property_edited)
		check(property_force_calls == force_before + 1, "actual ImageTexture property-list callback forced one draw")
		await observe("program_property_force_draw", false, "", true)
		program.property_list_changed.disconnect(_program_property_force)
		program = helper.create_program_texture(program_image)
		configure()
		await observe("property_program_recreated", true, "", true)
		publish(fixture(0, true))
		publish(fixture(0, true))
		var signed_bytes := program_image.get_data()
		signed_bytes.encode_u16(167 * 32 + 20, 0x8000)
		program = helper.create_program_texture(Image.create_from_data(4, 256, false, Image.FORMAT_RGBAH, signed_bytes))
		configure()
		await observe("signed_zero_endpoint", true, "exact_full_content")
		signed_bytes = program_image.get_data()
		signed_bytes.encode_u16(167 * 32 + 24, 0x8000)
		program = helper.create_program_texture(Image.create_from_data(4, 256, false, Image.FORMAT_RGBAH, signed_bytes))
		configure()
		await observe("signed_zero_colour", true, "exact_full_content")
		var bad_curve := program_image.duplicate()
		bad_curve.set_pixel(1, 255, Color(1, 1, 1, 1))
		program = helper.create_program_texture(bad_curve)
		configure()
		await observe("inactive_invalid_curve", false)
		program = helper.create_program_texture(program_image)
		publish(fixture(0))
		publish(fixture(0))
		configure()
		await observe("valid_program_restored", true, "exact_full_content")
		current.set_block_signals(true)
		await observe("current_signals_blocked", false)
		current.set_block_signals(false)
		await observe("current_signals_restored", true)
		previous.set_block_signals(true)
		await observe("previous_signals_blocked", false)
		previous.set_block_signals(false)
		await observe("previous_signals_restored", true)
		property_force_subject = "current"
		property_force_expect_change = true
		prior_image = reference.viewport.get_texture().get_image()
		property_force_before = digest(prior_image)
		property_force_prior = retain_nested_frame(prior_image,"prior")
		force_before = property_force_calls
		current.property_list_changed.connect(_program_property_force)
		current.update(fixture(2))
		check(property_force_calls == force_before + 1, "actual current material property-list callback forced one draw")
		await observe("current_property_force_draw", false, "", true)
		current.property_list_changed.disconnect(_program_property_force)
		publish(fixture(2), false)
		await observe("current_property_repaired", true)
		property_force_subject = "previous"
		property_force_expect_change = false
		prior_image = reference.viewport.get_texture().get_image()
		property_force_before = digest(prior_image)
		property_force_prior = retain_nested_frame(prior_image,"prior")
		force_before = property_force_calls
		previous.property_list_changed.connect(_program_property_force)
		previous.update(fixture(0, false, true))
		check(property_force_calls == force_before + 1, "actual previous material property-list callback forced one draw")
		await observe("previous_property_force_draw", false)
		previous.property_list_changed.disconnect(_program_property_force)
		check(certificate.publish(previous, fixture(0)), "repair exact previous material publication")
		await observe("previous_property_repaired", true)
		current.update(fixture(3))
		await observe("foreign_current_upload", false, "", true)
		publish(fixture(2), false)
		await observe("owned_current_repaired", true)
		requested = false
		await observe("disabled", false)
		requested = true
		await observe("reenabled", true)
		certificate.retire()
		await observe("certificate_retired", false)
		await cleanup()

func run() -> void:
	output = OS.get_environment("CYBERSAND_006C_EMISSION_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name() == "headless":
		check(false, "graphical execution required")
		quit(1)
		return
	hdr.initialize(root)
	var control: Dictionary = await hdr.self_test()
	check(control.ok, "original lossless HDR readback control")
	print("GRAPHICAL_006C_EMISSION_HDR_CONTROL ", JSON.stringify(control))
	RenderingServer.frame_pre_draw.connect(_guard_palette_material_domain)
	await run_controls()
	RenderingServer.frame_pre_draw.disconnect(_guard_palette_material_domain)
	print("GRAPHICAL_006C_EMISSION_RESULT ", JSON.stringify({"schema":"cybersand.006c.emission-reuse.v1",
		"checks":checks,"failures":failures,"rows":rows.size(),"engine":Engine.get_version_info(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_video_adapter_name(),
		"helper_sha256":FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),
		"certificate_sha256":FileAccess.get_sha256("res://scripts/palette_material_domain_certificate.gd"),
		"property_force_records":property_force_records,
		"emission_sha256":Emission.code.sha256_text(),"natural_shutdown":true,
		"scope":"additive actual-renderer source and resource controls; no application performance acceptance"}))
	quit(1 if failures else 0)
