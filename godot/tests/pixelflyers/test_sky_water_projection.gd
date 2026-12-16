extends SceneTree

# Low-flow Water over the Pixelflyers sky (2026-12-16 audit).
# 1. Always: the sky's copies of the world shader's Water projection must stay
#    textually identical to material_palette.gdshader (drift guard), and the
#    baseline uniforms must keep the original stored-identity mask.
# 2. With a graphical DisplayServer (e.g. xvfb + Mesa): render the real world
#    and sky shaders together and measure, per tiny Water cell over the sky,
#    opaque-Empty ("black") pixels, visible Water area, crossfade dips and frame
#    cost for baseline and projection-aware masks. Headless skips part 2.
# Env LOWFLOW_RENDER_OUT=<file> writes the measurements as JSON.

const PALETTE := "res://shaders/material_palette.gdshader"
const SKY := "res://shaders/pixelflyers_sky.gdshader"
const COPIED := ["float cheap_hash(", "float stable_coverage_hash(", "int water_coverage_samples(",
	"int water_coverage_mask(", "int water_subcell_index(", "int water_add_ordered_sample(", "bool water_mask_contains("]
const CONDITIONS := [1, 2, 8, 32, 63, 64, 65, 127, 128, 191, 192, 254, 255]
const SCALE := 8
const CELLS := Vector2i(48, 12)
const BACKGROUND := Color(0.031, 0.043, 0.071, 1.0)

var failures: Array[String] = []
var checks := 0
var report := {}

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message)

static func _function(code: String, signature: String) -> String:
	var start := code.find("\n" + signature)
	if start < 0: return ""
	var end := code.find("\n}\n", start)
	return code.substr(start + 1, end - start + 2) if end > start else ""

static func _normalised(text: String) -> String:
	var out := PackedStringArray()
	for line: String in text.split("\n"):
		var cut := line.find("//")
		if cut >= 0: line = line.substr(0, cut)
		line = line.strip_edges()
		if not line.is_empty(): out.append(line)
	return " ".join(out).replace(" ", "")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var palette := FileAccess.get_file_as_string(PALETTE)
	var sky := FileAccess.get_file_as_string(SKY)
	for signature: String in COPIED:
		var original := _function(palette, signature)
		_check(not original.is_empty() and original == _function(sky, signature), "sky copy drifted: " + signature)
	# The oriented ordering must match the world's, line for line.
	var world_order := _function(palette, "int water_oriented_mask(")
	world_order = world_order.substr(world_order.find("int fuller_x"))
	var sky_order := _function(sky, "int sky_oriented_mask(")
	sky_order = sky_order.substr(sky_order.find("int fuller_x"))
	_check(_normalised(world_order).replace("intfirst;intsecond;intthird;intfourth;", "intfirst;intsecond;intthird;intfourth;") \
		== _normalised(sky_order), "sky oriented ordering drifted")
	_check(_normalised(world_order).length() > 400, "world oriented ordering not found")
	_check(sky.contains("uniform bool water_projection_mask = false;") and sky.contains("uniform bool water_partial_fade = false;"),
		"shader defaults must be the original mask")
	_check(sky.contains("if (current.r>0.001 || current.g>0.001 || (snapshot_blend<0.999 && (previous.r>0.001 || previous.g>0.001))) discard;"),
		"original stored-identity mask must remain the baseline path")
	# Exact area semantics of the fade: visible quarters plus last fill = 4b/255.
	for b: int in range(1, 256):
		var samples: int = mini(4, (b * 4 + 254) / 255)
		var fill: float = clampf(float(b) * 4.0 / 255.0 - float(samples - 1), 0.0, 1.0)
		_check(is_equal_approx(float(samples - 1) + fill, minf(4.0, float(b) * 4.0 / 255.0)), "fade area differs at %d" % b)
	if DisplayServer.get_name() != "headless":
		await _rendered()
	else:
		report["rendered"] = "skipped: headless DisplayServer"
	report["checks"] = checks
	report["failures"] = failures
	var path := OS.get_environment("LOWFLOW_RENDER_OUT")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(report, " ")); f.close()
	for message: String in failures: push_error(message)
	print("SKY_WATER_PROJECTION " + JSON.stringify({"checks":checks, "failures":failures,
		"display":DisplayServer.get_name(), "adapter":RenderingServer.get_video_adapter_name()}))
	quit(0 if failures.is_empty() else 1)

# ---------------------------------------------------------------- rendered --

