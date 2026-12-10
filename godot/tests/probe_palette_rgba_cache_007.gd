extends "res://tests/probe_foundation_palette_prepass.gd"
## Both layouts shade identical RG8 planes with the current canonical shader.
## Compare their intermediate components and first-draw final frames directly.

func run() -> void:
	if DisplayServer.get_name() == "headless": quit(2);return
	hdr_readback.initialize(root)
	var control: Dictionary = await hdr_readback.self_test()
	check(control.ok,"HDR transport control")
	if not control.ok: quit(1);return
	current = ImageTexture.create_from_image(fixture("catalogue",0))
	previous = ImageTexture.create_from_image(fixture("catalogue",1))
	lut = Appearance.create_texture()
	program_image = Appearance.create_program_image()
	program = ImageTexture.create_from_image(program_image)
	trail = ImageTexture.create_from_image(Image.create(WORLD.x,WORLD.y,false,Image.FORMAT_RGH))
	var paired := make_target()
	var rgba := make_target()
	var old = Cache.new()
	old.rgba_payload_requested = false
	old.initialize(paired.viewport)
	var candidate = Cache.new()
	candidate.rgba_payload_requested = true
	candidate.initialize(rgba.viewport)
	var records: Array[Dictionary] = []
	for kind: String in ["architecture","catalogue","botanical"]:
		for water: int in range(3):
			for blend: float in [0.0,0.375,1.0]:
				current.update(fixture(kind,water))
				previous.update(fixture(kind,water+1))
				var row := {"blend":blend,"water":float(water),"time":7.5,
					"camera":Vector2(-0.375,0.625),"native_mapping":true,
					"fitted":Vector4(0.035,0.055,0.905,0.88),"transparent":true}
				configure(paired,row);configure(rgba,row)
				old.update(paired.material,current,Vector2(WORLD),row.camera,Vector2(OUTPUT),true)
				candidate.update(rgba.material,current,Vector2(WORLD),row.camera,Vector2(OUTPUT),true)
				check(old.active and candidate.active,"both caches admitted")
				check(candidate.status().rgba_payload_active and candidate.status().rgba_writer_source_bound,
					"single RGBA writer exact source bound")
				check(old.viewport.size == Vector2i(candidate.viewport.size.x*2,candidate.viewport.size.y),
					"candidate halves target texels")
				var name := "%s_water%d_blend%s"%[kind,water,str(blend)]
				var metrics: Dictionary = await capture_first_pair(paired,rgba,name)
				check(metrics.get("exact",false),"paired and RGBA final pixels exactly equal: "+name)
				if not metrics.get("exact",false):
					retain_failure(name,await hdr_readback.read(paired.viewport.get_texture(),OUTPUT),
						await hdr_readback.read(rgba.viewport.get_texture(),OUTPUT),metrics)
				records.append({"case":name,"metrics":metrics,"literal":old.status(),"candidate":candidate.status()})
				print("PALETTE_RGBA007_ROW ",JSON.stringify(records.back()))
	# In-place live LUT/program edits include alpha and out-of-range HDR values.
	for phase: int in range(3):
		var edit := program_image.duplicate()
		edit.set_pixel(3,28,Color(2.75,1.25,0.5,41.0))
		edit.set_pixel(2,28,Color(0.43+phase*0.1,0.81,0.7,2.5))
		program.update(edit)
		var values := {"blend":0.375,"water":2.0,"time":3.25+phase*0.125,
			"camera":Vector2(13.25+phase*0.2,6.375),"view":Vector2(132.5,74.75),
			"native_mapping":true,"fitted":Vector4(0.033,0.04,0.91,0.89),"transparent":true}
		current.update(fixture("catalogue",phase));previous.update(fixture("catalogue",phase+1))
		configure(paired,values);configure(rgba,values)
		old.update(paired.material,current,values.view,values.camera,Vector2(OUTPUT),true)
		candidate.update(rgba.material,current,values.view,values.camera,Vector2(OUTPUT),true)
		var metrics: Dictionary = await capture_first_pair(paired,rgba,"live_edit"+str(phase))
		check(metrics.get("exact",false),"live alpha/HDR edits exactly equal")
		records.append({"case":"live_edit"+str(phase),"metrics":metrics})
		print("PALETTE_RGBA007_ROW ",JSON.stringify(records.back()))
	candidate.material.shader.code += "\n// unowned writer edit\n"
	for repeated: int in range(2):
		candidate.update(rgba.material,current,Vector2(WORLD),Vector2.ZERO,Vector2(OUTPUT),true)
		check(not candidate.active and rgba.material.get_shader_parameter("palette_cache_enabled") == false,
			"mutated private writer refuses repeatedly and restores direct path")
	var source_control = Cache.new()
	source_control.rgba_payload_requested = true
	source_control.initialize(rgba.viewport)
	rgba.material.shader = Palette
	source_control.update(rgba.material,current,Vector2(WORLD),Vector2.ZERO,Vector2(OUTPUT),true)
	check(source_control.active,"canonical source initially admitted")
	# Mutate the actual canonical Resource. A different copied shader would
	# be rejected by the older outer guard before exercising the RGBA seal.
	var actual_canonical: Shader = Palette
	var saved_code: String = actual_canonical.code
	actual_canonical.code += "\n// canonical source identity changed\n"
	for repeated: int in range(2):
		source_control.update(rgba.material,current,Vector2(WORLD),Vector2.ZERO,Vector2(OUTPUT),true)
		check(not source_control.active and rgba.material.get_shader_parameter("palette_cache_enabled") == false,
			"refused source edit cannot poison the next-frame admission identity")
	actual_canonical.code = saved_code
	old.disable("completed");candidate.disable("completed");source_control.disable("completed")
	# 640x360 logical cells at the physical owner raster. With four Water
	# subcells, the original pair exceeds both width and texel capacity;
	# single RGBA fits the original unchanged limits and cost heuristic.
	var wide_extent := Vector2i(640,360)
	var wide_output := Vector2i(1920,1080)
	var wide_current := Image.create(wide_extent.x,wide_extent.y,false,Image.FORMAT_RG8)
	wide_current.fill(Color(0,0,0,1))
	wide_current.fill_rect(Rect2i(0,340,640,20),Color(58.0/255.0,0,0,1))
	wide_current.fill_rect(Rect2i(0,0,8,360),Color(58.0/255.0,0,0,1))
	wide_current.fill_rect(Rect2i(632,0,8,360),Color(58.0/255.0,0,0,1))
	for y: int in range(70,340,9):
		wide_current.fill_rect(Rect2i(8,y,624,mini(9,340-y)),
			Color(3.0/255.0,float([31,79,128,179,221,255][(y/9)%6])/255.0,0,1))
	var wide_previous: Image = wide_current.duplicate()
	wide_previous.fill_rect(Rect2i(190,70,120,90),Color(2.0/255.0,0,0,1))
	current = ImageTexture.create_from_image(wide_current)
	previous = ImageTexture.create_from_image(wide_previous)
	var wide_direct := make_target()
	var wide_rgba := make_target()
	for target: Dictionary in [wide_direct,wide_rgba]:
		target.viewport.size = wide_output
		target.drawable.size = Vector2(wide_output)
		target.background.size = Vector2(wide_output)
		configure(target,{"view":Vector2(wide_extent),"water":2.0,"blend":0.375,
			"native_mapping":true,"transparent":true})
		target.material.set_shader_parameter("world_size_px",Vector2(wide_extent))
		target.material.set_shader_parameter("content_screen_size",Vector2(wide_output))
		target.material.set_shader_parameter("world_units_per_screen_pixel",Vector2(wide_extent)/Vector2(wide_output))
	var wide_literal = Cache.new()
	wide_literal.rgba_payload_requested = false
	wide_literal.initialize(wide_direct.viewport)
	var wide_candidate = Cache.new()
	wide_candidate.rgba_payload_requested = true
	wide_candidate.initialize(wide_rgba.viewport)
	wide_literal.update(wide_direct.material,current,Vector2(wide_extent),Vector2.ZERO,Vector2(wide_output),true)
	wide_candidate.update(wide_rgba.material,current,Vector2(wide_extent),Vector2.ZERO,Vector2(wide_output),true)
	check(not wide_literal.active and wide_candidate.active,"new RGBA cache admits original capacity boundary without changing caps")
	var boundary: Dictionary = await capture_first_pair(wide_direct,wide_rgba,"wide_capacity_boundary")
	check(admissible(boundary),"newly eligible wide view retains original HDR quantization bounds")
	records.append({"case":"wide_capacity_boundary","metrics":boundary,
		"literal":wide_literal.status(),"candidate":wide_candidate.status(),"raster":[1920,1080],"view":[640,360]})
	print("PALETTE_RGBA007_ROW ",JSON.stringify(records.back()))
	wide_literal.disable("completed");wide_candidate.disable("completed")
	print("PALETTE_RGBA007_RESULT ",JSON.stringify({"rows":records.size(),"failures":failures,
		"palette_sha256":Palette.code.sha256_text(),"helper_sha256":FileAccess.get_sha256("res://scripts/palette_presentation_cache.gd"),
		"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name()}))
	quit(1 if failures else 0)
