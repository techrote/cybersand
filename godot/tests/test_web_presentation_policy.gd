extends SceneTree

const Policy = preload("res://scripts/web_presentation_policy.gd")
const WebPalette = preload("res://scripts/web_palette.gd")
const Piece = preload("res://scripts/workbench_piece_shader.gd")
const Palette = preload("res://shaders/material_palette.gdshader")
var checks := 0
var failures: Array[String] = []

func expect(ok: bool, reason: String) -> void:
	checks += 1
	if not ok: failures.append(reason)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var requests: Array = [Policy.BALANCED, Policy.FAST, Policy.REFERENCE, Policy.DESKTOP_ANGLE, "angle", 1, null, {}]
	var drivers: Array[String] = ["opengl3", "opengl3_angle", "vulkan", "unavailable"]
	for actual: String in drivers:
		for requested: Variant in requests:
			var native: Dictionary = Policy.select(false, requested, actual)
			expect(native.actual_driver == actual and native.effective_driver == actual,
				"desktop driver must remain exact for every Web request")
			expect(native.selected_contract == "native" and not native.experimental,
				"a persisted Web request cannot change desktop presentation")
			var web: Dictionary = Policy.select(true, requested, actual)
			expect(web.actual_driver == actual, "presentation choice must preserve actual observed driver")
			if requested is String and requested in [Policy.BALANCED,Policy.FAST]:
				expect(web.selected_contract == requested and web.effective_driver == requested and web.request_accepted,
					"explicit lighter program selects the requested contract")
				expect(not web.experimental and web.certificate_policy == "unchanged","lighter programmes keep simulation settings")
			elif requested is String and requested == Policy.DESKTOP_ANGLE:
				expect(web.experimental and web.effective_driver == Policy.ANGLE_DRIVER,
					"exact explicit experiment selects existing contract")
				expect(web.certificate_policy == "measured" and web.request_accepted,
					"experiment requests only existing measured certificate policy")
			else:
				expect(not web.experimental and web.effective_driver == actual and web.selected_contract == Policy.REFERENCE,
					"reference and malformed requests cannot infer a backend or enable the experiment")
				expect(web.request_accepted == (requested is String and requested == Policy.REFERENCE),
					"malformed requests remain visible as unaccepted")
	ProjectSettings.set_setting(Policy.SETTING, Policy.DESKTOP_ANGLE)
	var captured: Dictionary = Policy.capture()
	expect(captured.is_read_only(), "captured session route is read-only")
	expect(captured.selected_contract == "native" and captured.effective_driver == RenderingServer.get_current_rendering_driver_name(),
		"actual native capture ignores Web presentation setting")
	expect(not captured.has("actual_graphics"), "native capture does not fabricate a WebGL report")
	var balanced := CyberPaletteShader.palette_for_driver(Palette,Policy.BALANCED)
	var fast := CyberPaletteShader.palette_for_driver(balanced,Policy.FAST)
	var wrapped := CyberPaletteShader.strata_opacity_for_shader(fast)
	var piece := Shader.new()
	piece.code = Piece.code_for_route(Palette,Policy.FAST)
	for shader: Shader in [balanced,fast]:
		var identity := CyberPaletteShader.provenance(shader)
		expect(identity.source_bound and identity.variant == (Policy.FAST if shader == fast else Policy.BALANCED),
			"selected shader retains the actual catalogue source")
	expect(CyberPaletteShader.palette_for_driver(fast,Policy.BALANCED) == balanced and fast != balanced,
		"switching modes keeps the default shader intact")
	expect(CyberPaletteShader.strata_opacity_base(wrapped) == fast,"STRATA wrapper retains the exact Fast base")
	for program: String in [fast.code,piece.code]:
		expect(program.contains("vec4 material_base_colour(") and program.contains("look_texel(row, 1)")
			and program.contains("material_program_lut"),"Fast retains material, condition and authored lookup tables")
		for expensive: String in ["sampled_material_id(","sampled_water_condition_byte(","apply_ambient_particles(","fresh_face("]:
			expect(not program.contains(expensive),"Fast avoids "+expensive)
	expect(piece.code.count("COLOR = dressed_face(local, own, id);")==1,"foreground opacity hook retained")
	expect(WebPalette.program(Palette.code.replace(
		"float triangle_wave(","float changed_wave("),true).is_empty(),"unrecognised Fast source is refused")
	var graphical := DisplayServer.get_name() != "headless"
	if graphical: await render(wrapped,piece)
	elif "--require-render" in OS.get_cmdline_user_args(): expect(false,"pixel checks require a rendering display")
	print("WEB_PRESENTATION_ROUTE_REVIEW ", JSON.stringify({"checks":checks,"failures":failures,
		"rendered":graphical,"driver":RenderingServer.get_current_rendering_driver_name(),
		"fast_sha256":fast.code.sha256_text(),"balanced_sha256":balanced.code.sha256_text()}))
	quit(0 if failures.is_empty() else 1)


