extends SceneTree
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Worlds = preload("res://scripts/pixeltanks/pixeltanks_worlds.gd")
const Experiments = preload("res://scripts/pixeltanks/pixeltanks_experiments.gd")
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
	expect(runtime.observation().vehicle.manoeuvre == "pump_crouch" and runtime.vehicle._suspension_input_offset < 0.0,
		"physical Ctrl input shortens the raycast struts")
	key(KEY_SPACE,true)
	for i: int in range(4): await physics_frame
	expect(runtime.observation().vehicle.manoeuvre == "neutral" and is_zero_approx(runtime.vehicle._suspension_input_offset)
		and is_equal_approx(float(runtime.observation().vehicle.effective_gravity_multiplier),1.0),"Ctrl plus Space input is neutral")
	key(KEY_CTRL,false)
	for i: int in range(4): await physics_frame
	expect(runtime.observation().vehicle.manoeuvre == "neutral","releasing Ctrl does not retrigger held Space")
	key(KEY_SPACE,false)
	for i: int in range(4): await physics_frame
	key(KEY_SPACE,true)
	for i: int in range(4): await physics_frame
	expect(runtime.observation().vehicle.manoeuvre == "unweight_extend" and runtime.vehicle._suspension_input_offset > 0.0,
		"fresh Space input extends the raycast struts")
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
	# Exercise the visible authoring action and actual canvas coordinate mapping.
	var placement: Button = _find_button(workshop,"Place object")
	expect(placement != null,"ordinary Workshop exposes physical object placement")
	if placement != null:
		placement.pressed.emit()
		var content: Rect2 = workshop._content_rect()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = content.position+Vector2(0.60,0.40)*content.size
		workshop._canvas_input(click)
		expect(runtime.objects.count()==1,"visible object placement creates actual physical cargo")
		placement.pressed.emit()
		workshop._canvas_input(click)
		expect(runtime.objects.count()==1,"same-position authoring refuses immediate duplicate cargo")
		workshop._placing = ""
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
	expect(runtime.active() and runtime.paused and is_equal_approx(runtime.vehicle.chassis_body().mass,6.0+float(authored.initial_ballast_mass)),"authored chassis mass reconstructs actual paused vehicle")
	expect(is_equal_approx(float(workshop._tuning.chassis_mass.value),6.0),"parameter inspector reflects admitted authored mass")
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
	var visual_scenes: Array[Dictionary] = []
	workshop._experiment.select(Experiments.IDS.find("excavation"))
	workshop._run_experiment()
	runtime.set_paused(true)
	workshop._experiment_tick = -1
	for i: int in range(900):
		runtime.step(Experiments.input_for("excavation",i,runtime.observation()),true)
		if runtime.failed: break
	expect(not runtime.failed and runtime.tick==900,"rendered excavator uses real shared Lab schedule")
	workshop._zoom = 0
	workshop._follow = false
	workshop._camera_center = runtime.observation().position+Vector2(60,-25)
	workshop._trace_mode.select(3)
	workshop._message = "Excavation: powered articulated machinery and actual native material."
	await _capture_scene(workshop,output,"excavator")
	visual_scenes.append({"scene":"excavator","state":runtime.observation()})

	workshop._vehicles.select(Definitions.ids().find("atlas"))
	workshop._worlds.select(Worlds.ENVIRONMENTS.find("articulation"))
	workshop._canvases.select(Worlds.CANVASES.find(Vector2i(1024,512)))
	workshop._architecture.select(0)
	workshop._open()
	for machine: Array in [["mammoth",Vector2(270,240)],["terraformer",Vector2(450,240)],["centipede",Vector2(680,240)]]:
		expect(runtime.spawn_vehicle(Definitions.entry(str(machine[0])),machine[1]),"rendered fleet admits "+str(machine[0]))
	workshop._select_fleet(0)
	for i: int in range(300):
		runtime.step({"brake":true,"outriggers":i==120},true)
		if runtime.failed: break
	expect(not runtime.failed and runtime.fleet.size()==4,"rendered four-machine fleet remains physically active")
	workshop._zoom = 2
	workshop._follow = false
	workshop._camera_center = Vector2(480,270)
	workshop._trace_mode.select(2)
	workshop._message = "Four independently owned machines share one mutable World."
	await _capture_scene(workshop,output,"fleet")
	visual_scenes.append({"scene":"fleet","state":runtime.observation()})
	workshop.queue_free()
	await process_frame
	await process_frame
	_finish(started,{"framebuffer_colors":colors.size(),"state":state,"visual_scenes":visual_scenes})

func _capture_scene(workshop: Node, output: String, tag: String) -> void:
	workshop._process(0.06)
	workshop.runtime.refresh_render(true)
	for i: int in range(3): await process_frame
	await RenderingServer.frame_post_draw
	var capture: Image = root.get_texture().get_image()
	var world_capture: Image = workshop.runtime.viewport.get_texture().get_image()
	expect(not capture.is_empty() and not world_capture.is_empty(),tag+": actual renderer produces both images")
	if capture.is_empty() or world_capture.is_empty(): return
	if not output.is_empty():
		expect(capture.save_png(output.path_join(tag+".png"))==OK,tag+": actual application image retained")
		expect(world_capture.save_png(output.path_join(tag+"-world.png"))==OK,tag+": machinery viewport retained")
	var preview: Image = capture.duplicate()
	preview.resize(1280,720,Image.INTERPOLATE_NEAREST)
	print("PIXELTANKS_VISUAL_"+tag.to_upper()+" "+Marshalls.raw_to_base64(preview.save_png_to_buffer()))

func _finish(started: int, data: Dictionary) -> void:
	var result := {"schema":1,"checks":checks,"failures":failures,
		"headless":DisplayServer.get_name()=="headless","renderer":RenderingServer.get_video_adapter_name(),
		"seconds":(Time.get_ticks_usec()-started)/1000000.0,"data":data}
	print("PIXELTANKS_WORKSHOP_RESULT "+JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
