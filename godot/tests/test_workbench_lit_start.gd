extends "res://tests/test_workbench_session_lifetime.gd"

# Evaluator launchers pass --lighting. With Vulkan the Workbench opens lit; without
# it the plain picture is named on screen, never passed off as the lit one.
# --require-vulkan turns the second outcome into a failure for the Vulkan gate.
func exercise() -> bool:
	if not await until(paused_publication,"ready"): return false
	var driver := RenderingServer.get_current_rendering_driver_name()
	var vulkan := RenderingServer.get_rendering_device() != null # any device that can light
	print("LIT_START ",JSON.stringify({"driver":driver,"adapter":RenderingServer.get_video_adapter_name(),"vulkan":vulkan}))
	if "--require-vulkan" in OS.get_cmdline_user_args() and not check(vulkan and driver=="vulkan","Vulkan really runs / "+driver): return false
	check(ui.lighting.values.on,"the launcher's request is the starting choice")
	if vulkan:
		tiles_are_the_picture()
		check(ui.lighting._on.button_pressed and str(ui.lighting._state.text).begins_with("Running on"),"lit from the first picture")
		ui.lighting.change("on",false)
		check(not ui.lighting._on.button_pressed,"lighting can be switched off")
		ui.lighting.change("on",true)
		check(ui.lighting._on.button_pressed,"and on again")
		check(is_instance_valid(ui.lighting.notice) == (driver!="vulkan"),"another driver is named on screen, Vulkan needs no notice")
	else:
		var notice: Control = ui.lighting.notice
		check(not ui.lighting._on.button_pressed and is_instance_valid(notice) and notice.is_visible_in_tree()
			and "lighting is off" in notice.get_child(0).text,"missing Vulkan is said on screen")
	if not check(ui.toggle_pause(),"play") or not await advance("play with the chosen picture",30): return false
	return check(ui.toggle_pause(),"pause") and await until(paused_publication,"settled")


