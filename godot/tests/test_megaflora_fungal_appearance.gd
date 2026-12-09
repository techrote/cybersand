extends SceneTree

# Real palette pixels for the role/phase distinctions introduced by the
# fungal planner. These are deliberately authored test swatches, not growth
# evidence or an application landscape screenshot. A headless skip is not
# graphical qualification.
const Context = preload("res://tests/palette_qualification_context.gd")
const SIDE := Vector2i(24,24)
var failures := 0
var shader: Shader
var palette_lut: ImageTexture
var program_lut: ImageTexture

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if ok: return
	failures += 1
	push_error(description)

func _render(material_id: int, role: int, phase: int) -> Image:
	var cells := Image.create_empty(SIDE.x,SIDE.y,false,Image.FORMAT_RG8)
	cells.fill(Color(float(material_id)/255.0,float(role+64*phase)/255.0,0,1))
	var texture := ImageTexture.create_from_image(cells)
	var viewport := SubViewport.new()
	viewport.size = SIDE
	viewport.disable_3d = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("world_size_px",Vector2(SIDE))
	material.set_shader_parameter("view_size_px",Vector2(SIDE))
	material.set_shader_parameter("view_rect_uv",Vector4(0,0,1,1))
	material.set_shader_parameter("camera_origin_px",Vector2.ZERO)
	material.set_shader_parameter("player_origin_px",Vector2(-100,-100))
	material.set_shader_parameter("condition_projection_enabled",1.0)
	material.set_shader_parameter("snapshot_blend",1.0)
	material.set_shader_parameter("presentation_time_override",3.0)
	material.set_shader_parameter("current_world_texture",texture)
	material.set_shader_parameter("previous_world_texture",texture)
	material.set_shader_parameter("material_lut",palette_lut)
	material.set_shader_parameter("material_program_lut",program_lut)
	material.set_shader_parameter("material_lut_size",Vector2(
		CyberMaterialAppearanceLut.ATLAS_WIDTH,CyberMaterialAppearanceLut.ATLAS_HEIGHT))
	var rect := TextureRect.new()
	rect.size = Vector2(SIDE)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture = texture
	rect.material = material
	viewport.add_child(rect)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Image = viewport.get_texture().get_image()
	result.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	await process_frame
	return result

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("MEGAFLORA_FUNGAL_APPEARANCE SKIP: headless display submits no pixels")
		quit(0)
		return
	palette_lut = CyberMaterialAppearanceLut.create_texture()
	program_lut = CyberMaterialAppearanceLut.create_program_texture()
	shader = CyberPaletteShader.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	Context.emit(get_script().resource_path,shader)
	var fixtures := [
		[181,2,0,"tower-stalk"],[181,4,1,"tower-sidewall"],[181,5,1,"tower-rim"],
		[181,4,0,"tower-gills"],[185,4,1,"lantern-rim"],[185,4,3,"lantern-body"],
		[185,5,0,"lantern-foliage"],[183,3,0,"crystal-facet"],[183,4,2,"crystal-body"],
		[194,1,0,"shelf-root"],[194,3,0,"shelf-cap"],[195,3,0,"puffball-cap"],
		[196,1,0,"spiral-root"],[196,5,0,"spiral-polyp"],[197,5,0,"lattice-rosette"],
		[185,4,0,"lantern-neck"]]
	var images: Array[Image] = []
	var colors: Array[Color] = []
	var atlas := Image.create_empty(SIDE.x*fixtures.size(),SIDE.y,false,Image.FORMAT_RGBA8)
	for index: int in range(fixtures.size()):
		var fixture: Array = fixtures[index]
		var image: Image = await _render(int(fixture[0]),int(fixture[1]),int(fixture[2]))
		images.append(image)
		colors.append(image.get_pixel(12,12))
		atlas.blit_rect(image,Rect2i(Vector2i.ZERO,SIDE),Vector2i(index*SIDE.x,0))
		print("MEGAFLORA_FUNGAL_SWATCH ",JSON.stringify({"name":fixture[3],"id":fixture[0],
			"role":fixture[1],"phase":fixture[2],"pixel":[colors[index].r,colors[index].g,colors[index].b]}))
	_check(images[0].get_data() == images[1].get_data(),"Tower sidewall differs from cream stalk")
	_check(images[0].get_data() == images[2].get_data(),"Tower terminal sidewall lost stalk color")
	_check(colors[0].g > colors[3].g+0.15,"Tower gills lost their distinction from stalk")
	_check(colors[4].r > colors[5].r+0.12 and colors[4].g > colors[5].g+0.12,
		"Lantern solid body is not darker than its bright rim")
	_check(colors[6].g > colors[6].r,"Lantern support foliage became amber reproductive tissue")
	_check(colors[7].g > colors[8].g+0.10,"Crystal facets lost their brighter exterior")
	_check(colors[10].r > colors[9].r+0.15,"Shelf cap and root anatomy became indistinguishable")
	_check(colors[13].g > colors[12].g+0.15,"Spiral polyps lost their bright tissue distinction")
	_check(images[6].get_data() == images[15].get_data(),"Lantern suspension neck lost its green support color")
	Context.capture(atlas,"fungal-role-phase-swatches")
	print("MEGAFLORA_FUNGAL_APPEARANCE ","PASS" if failures == 0 else "FAIL", " failures=",failures)
	quit(0 if failures == 0 else 1)
