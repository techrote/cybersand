extends SceneTree
## Fixed-time same-host synthetic draw; independent of original route admission.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const PaletteSelector = preload("res://scripts/palette_shader_selector.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
const WORLD := Vector2i(320, 180)
const OUTPUT := Vector2i(960, 540)
var failures: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("FOUNDATION_PALETTE_HOTPATH: " + message)

func shader_from_env(key: String) -> Shader:
	var path: String = OS.get_environment(key)
	if path.is_empty() or not FileAccess.file_exists(path): return null
	var source := Shader.new()
	source.code = FileAccess.get_file_as_string(path)
	return source

func fixture(variant: int, previous: bool = false) -> Image:
	var result := Image.create(WORLD.x, WORLD.y, false, Image.FORMAT_RG8)
	result.fill(Color(0, 0, 0, 1))
	if variant == 0:
		result.fill_rect(Rect2i(0, 148, WORLD.x, 32), Color(58.0 / 255.0, 0, 0, 1))
		for x: int in range(8, WORLD.x, 48):
			result.fill_rect(Rect2i(x, 18, 5, 130), Color(28.0 / 255.0, 0, 0, 1))
			result.fill_rect(Rect2i(x, 64, mini(36, WORLD.x-x), 4), Color(7.0 / 255.0, 0, 0, 1))
		return result
	for id: int in range(198):
		var mid: int = (id + 1) % 198 if previous else id
		var condition: float = float((id * 37 + (23 if previous else 0)) % 256) / 255.0
		result.fill_rect(Rect2i((id % 22)*14, floori(id/22.0)*19, 12, 17), Color(mid/255.0, condition, 0, 1))
	return result

func make_material(shader: Shader, current: ImageTexture, previous: ImageTexture, lut: ImageTexture, program: ImageTexture, variant: int) -> ShaderMaterial:
	var value := ShaderMaterial.new()
	value.shader = PaletteSelector.for_current_renderer(shader)
	value.set_shader_parameter("current_world_texture", current)
	value.set_shader_parameter("previous_world_texture", previous)
	value.set_shader_parameter("material_lut", lut)
	value.set_shader_parameter("material_program_lut", program)
	value.set_shader_parameter("world_size_px", Vector2(WORLD))
	value.set_shader_parameter("view_size_px", Vector2(WORLD))
	value.set_shader_parameter("player_origin_px", Vector2(-1000, -1000))
	value.set_shader_parameter("condition_projection_enabled", 1.0)
	value.set_shader_parameter("presentation_time_override", 1.25)
	value.set_shader_parameter("snapshot_blend", 1.0 if variant == 0 else 0.375)
	value.set_shader_parameter("water_presentation_mode", 2.0 if variant == 2 else 0.0)
	return value

