extends SceneTree

const Context = preload("res://tests/palette_qualification_context.gd")

# Actual-pixel checks for presentation contracts changed by the material
# readability pass. Like test_water_presentation_render.gd this needs a real
# display; a headless DisplayServer submits no frames and the test skips.
#   <godot> --path godot --script res://tests/test_material_presentation_render.gd

const SIDE: Vector2i = Vector2i(48, 24)
const TOLERANCE: float = 2.0 / 255.0
var failures: int = 0
var palette_lut: ImageTexture
var program_lut: ImageTexture
var finish_lut: ImageTexture
var palette_shader: Shader
var emission_shader: Shader
var trail_shader: Shader


func _init() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if condition: return
	failures += 1
	push_error(message)


func _cell(image: Image, x: int, y: int, material_id: int, condition: int = 0) -> void:
	if image.get_format() == Image.FORMAT_RGBA8:
		image.set_pixel(x, y, Color8(material_id & 255, condition, material_id >> 8, 255))
	else:
		image.set_pixel(x, y, Color(float(material_id) / 255.0, float(condition) / 255.0, 0, 1))


func _block(image: Image, rect: Rect2i, material_id: int, condition: int = 0) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			_cell(image, x, y, material_id, condition)


func _blank(material_id: int = 0) -> Image:
	var format := Image.FORMAT_RGBA8 if material_id > 255 else Image.FORMAT_RG8
	var image: Image = Image.create_empty(SIDE.x, SIDE.y, false, format)
	image.fill(Color(0, 0, 0, 1))
	return image


func _render(current: Image, previous: Image, time: float, blend: float = 1.0,
		camera: Vector2i = Vector2i.ZERO, view: Vector2i = SIDE, extra: Dictionary = {},
		keep_raw: bool = false) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = view
	viewport.disable_3d = true
	# Preserve the original HDR fixtures. Wide packets use Main's canvas
	# mode (setup_glow_pipeline). On Vulkan an HDR canvas would apply an
	# sRGB transfer to both ID bytes in the built-in RGBA8 sampler.
	viewport.use_hdr_2d = current.get_format() != Image.FORMAT_RGBA8 or RenderingServer.get_rendering_device() == null
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var current_texture: ImageTexture = ImageTexture.create_from_image(current)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = palette_shader
	material.set_shader_parameter("world_size_px", Vector2(current.get_size()))
	material.set_shader_parameter("view_size_px", Vector2(view))
	material.set_shader_parameter("view_rect_uv", Vector4(0, 0, 1, 1))
	material.set_shader_parameter("camera_origin_px", Vector2(camera))
	material.set_shader_parameter("player_origin_px", Vector2(-100, -100))
	material.set_shader_parameter("condition_projection_enabled", 1.0)
	material.set_shader_parameter("snapshot_blend", blend)
	material.set_shader_parameter("presentation_time_override", time)
	material.set_shader_parameter("current_world_texture", current_texture)
	material.set_shader_parameter("previous_world_texture", ImageTexture.create_from_image(previous))
	material.set_shader_parameter("material_lut", palette_lut)
	# State looks use this table even when no finish was painted.
	material.set_shader_parameter("finish_lut",finish_lut)
	material.set_shader_parameter("material_program_lut", program_lut)
	material.set_shader_parameter("material_lut_size", Vector2(
		CyberMaterialAppearanceLut.ATLAS_WIDTH, CyberMaterialAppearanceLut.ATLAS_HEIGHT))
	for key: String in extra:
		material.set_shader_parameter(key, extra[key])
	var rect: TextureRect = TextureRect.new()
	rect.size = Vector2(view)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture = current_texture
	rect.material = material
	viewport.add_child(rect)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Image = viewport.get_texture().get_image()
	if not keep_raw: result.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	await process_frame
	return result


func _render_emission(world: Image, time: float, output: Vector2i = SIDE,
		camera: Vector2i = Vector2i.ZERO, simple_materials: bool = false, extra: Dictionary = {}) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = output
	viewport.use_hdr_2d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = emission_shader
	material.set_shader_parameter("ambient_sources_absent",simple_materials)
	material.set_shader_parameter("world_texture", ImageTexture.create_from_image(world))
	material.set_shader_parameter("material_program_lut", program_lut)
	material.set_shader_parameter("world_size_px", Vector2(world.get_size()))
	material.set_shader_parameter("view_size_px", Vector2(SIDE))
	material.set_shader_parameter("camera_origin_px", Vector2(camera))
	material.set_shader_parameter("condition_projection_enabled", 1.0)
	material.set_shader_parameter("presentation_time_override", time)
	for key: String in extra: material.set_shader_parameter(key,extra[key])
	var source: ColorRect = ColorRect.new()
	source.size = Vector2(output)
	source.material = material
	viewport.add_child(source)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	await process_frame
	return result


# The emission pass must retain authored light even if the entire actual
# material image belongs to the four IDs whose other ambient effects are absent.
func _check_simple_material_emission() -> void:
	var world := _blank()
	var ids: Array[int] = [0,2,3,58]
	for i in ids.size():
		_block(world,Rect2i(i*12,0,12,SIDE.y),ids[i],180)
	var ordinary := await _render_emission(world,3.0)
	var certified := await _render_emission(world,3.0,SIDE,Vector2i.ZERO,true)
	_expect(ordinary.get_data() == certified.get_data(),
		"certified normal four-material emission differs in the raw render target")
	var original_program := program_lut
	for i in ids.size():
		var program := original_program.get_image()
		var id := ids[i]
		program.set_pixel(1,id,Color(0,1,0,0))
		program.set_pixel(2,id,Color(1,1,0.75 if i % 2 == 0 else 0.0,0.0 if i % 2 == 0 else 0.75))
		program.set_pixel(3,id,Color(1.0,0.7,0.2,0.0))
		program_lut = ImageTexture.create_from_image(program)
		ordinary = await _render_emission(world,3.0)
		certified = await _render_emission(world,3.0,SIDE,Vector2i.ZERO,true)
		_expect(_mean_luma(ordinary,Rect2i(i*12+4,4,4,4)) > 0.005,
			"custom material %d actually emits in the ordinary source" % id)
		_expect(ordinary.get_data() == certified.get_data(),
			"certified draw changed the custom material %d emission" % id)
	program_lut = original_program


