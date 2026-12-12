extends SceneTree
## Fixed-input pure rendering. Ordinary post-draw intervals, no timed readbacks.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const Cache = preload("res://scripts/palette_presentation_cache.gd")
var world_extent := Vector2i(256, 144)
const OUTPUT := Vector2i(1920, 1080)
var output := ""
var current: ImageTexture
var previous: ImageTexture
var lut: ImageTexture
var program: ImageTexture
var trail: ImageTexture
var drawable: TextureRect
var material: ShaderMaterial
var cache = Cache.new()
var rows: Array[Dictionary] = []
var samples := 48

func _initialize() -> void:
	if OS.get_environment("CYBERSAND_007_WIDE") == "1": world_extent = Vector2i(640,360)
	output = OS.get_environment("CYBERSAND_007_OUTPUT")
	if output.is_empty(): output = "user://render-ablation"
	DirAccess.make_dir_recursive_absolute(output)
	run.call_deferred()

func fixture(kind: String, phase: int) -> Image:
	var image := Image.create(world_extent.x, world_extent.y, false, Image.FORMAT_RG8)
	image.fill(Color(0,0,0,1))
	if kind == "empty": return image
	for y: int in range(world_extent.y):
		for x: int in range(world_extent.x):
			var id := 0
			var condition := 0
			if kind == "water":
				id = 58 if y > world_extent.y-12 or x < 3 or x > world_extent.x-4 else (3 if y > world_extent.y/7+(x+phase*3)%19 else 0)
				condition = [31,79,128,179,221,255][(x/6+y/7+phase)%6] if id == 3 else 0
			elif kind == "botanical":
				id = 132 + ((x/12)+(y/12)*22) % 66
				condition = (x*7+y*11+phase*33)%256
			else:
				id = ((x/16)+(y/16)*16+phase)%132
				condition = (x*7+y*11+phase*33)%256
			image.set_pixel(x,y,Color(float(id)/255.0,float(condition)/255.0,0,1))
	return image

func hash_bytes(value: PackedByteArray) -> String:
	var h := HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(value);return h.finish().hex_encode()

func run() -> void:
	if DisplayServer.get_name() == "headless": quit(2);return
	root.size = OUTPUT
	root.use_hdr_2d = true
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	current = ImageTexture.create_from_image(fixture("empty",0))
	previous = ImageTexture.create_from_image(fixture("empty",1))
	lut = Appearance.create_texture()
	program = Appearance.create_program_texture()
	trail = ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGH))
	cache.initialize(root)
	material = ShaderMaterial.new()
	drawable = TextureRect.new()
	drawable.size = Vector2(OUTPUT)
	drawable.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drawable.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drawable.material = material
	drawable.texture = current
	root.add_child(drawable)
	var kinds: Array[String] = ["empty","water","mixed","botanical"]
	var requested_kind := OS.get_environment("CYBERSAND_007_KIND")
	if not requested_kind.is_empty(): kinds = [requested_kind]
	var arms: Array[String] = ["b_cache","rgba_cache","rgba_cache","b_cache"]
	var requested_arm := OS.get_environment("CYBERSAND_007_ARM")
	if not requested_arm.is_empty(): arms = [requested_arm]
	for kind: String in kinds:
		# Main has no appended botanical catalogue. It is not a comparator there.
		current.update(fixture(kind,0));previous.update(fixture(kind,1))
		for arm: String in arms:
			if kind == "botanical" and arm == "main_direct": continue
			await measure(kind,arm)
	var receipt := {"schema":"cybersand007-rgba-layout-benchmark-v1","rows":rows,
		"renderer":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"engine":Engine.get_version_info(),"resolution":[OUTPUT.x,OUTPUT.y],"world":[world_extent.x,world_extent.y],
		"source":JSON.parse_string(FileAccess.get_file_as_string("res://SOURCE-IDENTITY.json")),
		"scope":"Matched current-source paired versus singleRGBA cache layout only. Pure fixed-input rendering; ordinary frame-post-draw callback intervals; no native or physics work; no physical GPU or gameplay claim; compilation and readback excluded."}
	var file := FileAccess.open(output.path_join("render-ablation.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt,"\t")+"\n");file.close()
	print("CYBERSAND007_RENDER_COMPLETE ",JSON.stringify({"rows":rows.size(),"path":output}))
	quit()

func measure(kind: String,arm: String) -> void:
	cache.disable("change_arm")
	cache.rgba_payload_requested = arm == "rgba_cache"
	var path := "res://shaders/material_palette.gdshader"
	if arm == "main_direct": path = "res://shaders/accepted_main.gdshader"
	if arm == "simple_direct": path = "res://shaders/base_finish.gdshader"
	material.shader = load(path) as Shader
	var values := {"current_world_texture":current,"previous_world_texture":previous,
		"material_lut":lut,"material_program_lut":program,"world_size_px":Vector2(world_extent),
		"view_size_px":Vector2(world_extent),"view_rect_uv":Vector4(0,0,1,1),"camera_origin_px":Vector2.ZERO,
		"native_pixel_mapping_enabled":true,"content_screen_origin":Vector2.ZERO,"content_screen_size":Vector2(OUTPUT),
		"world_zero_screen":Vector2.ZERO,"world_units_per_screen_pixel":Vector2(world_extent)/Vector2(OUTPUT),
		"condition_projection_enabled":1.0,"water_presentation_mode":2.0,"snapshot_blend":0.5,
		"presentation_time_override":1.25,"vapour_trail_texture":trail,"vapour_trail_strength":0.0,
		"ambient_sources_absent":true,"particle_sources_absent":true,"palette_cache_enabled":false,
		"player_size_px":Vector2.ZERO,"rigid_body_data_0":Vector4.ZERO,"rigid_body_data_1":Vector4.ZERO,"rigid_body_data_2":Vector4.ZERO}
	for name: String in values: material.set_shader_parameter(name,values[name])
	if arm in ["b_cache","rgba_cache"]: cache.update(material,current,Vector2(world_extent),Vector2.ZERO,Vector2(OUTPUT),true)
	for warm: int in range(12): await RenderingServer.frame_post_draw
	var intervals: Array[int] = []
	var first_frame := Engine.get_frames_drawn()
	var then := Time.get_ticks_usec()
	for sample: int in range(samples):
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		intervals.append(now-then);then=now
	var drawn := Engine.get_frames_drawn()-first_frame
	# Readback occurs after the timed population. PNG is a viewable visual receipt.
	RenderingServer.force_sync()
	var image := root.get_texture().get_image()
	var suffix := "%s-%s-%02d"%[kind,arm,rows.size()]
	var png := output.path_join(suffix+".png")
	var error := image.save_png(png)
	rows.append({"kind":kind,"arm":arm,"interval_usec":intervals,"drawn_frames":drawn,
		"shader_sha256":material.shader.code.sha256_text(),"current_sha256":hash_bytes(current.get_image().get_data()),
		"previous_sha256":hash_bytes(previous.get_image().get_data()),"lut_sha256":hash_bytes(lut.get_image().get_data()),
		"program_sha256":hash_bytes(program.get_image().get_data()),"frame_sha256":hash_bytes(image.get_data()),
		"png":png,"png_error":error,"cache":cache.status(),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
	print("CYBERSAND007_RENDER_ROW ",JSON.stringify({"kind":kind,"arm":arm,"frames":drawn,"cache":cache.status(),"mean_usec":float(intervals.reduce(func(a:int,b:int)->int:return a+b,0))/intervals.size()}))