## A great World sends only its changed tiles to the card. What a shader reads there afterwards
## must be the World's picture, cell for cell, and the one it blends from must be the last one.
func tiles_are_the_picture() -> void:
	const Tiles := preload("res://scripts/rd_material_publisher.gd")
	var dice := RandomNumberGenerator.new()
	dice.seed = 20261226
	var size := Vector2i(2048,1024)
	var now := Image.create_empty(size.x,size.y,false,Image.FORMAT_RG8)
	var last: Image = now.duplicate()
	var made: RefCounted = Tiles.create_pair(now,last)
	if not check(made != null,"two pictures on the card"): return
	# Godot decides by the format alone which channel a shader finds a byte in. In an ordinary
	# picture of two bytes a cell the second is green, nothing is blue and nothing see-through.
	var seen := func(texture: Texture2D) -> PackedByteArray:
		var image: Image = texture.get_image()
		image.convert(Image.FORMAT_RGBA8)
		return image.get_data()
	var sizes := {}
	var same := true
	for turn: int in 36:
		last = now.duplicate()
		var changed := PackedInt32Array()
		# From nothing at all, over a few cells, to all of it.
		for k: int in [0,1,3,12,200,1][turn%6]:
			var box := Rect2i(dice.randi_range(0,size.x-1),dice.randi_range(0,size.y-1),dice.randi_range(1,150),dice.randi_range(1,60)).intersection(Rect2i(Vector2i.ZERO,size))
			if turn%6 == 5: box = Rect2i(Vector2i.ZERO,size)
			now.fill_rect(box,Color8(dice.randi_range(0,255),dice.randi_range(0,255),0))
			changed.append_array(PackedInt32Array([box.position.x,box.position.y,box.size.x,box.size.y,0,0]))
		if not check(made.publish(now,changed),"turn %d goes out" % turn): return
		sizes[int(made.last_update.submitted_bytes)] = true
		same = same and seen.call(made.current) == seen.call(ImageTexture.create_from_image(now)) and seen.call(made.previous) == seen.call(ImageTexture.create_from_image(last))
	check(same and sizes.size() >= 3,"changed tiles make the same picture as the whole / %s" % str(sizes.keys()))

	# Split a wide batch across two buffer fills, including tile 1024
	# and one partially occupied final row, then patch a lone tile. Distinct
	# sentinels catch reusing the final buffer contents in earlier dispatches.
	var wide := Image.create_empty(2112,2048,false,Image.FORMAT_RGBA8)
	var surface: RefCounted = Tiles.create_surface(wide)
	if not check(surface != null,"single Strata history on the card"): return
	wide.fill(Color8(231,42,1,165))
	wide.fill_rect(Rect2i(0,1984,2112,64),Color8(213,5,0,87))
	wide.set_pixel(2111,2047,Color8(0,73,1,9))
	check(surface.publish(wide,PackedInt32Array([0,0,2112,2048,0,0])) and seen.call(surface.current) == wide.get_data(),
		"multiple batches preserve a full Strata plane including IDs over 255 and alpha")
	wide.set_pixel(80,97,Color8(41,150,1,100))
	check(surface.publish(wide,PackedInt32Array([80,97,1,1,0,0])) and seen.call(surface.current) == wide.get_data()
		and surface.last_update.submitted_bytes < 1024*1024,"a single small repair does not send the whole staging buffer")

	var narrow: RefCounted = Tiles.create_surface(now)
	if not check(narrow != null,"legacy Strata uses the same sparse path"): return
	now.set_pixel(0,0,Color8(62,113,0))
	check(narrow.publish(now,PackedInt32Array([0,0,1,1,0,0])) and seen.call(narrow.current) == seen.call(ImageTexture.create_from_image(now))
		and narrow.last_update.submitted_bytes < now.get_data_size(),"RG8 wear keeps both channels with a bounded upload")

	# Changing a tiny part of a restored nonidentical pair must also restore
	# the rest of the recycled history. The two edits straddle a record and
	# overlap. Keeping this same input after publication also checks that the
	# publisher does not append the older patch list to its caller's array.
	if not Tiles.span_support(): return
	var plant := Image.create_empty(1024,704,false,Image.FORMAT_RGBA8)
	plant.fill(Color8(15,0,1,255))
	var other := plant.duplicate()
	other.set_pixel(1023,703,Color8(22,197,0,255))
	var compact: RefCounted = Tiles.create_pair(plant,other)
	if not check(compact != null,"span publisher starts"): return
	var start := plant.get_data()
	plant.set_pixel(511,411,Color8(23,201,1,255))
	plant.set_pixel(512,411,Color8(34,134,0,255))
	var damage := PackedInt32Array([511,411,2,1,0,8,511,411,1,1,0,4])
	if not check(compact.publish(plant,damage) and damage.size() == 12,"immutable patch union"): return
	check(compact.last_update.get("span_count",0) == 3 and int(compact.last_update.submitted_bytes) == 112,
		"two changed records and one missed from restore")
	check(seen.call(compact.current)==plant.get_data() and seen.call(compact.previous)==start,"distinct restored histories")
	var stable := plant.get_data()
	if not check(compact.publish(plant,PackedInt32Array()),"missed cells follow the other slot"): return
	check(int(compact.last_update.get("span_count",0)) == 2 and seen.call(compact.current)==stable and seen.call(compact.previous)==stable,
		"empty publication repairs the recycled slot")
	check(compact.publish(plant,damage) and int(compact.last_update.submitted_bytes)==0,
		"redundant edit transmits nothing")
	plant.fill(Color8(45,77,0,71))
	check(compact.publish(plant,PackedInt32Array([0,0,1024,704,0,4096])) and seen.call(compact.current)==plant.get_data() \
		and seen.call(compact.previous)==stable,"dense fallback preserves both pictures")
	var dense := plant.get_data()
	plant.set_pixel(8,0,Color8(20,66,1,17))
	check(compact.publish(plant,PackedInt32Array([8,0,1,1,0,4])) and seen.call(compact.current)==plant.get_data() \
		and seen.call(compact.previous)==dense,"a tiny repair after a full update retains every missed row")

	# A large World retains the missed rectangles without CPU byte histories.
	# Erasing material restores transparent Empty in sparse and dense updates.
	var large := Image.create_empty(1024,1024,false,Image.FORMAT_RGBA8)
	large.fill(Color8(37,72,1,255))
	var pair: RefCounted = Tiles.create_pair(large,large)
	if not check(pair != null,"large World starts"): return
	var full := large.get_data()
	large.set_pixel(1023,1023,Color8(0,0,0,0))
	check(pair.publish(large,PackedInt32Array([1023,1023,1,1,0,4])) and seen.call(pair.current)==large.get_data() \
		and seen.call(pair.previous)==full,"sparse large World erasure preserves Empty alpha")
	var sparse := large.get_data()
	large.fill(Color8(0,0,0,0))
	check(pair.publish(large,PackedInt32Array([0,0,1024,1024,0,4096])) and seen.call(pair.current)==large.get_data() \
		and seen.call(pair.previous)==sparse,"dense large World erasure preserves Empty alpha")

	# Source rows are padded except for the last one. The second rectangle
	# overlaps the first, and wins. Neither source can change on success or
	# on a refusal after a valid prefix.
	if not ClassDB.class_has_method(&"CyberNativeCellWorld",&"material_patch_pixels"): return
	var empty := PackedByteArray()
	empty.resize(24)
	var payload := PackedByteArray([1,2,3,4,5,6,7,8,251,252,253,254,9,10,11,12,13,14,15,16,42,7,1,255])
	var rows := PackedInt32Array([1,0,2,2,0,12,2,1,1,1,20,4])
	var compacted: PackedByteArray = ClassDB.class_call_static(&"CyberNativeCellWorld",&"material_patch_pixels",empty,payload,rows,3)
	check(compacted==PackedByteArray([0,0,0,0,1,2,3,4,5,6,7,8,0,0,0,0,9,10,11,12,42,7,1,255]) \
		and empty.count(0)==24 and payload[8]==251,"padded rows and ordered overlap without modifying the previous frame")
	rows[10] += 1
	var refused: PackedByteArray = ClassDB.class_call_static(&"CyberNativeCellWorld",&"material_patch_pixels",empty,payload,rows,3)
	check(refused.is_empty() and empty.count(0)==24,"a truncated packet cannot partially patch the old frame")