func _difference(a: Image, b: Image, rect: Rect2i, offset: Vector2i = Vector2i.ZERO) -> float:
	var largest: float = 0.0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x + offset.x, y + offset.y)
			largest = maxf(largest, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))))
	return largest


func _mean_luma(image: Image, rect: Rect2i) -> float:
	var total: float = 0.0
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			total += image.get_pixel(x, y).get_luminance()
	return total / float(rect.get_area())


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("MATERIAL_PRESENTATION_RENDER: skipped (headless DisplayServer has no frame submission)")
		quit(0)
		return
	palette_lut = CyberMaterialAppearanceLut.create_texture()
	program_lut = CyberMaterialAppearanceLut.create_program_texture()
	finish_lut = ImageTexture.create_from_image(CyberMaterialFinish.create_image())
	# Retain these across fixtures instead of repeatedly compiling an identical
	# large shader as each temporary viewport is freed.
	palette_shader = CyberPaletteShader.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	Context.emit(get_script().resource_path, palette_shader)
	emission_shader = load("res://shaders/material_emission.gdshader")
	trail_shader = load("res://shaders/material_vapour_trail.gdshader")
	var full: Rect2i = Rect2i(Vector2i.ZERO, SIDE)

	# Fixed presentation time reaches palette and emission; animated finishes
	# still animate (Oil's approved wave included) when the sample changes.
	var animated: Image = _blank()
	_block(animated, Rect2i(0, 0, 16, 24), CyberCellWorld.OIL)
	_block(animated, Rect2i(16, 0, 16, 24), CyberCellWorld.FIRE, 200)
	_block(animated, Rect2i(32, 0, 16, 24), CyberCellWorld.NEON_CYAN)
	var oil: Rect2i = Rect2i(0, 0, 16, 24)
	var early: Image = await _render(animated, animated, 3.0)
	var repeat: Image = await _render(animated, animated, 3.0)
	var later: Image = await _render(animated, animated, 9.5)
	_expect(_difference(early, repeat, full) <= TOLERANCE, "fixed palette time is not repeatable")
	_expect(_difference(early, later, oil) > 0.02, "Oil wave no longer animates")
	_expect(_difference(early, later, Rect2i(16, 0, 16, 24)) > 0.02, "Fire palette ignored the time sample")
	var glow_early: Image = await _render_emission(animated, 3.0)
	var glow_repeat: Image = await _render_emission(animated, 3.0)
	var glow_later: Image = await _render_emission(animated, 3.25)
	_expect(_difference(glow_early, glow_repeat, full) <= TOLERANCE, "fixed emission time is not repeatable")
	_expect(_difference(glow_early, glow_later, full) > 0.004, "emission pass ignored the time sample")

	# Still scenery: glazing, Ice and wet construction are time-independent.
	var still: Image = _blank()
	# Chemical Glass is a liquid tank with rising bubbles, so it is not listed.
	var still_ids: Array[int] = [CyberCellWorld.GLASS, CyberCellWorld.SLATE,
		CyberCellWorld.DARK_GLASS, CyberCellWorld.ICE, CyberCellWorld.WET_ASPHALT,
		CyberCellWorld.WET_COBBLESTONE, CyberCellWorld.WROUGHT_IRON, CyberCellWorld.CEMENT]
	for index: int in range(still_ids.size()):
		_block(still, Rect2i(index * 6, 0, 6, 24), still_ids[index])
	var still_a: Image = await _render(still, still, 0.0)
	var still_b: Image = await _render(still, still, 11.7)
	_expect(_difference(still_a, still_b, full) <= TOLERANCE, "still-scenery finish changed over time")

	# Shape-aware fills are still and follow the run: a pipe is brighter on
	# its centre line than its rim, whichever way the run points.
	var shaped: Image = _blank()
	_block(shaped, Rect2i(0, 2, 30, 5), CyberCellWorld.STEEL_PIPE)
	_block(shaped, Rect2i(36, 0, 5, 24), CyberCellWorld.STEEL_PIPE)
	_block(shaped, Rect2i(0, 10, 16, 14), CyberCellWorld.HAZARD_STRIPE)
	_block(shaped, Rect2i(18, 10, 14, 14), CyberCellWorld.INSULATION)
	_block(shaped, Rect2i(42, 0, 6, 24), CyberCellWorld.STAINED_GLASS)
	var shaped_a: Image = await _render(shaped, shaped, 0.0)
	var shaped_b: Image = await _render(shaped, shaped, 8.3)
	# Material cells only: Empty cells above pipes may show animated steam leaks.
	for still_rect: Rect2i in [Rect2i(0, 2, 30, 5), Rect2i(36, 0, 5, 24), Rect2i(0, 10, 16, 14),
			Rect2i(18, 10, 14, 14), Rect2i(42, 0, 6, 24)]:
		_expect(_difference(shaped_a, shaped_b, still_rect) <= TOLERANCE,
			"shape-aware fill changed over time in %s" % str(still_rect))
	_expect(_mean_luma(shaped_a, Rect2i(0, 4, 30, 1)) > _mean_luma(shaped_a, Rect2i(0, 2, 30, 1)) + 0.03,
		"horizontal pipe lacks cross-section shading")
	_expect(_mean_luma(shaped_a, Rect2i(38, 0, 1, 24)) > _mean_luma(shaped_a, Rect2i(36, 0, 1, 24)) + 0.03,
		"vertical pipe lacks cross-section shading")

	# World anchoring: a one-cell camera pan shifts output by exactly one cell.
	var world: Image = Image.create_empty(64, 40, false, Image.FORMAT_RG8)
	world.fill(Color(0, 0, 0, 1))
	_block(world, Rect2i(0, 0, 64, 40), CyberCellWorld.RED_BRICK)
	_block(world, Rect2i(10, 8, 30, 20), CyberCellWorld.STEEL_PLATE)
	_block(world, Rect2i(44, 4, 12, 30), CyberCellWorld.WET_COBBLESTONE)
	_block(world, Rect2i(2, 30, 30, 8), CyberCellWorld.OIL)
	var at_origin: Image = await _render(world, world, 2.0, 1.0, Vector2i(0, 0))
	var panned: Image = await _render(world, world, 2.0, 1.0, Vector2i(3, 2))
	_expect(_difference(at_origin, panned, Rect2i(3, 2, SIDE.x - 3, SIDE.y - 2), Vector2i(-3, -2)) <= TOLERANCE,
		"texture swam with the camera")

	# Crossfade endpoints: an eligible changed pixel at blend 0 matches the
	# previous snapshot alone, including its own neighbourhood relief.
	# Same-ID and unsupported pairs keep their non-crossfaded behavior.
	var previous: Image = _blank()
	var current: Image = _blank()
	_block(previous, Rect2i(2, 10, 12, 8), CyberCellWorld.WATER, 255)
	_block(current, Rect2i(2, 6, 12, 12), CyberCellWorld.SAND)
	_block(previous, Rect2i(18, 6, 12, 12), CyberCellWorld.SAND)
	_block(current, Rect2i(18, 10, 12, 8), CyberCellWorld.SAND)
	_block(previous, Rect2i(34, 10, 12, 8), CyberCellWorld.WALL)
	_block(current, Rect2i(34, 10, 12, 8), CyberCellWorld.STONE)
	var eligible: Rect2i = Rect2i(2, 10, 12, 8)
	var same_id: Rect2i = Rect2i(18, 10, 12, 8)
	var unsupported: Rect2i = Rect2i(34, 10, 12, 8)
	var old_alone: Image = await _render(previous, previous, 0.0)
	var new_alone: Image = await _render(current, current, 0.0)
	var start: Image = await _render(current, previous, 0.0, 0.0)
	var finish: Image = await _render(current, previous, 0.0, 1.0)
	if CyberPaletteShader.uses_bounded_crossfade():
		# The ANGLE-specific base/program endpoint and intermediate mixture have
		# positive independent-LUT pixel oracles for every ID/condition/camera in
		# test_palette_crossfade_render. Here retain the endpoint's shader custody.
		_expect(CyberPaletteShader.provenance(palette_shader).source_bound
			and CyberPaletteShader.provenance(palette_shader).variant == "angle_bounded_crossfade",
			"bounded crossfade uses unbound or wrong-variant bytes")
	else:
		_expect(_difference(start, old_alone, eligible) <= TOLERANCE,
			"blend 0 eligible pixels did not use the previous neighbourhood")
	_expect(_difference(finish, new_alone, eligible) <= TOLERANCE, "blend 1 eligible pixels differ from current")
	_expect(_difference(start, new_alone, same_id) <= TOLERANCE, "same-ID pixels were crossfaded")
	_expect(_difference(start, new_alone, unsupported) <= TOLERANCE, "unsupported pair was crossfaded")

	# Condition meanings and invalid rows.
	var conditions: Image = _blank()
	_block(conditions, Rect2i(0, 0, 12, 24), CyberCellWorld.SMOKE, 240)
	_block(conditions, Rect2i(12, 0, 12, 24), CyberCellWorld.SMOKE, 8)
	_block(conditions, Rect2i(24, 0, 12, 24), CyberCellWorld.CEMENT, 180)
	_block(conditions, Rect2i(36, 0, 12, 24), 10)
	var conditioned: Image = await _render(conditions, conditions, 0.0)
	_expect(_mean_luma(conditioned, Rect2i(0, 0, 12, 24)) > _mean_luma(conditioned, Rect2i(12, 0, 12, 24)) + 0.04,
		"fresh Smoke is not more visible than nearly expired Smoke")
	var cured: Image = conditions.duplicate()
	_block(cured, Rect2i(24, 0, 12, 24), CyberCellWorld.CEMENT, 0)
	var cured_render: Image = await _render(cured, cured, 0.0)
	_expect(_mean_luma(conditioned, Rect2i(24, 0, 12, 24)) > _mean_luma(cured_render, Rect2i(24, 0, 12, 24)),
		"wet Cement cure response inverted")
	# Flair branch, not just the LUT curve: wet Cement (cure remaining) swells
	# over time while cured Cement (condition 0, in the still set above) does
	# not; Paste projects no condition, so its G byte must not matter.
	var wet_later: Image = await _render(conditions, conditions, 17.0)
	_expect(_difference(conditioned, wet_later, Rect2i(24, 0, 12, 24)) > 1.5 / 255.0,
		"wet Cement finish ignores its cure-remaining condition")
	var paste_zero: Image = _blank()
	var paste_byte: Image = _blank()
	_block(paste_zero, full, CyberCellWorld.PASTE, 0)
	_block(paste_byte, full, CyberCellWorld.PASTE, 200)
	_expect(_difference(await _render(paste_zero, paste_zero, 4.0),
		await _render(paste_byte, paste_byte, 4.0), full) <= TOLERANCE,
		"Paste appearance depends on an unprojected condition byte")
	var invalid: Color = conditioned.get_pixel(42, 12)
	_expect(invalid.r > 0.6 and invalid.b > 0.6 and invalid.g < 0.35, "reserved ID 10 is not visibly invalid")

	await _check_fidelity_pass_two(full)
	await _check_renaissance_animation()
	await _check_laboratory_memory()
	await _check_spatial_ambient()

	if failures == 0:
		print("MATERIAL_PRESENTATION_RENDER: actual pixels passed (time override, still scenery, anchoring, crossfade endpoints, conditions, all %d ID slots, invalid bounds, growth blockers, vapour footprint, half-resolution single-cell fireworks)" % (CyberCellWorld.LAST_MATERIAL + 1))
	quit(failures)


