extends "res://tests/probe_foundation_palette_prepass.gd"

## Additive balanced fixed-input publication discriminator, never a substitute
## for original Mature/Megaflora or Step qualification. Every arm draws the
## same authored shader, histories, view, HDR target and publication count.
const Certificate = preload("res://scripts/palette_material_domain_certificate.gd")
const Upload = preload("res://scripts/exact_material_upload.gd")
const Companion = preload("res://scripts/vapour_source_certificate.gd")
const EXTENT := Vector2i(2048, 1024)
const ORIGINAL_INPUT_SHA := "5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
const SAMPLES := 32
const WARMUP := 4


func input_plane() -> Image:
	var path := OS.get_environment("CYBERSAND_PUBLICATION_INPUT")
	if not path.is_empty():
		check(FileAccess.get_sha256(path) == ORIGINAL_INPUT_SHA, "exact recovered mature input identity")
		var data := FileAccess.get_file_as_bytes(path)
		check(data.size() == EXTENT.x * EXTENT.y * 2, "complete original input plane")
		return Image.create_from_data(EXTENT.x, EXTENT.y, false, Image.FORMAT_RG8, data)
	# Deterministic additive component source. This is NOT a mature native world.
	var synthetic := Image.create(EXTENT.x, EXTENT.y, false, Image.FORMAT_RG8)
	synthetic.fill(Color8(0, 0, 0))
	for y: int in range(768, EXTENT.y):
		for x: int in range(EXTENT.x):
			synthetic.set_pixel(x, y, Color8([0, 1, 2, 3, 161, 167, 197][(x / 16 + y / 8) % 7], (x + y) % 256, 0))
	return synthetic


