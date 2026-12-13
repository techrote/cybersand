extends SceneTree
var checks: int = 0
var failures: Array[String] = []
var frames: Array[String] = []
func _initialize() -> void: call_deferred("_run")
func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		failures.append(label)
		printerr("MECHANOGENESIS_WORKSHOP_FAIL: "+label)
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func pointer(position: Vector2) -> void:
	# The same viewport event route as keyboard qualification. OS cursor warps
	# can be clipped by the hosted Windows desktop or ignored without focus.
	var event := InputEventMouseMotion.new()
	event.position=position
	event.global_position=position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func screenshot(name_value: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	check(not picture.is_empty() and picture.get_width()>=1280,"real framebuffer "+name_value)
	var output: String = OS.get_environment("CYBERSAND_PIXELTANKS_OUTPUT")
	if output.is_empty(): output="user://pixeltanks/mechanogenesis-screenshots"
	DirAccess.make_dir_recursive_absolute(output)
	var path: String=output.path_join(name_value+".png")
	check(picture.save_png(path)==OK,"frame saved "+name_value)
	frames.append(path)
func _run() -> void:
	var start: int = Time.get_ticks_usec()
	check(DisplayServer.get_name()!="headless","graphical compatibility backend")
	if DisplayServer.get_name()=="headless":
		_finish(start)
		return
	root.size=Vector2i(1920,1080)
	check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop opens")
	await process_frame
	await process_frame
	var workshop: Node = current_scene
	check(workshop._mechanogenesis,"ordinary command line selects integrated product")
	var runtime: Node=workshop.runtime
	check(runtime.active() and not runtime.failed,"large integrated runtime active")
	if not runtime.active():
		_finish(start)
		return
	check(runtime.config.extent==Vector2i(8192,1024),"default Expedition canvas")
	check(runtime.config.architecture=="raycast_virtual","selected traction architecture")
	check(not workshop._sidebar.visible,"ordinary view keeps detailed diagnostics optional")
	for i: int in range(120):
		runtime.step({"brake":true},true)
		if i%20==0: await process_frame
	check(not runtime.failed,"complete settle through ordinary runtime")
	await screenshot("expedition-operator")
	workshop._rearm=false
	key(KEY_P,true)
	key(KEY_P,false)
	key(KEY_D,true)
	workshop._rearm=false
	var before: Vector2=runtime.observation().position
	for i: int in range(90): await physics_frame
	key(KEY_D,false)
	key(KEY_P,true)
	key(KEY_P,false)
	check(runtime.paused and runtime.observation().position.x>before.x+2,"ordinary drive and pause keys move physical assembly")
	workshop._show_help()
	check(workshop._help_dialog.visible and runtime.paused,"operator reference pauses and opens")
	workshop._help_dialog.hide()
	workshop._toggle_equipment()
	check(workshop._equipment_mode,"ordinary equipment control mode")
	workshop._rearm=false
	key(KEY_DOWN,true)
	var equipment_hold: Dictionary=workshop._input_state()
	check(equipment_hold.get("brake",false) and equipment_hold.get("drive",1.0)==0.0,"Down holds the chassis during powered equipment operation")
	key(KEY_DOWN,false)
	key(KEY_S,true)
	var boom_action: Dictionary=workshop._input_state()
	check(not boom_action.get("brake",true) and boom_action.get("equipment_axis",Vector3.ZERO).x<0.0,"equipment S remains the independent boom control")
	key(KEY_S,false)
	workshop._camera_mode.select(1)
	workshop._follow=true
	for i: int in range(5): await process_frame
	await screenshot("excavator-equipment")
	workshop._toggle_diagnostics()
	check(workshop._sidebar.visible,"engineering readings are available")
	await screenshot("engineering-diagnostics")
	workshop._toggle_diagnostics()
	workshop._worlds.select(workshop.Worlds.ENVIRONMENTS.find("quarry_works"))
	workshop._recommend_canvas(workshop._worlds.selected)
	workshop._open()
	check(runtime.active() and runtime.config.extent==Vector2i(4096,1024),"ordinary scenario switch builds recommended Quarry canvas")
	check(runtime.tick==0 and runtime.fleet.size()==1,"scene replacement retires previous assemblies")
	for i: int in range(90): runtime.step({"brake":true},true)
	await screenshot("quarry-works")
	runtime.close()
	check(not runtime.active(),"complete graphical runtime retirement")
	_finish(start)
func _finish(start: int) -> void:
	print("PIXELTANKS_MECHANOGENESIS_WORKSHOP "+JSON.stringify({"checks":checks,"failures":failures,"screenshots":frames,
		"headless":DisplayServer.get_name()=="headless","wall_ms":(Time.get_ticks_usec()-start)/1000.0,"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)