func _check_laboratory_memory() -> void:
	var full := Rect2i(Vector2i.ZERO,SIDE)
	var renders: Array[Image] = []
	for state: int in [0,128,255]:
		var swatch := _blank()
		_block(swatch,full,CyberCellWorld.MEMORY_MESH,state)
		var early := await _render(swatch,swatch,1.0)
		var later := await _render(swatch,swatch,17.0)
		_expect(_difference(early,later,full) <= TOLERANCE,"Memory Mesh invents motion without a native state change: "+str(state))
		renders.append(early)
	_expect(_difference(renders[0],renders[1],full) > 0.08,"Recorded Memory Mesh is not visibly distinct from clear mesh")
	_expect(_difference(renders[1],renders[2],full) > 0.08,"Real Memory Mesh excitation is not visibly distinct from recorded history")


func _same_raw(reference: Image, bounded: Image, label: String) -> void:
	var same := reference.get_size() == bounded.get_size() and reference.get_format() == bounded.get_format() \
		and reference.get_data() == bounded.get_data()
	_expect(same,"bounded ambient pixels differ from unrestricted same-time render: "+label)
	Context.capture(reference,label+"-reference")
	Context.capture(bounded,label+"-bounded")


func _proof(area: Rect2i, valid: bool = true) -> Dictionary:
	return {"ambient_source_bounds":Vector4(area.position.x,area.position.y,area.end.x,area.end.y),
		"ambient_bounds_valid":valid}