func _world(conditions: Array, previous: bool = false) -> Image:
	var image := Image.create_empty(CELLS.x, CELLS.y, false, Image.FORMAT_RG8)
	image.fill(Color(0, 0, 0, 0))
	# Row 3: isolated single cells (fixed masks). Row 7: a horizontal one-cell
	# stream whose right neighbour is fuller (oriented gradients).
	for i: int in range(conditions.size()):
		var c: int = int(conditions[i])
		image.set_pixel(2 + i * 3, 3, Color8(3, c, 0, 0))
		image.set_pixel(2 + i * 3, 7, Color8(3, c, 0, 0))
		image.set_pixel(3 + i * 3, 7, Color8(3, 255, 0, 0))
	return image

func _rig(current: Image, previous: Image, mode: float, projection: bool, fade: bool, scale: int, camera: Vector2) -> Dictionary:
	var size := CELLS * scale
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.disable_3d = true
	viewport.use_hdr_2d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var background := ColorRect.new(); background.color = BACKGROUND; background.size = Vector2(size)
	viewport.add_child(background)
	var cur := ImageTexture.create_from_image(current)
	var prev := ImageTexture.create_from_image(previous)
	var palette := ShaderMaterial.new()
	palette.shader = load(PALETTE)
	var view := Vector2(CELLS)
	for pair: Array in [["world_size_px", Vector2(CELLS)], ["view_size_px", view], ["view_rect_uv", Vector4(0, 0, 1, 1)],
			["player_origin_px", Vector2(-1000, -1000)], ["condition_projection_enabled", 1.0], ["water_presentation_mode", mode],
			["current_world_texture", cur], ["previous_world_texture", prev], ["camera_origin_px", camera],
			["material_lut", CyberMaterialAppearanceLut.create_texture()],
			["material_program_lut", CyberMaterialAppearanceLut.create_program_texture()],
			["material_lut_size", Vector2(CyberMaterialAppearanceLut.ATLAS_WIDTH, CyberMaterialAppearanceLut.ATLAS_HEIGHT)],
			["presentation_time_override", 0.5], ["snapshot_blend", 1.0]]:
		palette.set_shader_parameter(pair[0], pair[1])
	var world := TextureRect.new()
	world.size = Vector2(size); world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	world.stretch_mode = TextureRect.STRETCH_SCALE; world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world.texture = cur; world.material = palette
	viewport.add_child(world)
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load(SKY)
	for pair: Array in [["current_world_texture", cur], ["previous_world_texture", prev], ["world_size_px", Vector2(CELLS)],
			["view_size_px", view], ["camera_origin_px", camera], ["snapshot_blend", 1.0],
			["water_projection_mask", projection], ["water_partial_fade", projection and fade],
			["condition_projection_enabled", 1.0], ["water_presentation_mode", mode]]:
		sky_material.set_shader_parameter(pair[0], pair[1])
	var sky := ColorRect.new(); sky.size = Vector2(size); sky.material = sky_material
	world.add_child(sky) # Workbench order: the sky is a child drawn over the world.
	return {"viewport":viewport, "palette":palette, "sky":sky_material}

func _set_blend(rig: Dictionary, blend: float) -> void:
	rig.palette.set_shader_parameter("snapshot_blend", blend)
	rig.sky.set_shader_parameter("snapshot_blend", blend)

func _grab(rig: Dictionary) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = rig.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func _black(c: Color) -> bool:
	# Empty's LUT colour (0x080B12 with variation/AO). The sky's darkest zenith
	# is (0.035,0.075,0.145), so a blue channel under 0.11 is never sky.
	return c.b < 0.11 and c.r < 0.08 and c.g < 0.08

func _measure(image: Image, reference: Image, row: int, scale: int) -> Array:
	var cells: Array = []
	for i: int in range(CONDITIONS.size()):
		var black := 0; var sky := 0; var water := 0; var lum := 0.0
		var x0 := (2 + i * 3) * scale; var y0 := row * scale
		for y: int in range(y0, y0 + scale):
			for x: int in range(x0, x0 + scale):
				var c := image.get_pixel(x, y); var r := reference.get_pixel(x, y)
				lum += c.get_luminance()
				if _black(c): black += 1
				elif absf(c.r - r.r) + absf(c.g - r.g) + absf(c.b - r.b) <= 3.0 / 255.0: sky += 1
				else: water += 1
		var n := float(scale * scale)
		cells.append({"condition":CONDITIONS[i], "black":black / n, "sky":sky / n, "water":water / n, "lum":snappedf(lum / n, 0.0001)})
	return cells

