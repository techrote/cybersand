extends "res://tests/probe_foundation_palette_prepass.gd"

# Experimental fixed-payload ABBA component, outside every original population.
# The complete mature plane is retained from the original application fixture.
# No native tick, Step acknowledgement or whole-application timing is claimed.
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Companion = preload("res://scripts/vapour_source_certificate.gd")
const INPUT_SHA := "5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
const EXTENT := Vector2i(2048, 1024)

func run() -> void:
	var input_path := OS.get_environment("CYBERSAND_PUBLICATION_INPUT")
	var output := OS.get_environment("CYBERSAND_PUBLICATION_OUTPUT")
	check(DisplayServer.get_name() != "headless", "actual graphical backend")
	check(FileAccess.get_sha256(input_path) == INPUT_SHA, "exact retained original mature input")
	var bytes := FileAccess.get_file_as_bytes(input_path)
	check(bytes.size() == 4194304, "complete original RG8 plane")
	if failures:
		quit(1)
		return
	var plane := Image.create_from_data(EXTENT.x, EXTENT.y, false, Image.FORMAT_RG8, bytes)
	var proof := Certificate.new()
	proof.diagnostic_publication_phases = true
	proof.diagnostic_image_replacement = false
	var companion := Companion.new()
	companion.classify_full(plane, EXTENT, true)
	current = proof.create_texture(plane, companion)
	previous = proof.create_texture(plane, companion)
	check(current != null and previous != null, "two original owned immutable slots")
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(EXTENT.x, EXTENT.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var target := make_target()
	target.material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	configure(target, {"view":Vector2(EXTENT), "time":1.625, "blend":0.375, "water":2.0,
		"native_mapping":true, "camera":Vector2(-0.375,0.625)})
	target.material.set_shader_parameter("world_size_px", Vector2(EXTENT))
	target.material.set_shader_parameter("vapour_trail_size_px", Vector2(EXTENT))
	check(proof.bind(target.material,target.drawable,current,previous,Selector.ANGLE_DRIVER_NAME,"measured"), "original owned binding")
	check(proof.status().absent_families == 7, "actual botanical complete-plane mask7")
	var shader: Shader = target.material.shader
	var ids := [current.get_instance_id(),previous.get_instance_id()]
	var rids := [current.get_rid().get_id(),previous.get_rid().get_id()]
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Explicitly declared shared-program construction precedes measured ABBA.
	# No startup claim is made. Neither arm receives a different program/cache.
	for ignored: int in range(4): await process_frame
	var evidence: Array = []
	var framebuffer_hashes: Array[String] = []
	var frame_formats: Array[int] = []
	for block: int in range(4):
		proof.diagnostic_image_replacement = block == 1 or block == 2
		for index: int in range(32):
			await process_frame
			# Match Main's actual order: update the former previous slot, then
			# swap both shader histories and the drawable before its next draw.
			var selected: ImageTexture = previous
			var begin := Time.get_ticks_usec()
			var admitted: bool = proof.publish(selected, plane, companion)
			var ended := Time.get_ticks_usec()
			var state: Dictionary = proof.status()
			check(admitted and state.active and state.absent_families == 7
				and target.material.shader == shader, "same material program retained")
			var old_current := current
			current = previous
			previous = old_current
			target.material.set_shader_parameter("current_world_texture",current)
			target.material.set_shader_parameter("previous_world_texture",previous)
			target.drawable.texture = current
			check(proof.bind(target.material,target.drawable,current,previous,Selector.ANGLE_DRIVER_NAME,"measured")
				and target.material.shader == shader, "exact post-swap consumer binding")
			var parity: int = (index + 1) % 2
			check(current.get_instance_id() == ids[parity] and previous.get_instance_id() == ids[1-parity]
				and current.get_rid().get_id() == rids[parity] and previous.get_rid().get_id() == rids[1-parity],
				"same logical consumer resources in original ping-pong order")
			evidence.append({"block":block,"index":index,"replacement":proof.diagnostic_image_replacement,
				"slot":parity,"input_sha256":INPUT_SHA,"publication_usec":ended-begin,
				"timing":state.diagnostic_publication,"retained_publications":state.retained_publications,
				"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
				"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
		await RenderingServer.frame_post_draw
		for texture: ImageTexture in [current,previous]:
			var returned := texture.get_image()
			check(returned.get_format() == Image.FORMAT_RG8 and returned.get_size() == EXTENT
				and returned.get_data() == bytes, "both returned full material histories are byte-exact")
		var frame: Image = target.viewport.get_texture().get_image()
		framebuffer_hashes.append(digest(frame))
		frame_formats.append(frame.get_format())
		var raw := FileAccess.open(output.path_join("block-%d-frame.raw" % block),FileAccess.WRITE)
		if raw != null:
			raw.store_buffer(frame.get_data())
			raw.close()
	for value: String in framebuffer_hashes: check(value == framebuffer_hashes[0], "same fixed-input raw HDR across all ABBA arms")
	check(frame_formats.size() == 4 and frame_formats[0] in [Image.FORMAT_RGBAH,Image.FORMAT_RGBAF], "actual native HDR representation")
	proof.retire()
	companion.retire()
	target.viewport.queue_free()
	await process_frame
	await process_frame
	var result := {"schema":"cybersand.completion005.image-publication-component.v1","failures":failures,
		"rows":evidence,"raw_frame_sha256":framebuffer_hashes,"raw_frame_formats":frame_formats,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"input_sha256":INPUT_SHA,
		"shader_sha256":shader.code.sha256_text(),"backend":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),
		"original_acceptance":false,"physical_acceptance":false,"natural_shutdown":not is_instance_valid(target.viewport),
		"scope":"same original complete mature plane; 128 extra experimental publications; fixed authored shader parameters; no native work or whole-case claim"}
	var file := FileAccess.open(output.path_join("image-publication-component.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result,"  ")+"\n")
		file.close()
	print("COMPLETION005_IMAGE_PUBLICATION_RESULT ",JSON.stringify(result))
	quit(0 if failures == 0 and result.natural_shutdown else 1)