func _check_ambient_publications() -> void:
	var owner: Control = preload("res://scripts/main.gd").new()
	owner.shared_workbench = Control.new()
	owner._check_ambient_sources = true
	owner._workbench_submission_requested = false
	for format: Image.Format in [Image.FORMAT_R8,Image.FORMAT_RG8]:
		var channels := 1 if format == Image.FORMAT_R8 else 2
		var extent := Vector2i(31,17)
		var plane := Image.create_empty(extent.x,extent.y,false,format)
		plane.fill(Color(3.0/255.0,6.0/255.0,0,1))
		owner.world_extent = extent
		owner.render_image_format = format
		owner.render_channels = channels
		owner.image = plane.duplicate()
		var full := PackedInt32Array([0,0,extent.x,extent.y,0,extent.x*channels])
		_expect(owner.apply_render_patches_to_image(full,plane.get_data(),channels) and owner._ambient_bounds_valid
			and owner._ambient_sources_absent,"texture refresh recognizes material IDs independently from condition bytes")
		for cell: Vector2i in [Vector2i(0,0),extent-Vector2i.ONE]:
			var delta := PackedByteArray([6,210]) if channels==2 else PackedByteArray([6])
			var patch := PackedInt32Array([cell.x,cell.y,1,1,0,channels])
			_expect(owner.apply_render_patches_to_image(patch,delta,channels) and not owner._ambient_sources_absent
				and owner._ambient_source_bounds.has_point(cell),"incremental Fire at a World edge expands the published proof")
		_expect(owner._ambient_source_bounds.encloses(Rect2i(Vector2i.ZERO,extent)),
			"adding a distant source retains the first published bound")
		_cell(plane,28,15,CyberCellWorld.FIRE,255)
		_expect(owner.apply_render_patches_to_image(full,plane.get_data(),channels)
			and owner._ambient_source_bounds.has_point(Vector2i(28,15))
			and not owner._ambient_source_bounds.has_point(Vector2i.ZERO),
			"a full material replacement retires a now-empty source region")
	owner._check_ambient_sources = false
	owner._reset_ambient_bounds(owner.image)
	_expect(not owner._ambient_bounds_valid and not owner._ambient_sources_absent,"disabling the evaluator retires its proof")
	owner.shared_workbench.free()
	owner.free()