func _rendered() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	report["adapter"] = RenderingServer.get_video_adapter_name()
	report["renderer"] = str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var empty := Image.create_empty(CELLS.x, CELLS.y, false, Image.FORMAT_RG8)
	empty.fill(Color(0, 0, 0, 0))
	var water := _world(CONDITIONS)
	var variants := {"baseline":[false, false], "projection":[true, false], "projection_fade":[true, true]}
	var static_results := {}
	var opaque_quarters: Image
	for scale: int in [SCALE, 3]:
		for camera: Vector2 in [Vector2.ZERO, Vector2(0.375, 0.625)]:
			var ref_rig := _rig(empty, empty, 1.0, false, false, scale, camera)
			var reference: Image = await _grab(ref_rig)
			ref_rig.viewport.queue_free()
			for mode: float in [0.0, 1.0, 2.0]:
				for name: String in variants:
					var rig := _rig(water, water, mode, variants[name][0], variants[name][1], scale, camera)
					var image: Image = await _grab(rig)
					var key := "s%d_c%s_m%d_%s" % [scale, "0" if camera == Vector2.ZERO else "frac", int(mode), name]
					static_results[key] = {"isolated":_measure(image, reference, 3, scale), "stream":_measure(image, reference, 7, scale)}
					if scale == SCALE and camera == Vector2.ZERO and OS.get_environment("LOWFLOW_PNG_DIR") != "":
						image.save_png(OS.get_environment("LOWFLOW_PNG_DIR").path_join(key + ".png"))
					if scale == SCALE and camera == Vector2.ZERO and mode > 0.0:
						if name == "projection":
							opaque_quarters = image
						elif name == "projection_fade":
							# Byte 192 first covers the fourth quarter. It should still
							# look closer to the sky there than to opaque Water.
							for row: int in [3, 7]:
								var restored := 0
								var left := (2 + CONDITIONS.find(192) * 3) * scale
								for y in range(row * scale, (row + 1) * scale):
									for x in range(left, left + scale):
										var pixel := image.get_pixel(x, y)
										var backdrop := reference.get_pixel(x, y)
										var solid := opaque_quarters.get_pixel(x, y)
										if absf(pixel.b - backdrop.b) < absf(pixel.b - solid.b): restored += 1
								_check(restored * 4 == scale * scale, "fourth quarter fade m%d row%d got %d" % [int(mode), row, restored])
					rig.viewport.queue_free()
	report["static"] = static_results
	# Acceptance on the exact case the owner reported: tiny stored Water over sky.
	for mode: int in [0, 1, 2]:
		for row: String in ["isolated", "stream"]:
			var base: Array = static_results["s8_c0_m%d_baseline" % mode][row]
			var proj: Array = static_results["s8_c0_m%d_projection" % mode][row]
			var fade: Array = static_results["s8_c0_m%d_projection_fade" % mode][row]
			for i: int in range(CONDITIONS.size()):
				_check(float(proj[i].black) == 0.0, "projection leaves black pixels m%d %s c%d" % [mode, row, CONDITIONS[i]])
				_check(float(fade[i].black) == 0.0, "fade leaves black pixels m%d %s c%d" % [mode, row, CONDITIONS[i]])
				if CONDITIONS[i] == 255:
					_check(float(proj[i].water) == 1.0 and float(base[i].water) == 1.0, "full Water must stay fully covered m%d %s" % [mode, row])
	# Temporal: previous publication holds Water, current is Empty; sweep blend.
	var temporal := {}
	for name: String in variants:
		var rig := _rig(empty, water, 1.0, variants[name][0], variants[name][1], SCALE, Vector2.ZERO)
		var ref_rig := _rig(empty, empty, 1.0, false, false, SCALE, Vector2.ZERO)
		var reference: Image = await _grab(ref_rig)
		ref_rig.viewport.queue_free()
		var series: Array = []
		for blend: float in [0.0, 0.25, 0.5, 0.75, 0.999]:
			_set_blend(rig, blend)
			series.append({"blend":blend, "isolated":_measure(await _grab(rig), reference, 3, SCALE)})
		temporal[name] = series
		rig.viewport.queue_free()
	report["temporal_water_to_empty"] = temporal
	# Frame cost (relative only, see recorded adapter). 1280x480 output, oriented mode.
	var cost := {}
	for name: String in variants:
		var rig := _rig(water, water, 2.0, variants[name][0], variants[name][1], 27, Vector2.ZERO)
		for warm: int in range(10): await RenderingServer.frame_post_draw
		var started := Time.get_ticks_usec()
		for frame: int in range(60): await RenderingServer.frame_post_draw
		cost[name] = snappedf(float(Time.get_ticks_usec() - started) / 60000.0, 0.01)
		rig.viewport.queue_free()
		await process_frame
	report["frame_ms_1296x324"] = cost