func run() -> void:
	check(DisplayServer.get_name() != "headless", "actual graphical backend")
	var source := input_plane()
	var bytes := source.get_data()
	var input_hash := digest(source)
	var output := OS.get_environment("CYBERSAND_PUBLICATION_OUTPUT")
	check(not output.is_empty() and DirAccess.dir_exists_absolute(output), "explicit evidence directory")
	if failures:
		quit(1)
		return
	var domain_mode := OS.get_environment("CYBERSAND_PUBLICATION_DOMAIN") == "1"
	var proof: RefCounted = Certificate.new() if domain_mode else Upload.new()
	if domain_mode: proof.exact_upload_enabled = false
	else: proof.enabled = false
	var companion := Companion.new()
	companion.classify_full(source, EXTENT, true)
	current = proof.create_texture(source, companion)
	previous = proof.create_texture(source, companion)
	check(current != null and previous != null, "two complete owned input histories")
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	var trail_image := Image.create(EXTENT.x, EXTENT.y, false, Image.FORMAT_RGH)
	trail_image.fill(Color(0.05, 0.03, 0, 1))
	trail = ImageTexture.create_from_image(trail_image)
	var target := make_target()
	target.material.shader = Selector.palette_for_driver(Palette, Selector.ANGLE_DRIVER_NAME)
	configure(target, {"view":Vector2(EXTENT), "time":1.625, "blend":0.375, "water":2.0,
		"native_mapping":true,"camera":Vector2(-0.375,0.625)})
	target.material.set_shader_parameter("world_size_px", Vector2(EXTENT))
	target.material.set_shader_parameter("vapour_trail_size_px", Vector2(EXTENT))
	if domain_mode:
		check(proof.bind(target.material, target.drawable, current, previous, Selector.ANGLE_DRIVER_NAME, "measured"),
			"exact observed domain consumer")
	var selected: Shader = target.material.shader
	var ids := [current.get_instance_id(), previous.get_instance_id()]
	var rids := [current.get_rid().get_id(), previous.get_rid().get_id()]
	target.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for ignored: int in range(4): await process_frame
	var evidence: Array[Dictionary] = []
	var hashes: Array[String] = []
	var formats: Array[int] = []
	var last_frame := Time.get_ticks_usec()
	for block: int in range(4):
		var reuse := block in [1, 2]
		if domain_mode: proof.exact_upload_enabled = reuse
		else: proof.enabled = reuse
		for index: int in range(SAMPLES + WARMUP):
			await process_frame
			var frame_time := Time.get_ticks_usec()
			var frame_gap := frame_time - last_frame
			last_frame = frame_time
			var destination: ImageTexture = previous
			var began := Time.get_ticks_usec()
			var admitted: bool = proof.publish(destination, source, companion)
			var ended := Time.get_ticks_usec()
			check(admitted and target.material.shader == selected, "same publication and shader admission")
			var old_current := current
			current = previous
			previous = old_current
			target.material.set_shader_parameter("current_world_texture", current)
			target.material.set_shader_parameter("previous_world_texture", previous)
			target.drawable.texture = current
			if domain_mode:
				check(proof.bind(target.material, target.drawable, current, previous, Selector.ANGLE_DRIVER_NAME, "measured"),
					"exact post-swap domain consumer")
			var parity := (index + 1) % 2
			check(current.get_instance_id() == ids[parity] and previous.get_instance_id() == ids[1-parity]
				and current.get_rid().get_id() == rids[parity] and previous.get_rid().get_id() == rids[1-parity],
				"unchanged two resources and history rotation")
			if index >= WARMUP:
				var state: Dictionary = proof.status()
				var reused: bool = state.last_exact_upload_reused if domain_mode else proof.last_update.exact_upload_reused
				check(reused == reuse, "every measured arm takes its requested literal/reuse path")
				evidence.append({"block":block,"index":index-WARMUP,"reuse_requested":reuse,"reused":reused,
					"publication_usec":ended-began,"frame_interval_usec":frame_gap,
					"process_frame":Engine.get_process_frames(),"rendered_frame":Engine.get_frames_drawn(),
					"memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
		await RenderingServer.frame_post_draw
		for value: ImageTexture in [current, previous]:
			var returned := value.get_image()
			check(returned.get_format() == Image.FORMAT_RG8 and returned.get_size() == EXTENT
				and returned.get_data() == bytes, "actual full history bytes equal input")
		var frame: Image = target.viewport.get_texture().get_image()
		hashes.append(digest(frame))
		formats.append(frame.get_format())
		var raw := FileAccess.open(output.path_join("block-%d.raw" % block), FileAccess.WRITE)
		if raw != null:
			raw.store_buffer(frame.get_data())
			raw.close()
	for value: String in hashes: check(value == hashes[0], "literal/reuse raw HDR frame equality")
	check(formats[0] in [Image.FORMAT_RGBAH, Image.FORMAT_RGBAF], "original HDR target precision")
	proof.retire()
	companion.retire()
	target.viewport.queue_free()
	await process_frame
	await process_frame
	var result := {"schema":"cybersand.006c.exact-upload-component.v1","failures":failures,"rows":evidence,
		"input_sha256":input_hash,"input_origin":"recovered original mature" if not OS.get_environment("CYBERSAND_PUBLICATION_INPUT").is_empty() else "additive synthetic component",
		"mode":"domain" if domain_mode else "full_literal_shader","raw_frame_sha256":hashes,"raw_frame_formats":formats,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"shader_sha256":selected.code.sha256_text(),
		"engine":Engine.get_version_info(),"backend":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"original_acceptance":false,"physical_acceptance":false,
		"gpu_timing":false,"native_steps":0,"measured_publications_per_arm":64,
		"scope":"balanced fixed-input component; CPU publication and process-frame intervals, no native or GPU-duration claim"}
	var file := FileAccess.open(output.path_join("result.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(result, "  ") + "\n")
		file.close()
	print("EXACT_UPLOAD_COMPONENT_006C_RESULT ", JSON.stringify({"failures":failures,"rows":evidence.size(),"mode":result.mode,"raw_frame_sha256":hashes}))
	quit(1 if failures else 0)
