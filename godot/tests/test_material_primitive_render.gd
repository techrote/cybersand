extends "res://tests/test_material_presentation_render.gd"

# Natural drawn-frame pixel fixture; inherits the canonical renderer and its
# 48x24 fixture extent. This does not qualify full application cold startup.
func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("MATERIAL_PRIMITIVE_RENDER: display required; no graphical assertions executed")
		quit(1)
		return
	palette_lut = CyberMaterialAppearanceLut.create_texture()
	program_lut = CyberMaterialAppearanceLut.create_program_texture()
	var original: Shader = load("res://shaders/material_palette.gdshader")
	palette_shader = CyberPaletteShader.for_current_renderer(original)
	Context.emit(get_script().resource_path, palette_shader)
	var dry: Image = _blank()
	var wet: Image = _blank()
	var brine: Image = _blank()
	var region := Rect2i(4, 4, 40, 16)
	for id: int in [CyberCellWorld.SAND, CyberCellWorld.DUST, CyberCellWorld.GUNPOWDER]:
		_block(dry, Rect2i(Vector2i.ZERO, SIDE), id, 0)
		_block(wet, Rect2i(Vector2i.ZERO, SIDE), id, 63)
		var dry_pixels: Image = await _render(dry, dry, 3.0)
		var wet_pixels: Image = await _render(wet, wet, 3.0)
		var dry_light: float = _brightness(dry_pixels, region)
		var wet_light: float = _brightness(wet_pixels, region)
		_expect(wet_light < dry_light * 0.85 and wet_light > 0.0, "absorbed material %d did not visibly darken" % id)
		print("MATERIAL_PRIMITIVE_RENDER material=%d dry=%f wet=%f viewport=%s" % [id, dry_light, wet_light, SIDE])
	_block(dry, Rect2i(Vector2i.ZERO, SIDE), CyberCellWorld.SAND, 0)
	_block(wet, Rect2i(Vector2i.ZERO, SIDE), CyberCellWorld.SAND, 63)
	_block(brine, Rect2i(Vector2i.ZERO, SIDE), CyberCellWorld.SAND, 127)
	var water_pixels: Image = await _render(wet, wet, 3.0)
	var brine_pixels: Image = await _render(brine, brine, 3.0)
	_expect(_difference(water_pixels, brine_pixels, region) > 0.015, "Brine and Water absorption slot tints collided")
	var empty: Image = _blank()
	# At blend zero, a differing current material selects the previous snapshot.
	var previous_dry: Image = await _render(empty, dry, 3.0, 0.0)
	var previous_wet: Image = await _render(empty, wet, 3.0, 0.0)
	_expect(_brightness(previous_wet, region) < _brightness(previous_dry, region) * 0.85,
		"full previous snapshot lost wet appearance")
	# Exercise the bounded shader source on this renderer. This is not a claim
	# that Linux executed Windows ANGLE or its cold-compilation deadline.
	palette_shader = CyberPaletteShader.palette_for_driver(original, "opengl3_angle")
	var bounded_dry: Image = await _render(empty, dry, 3.0, 0.0)
	var bounded_wet: Image = await _render(empty, wet, 3.0, 0.0)
	_expect(_brightness(bounded_wet, region) < _brightness(bounded_dry, region) * 0.85,
		"bounded previous snapshot lost wet appearance")
	if failures == 0:
		print("PASS: material primitive rendering (absorption slots and both crossfade sources)")
	quit(1 if failures else 0)

func _brightness(pixels: Image, region: Rect2i) -> float:
	var total: float = 0.0
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			var colour: Color = pixels.get_pixel(x, y)
			total += (colour.r + colour.g + colour.b) / 3.0
	return total / float(region.size.x * region.size.y)
