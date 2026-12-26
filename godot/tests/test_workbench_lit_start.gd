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