func render(world: Shader, piece: Shader) -> void:
	var screen := SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(64,16)
	screen.transparent_bg = true
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var cells := Image.create(64,8,false,Image.FORMAT_RGBA8)
	# ID326 Shade Glass responds to heat. ID256 has an empty low byte.
	var samples := [Color8(70,0,1),Color8(70,255,1),Color8(2,0,0),Color8(2,63,0),
		Color8(0,0,1),Color8(0,0,0),Color8(2,0,0),Color8(2,0,0)]
	for index: int in samples.size(): cells.fill_rect(Rect2i(index*8,0,8,8),samples[index])
	var texture := ImageTexture.create_from_image(cells)
	var parameters := {"world_size_px":Vector2(64,8),"view_size_px":Vector2(64,8),"piece_size":Vector2i(64,8),
		"current_world_texture":texture,"previous_world_texture":texture,"piece_cells":texture,
		"material_lut":CyberMaterialAppearanceLut.create_texture(),
		"material_program_lut":CyberMaterialAppearanceLut.create_program_texture(),
		"finish_lut":ImageTexture.create_from_image(CyberMaterialFinish.create_image()),
		"player_origin_px":Vector2(48,0),"player_size_px":Vector2(8,8),"player_colour":Color.GREEN,
		"rigid_body_data_0":Vector4(60,4,8,8),"rigid_body_colour":Color.RED}
	var play: ShaderMaterial
	for shader: Shader in [world,piece]:
		var rect := TextureRect.new()
		rect.texture = texture
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var mat := ShaderMaterial.new()
		mat.shader = shader
		for key: String in parameters: mat.set_shader_parameter(key,parameters[key])
		rect.material = mat
		if shader == world: play = mat
		else: rect.position.y = 8
		screen.add_child(rect)
	for i: int in 3: await RenderingServer.frame_post_draw
	var first := screen.get_texture().get_image()
	for y: int in [4,12]:
		expect(first.get_pixel(4,y).a < 0.6 and first.get_pixel(12,y).a > 0.9,"Shade Glass condition controls opacity")
		expect(first.get_pixel(20,y).r > first.get_pixel(28,y).r + 0.15,"wet Sand darkens")
		expect(first.get_pixel(36,y).a > 0.9 and first.get_pixel(36,y) != first.get_pixel(44,y),"high byte survives")
	expect(first.get_pixel(52,4).g > 0.95 and first.get_pixel(60,4).r > 0.95,"player and body overlays retained")
	play.set_shader_parameter("strata_play_opacity",0.25)
	for i: int in 2: await RenderingServer.frame_post_draw
	var faded := screen.get_texture().get_image()
	expect(absf(faded.get_pixel(36,4).a-0.25)<0.02 and faded.get_pixel(36,12).a > 0.9,"Play opacity leaves pieces untouched")
	screen.queue_free()
