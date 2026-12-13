extends SceneTree
const Settings=preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
var checks: int=0
var failures: Array[String]=[]
var applications: Array[Dictionary]=[]
var screenshots: Array[String]=[]

func _initialize() -> void: call_deferred("_run")
func check(value: bool, message: String) -> void:
	checks+=1
	if not value:
		failures.append(message)
		printerr("PIXELTANKS_WATER_WORKSHOP_FAIL: "+message)

func button(parent: Node, caption: String) -> Button:
	for child: Node in parent.get_children():
		if child is Button and child.text==caption: return child
		var found: Button=button(child,caption)
		if found!=null: return found
	return null

func capture(viewport: Viewport, name_value: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image=viewport.get_texture().get_image()
	var directory: String=OS.get_environment("CYBERSAND_PIXELTANKS_OUTPUT")
	if directory.is_empty(): directory="user://pixeltanks/cumulative-water"
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String=directory.path_join(name_value+".png")
	check(not picture.is_empty() and picture.save_png(path)==OK,"actual Water window framebuffer "+name_value)
	screenshots.append(path)

func _run() -> void:
	var began: int=Time.get_ticks_usec()
	check(DisplayServer.get_name()!="headless","graphical Water controls run in the actual application")
	if DisplayServer.get_name()=="headless": _finish(began); return
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","pixeltanks")
	check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary PixelTanks scene opens")
	await process_frame
	await process_frame
	var workshop: Node=current_scene
	var runtime: Node=workshop.runtime
	var panel: RefCounted=workshop._water_panel
	check(runtime.active() and not runtime.failed,"ordinary mechanical runtime active")
	check(not panel.visible(),"Water window does not capture controls before opening")
	workshop._worlds.select(workshop.Worlds.ENVIRONMENTS.find("excavation"))
	workshop._canvases.select(workshop.Worlds.CANVASES.find(Vector2i(512,512)))
	workshop._vehicles.select(workshop.Definitions.IDS.find("scout"))
	workshop._open()
	check(runtime.active() and runtime.config.environment=="excavation","original wet Excavation Laboratory selected")
	var opener: Button=button(workshop,"Water settings")
	check(opener!=null,"ordinary Water settings button remains reachable")
	if opener==null: _finish(began); return
	opener.emit_signal("pressed")
	await process_frame
	check(panel.visible() and panel._profile.item_count==12,"all twelve historical profiles appear in Water window")
	var apply: Button=button(panel.window,"Apply / rebuild current environment")
	var step_button: Button=button(panel.window,"Step")
	check(apply!=null and step_button!=null,"ordinary Apply and Step controls accessible")
	if apply==null or step_button==null: _finish(began); return
	for index: int in range(12):
		var previous: WeakRef=weakref(runtime.world)
		var generation: int=runtime.machinery_generation
		panel._profile.select(index)
		panel._profile.emit_signal("item_selected",index)
		check(previous.get_ref()==runtime.world,"staging profile %d leaves native authority intact" % index)
		apply.emit_signal("pressed")
		check(panel._confirmation.visible,"profile %d explains scenario rebuild before Apply" % index)
		panel._confirmation.emit_signal("confirmed")
		panel._confirmation.hide()
		check(runtime.active() and runtime.config.water.profile==index,"profile %d applies in original vehicle environment" % index)
		check(previous.get_ref()==null and runtime.machinery_generation>generation,"profile %d retires old native owner and fences actions" % index)
		check(runtime.config.environment=="excavation" and runtime.paused,"profile %d preserves selected original map and pauses fresh simulation" % index)
		for turn: int in range(8): step_button.emit_signal("pressed")
		check(not runtime.failed and runtime.tick==8 and int(runtime.world.get_tick_index())==8,"profile %d Step advances actual native and Rapier clocks" % index)
		panel._clock=1.0
		panel.refresh(1.0/60.0)
		var native: Dictionary=JSON.parse_string(panel._readback.text)
		check(int(native.get("tick",-1))==8 and native.source=="authoritative native World","profile %d visible readback comes from active World" % index)
		check("native 8 ticks" in panel._metrics.text and "Rapier" in panel._metrics.text,"profile %d distinguishes presentation and simulation measures" % index)
		applications.append({"profile":index,"name":Settings.Shared.WATER_PROFILES[index][0],"native_ticks":runtime.world.get_tick_index(),
			"native_ms":runtime.observation().native_ms,"coupled_ms":runtime.observation().step_ms})
		if index in [1,6]: await capture(panel.window,"water-profile-%d" % index)
	# Editing a native-supported combination should never retain hidden tuning
	# from a previous live profile when its controlling mode is switched off.
	panel.stage_profile(11)
	panel._switches.workbench_ballistic.button_pressed=true
	panel._switches.workbench_face_release.button_pressed=true
	panel._request=panel.requested()
	panel._switches.workbench_face_release.button_pressed=false
	var cleared: Dictionary=panel.requested()
	for spec: Array in Settings.FACE_SPINS: check(not cleared.options.has(spec[0]),"disabled face release removes stale "+str(spec[0]))
	panel.stage_profile(6)
	panel._switches.workbench_wave_spill.button_pressed=false
	var without_spill: Dictionary=panel.requested()
	check(not without_spill.options.workbench_wave_spill_parcels and not without_spill.options.workbench_wave_spill_full_face,"disabling spill clears its dependent modes")
	panel._switches.workbench_wave_spill_parcels.button_pressed=true
	check(panel.requested().options.workbench_wave_spill and panel.requested().options.workbench_ballistic,"spill parcels retain their native prerequisites")
	panel.stage_profile(1)
	panel._gas.button_pressed=true
	panel._fields.pressure_gas_cadence.value=2
	panel._switches.workbench_fine_cores.button_pressed=true
	panel.stage_profile(6)
	panel.stage_profile(2)
	check(panel.requested().gas and panel.requested().options.pressure_gas_cadence==2 and panel.requested().options.workbench_fine_cores,
		"transport profile changes retain independent gas and scheduling settings")
	# A confirmation for one World must not mutate a newer scenario.
	apply.emit_signal("pressed")
	workshop._open()
	var current_id: int=runtime.world.get_instance_id()
	panel._confirmation.emit_signal("confirmed")
	panel._confirmation.hide()
	check(runtime.world.get_instance_id()==current_id and "World changed" in panel._status.text,"stale Apply confirmation refuses a replaced World")
	panel.window.hide()
	var retired: WeakRef=weakref(runtime.world)
	check(workshop.prepare_feature_navigation_exit(),"ordinary navigation acknowledges tank retirement")
	check(retired.get_ref()==null and runtime.world==null,"Water operation leaves no retained native World on navigation")
	_finish(began)

func _finish(began: int) -> void:
	print("PIXELTANKS_CUMULATIVE_WATER_WORKSHOP "+JSON.stringify({"checks":checks,"failures":failures,
		"applications":applications,"screenshots":screenshots,"presentation_fps":Engine.get_frames_per_second(),
		"wall_seconds":(Time.get_ticks_usec()-began)/1000000.0,"owner_hardware_performance":false}))
	quit(0 if failures.is_empty() else 1)
