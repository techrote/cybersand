extends "res://tests/test_pixelboats_workbench.gd"

# Exercise one ordinary editable inlet. No extra World, water plane or physics step.
const WISP := "pxf_wisp"

var completed := false

func run() -> void:
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		host.world_view.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton: _paint_events += 1)
		if await until(installed,"inlet ready"): await mixed()
	check(completed,"completed mixed Workbench round trip")
	print("MIXED_INLET_RESULT ",JSON.stringify({"schema":"mixed-inlet-v1","checks":checks,"failures":failures,"passed":completed and failures.is_empty()}))
	await finish()

func mixed() -> void:
	var hull: Dictionary = ui.actor(ui.applied,1).duplicate(true)
	if not check(hull.model == str(Boat.ID) and ui.applied.pixelboats.scene == "inlet","Inlet Runner authored"): return
	var flyer := int(ui.applied.next_id)
	if not check(ui.place(WISP,Vector2(405,120)),"Place WISP / "+str(ui.message)): return
	if not await until(installed,"retained insertion"): return
	if not check(ui.applied.actors.size()==2 and ui.actor(ui.applied,flyer).get("model")==WISP and ui.actor(ui.applied,1)==hull,"placement preserves boat and adds WISP / "+str(ui.message)): return
	check(not ui._flight_view and ui.pixelboats._pilot_view and not ui.pixel_flight.sky_visible,"placing an aircraft leaves the inlet view alone")
	ui.set_flight_view(true)
	check(ui._flight_view and not ui.pixelboats._pilot_view and ui.workspace_layout.collapsed,"Flight view replaces Boating view")
	ui.pixelboats.set_pilot_view(true)
	check(ui.pixelboats._pilot_view and not ui._flight_view,"Boating view returns brush input")
	ui.workspace_layout.set_collapsed(false)
	await process_frame
	await process_frame
	check(not ui.pixelboats._pilot_view and not ui._flight_view and not ui.workspace_layout.collapsed,"opening Controls exits compact views")
	var session: Node2D = host.physical_actor_session
	var worker: Object = host.simulation_worker
	var generation := int(host.last_uploaded_world_generation)
	var space: RID = session.bridge._space
	if not check(space.is_valid() and session.slot_for_instance(1)!=session.slot_for_instance(flyer),"distinct actors share the installed bridge"): return
	for id: int in [1,flyer]:
		var body: RigidBody2D = session._rigs[session.slot_for_instance(id)].bodies()[0]
		check(PhysicsServer2D.body_get_space(body.get_rid())==space,"body in shared space "+str(id))
	check(ui.pilot_instance(flyer) and ui.pilot_id()==flyer,"possess WISP")
	if not check(ui.toggle_pause(),"play"): return
	if not await phase("rearm flight",5): return
	var start: Vector2 = ui.body_state(flyer).position
	key(KEY_W,true)
	if not await phase("fly WISP",32): return
	key(KEY_W,false)
	var flight: Dictionary = ui.actor_observation(flyer).get("pixelflyers",{})
	var end: Vector2 = ui.body_state(flyer).position
	print("MIX flight ",start," -> ",end," ",flight.get("forces",{}).get("thrust"))
	check(end.y < start.y and bool(flight.get("forces",{}).get("valid",false)) and flight.forces.thrust.y < 0,"WISP physical motion and accepted forces")
	check(ui.pilot_instance(1) and ui.pilot_id()==1,"possess existing boat")
	if not await phase("rearm boat",5): return
	key(KEY_W,true)
	if not await phase("drive Inlet Runner",100): return
	key(KEY_W,false)
	var observed: Dictionary = ui.actor_observation(1)
	var boat: Dictionary = observed.get("boat",{})
	check(float(boat.get("propulsive_step_work",0))>0 and boat.throttle>0,"accepted propeller work")
	print("MIX boat thrust ",boat.get("force")," wet ",observed.get("hydromechanics",{}).get("wet_area"))
	check(float(observed.get("hydromechanics",{}).get("wet_area",0))>0.0,"hull samples actual Water")
	var driver: Dictionary = host.tower_context.get("water_driver",{})
	check(int(driver.get("changed_faces",0))>0 and int(driver.get("ticks",0))>0,"native wave driver active")
	ui._camera.select(2)
	ui.set_camera(2)
	ui.paint_editor.select_material(Setup.WALL)
	ui._tool.select(0)
	var edits := int(ui.applied.edits.size())
	if not await _click_canvas(Vector2i(470,240)): return
	if not await until(func() -> bool: return ui.applied.edits.size()>edits,"live viewport edit acknowledged"): return
	if not await phase("after paint",10): return
	check(host.physical_actor_session==session and host.simulation_worker==worker and session.bridge._space==space and int(host.last_uploaded_world_generation)==generation,"pilot handoff and painting preserve the session, space and World generation")
	check(ui.toggle_pause(),"pause")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty() and session._suspended,"save fence"): return
	saved_name = "mixed-inlet-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	ui._name.text = saved_name
	if not check(ui.save_setup(),"save mixed start / "+str(ui.message)): return
	saved_path = Setup._path(saved_name)
	# Compare the full authored document in the storage domain. JSON decodes
	# numeric fields in aircraft payloads and material cells as floats.
	var before: Dictionary = JSON.parse_string(JSON.stringify(ui.applied,"",true,true))
	if not check(ui.load_setup(),"open mixed start / "+str(ui.message)): return
	if not await until(installed,"reopened inlet"): return
	await process_frame
	var after: Dictionary = JSON.parse_string(JSON.stringify(ui.applied,"",true,true))
	check(after==before,"full authored document including aircraft cells, edits and sea settings survives reopen")
	check(not ui._flight_view,"reopening a mixed inlet does not automatically enable Flight view")
	check(ui.pixel_flight.weather!=null and not ui.body_state(flyer).is_empty(),"aircraft and weather still present")
	ui._camera.select(2)
	ui.set_camera(2)
	ui.paint_editor.select_material(Setup.WALL)
	ui._tool.select(0)
	edits = ui.applied.edits.size()
	if not await _click_canvas(Vector2i(510,240)): return
	if not await until(func() -> bool: return ui.applied.edits.size()>edits,"viewport still edits after reopening"): return
	ui.pixel_flight.open()
	await process_frame
	var panel: Window = ui.pixel_flight.panel
	var weather: RefCounted = ui.pixel_flight.weather
	panel.widgets.sky_visible.button_pressed = true
	panel.widgets.weather_visible.button_pressed = false
	panel.widgets.wind_visible.button_pressed = true
	await process_frame
	await process_frame
	var view: Control = ui.pixel_flight._weather_view
	check(ui.pixel_flight.sky_visible and view.visible and view.vectors_visible and not view.clouds_visible and not view.particles_visible,"wind alone without clouds or plumes")
	panel.widgets.sky_visible.button_pressed = false
	panel.widgets.wind_visible.button_pressed = false
	await process_frame
	await process_frame
	check(not ui.pixel_flight.sky_visible and not view.visible and weather==ui.pixel_flight.weather,"hide all overlays without changing physics")
	panel._close()
	completed = true
