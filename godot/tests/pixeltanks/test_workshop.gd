extends SceneTree
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("PIXELTANKS_WORKSHOP_FAIL: "+label)

func _find_button(node: Node, text_fragment: String) -> Button:
	if node is Button and text_fragment in node.text: return node
	for child: Node in node.get_children():
		var found: Button = _find_button(child,text_fragment)
		if found != null: return found
	return null

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	expect(DisplayServer.get_name()!="headless","graphical compatibility backend is active")
	expect(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary launcher loads")
	await process_frame
	await process_frame
	var entry: Button = _find_button(current_scene,"PixelTanks")
	expect(entry != null,"ordinary launcher exposes PixelTanks entry")
	if entry == null:
		_finish(started,{})
		return
	entry.pressed.emit()
	await process_frame
	await process_frame
	var workshop: Node = current_scene
	expect(workshop != null and workshop.get_script().resource_path=="res://scripts/pixeltanks/pixeltanks_workshop.gd","launcher opens actual PixelTanks Workshop")
	if workshop == null or workshop.get_script().resource_path!="res://scripts/pixeltanks/pixeltanks_workshop.gd":
		_finish(started,{})
		return
	var runtime: Node = workshop.runtime
	expect(runtime.active() and not runtime.failed,"Workshop builds native/physical assembly")
	if not runtime.active():
		_finish(started,{})
		return
	expect(runtime.paused,"new Workshop starts safely paused")
	workshop._rearm = false
	key(KEY_P,true)
	key(KEY_P,false)
	await physics_frame
	expect(not runtime.paused,"ordinary P input unpauses simulation")
	workshop._rearm = false
	key(KEY_CTRL,true)
	for i: int in range(8): await physics_frame
	expect(float(runtime.observation().vehicle.get("effective_gravity_multiplier",0.0))>1.0,"physical Ctrl input operates Pump")
	key(KEY_SPACE,true)
	for i: int in range(4): await physics_frame
	expect(is_equal_approx(float(runtime.observation().vehicle.get("effective_gravity_multiplier",0.0)),1.0),"Ctrl plus Space input is neutral")
	key(KEY_CTRL,false)
	for i: int in range(4): await physics_frame
	expect(float(runtime.observation().vehicle.get("effective_gravity_multiplier",2.0))<1.0,"Space input operates Unweight")
	workshop._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	expect(is_equal_approx(runtime.vehicle.chassis_body().gravity_scale,float(runtime.config.definition.gravity)/float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))),"focus loss clears assembly loading")
	key(KEY_SPACE,false)
	workshop._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	workshop._rearm = false
	key(KEY_P,true)
	key(KEY_P,false)
	await physics_frame
	expect(runtime.paused,"P pauses without held controls")
	var before: int = runtime.tick
	key(KEY_PERIOD,true)
	key(KEY_PERIOD,false)
	await physics_frame
	expect(runtime.tick==before+1,"single-step advances exactly one semantic tick / before=%d after=%d" % [before,runtime.tick])
	expect(runtime.paint(Vector2i(125,290),2,4),"Workshop authors real native sand")
	var crop: Dictionary = runtime.terrain.crop(Vector2i(120,285),Vector2i(12,12))
	expect(PackedByteArray(crop.get("cells",PackedByteArray())).count(2)>0,"painted cells exist in native state")
	workshop._open_definition()
	var authored: Dictionary = JSON.parse_string(workshop._definition_text.text)
	var old_world: Object = runtime.world
	authored.chassis_mass = -1.0
	workshop._definition_text.text = JSON.stringify(authored)
	workshop._apply_definition()
	expect(runtime.world == old_world,"invalid authored mass retains current World")
	authored.chassis_mass = 6.0
	workshop._definition_text.text = JSON.stringify(authored)
	workshop._save_definition()
	expect(FileAccess.file_exists("user://pixeltanks/definitions/custom.json"),"validated definition JSON saved")
	workshop._apply_definition()
	expect(runtime.active() and runtime.paused and is_equal_approx(runtime.vehicle.chassis_body().mass,6.0),"authored chassis mass reconstructs actual paused vehicle")
	runtime.refresh_render(true)
	for i: int in range(3): await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var world_image: Image = runtime.viewport.get_texture().get_image()
	expect(not image.is_empty() and image.get_width()>=960 and image.get_height()>=540,"actual application framebuffer captured")
	var colors: Dictionary = {}
	for y: int in range(0,image.get_height(),23):
		for x: int in range(0,image.get_width(),23):
			colors[image.get_pixel(x,y).to_rgba32()] = true
	expect(colors.size()>12,"framebuffer contains visible UI, material and machinery variation")
	expect(not world_image.is_empty(),"actual mechanical viewport renders")
	var output: String = OS.get_environment("CYBERSAND_PIXELTANKS_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		expect(image.save_png(output.path_join("workshop.png"))==OK,"application screenshot retained")
		expect(world_image.save_png(output.path_join("mechanical-world.png"))==OK,"mechanical viewport screenshot retained")
	var preview: Image = image.duplicate()
	preview.resize(1280,720,Image.INTERPOLATE_NEAREST)
	print("PIXELTANKS_SCREENSHOT_BASE64 "+Marshalls.raw_to_base64(preview.save_png_to_buffer()))
	var state: Dictionary = runtime.observation()
	expect(not runtime.failed,"actual UI sequence retains valid mechanics")
	workshop.queue_free()
	await process_frame
	await process_frame
	_finish(started,{"framebuffer_colors":colors.size(),"state":state})

func _finish(started: int, data: Dictionary) -> void:
	var result := {"schema":1,"checks":checks,"failures":failures,
		"headless":DisplayServer.get_name()=="headless","renderer":RenderingServer.get_video_adapter_name(),
		"seconds":(Time.get_ticks_usec()-started)/1000000.0,"data":data}
	print("PIXELTANKS_WORKSHOP_RESULT "+JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
