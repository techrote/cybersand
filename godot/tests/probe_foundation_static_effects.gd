extends SceneTree
# Separate graphical proof: does not replace or modify the four registered
# Architecture cases. The identical shader uses proof OFF versus ON.
const Main = preload("res://scripts/main.gd")
const Program = preload("res://scripts/material_appearance_lut.gd")
const Emission = preload("res://shaders/material_emission.gdshader")
const Composite = preload("res://shaders/glow_composite.gdshader")
const Palette = preload("res://shaders/material_palette.gdshader")
const IDS: Array[int] = [0, 2, 3, 7, 28, 58]
const EXTENT := Vector2i(96, 64)
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FOUNDATION_STATIC_EFFECTS: " + message)

func target(extent: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	viewport.size = extent
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport

func capture(viewport: SubViewport) -> PackedByteArray:
	await RenderingServer.frame_post_draw
	RenderingServer.force_sync()
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		check(false, "graphical readback unavailable")
		return PackedByteArray()
	return image.get_data()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		check(false, "actual graphical renderer required")
		quit(1)
		return
	var app := Main.new()
	var old := Image.create_from_data(4, 1, false, Image.FORMAT_RG8,
		PackedByteArray([0, 255, 2, 51, 3, 128, 58, 17]))
	check(app._no_ambient_source(old), "historical four-ID proof retains arbitrary conditions")
	var cold := Image.create_from_data(3, 1, false, Image.FORMAT_RG8,
		PackedByteArray([0, 0, 7, 0, 28, 0]))
	check(app._no_ambient_source(cold), "cold wood and uncharged metal admitted")
	for index: int in [0, 1, 2]:
		var changed := cold.duplicate()
		var id: int = [0, 7, 28][index]
		changed.set_pixel(index, 0, Color(id / 255.0, 1.0 / 255.0, 0, 1))
		check(not app._no_ambient_source(changed), "condition introduction conservatively invalidates certificate")
	var unknown := cold.duplicate()
	unknown.set_pixel(0, 0, Color(197.0 / 255.0, 0, 0, 1))
	check(not app._no_ambient_source(unknown), "unclassified material invalidates certificate")
	var id_only := Image.create_from_data(2, 1, false, Image.FORMAT_R8, PackedByteArray([7, 28]))
	check(not app._no_ambient_source(id_only), "material-only structural plane is not certified")

	var cells := Image.create(EXTENT.x, EXTENT.y, false, Image.FORMAT_RG8)
	for band: int in range(IDS.size()):
		cells.fill_rect(Rect2i(band * 16, 0, 16, EXTENT.y), Color(IDS[band] / 255.0, 0, 0, 1))
	var plane := ImageTexture.create_from_image(cells)
	var program_image := Program.create_program_image()
	var program := ImageTexture.create_from_image(program_image)
	var palette_view := target(EXTENT)
	var palette_rect := TextureRect.new()
	palette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	palette_rect.texture = plane
	palette_rect.size = Vector2(EXTENT)
	palette_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var palette_material := ShaderMaterial.new()
	palette_material.shader = CyberPaletteShader.for_current_renderer(Palette)
	palette_rect.material = palette_material
	palette_view.add_child(palette_rect)
	for name: String in ["current_world_texture", "previous_world_texture"]:
		palette_material.set_shader_parameter(name, plane)
	palette_material.set_shader_parameter("material_lut", Program.create_texture())
	palette_material.set_shader_parameter("material_program_lut", program)
	palette_material.set_shader_parameter("world_size_px", Vector2(EXTENT))
	palette_material.set_shader_parameter("view_size_px", Vector2(EXTENT))
	palette_material.set_shader_parameter("player_origin_px", Vector2(-1000, -1000))
	palette_material.set_shader_parameter("condition_projection_enabled", 1.0)
	palette_material.set_shader_parameter("presentation_time_override", 1.25)
	palette_material.set_shader_parameter("snapshot_blend", 1.0)

	var source := target(EXTENT / 2)
	var emitter := ColorRect.new()
	emitter.size = Vector2(source.size)
	var emission_material := ShaderMaterial.new()
	emission_material.shader = Emission
	emitter.material = emission_material
	source.add_child(emitter)
	emission_material.set_shader_parameter("world_texture", plane)
	emission_material.set_shader_parameter("material_program_lut", program)
	emission_material.set_shader_parameter("world_size_px", Vector2(EXTENT))
	emission_material.set_shader_parameter("view_size_px", Vector2(EXTENT))
	emission_material.set_shader_parameter("condition_projection_enabled", 1.0)
	emission_material.set_shader_parameter("presentation_time_override", 1.25)

	var output := target(EXTENT)
	var background := ColorRect.new()
	background.color = Color(0.125, 0.32, 0.5, 0.4)
	background.size = Vector2(EXTENT)
	output.add_child(background)
	var halo := TextureRect.new()
	halo.texture = source.get_texture()
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	halo.size = Vector2(EXTENT)
	var composite_material := ShaderMaterial.new()
	composite_material.shader = Composite
	composite_material.set_shader_parameter("material_program_lut", program)
	halo.material = composite_material
	output.add_child(halo)
	var reference_glow := PackedByteArray()
	for variant: int in range(5):
		var edited := program_image.duplicate()
		if variant in [1, 2]:
			var id: int = 7 if variant == 1 else 28
			edited.set_pixel(1, id, Color(0, 1, 1, 1))
			edited.set_pixel(2, id, Color(1, 1, 0.6, 0.6))
			edited.set_pixel(3, id, Color(1, 0.6, 0.3, 0))
		elif variant == 3:
			# Condition zero is not the first endpoint for a negative lower edge.
			edited.set_pixel(1, 28, Color(-0.5, 0.5, 1, 1))
			edited.set_pixel(2, 28, Color(1, 1, 0, 1))
			edited.set_pixel(3, 28, Color(1, 0.6, 0.3, 0))
		program.update(edited)
		if variant == 4:
			# A real condition change must refuse the proof, not suppress effects.
			cells.fill_rect(Rect2i(64, 0, 16, EXTENT.y), Color(28.0 / 255.0, 1, 0, 1))
			plane.update(cells)
		var admitted: bool = app._no_ambient_source(cells)
		check(admitted == (variant != 4), "actual RG8 certificate variation %d" % variant)
		var baseline_palette := PackedByteArray()
		var baseline_emission := PackedByteArray()
		var baseline_composite := PackedByteArray()
		for policy: int in [0, 1]:
			var active: bool = admitted and policy == 1
			palette_material.set_shader_parameter("ambient_sources_absent", active)
			emission_material.set_shader_parameter("ambient_sources_absent", active)
			composite_material.set_shader_parameter("ambient_sources_absent", active)
			# Let the dependent viewport composition settle before readback.
			await RenderingServer.frame_post_draw
			var p: PackedByteArray = await capture(palette_view)
			var e: PackedByteArray = await capture(source)
			var g: PackedByteArray = await capture(output)
			if policy == 0:
				baseline_palette = p
				baseline_emission = e
				baseline_composite = g
				if variant == 0: reference_glow = g
				else: check(g != reference_glow, "live LUT/charged metal changes actual composite %d" % variant)
			else:
				check(not p.is_empty() and p == baseline_palette, "palette byte equivalence %d" % variant)
				check(not e.is_empty() and e == baseline_emission, "emission byte equivalence %d" % variant)
				check(not g.is_empty() and g == baseline_composite, "composite byte equivalence %d" % variant)
	print("FOUNDATION_STATIC_EFFECTS ", JSON.stringify({"checks":checks,"failures":failures,
		"renderer":RenderingServer.get_video_adapter_name(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"scope":"Independent fixed-time actual graphical byte readback; proof off/on; no route gate substitution"}))
	app.free()
	quit(0 if failures == 0 else 1)
