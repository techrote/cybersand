extends SceneTree
# Ordinary Workshop input and real persisted mechanical state on the selected
# native/Rapier runtime. No fake body or UI-only brake acknowledgement.
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var screenshots: Array[String] = []
var output: String = OS.get_environment("CYBERSAND_OWNER_TANKS_OUTPUT")

func _initialize() -> void: call_deferred("_run")
func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures.append(reason)
		printerr("OWNER_EQUIPMENT_FAIL "+reason)
func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func tap(code: Key) -> void:
	key(code,true)
	key(code,false)
func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var path: String = output.path_join(label+".png")
	var picture: Image = root.get_texture().get_image()
	check(not picture.is_empty() and picture.save_png(path)==OK,"real framebuffer "+label)
	screenshots.append(path)

func _run() -> void:
	if output.is_empty(): output = "user://pixeltanks/owner-controls"
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920,1080)
	root.set_meta("cybersand_feature","pixeltanks")
	set_meta("cybersand_feature","pixeltanks")
	check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop scene opens")
	await process_frame
	await process_frame
	var workshop: Node = current_scene
	var runtime: Node = workshop.runtime
	check(runtime.active() and not runtime.failed,"real integrated runtime admits")
	if not runtime.active(): _finish(); return
	check(workshop._mechanogenesis and runtime.config.architecture=="raycast_virtual","ordinary selected virtual track configuration")
	check(runtime.config.extent==Vector2i(1024,512),"explicit compact authored scene")
	check(workshop._brake_latch_button.is_visible_in_tree(),"brake latch is visible in ordinary view")
	check(not runtime.vehicle.brake_latched,"new vehicle starts unlatched")
	tap(KEY_TAB)
	check(workshop._equipment_mode,"ordinary Tab equipment mode")
	tap(KEY_H)
	check(runtime.vehicle.brake_latched and workshop._brake_latch_button.button_pressed,"H engages actual persistent brake state")
	workshop._rearm = false
	key(KEY_S,true)
	var boom: Dictionary = workshop._input_state()
	check(boom.get("equipment_axis",Vector3.ZERO).x<0.0 and not bool(boom.get("brake",true)),"equipment S is a boom input while latch supplies brake independently")
	key(KEY_S,false)
	workshop._support_friction.value = 1.0
	check(is_equal_approx(float(runtime.equipment.refresh_observation().support_friction),1.0),"visible foot-friction control reaches equipment")
	for leg: Dictionary in runtime.equipment._legs:
		check(is_equal_approx(leg.body.physics_material_override.friction,1.0),"actual Rapier support material readback")
	check(not runtime.equipment.set_support_friction(-0.01) and not runtime.equipment.set_support_friction(1.01) and not runtime.equipment.set_support_friction(NAN),"invalid foot friction is refused before mutation")
	var max_work: float = 0.0
	for turn: int in range(180):
		var before: int = runtime.tick
		var state: Dictionary = runtime.step({"outriggers":turn==0},true)
		check(not runtime.failed and runtime.tick==before+1 and int(state.native_tick)==runtime.tick,"latched equipment completes coupled turn "+str(turn))
		if runtime.failed: break
		var work: Dictionary = state.equipment.get("support_work",{})
		max_work = maxf(max_work,float(work.get("positive_work_bound",0.0))/maxf(.001,float(work.get("energy_budget",1.0))))
	check(max_work<=1.000001,"real support work remains within finite budget")
	check(runtime.vehicle.brake_latched,"zero held controls do not release latch")
	workshop._notification(Control.NOTIFICATION_APPLICATION_FOCUS_OUT)
	workshop._notification(Control.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(runtime.vehicle.brake_latched,"focus changes keep deliberate brake latch")
	tap(KEY_TAB)
	check(not workshop._equipment_mode and runtime.vehicle.brake_latched,"switching to drive keeps brake engaged")
	workshop._refresh_clock = 1.0
	await process_frame
	await capture("equipment-latched-supports")
	var saved: Dictionary = runtime.capture_state()
	check(bool(saved.get("ok",false)),"real continuation captures latched equipment")
	if bool(saved.get("ok",false)):
		check(bool(saved.vehicle.get("brake_latched",false)) and is_equal_approx(float(saved.equipment.get("support_friction",0.0)),1.0),"save carries latch and friction")
		var before_save: Vector2 = runtime.observation().position
		runtime.vehicle.set_brake_latched(false)
		runtime.equipment.set_support_friction(0.2)
		check(runtime.restore_state(saved),"native/Rapier continuation restores")
		check(runtime.vehicle.brake_latched and is_equal_approx(float(runtime.equipment.refresh_observation().support_friction),1.0),"reopen restores both mechanical settings")
		check(Vector2(runtime.observation().position).distance_to(before_save)<0.001,"reopen preserves actual chassis pose")
		var forged: Dictionary = saved.duplicate(true)
		forged.vehicle.brake_latched = "true"
		check(not runtime.restore_state(forged),"forged latch type refused transactionally")
		check(runtime.vehicle.brake_latched and runtime.active(),"bad restore leaves live selected machine intact")
	workshop._canvas.texture = runtime.viewport.get_texture()
	workshop._sync_brake_controls()
	tap(KEY_H)
	check(not runtime.vehicle.brake_latched and not workshop._brake_latch_button.button_pressed,"explicit H deliberately releases")
	workshop._rearm = false
	key(KEY_DOWN,true)
	check(bool(workshop._input_state().get("brake",false)),"Down remains ordinary held brake after release")
	key(KEY_DOWN,false)
	var old: Dictionary = runtime.vehicle.capture_state()
	old.erase("brake_latched")
	runtime.vehicle.set_brake_latched(true)
	check(runtime.vehicle.restore_state(old) and not runtime.vehicle.brake_latched,"older vehicle state defaults to released latch")
	observations.append({"tick":runtime.tick,"position":runtime.observation().position,"support_work_ratio":max_work,"state":runtime.equipment.refresh_observation(),"vehicle":runtime.vehicle.observation()})
	await capture("equipment-brake-released")
	workshop._canvas.texture = null
	runtime.close()
	check(not runtime.active(),"mechanical owner retires")
	_finish()

func _finish() -> void:
	var report: Dictionary = {"schema":1,"checks":checks,"failures":failures,"godot":Engine.get_version_info(),"platform":OS.get_name(),"renderer":DisplayServer.get_name(),"observations":observations,"screenshots":screenshots,"owner_physically_qualified":false,"source_sha":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),"source_files_sha256":{}}
	for path: String in ["scripts/pixeltanks/pixeltanks_vehicle.gd","scripts/pixeltanks/pixeltanks_articulated_vehicle.gd","scripts/pixeltanks/pixeltanks_equipment.gd","scripts/pixeltanks/pixeltanks_workshop.gd","tests/pixeltanks/test_owner_equipment_controls.gd"]:
		report.source_files_sha256[path] = FileAccess.get_sha256("res://"+path)
	var file := FileAccess.open(output.path_join("controls.json"),FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(report,"\t")+"\n")
	print("OWNER_EQUIPMENT_CONTROLS "+JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