# Keep a narrow exact source rectangle and compare complete GPU targets. The
# Fire moves across scan and camera edges, including outside the viewport where
# its neighbouring pixels can still receive an ember or a downsampled glow.
func _check_spatial_ambient() -> void:
	for shader: Shader in [palette_shader,emission_shader]:
		var uniforms: Array = shader.get_shader_uniform_list().map(func(row: Dictionary): return str(row.name))
		_expect("ambient_bounds_valid" in uniforms and "ambient_source_bounds" in uniforms,
			"actual renderer compiled the spatial ambient proof uniforms")
	_check_ambient_publications()
	var camera := Vector2i(10,10)
	var full := Rect2i(Vector2i.ZERO,SIDE)
	var dry := Image.create_empty(72,48,false,Image.FORMAT_RG8)
	var output := SIDE/2
	var previous := dry
	var dark := await _render_emission(dry,1.25,output,camera)
	var placements: Array[Rect2i] = [Rect2i(4,18,6,5),Rect2i(9,18,6,5),Rect2i(22,20,16,4),
		Rect2i(54,18,6,5),Rect2i(58,18,6,5),Rect2i(25,5,10,5),Rect2i(25,34,10,5)]
	for i in placements.size():
		var area := placements[i]
		var world := dry.duplicate()
		_block(world,area,CyberCellWorld.FIRE,255)
		var settings := _proof(area)
		var ref := await _render(world,previous,1.25,0.65,camera,SIDE,{},true)
		var bounded := await _render(world,previous,1.25,0.65,camera,SIDE,settings,true)
		_same_raw(ref,bounded,"ambient-fire-palette-%d"%i)
		var glow := await _render_emission(world,1.25,output,camera)
		var crop := await _render_emission(world,1.25,output,camera,false,settings)
		_same_raw(glow,crop,"ambient-fire-emission-%d"%i)
		_expect(_difference(glow,dark,Rect2i(Vector2i.ZERO,output))>0.005,
			"authored Fire reaches the actual low-resolution target at position %d"%i)
		if i == 2:
			# Exclude the Fire row: prove the neighbouring Empty pixels really
			# rendered particles, independently of the material's own colour.
			var without_particles := await _render(world,previous,1.25,0.65,camera,SIDE,
				{"ambient_sources_absent":true},true)
			_expect(_difference(ref,without_particles,Rect2i(0,0,SIDE.x,area.position.y-camera.y))>0.01,
				"authored Fire produces a visible ember outside its source rectangle")
			var invalid := await _render_emission(world,1.25,output,camera,false,_proof(Rect2i(0,0,1,1),false))
			_same_raw(glow,invalid,"ambient-invalid-emission-proof")
		previous = world
	# On a cropped/clamped camera, material sampling also clamps at the actual
	# World edge. The negative origin keeps part of this viewport beyond it.
	var shore := dry.duplicate()
	var edge := Rect2i(0,13,4,7)
	_block(shore,edge,CyberCellWorld.FIRE,255)
	var edge_camera := Vector2i(-20,4)
	var edge_ref := await _render(shore,shore,1.25,1.0,edge_camera,SIDE,{},true)
	var edge_test := await _render(shore,shore,1.25,1.0,edge_camera,SIDE,_proof(edge),true)
	_same_raw(edge_ref,edge_test,"ambient-world-edge-palette")
	var bright_edge := await _render_emission(shore,1.25,output,edge_camera)
	var bounded_edge := await _render_emission(shore,1.25,output,edge_camera,false,_proof(edge))
	_same_raw(bright_edge,bounded_edge,"ambient-world-edge-emission")

	# A LUT edit can make a nominally non-emitting material light up far
	# outside the Fire rectangle. Both low/high condition endpoints are live.
	var original := program_lut
	var program := original.get_image()
	program.set_pixel(1,3,Color(0,1,0,0))
	program.set_pixel(2,3,Color(1,1,0,0.9))
	program.set_pixel(3,3,Color(0.9,0.6,0.2,0))
	program_lut = ImageTexture.create_from_image(program)
	var edited := dry.duplicate()
	_block(edited,Rect2i(12,17,7,7),CyberCellWorld.WATER,255)
	var fire := Rect2i(51,22,4,4)
	_block(edited,fire,CyberCellWorld.FIRE,255)
	var edited_glow := await _render_emission(edited,1.25,output,camera)
	var edited_bounded := await _render_emission(edited,1.25,output,camera,false,_proof(fire))
	_same_raw(edited_glow,edited_bounded,"ambient-live-water-glow")
	_expect(_mean_luma(edited_glow,Rect2i(2,4,2,2))>0.02,"live Water glow is visible outside the Fire bounds")
	program_lut = original

	# Record Steam/Smoke in the real ping-pong shader, then advance a dry
	# material plane. Both histories survive outside the current Fire bounds.
	var vapour := dry.duplicate()
	_block(vapour,Rect2i(13,14,7,6),CyberCellWorld.STEAM,255)
	_block(vapour,Rect2i(26,21,7,6),CyberCellWorld.SMOKE,255)
	var black := ImageTexture.create_from_image(Image.create_empty(SIDE.x,SIDE.y,false,Image.FORMAT_RGBAH))
	var seed := await _render_trail(vapour,black,camera,camera,0.0)
	var retained := await _render_trail(dry,ImageTexture.create_from_image(seed),camera,camera,0.15)
	var trail := {"vapour_trail_texture":ImageTexture.create_from_image(retained),"vapour_trail_strength":1.0,
		"vapour_trail_origin_px":Vector2(camera),"vapour_trail_size_px":Vector2(SIDE)}
	var moved := dry.duplicate()
	_block(moved,fire,CyberCellWorld.FIRE,255)
	var unlit := await _render(moved,moved,1.25,1.0,camera,SIDE,{},true)
	var trail_ref := await _render(moved,moved,1.25,1.0,camera,SIDE,trail,true)
	trail.merge(_proof(fire))
	var trail_bounded := await _render(moved,moved,1.25,1.0,camera,SIDE,trail,true)
	_same_raw(trail_ref,trail_bounded,"ambient-retained-vapour")
	for sample: Rect2i in [Rect2i(3,4,7,6),Rect2i(16,11,7,6)]:
		_expect(_difference(unlit,trail_ref,sample.intersection(full))>0.01,"retained vapour changes actual Empty pixels")


