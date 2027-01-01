extends SceneTree

# Pure packing checks run headless. A Compatibility viewport adds pixel checks
# under --require-render. Neither result qualifies the browser/driver by itself.
const Preview = preload("res://shaders/fixture_preview.gdshader")
const Relief = preload("res://scripts/material_relief.gd")
const Fixtures = preload("res://scripts/light_fixtures.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)


# FileAccess sees the Windows checkout's CRLF bytes; shader resources may
# normalize them while loading. Compare the exact function body, not EOLs.
func fixture_pattern_matches(compute: String, preview: String, signature: String) -> bool:
	compute = compute.replace("\r\n", "\n")
	preview = preview.replace("\r\n", "\n")
	var start := compute.find(signature)
	var finish := compute.find("\n}", start)
	return start >= 0 and finish > start and preview.contains(compute.substr(start,finish+2-start))


func run() -> void:
	var compute := FileAccess.get_file_as_string(Relief.SOURCE)
	for signature: String in ["float cheap_hash(", "float value_noise(", "float pattern_of("]:
		check(fixture_pattern_matches(compute, Preview.code, signature),
			"fixture pattern matches Vulkan source " + signature)
		check(fixture_pattern_matches(compute.replace("\r\n","\n").replace("\n","\r\n"), Preview.code, signature),
			"fixture comparison also accepts CRLF source " + signature)
	check(not fixture_pattern_matches(compute, Preview.code.replace("float cheap_hash(", "float changed_hash("), "float cheap_hash("),
		"fixture comparison rejects a changed function")
	var window := Rect2(0,0,128,64)
	var spot := Fixtures.fresh("spot",Vector2(32,32))
	spot.aim = 0.0
	spot.colour = "ff0000"
	var rows := Relief.preview_rows([spot], window, 0.0, 1.0)
	check(rows.size() == 4 and rows[0].x == 32.5 and rows[1].x == 1.0 and rows[2].y == 0,
		"spot centre, direction and colour are from the authored light")
	check(Relief.preview_rows([spot], window, 0.0, 0.0).is_empty(), "power zero culls every light")
	check(Relief.preview_rows([spot], Rect2(1024,1024,128,64), 0.0, 1.0).is_empty(), "out of reach is culled")
	var all: Array = []
	for i: int in Fixtures.MOST: all.append(Fixtures.fresh("strip", Vector2(64, 12)))
	check(Relief.preview_rows(all, window, 0.0, 1.0).size() == Fixtures.SLOTS * 4, "maximum strip rig fits the shared slots")
	var projector := Fixtures.fresh("projector", Vector2(64, 12))
	projector.drift = 0.25
	var key := Fixtures.fresh("key", Vector2(32, 32))
	rows = Relief.preview_rows([projector,key], window, 2.0, 1.0)
	check(rows.size() == 8 and rows[3].x == 2 and rows[3].z == 0.5 and rows[4].w == 1, "projector pattern, phase and key retained")
	var graphical := DisplayServer.get_name() != "headless"
	if graphical:
		await render(spot)
	elif "--require-render" in OS.get_cmdline_user_args():
		check(false, "pixel checks require a rendering display")
	print("WEB_FIXTURE_PREVIEW ",JSON.stringify({"checks":checks, "failures":failures, "rendered":graphical,
		"driver":RenderingServer.get_current_rendering_driver_name()}))
	quit(0 if failures.is_empty() else 1)


func render(spot: Dictionary) -> void:
	var screen := SubViewport.new()
	screen.world_2d = World2D.new()
	screen.size = Vector2i(128,64)
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var background := ColorRect.new()
	background.color = Color(0.4,0.4,0.4)
	background.size = screen.size
	screen.add_child(background)
	var preview := Relief.new()
	preview._preview = true
	preview.material = ShaderMaterial.new()
	preview.material.shader = Preview
	preview.size = screen.size
	preview.material.set_shader_parameter("view_cells",Vector2(screen.size))
	preview.material.set_shader_parameter("ambient",0.5)
	preview.settings.ambient = 0.5
	preview.fixtures = [spot]
	screen.add_child(preview)
	preview.set_process(false)
	preview._preview_frame(Vector2.ZERO,Vector2(screen.size),Vector2.ZERO)
	for i: int in 3: await RenderingServer.frame_post_draw
	var first := screen.get_texture().get_image()
	var inside := first.get_pixel(52,32)
	var outside := first.get_pixel(12,32)
	check(inside.r > outside.r + 0.25 and absf(inside.g - outside.g) < 0.02,
		"red spot lights the forward patch only: %s %s" % [inside, outside])
	spot.aim = 180.0
	preview._preview_frame(Vector2.ZERO, Vector2(screen.size), Vector2.ZERO)
	for i: int in 2: await RenderingServer.frame_post_draw
	var second := screen.get_texture().get_image()
	check(second.get_pixel(12,32).r > second.get_pixel(52,32).r + 0.25, "rotating the same spot reverses the illuminated patch")
	spot.on = false
	preview._preview_frame(Vector2.ZERO, Vector2(screen.size), Vector2.ZERO)
	for i: int in 2: await RenderingServer.frame_post_draw
	var dark := screen.get_texture().get_image()
	check(preview.preview_points == 0 and dark.get_pixel(12,32).is_equal_approx(dark.get_pixel(52,32)),
		"off removes the old beam and leaves equal daylight")
	screen.queue_free()
	await process_frame
