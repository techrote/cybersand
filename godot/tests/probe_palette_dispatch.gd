extends SceneTree

# Matched source-before/source-after presentation diagnostic. Every frame uses
# the actual catalogue, program and production shader. The external comparison
# must compare the retained raw bytes; rendering alone is not equivalence.
const Context = preload("res://tests/palette_qualification_context.gd")
const SIZE := Vector2i(320,160)
const TILE := 16
var rows: Array[Dictionary] = []
var failures: Array[String] = []
var selected: Shader
var palette: ImageTexture
var program: ImageTexture
var variant := "bounded"

func _initialize() -> void:
	run.call_deferred()

func world(condition: int, layout: String) -> Image:
	var pixels := Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RG8)
	for y: int in range(SIZE.y):
		for x: int in range(SIZE.x):
			var id: int = (y/TILE)*20+x/TILE
			if id >= 198: id = 0
			if layout == "bars" and ((x/TILE)%2 == 0 and y%TILE not in [6,7,8,9] \
				or (x/TILE)%2 != 0 and x%TILE not in [6,7,8,9]): id = 0
			pixels.set_pixel(x,y,Color(float(id)/255.0,float(condition)/255.0,0,1))
	return pixels

func draw(condition: int, layout: String) -> Dictionary:
	var start := Time.get_ticks_usec()
	var viewport := SubViewport.new()
	viewport.size = SIZE
	viewport.disable_3d = true
	viewport.use_hdr_2d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var texture := ImageTexture.create_from_image(world(condition,layout))
	var material := ShaderMaterial.new()
	material.shader = selected
	var values := {"world_size_px":Vector2(SIZE),"view_size_px":Vector2(SIZE),
		"view_rect_uv":Vector4(0,0,1,1),"camera_origin_px":Vector2.ZERO,
		"player_origin_px":Vector2(-1000,-1000),"condition_projection_enabled":1.0,
		"snapshot_blend":1.0,"presentation_time_override":3.0,"growth_decor":1.0,
		"vapour_trail_strength":0.0,"material_lut_size":Vector2(64,256),
		"current_world_texture":texture,"previous_world_texture":texture,
		"material_lut":palette,"material_program_lut":program}
	for key: String in values: material.set_shader_parameter(key,values[key])
	var rect := TextureRect.new()
	rect.size = Vector2(SIZE)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.texture = texture
	rect.material = material
	viewport.add_child(rect)
	root.add_child(viewport)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var elapsed := Time.get_ticks_usec()-start
	var label := "%s-%s-%d" % [variant,layout,condition]
	var capture := Context.capture(image,label)
	if image.get_size() != SIZE or capture.is_empty() or capture.has("error"):
		failures.append(label+" did not retain an actual full framebuffer")
	viewport.queue_free()
	await process_frame
	return {"condition":condition,"layout":layout,"capture":capture,
		"request_to_readback_usec":elapsed,"material_slots":198}

func run() -> void:
	variant = OS.get_environment("CYBERSAND_PALETTE_DISPATCH_VARIANT")
	if variant.is_empty(): variant = "bounded"
	if DisplayServer.get_name() == "headless" or variant not in ["full","bounded"]:
		print("PALETTE_DISPATCH_DIAGNOSTIC ",JSON.stringify({"ok":false,"reason":"actual graphics and registered variant required"}))
		quit(1);return
	var source: Shader = load("res://shaders/material_palette.gdshader")
	selected = CyberPaletteShader.palette_for_driver(source,"opengl3_angle" if variant == "bounded" else "opengl3")
	Context.emit(get_script().resource_path,selected)
	palette = CyberMaterialAppearanceLut.create_texture()
	program = CyberMaterialAppearanceLut.create_program_texture()
	for layout: String in ["blocks","bars"]:
		for condition: int in [0,128,255]: rows.append(await draw(condition,layout))
	print("PALETTE_DISPATCH_DIAGNOSTIC ",JSON.stringify({"ok":failures.is_empty(),
		"failures":failures,"rows":rows,"variant":variant,"material_slots":198,
		"shader":CyberPaletteShader.provenance(selected),"gameplay_qualified":false,
		"equivalence_qualified":false,"scope":"retained frames for external exact source-before/source-after comparison"}))
	quit(0 if failures.is_empty() else 1)