func run() -> void:
	var smoke: bool = "--foundation-palette-smoke" in OS.get_cmdline_user_args()
	var candidate_only: bool = "--foundation-palette-candidate" in OS.get_cmdline_user_args()
	var smoke_arm: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--foundation-palette-smoke-arm="):
			check(smoke_arm.is_empty(), "one isolated smoke arm required")
			smoke_arm = argument.trim_prefix("--foundation-palette-smoke-arm=")
	if not smoke_arm.is_empty():
		check(smoke and smoke_arm in ["F2" if candidate_only else "F4", "Candidate"], "isolated arm is smoke-only")
	if failures != 0:
		quit(1)
		return
	var foundation: Shader = shader_from_env("CYBERSAND_FOUNDATION_ORIGINAL_PALETTE")
	var f2: Shader = shader_from_env("CYBERSAND_FOUNDATION_F2_PALETTE")
	var f3: Shader = shader_from_env("CYBERSAND_FOUNDATION_F3_PALETTE")
	var f4: Shader = shader_from_env("CYBERSAND_FOUNDATION_F4_PALETTE")
	if DisplayServer.get_name() == "headless" or foundation == null or f2 == null or f3 == null or f4 == null:
		check(false, "display and frozen shader inputs required")
		quit(1)
		return
	var sources: Dictionary = {"Foundation": foundation, "F2": f2, "F3": f3, "F4": f4, "Candidate": Palette}
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = OUTPUT
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var drawable := TextureRect.new()
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.size = Vector2(OUTPUT)
	viewport.add_child(drawable)
	var lut: ImageTexture = Appearance.create_texture()
	var program_image: Image = Appearance.create_program_image()
	var program: ImageTexture = ImageTexture.create_from_image(program_image)
	var rows: int = 0
	for variant: int in range(1 if smoke else (4 if candidate_only else 3)):
		var current: ImageTexture = ImageTexture.create_from_image(fixture(variant))
		var previous: ImageTexture = current if variant == 0 else ImageTexture.create_from_image(fixture(variant, true))
		if variant == 2:
			var edited: Image = program_image.duplicate()
			var entry: Color = edited.get_pixel(3, 0)
			entry.a = 11.0
			edited.set_pixel(3, 0, entry)
			program.update(edited)
		elif variant == 3:
			# Identity-specific finishes precede the legacy flair switch.
			var edited: Image = program_image.duplicate()
			for id: int in range(132, 198):
				var entry: Color = edited.get_pixel(3, id)
				entry.a = 0.0
				edited.set_pixel(3, id, entry)
			program.update(edited)
		drawable.texture = current
		var materials: Dictionary = {}
		for name: String in sources.keys():
			# An isolated smoke process must submit only its selected shader.
			# The driver compares the two retained framebuffers before the full run.
			if not smoke_arm.is_empty() and name != smoke_arm:
				continue
			materials[name] = make_material(sources[name], current, previous, lut, program, variant)
		# Conditional expressions infer an untyped Array; assign its values.
		var order: Array[String] = ["Foundation", "F2", "F4", "Candidate"]
		if smoke:
			if not smoke_arm.is_empty():
				order.assign([smoke_arm])
			elif candidate_only:
				order.assign(["F2", "Candidate"])
			else:
				order.assign(["F4", "Candidate"])
		elif candidate_only:
			order.assign(["Foundation", "F2", "Candidate"])
			if variant == 0:
				order.assign(["Foundation", "Candidate", "F2", "Candidate", "Foundation"])
		elif variant == 0:
			order.assign(["Foundation", "Candidate", "F2", "Candidate", "F4", "Candidate", "F3", "Candidate", "F4", "F2", "Foundation"])
		var reference: String = ""
		for name: String in order:
			drawable.material = materials[name]
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			RenderingServer.force_sync()
			var times: Array[int] = []
			var digest: String = ""
			var last_frame: Image
			for draw: int in range(1 if smoke else 3):
				var began: int = Time.get_ticks_usec()
				RenderingServer.force_draw(false)
				RenderingServer.force_sync()
				var frame: Image = viewport.get_texture().get_image()
				times.append(Time.get_ticks_usec() - began)
				if frame == null or frame.is_empty():
					check(false, "framebuffer readback unavailable")
					continue
				last_frame = frame
				var hash := HashingContext.new()
				hash.start(HashingContext.HASH_SHA256)
				hash.update(frame.get_data())
				var sha: String = hash.finish().hex_encode()
				if digest.is_empty(): digest = sha
				check(digest == sha, "fixed-time bytes changed within arm")
			if reference.is_empty(): reference = digest
			if name != "F3": check(not digest.is_empty() and digest == reference, "Frozen/candidate exact framebuffer mismatch: " + name)
			# Retain raw pixels as well as hashes so a mismatch can be localized
			# and quantified. Writes are outside the measured draw intervals.
			var directory: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
			var frame_path: String = ""
			if not directory.is_empty() and last_frame != null:
				check(DirAccess.make_dir_recursive_absolute(directory) == OK, "frame evidence directory")
				frame_path = directory.path_join("variant-%d-%s" % [variant, name])
				var raw: FileAccess = FileAccess.open(frame_path + ".bin", FileAccess.WRITE)
				check(raw != null, "raw framebuffer evidence")
				if raw != null:
					raw.store_buffer(last_frame.get_data())
					raw.close()
				check(last_frame.save_png(frame_path + ".png") == OK, "framebuffer preview evidence")
			rows += 1
			print("FOUNDATION_PALETTE_HOTPATH_ROW ", JSON.stringify({"variant":variant,"arm":name,"usec":times,"frame_sha256":digest,"frame_path":frame_path,"frame_format":last_frame.get_format() if last_frame != null else -1,"frame_size":last_frame.get_size() if last_frame != null else Vector2i.ZERO,"shader_sha256":materials[name].shader.code.sha256_text()}))
	check(rows == (1 if not smoke_arm.is_empty() else (2 if smoke else (14 if candidate_only else 19))), "complete diagnostic arm population")
	print("FOUNDATION_PALETTE_HOTPATH ", JSON.stringify({"failures":failures,"rows":rows,"smoke_only":smoke,"smoke_arm":smoke_arm,"candidate_only":candidate_only,"historical_f4_included":not candidate_only,"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),"scope":"Synthetic draw, sync and readback; not GPU-only or route qualification"}))
	quit(0 if failures == 0 else 1)