# Second fidelity pass (MAT-002): building catalogue stillness, Empty-cell
# growth decor, the vapour-trail sampler and firework presentation.
func _check_fidelity_pass_two(full: Rect2i) -> void:
	# Static building finishes are time-independent. Glinting metals, snow
	# glitter and phosphor breathing are deliberate exceptions.
	var animated_ids: Array[int] = [CyberCellWorld.PACKED_SNOW, CyberCellWorld.ALUMINIUM_PANEL,
		CyberCellWorld.GOLD_LEAF, CyberCellWorld.BRASS_PANEL, CyberCellWorld.PHOSPHOR_PANEL]
	var static_ids: Array[int] = []
	for id: int in range(CyberCellWorld.FIRST_BUILDING_MATERIAL, CyberCellWorld.LAST_BUILDING_MATERIAL + 1):
		if not id in animated_ids:
			static_ids.append(id)
	var offset: int = 0
	while offset < static_ids.size():
		var still: Image = _blank()
		var rects: Array[Rect2i] = []
		for slot: int in range(8):
			if offset + slot >= static_ids.size():
				break
			var rect: Rect2i = Rect2i(slot * 6, 0, 6, 24)
			_block(still, rect, static_ids[offset + slot])
			rects.append(rect)
		var a: Image = await _render(still, still, 0.0)
		var b: Image = await _render(still, still, 11.7)
		for index: int in range(rects.size()):
			_expect(_difference(a, b, rects[index]) <= TOLERANCE,
				"building material %d finish changed over time" % static_ids[offset + index])
			_expect(_mean_luma(a, rects[index]) > 0.0,
				"building material %d rendered black" % static_ids[offset + index])
		offset += 8

	# Growth decor: Empty cells above Plant/Fungus and below an overhang gain
	# presentation-only growth; the quality hook removes it; material cells
	# are unaffected by the hook.
	var garden: Image = _blank()
	_block(garden, Rect2i(0, 16, 24, 8), CyberCellWorld.PLANT, 64)
	_block(garden, Rect2i(24, 16, 24, 8), CyberCellWorld.FUNGUS, 64)
	_block(garden, Rect2i(0, 0, 48, 3), CyberCellWorld.MOSS_WALL)
	var with_decor: Image = await _render(garden, garden, 1.0)
	var without_decor: Image = await _render(garden, garden, 1.0, 1.0, Vector2i.ZERO, SIDE, {"growth_decor": 0.0})
	_expect(_difference(with_decor, without_decor, Rect2i(0, 9, 24, 7)) > 0.1,
		"no flowers/grass grew above Plant")
	_expect(_difference(with_decor, without_decor, Rect2i(24, 9, 24, 7)) > 0.1,
		"no mushrooms grew above Fungus")
	_expect(_difference(with_decor, without_decor, Rect2i(0, 3, 48, 5)) > 0.1,
		"no vines hang beneath the Moss Wall overhang")
	_expect(_difference(with_decor, without_decor, Rect2i(0, 16, 48, 8)) <= TOLERANCE and
		_difference(with_decor, without_decor, Rect2i(0, 0, 48, 3)) <= TOLERANCE,
		"growth decor changed material cells")
	# A wall interrupts the host search. Decorative growth must not appear
	# through it, and unrelated hard surfaces must never sprout.
	var blocked: Image = garden.duplicate()
	_block(blocked, Rect2i(0, 13, 48, 1), CyberCellWorld.WALL)
	_block(blocked, Rect2i(0, 5, 48, 1), CyberCellWorld.WALL)
	var blocked_on: Image = await _render(blocked, blocked, 1.0)
	var blocked_off: Image = await _render(blocked, blocked, 1.0, 1.0, Vector2i.ZERO, SIDE, {"growth_decor": 0.0})
	_expect(_difference(blocked_on, blocked_off, Rect2i(0, 6, 48, 7)) <= TOLERANCE,
		"growth passed through a solid blocker")
	var nonhost: Image = _blank()
	_block(nonhost, Rect2i(0, 16, 48, 8), CyberCellWorld.GRANITE_BLOCK)
	_expect(_difference(await _render(nonhost, nonhost, 1.0),
		await _render(nonhost, nonhost, 1.0, 1.0, Vector2i.ZERO, SIDE, {"growth_decor": 0.0}), full) <= TOLERANCE,
		"a non-host material produced growth decor")
	var panned_growth: Image = await _render(garden, garden, 1.0, 1.0, Vector2i(3, 2))
	_expect(_difference(with_decor, panned_growth, Rect2i(3, 3, 42, 13), Vector2i(-3, -2)) <= TOLERANCE,
		"growth decor moved with the camera")

	# Vapour trail: zero strength is an exact no-op; a remembered vapour only
	# brightens Empty cells.
	var trail_image: Image = Image.create_empty(SIDE.x, SIDE.y, false, Image.FORMAT_RGBAH)
	trail_image.fill(Color(1.0, 1.0, 0.0, 1.0))
	var trail: ImageTexture = ImageTexture.create_from_image(trail_image)
	var scene: Image = _blank()
	_block(scene, Rect2i(0, 12, 48, 12), CyberCellWorld.GRANITE_BLOCK)
	var plain: Image = await _render(scene, scene, 2.0)
	var off: Image = await _render(scene, scene, 2.0, 1.0, Vector2i.ZERO, SIDE,
		{"vapour_trail_texture": trail, "vapour_trail_strength": 0.0})
	var on: Image = await _render(scene, scene, 2.0, 1.0, Vector2i.ZERO, SIDE,
		{"vapour_trail_texture": trail, "vapour_trail_strength": 1.0})
	var certified_plane := _blank()
	for index in 3:
		_block(certified_plane, Rect2i(index * 16, 12, 16, 12), [2, 3, 58][index], 150)
	for strength in [0.0, 1.0]:
		var settings := {"vapour_trail_texture": trail, "vapour_trail_strength": strength}
		var reference := await _render(certified_plane, scene, 2.0, 0.5, Vector2i.ZERO, SIDE, settings)
		settings["ambient_sources_absent"] = true
		var certified := await _render(certified_plane, scene, 2.0, 0.5, Vector2i.ZERO, SIDE, settings)
		_expect(reference.get_data() == certified.get_data(), "Empty shortcut changed the palette or retained vapour history")
	_expect(_difference(plain, off, full) <= TOLERANCE, "disabled vapour trail changed the output")
	_expect(_mean_luma(on, Rect2i(0, 0, 48, 12)) > _mean_luma(plain, Rect2i(0, 0, 48, 12)) + 0.2,
		"vapour afterimage did not appear over Empty cells")
	_expect(_difference(plain, on, Rect2i(0, 12, 48, 12)) <= TOLERANCE,
		"vapour afterimage was drawn over solid material")
	var outside: Image = await _render(scene, scene, 2.0, 1.0, Vector2i.ZERO, SIDE,
		{"vapour_trail_texture": trail, "vapour_trail_strength": 1.0,
		"vapour_trail_origin_px": Vector2(SIDE.x, 0)})
	_expect(_difference(plain, outside, full) <= TOLERANCE,
		"vapour outside the history footprint smeared its edge into the view")

	# Fireworks: a flying Rocket is a bright, blooming source; an idle one
	# emits nothing. Mites glisten over time.
	var rockets: Image = _blank()
	_block(rockets, Rect2i(4, 4, 8, 8), CyberCellWorld.ROCKET, 0)
	_block(rockets, Rect2i(20, 4, 8, 8), CyberCellWorld.ROCKET, 3)
	_block(rockets, Rect2i(34, 4, 8, 8), CyberCellWorld.MITE, 1)
	var fireworks: Image = await _render(rockets, rockets, 1.0)
	_expect(_mean_luma(fireworks, Rect2i(20, 4, 8, 8)) > _mean_luma(fireworks, Rect2i(4, 4, 8, 8)) + 0.15,
		"activated firework is not brighter than an idle rocket")
	var rocket_glow: Image = await _render_emission(rockets, 1.0)
	_expect(_mean_luma(rocket_glow, Rect2i(20, 4, 8, 8)) > 0.2 and
		_mean_luma(rocket_glow, Rect2i(4, 4, 8, 8)) < 0.02,
		"firework bloom source is wrong")
	var mites_later: Image = await _render(rockets, rockets, 2.3)
	_expect(_difference(fireworks, mites_later, Rect2i(34, 4, 8, 8)) > 0.05, "mite iridescence does not animate")

	await _check_vapour_trail_feedback()
	await _check_single_cell_emission()
	await _check_simple_material_emission()
	await _check_catalogue_rendering()

	# Colour intent: Toxic Sludge is darker than Acid; Steam is near-white.
	var liquids: Image = _blank()
	_block(liquids, Rect2i(0, 0, 16, 24), CyberCellWorld.TOXIC_SLUDGE)
	_block(liquids, Rect2i(16, 0, 16, 24), CyberCellWorld.ACID, 255)
	_block(liquids, Rect2i(32, 0, 16, 24), CyberCellWorld.STEAM, 180)
	var tinted: Image = await _render(liquids, liquids, 1.0)
	_expect(_mean_luma(tinted, Rect2i(0, 0, 16, 24)) < _mean_luma(tinted, Rect2i(16, 0, 16, 24)) - 0.15,
		"Toxic Sludge is not a deep, dark green")
	var steam_colour: Color = tinted.get_pixel(40, 12)
	_expect(steam_colour.s < 0.15, "Steam is tinted instead of white")


# Exercise the actual 2:1 source-viewport footprint, including the top/left
# border and a camera offset. Large firework blocks at 1:1 resolution cannot
# detect a missed quadrant in the downsample filter.
func _check_single_cell_emission() -> void:
	var output: Vector2i = SIDE / 2
	for camera: Vector2i in [Vector2i.ZERO, Vector2i(3, 5)]:
		for block: Vector2i in [Vector2i.ZERO, Vector2i(10, 8), SIDE - Vector2i(2, 2)]:
			for quadrant: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var world: Image = Image.create_empty(64, 40, false, Image.FORMAT_RG8)
				var source: Vector2i = camera + block + quadrant
				_cell(world, source.x, source.y, CyberCellWorld.ROCKET, 1)
				var rendered: Image = await _render_emission(world, 1.0, output, camera)
				var target: Vector2i = block / 2
				_expect(rendered.get_pixelv(target).get_luminance() > 0.20,
					"single-cell firework missed its 2x2 output footprint: camera %s, block %s, quadrant %s" % [camera, block, quadrant])
	var idle: Image = _blank()
	_cell(idle, 10, 8, CyberCellWorld.ROCKET, 0)
	_expect(_mean_luma(await _render_emission(idle, 1.0, output), Rect2i(Vector2i.ZERO, output)) < 0.0001,
		"idle single-cell Rocket emitted light")
	var spark: Image = _blank()
	_cell(spark, 10, 8, CyberCellWorld.SPARK, 255)
	_expect((await _render_emission(spark, 1.0, output)).get_pixel(5, 4).get_luminance() > 0.1,
		"single-cell Spark missed its downsampled bloom source")


# These new gas, gel and critter finishes explicitly use presentation_time().
# They are outside the building catalogue's stillness contract. The same time
# must reproduce their pixels, while a changed time must animate each finish.
func _check_renaissance_animation() -> void:
	var ids: Array[int] = [CyberCellWorld.FUEL_GAS, CyberCellWorld.FLAMMABLE_VAPOUR,
		CyberCellWorld.MORPH_GEL, CyberCellWorld.REPAIR_GEL, CyberCellWorld.GREY_GOO,
		CyberCellWorld.NIBBLEBYTE, CyberCellWorld.BLOOMBOING, CyberCellWorld.COILVIPER]
	var moving: Image = _blank()
	var rects: Array[Rect2i] = []
	for index: int in range(ids.size()):
		var rect: Rect2i = Rect2i(index * 6, 0, 6, SIDE.y)
		_block(moving, rect, ids[index])
		rects.append(rect)
	var early: Image = await _render(moving, moving, 0.0)
	var repeat: Image = await _render(moving, moving, 0.0)
	var later: Image = await _render(moving, moving, 11.7)
	for index: int in range(ids.size()):
		_expect(_difference(early, repeat, rects[index]) <= TOLERANCE,
			"Renaissance material %d ignored fixed presentation time" % ids[index])
		_expect(_difference(early, later, rects[index]) > TOLERANCE,
			"Renaissance material %d lost its authored animation" % ids[index])


# Every defined row reaches the real palette shader, including the animated
# building exceptions omitted by the stillness test. Reserved/unknown IDs are
# tested at both ends of the unused 16-bit range and in the reserved gap.
func _check_catalogue_rendering() -> void:
	var empty_render: Image = await _render(_blank(), _blank(), 1.0)
	var atlas_rows: int = ceili(float(CyberCellWorld.LAST_MATERIAL + 1) / 12.0)
	var atlas := Image.create_empty(SIDE.x * 12, SIDE.y * atlas_rows, false, Image.FORMAT_RGBA8)
	atlas.blit_rect(empty_render, Rect2i(Vector2i.ZERO, SIDE), Vector2i.ZERO)
	for material_id: int in range(1, CyberCellWorld.LAST_MATERIAL + 1):
		if material_id == 10:
			continue
		var swatch: Image = _blank(material_id)
		_block(swatch, Rect2i(Vector2i.ZERO, SIDE), material_id, 180)
		var rendered: Image = await _render(swatch, swatch, 1.0)
		atlas.blit_rect(rendered, Rect2i(Vector2i.ZERO, SIDE),
			Vector2i(material_id % 12, material_id / 12) * SIDE)
		_expect(_difference(rendered, empty_render, Rect2i(4, 4, 40, 16)) > TOLERANCE,
			"material %d rendered as Empty" % material_id)
		var invalid_pixels: int = 0
		for y: int in range(4, 20):
			for x: int in range(4, 44):
				var colour: Color = rendered.get_pixel(x, y)
				if colour.r > 0.6 and colour.b > 0.6 and colour.g < 0.1:
					invalid_pixels += 1
		_expect(invalid_pixels < 640, "material %d rendered the invalid-ID fallback" % material_id)
		# A wide swatch must not silently show a valid low-byte material.
		# Keep texture format, coordinates, condition and light identical.
		if material_id > 255:
			var low := material_id & 255
			_block(swatch, Rect2i(Vector2i.ZERO, SIDE), low, 180)
			var control := await _render(swatch,swatch,1.0)
			_expect(_difference(rendered,control,Rect2i(4,4,40,16)) > TOLERANCE,
				"material %d aliased low byte %d" % [material_id,low])
	for invalid_id: int in [10, CyberCellWorld.LAST_MATERIAL + 1, 65535]:
		var swatch: Image = _blank(invalid_id)
		_block(swatch, Rect2i(Vector2i.ZERO, SIDE), invalid_id)
		var rendered: Image = await _render(swatch, swatch, 1.0)
		if invalid_id == 10:
			atlas.blit_rect(rendered, Rect2i(Vector2i.ZERO, SIDE), Vector2i(10, 0) * SIDE)
		var colour: Color = rendered.get_pixel(24, 12)
		_expect(colour.r > 0.6 and colour.b > 0.6 and colour.g < 0.1,
			"invalid material %d did not render the explicit magenta fallback" % invalid_id)
	var evidence: String = OS.get_environment("CYBERSAND_PRESENTATION_EVIDENCE")
	if not evidence.is_empty():
		_expect(DirAccess.make_dir_recursive_absolute(evidence) == OK,
			"could not create the presentation evidence directory")
		_expect(atlas.save_png(evidence.path_join("material-id-slots-000-%03d.png" % CyberCellWorld.LAST_MATERIAL)) == OK,
			"could not retain the rendered catalogue evidence")


func _render_trail(world: Image, history: Texture2D, camera: Vector2i, history_origin: Vector2i,
		delta: float) -> Image:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = SIDE
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = trail_shader
	material.set_shader_parameter("world_texture", ImageTexture.create_from_image(world))
	material.set_shader_parameter("history_texture", history)
	material.set_shader_parameter("world_size_px", Vector2(world.get_size()))
	material.set_shader_parameter("view_size_px", Vector2(SIDE))
	material.set_shader_parameter("camera_origin_px", Vector2(camera))
	material.set_shader_parameter("history_origin_px", Vector2(history_origin))
	material.set_shader_parameter("delta_seconds", delta)
	material.set_shader_parameter("condition_projection_enabled", 1.0)
	material.set_shader_parameter("presentation_time_override", 0.0)
	material.set_shader_parameter("rise_px_per_second", 0.0)
	var source: ColorRect = ColorRect.new()
	source.size = Vector2(SIDE)
	source.material = material
	viewport.add_child(source)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var result: Image = viewport.get_texture().get_image()
	viewport.queue_free()
	await process_frame
	return result


# The afterimage keeps the brighter of current vapour and the decayed history,
# clears on a zero delta, and follows the world when the camera pans.
func _check_vapour_trail_feedback() -> void:
	var steam: Image = Image.create_empty(64, 40, false, Image.FORMAT_RG8)
	steam.fill(Color(0, 0, 0, 1))
	_block(steam, Rect2i(10, 8, 6, 6), CyberCellWorld.STEAM, 255)
	_block(steam, Rect2i(30, 8, 6, 6), CyberCellWorld.SMOKE, 255)
	var empty: Image = Image.create_empty(64, 40, false, Image.FORMAT_RG8)
	empty.fill(Color(0, 0, 0, 1))
	var black: ImageTexture = ImageTexture.create_from_image(Image.create_empty(SIDE.x, SIDE.y, false, Image.FORMAT_RGBAH))
	var first: Image = await _render_trail(steam, black, Vector2i.ZERO, Vector2i.ZERO, 0.0)
	_expect(first.get_pixel(12, 10).r > 0.9 and first.get_pixel(32, 10).g > 0.9,
		"vapour trail did not record current Steam/Smoke")
	_expect(first.get_pixel(2, 2).r == 0.0 and first.get_pixel(2, 2).g == 0.0,
		"vapour trail recorded vapour in an Empty cell")
	var history: ImageTexture = ImageTexture.create_from_image(first)
	var faded: Image = await _render_trail(empty, history, Vector2i.ZERO, Vector2i.ZERO, 0.2)
	var steam_left: float = faded.get_pixel(12, 10).r
	var smoke_left: float = faded.get_pixel(32, 10).g
	_expect(steam_left > 0.4 and steam_left < 0.8, "vanished Steam did not leave a decaying afterimage")
	_expect(smoke_left > steam_left, "Smoke afterimage does not outlast Steam")
	var cleared: Image = await _render_trail(empty, history, Vector2i.ZERO, Vector2i.ZERO, 0.0)
	_expect(cleared.get_pixel(12, 10).r == 0.0, "zero delta did not clear the history")
	var panned: Image = await _render_trail(empty, history, Vector2i(3, 2), Vector2i.ZERO, 0.2)
	_expect(absf(panned.get_pixel(9, 8).r - steam_left) < 0.05,
		"afterimage did not stay world-anchored when the camera panned")
