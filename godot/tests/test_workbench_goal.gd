extends "res://tests/test_pixelboats_workbench.gd"

# Real vessel, flyer, native Water and ordinary PAINT selection in one World.
# FocusHost supplies only OS focus in headless mode.
const WISP := "pxf_wisp"
const ZONE := Rect2i(340,40,128,79)
var completed := false
var finish_tick := -1

func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"inlet ready"): await score()
	check(completed,"completed finish-region round trip")
	print("WORKBENCH_GOAL_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"passed":completed and failures.is_empty(),"finish_tick":finish_tick,"region":ZONE,"native":_native_sha256}))
	await finish()

func _select() -> bool:
	ui.workspace_layout.set_collapsed(false)
	ui.set_camera(2)
	ui._set_view(Vector2(272,0),Vector2i(240,200))
	if not check(ui.actions.invoke("paint.select"),"Select through Commands"): return false
	for index: int in 3: await process_frame
	var view: Rect2 = host.view_content_rect()
	for pressed: bool in [true,false]:
		var cell: Vector2i = ZONE.position if pressed else ZONE.end-Vector2i.ONE
		var local: Vector2 = view.position+(Vector2(cell)+Vector2(0.5,0.5)-host.presentation_camera_origin())*view.size/Vector2(host.current_view_size)
		if not check(view.has_point(local),"PAINT target visible"): return false
		var event := InputEventMouseButton.new()
		event.position = host.world_view.get_global_transform_with_canvas()*local
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		host.world_view.get_viewport().push_input(event,true)
		await process_frame
	return check(ui.paint_editor.selection == ZONE,"real drag selected "+str(ui.paint_editor.selection))

func _reopen(flyer: int) -> bool:
	if not check(ui.load_setup(),"load goal map "+str(ui.message)): return false
	if not await until(installed,"mixed scene reopened"): return false
	await process_frame
	return check(ui.pilot_instance(flyer) and ui.goal.region==ZONE and ui.goal.finished_step<0 and not ui.goal.armed,
		"only region persists across load, no runtime progress")

func score() -> void:
	check(not ui.applied.has(Setup.FINISH_REGION) and not ui.goal.visible,"old setup untouched without a goal")
	for bad: Variant in [null,{},[1,2,3],[-1,0,1,1],[0,0,0,1],[0,0,1,1.5],[0,0,1,true],[511,511,8192,8192]]:
		var invalid: Dictionary = ui.applied.duplicate(true)
		invalid[Setup.FINISH_REGION] = bad
		check(Setup.validate(invalid).contains("Finish region"),"reject invalid finish rectangle "+str(bad))
	var flyer := int(ui.applied.next_id)
	if not check(ui.place(WISP,Vector2(405,120)),"Place WISP / "+str(ui.message)): return
	if not await until(installed,"retained insertion"): return
	if not check(ui.pilot_instance(flyer),"possess WISP"): return
	var session: Node = host.physical_actor_session
	var worker: Object = host.simulation_worker
	var space: RID = session.bridge._space
	check(not ui.actions.invoke("goal.set"),"empty selection refused")
	if not await _select(): return
	if not check(ui.actions.invoke("goal.set"),"author finish region / "+str(ui.message)): return
	check(ui.goal.region == ZONE and ui.goal.mouse_filter == Control.MOUSE_FILTER_IGNORE and ui.goal.visible,"mouse-transparent zone installed")
	check(ui.actions.invoke("goal.overlay") and not ui.goal.visible and ui.actions.invoke("goal.overlay") and ui.goal.visible,"marker independently hideable")
	check(host.physical_actor_session==session and host.simulation_worker==worker and session.bridge._space==space,"authoring preserves worker, session and shared space")
	saved_name = "finish-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	ui._name.text = saved_name
	if not check(ui.save_setup(),"save region / "+str(ui.message)): return
	saved_path = Setup._path(saved_name)
	var decoded: Dictionary = Setup.read_named(saved_name)
	check(decoded.get("setup",{}).get(Setup.FINISH_REGION)==[340,40,128,79],"strict named round trip")
	if not check(ui.toggle_pause(),"play"): return
	if not await phase("outside",5): return
	print("GOAL_START ",ui.body_state(flyer).position," ",ui.goal._status)
	check(ui.goal.armed and ui.goal.finished_step<0,"pilot armed by completed step outside")
	check(not ui.actions.invoke("goal.clear") and ui.goal.region==ZONE,"no authored replacement during play")
	key(KEY_W,true)
	if not await phase("enter",48): return
	key(KEY_W,false)
	finish_tick = ui.goal.finished_step
	print("GOAL_END ",ui.body_state(flyer).position," ",ui.goal._status)
	check(finish_tick>0 and finish_tick<=physical_tick(),"WISP entered by completed physical step")
	if not check(ui.toggle_pause(),"pause"): return
	check(ui.goal.finished_step==finish_tick,"pause retains completed result")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"post-finish save fence"): return
	check(ui.save_setup() and decoded == Setup.read_named(saved_name),"save after victory stores the same authored data")
	if not check(ui.pilot_instance(1),"possess boat"): return
	await process_frame
	check(ui.goal.finished_step<0 and not ui.goal.armed,"pilot handoff clears progress")
	if not await _reopen(flyer): return
	if not check(ui.actor_interaction.place_exact(flyer,Vector2(405,85),0.0),"paused actor placement "+str(ui.message)): return
	if not await until(func() -> bool: return installed() and ui.pixel_flight.pending.is_empty(),"placement ready"): return
	await process_frame
	print("GOAL_PLACE ",ui.body_state(flyer).position," ",ui.goal._status," ",ui.actor(ui.applied,flyer).spawn," ",ui.message," ",host.microscenario_error," ",ui.pilot_id())
	if not check(Rect2(ZONE).has_point(ui.body_state(flyer).position) and ui.goal.finished_step<0,"placement into region does not trigger"): return
	if not check(ui.toggle_pause(),"play inside"): return
	if not await phase("inside",4): return
	check(ui.goal.finished_step<0 and not ui.goal.armed,"starting inside cannot finish")
	if not check(ui.toggle_pause(),"pause inside"): return
	if not await _reopen(flyer): return
	ui.actor_interaction.set_mode("grab")
	if not check(ui.toggle_pause(),"grab run"): return
	if not await phase("outside again",5): return
	var hand: RefCounted = ui.actor_interaction.manipulator()
	var start: Vector2 = ui.body_state(flyer).position
	if not check(hand.begin_grab(start).get("active",false),"grab actual WISP root"): return
	hand.update_target(Vector2(405,75))
	if not await phase("held pull",20): return
	var pulled: Vector2 = ui.body_state(flyer).position
	print("GOAL_GRAB ",start," -> ",pulled," ",ui.goal._status)
	check(hand.active() and Rect2(ZONE).has_point(pulled) and ui.goal.finished_step<0 and not ui.goal.armed,"drag inside gives no finish")
	hand.end_grab("release")
	if not await phase("released inside",2): return
	check(ui.goal.finished_step<0,"release in region gives no finish")
	check(ui.actions.invoke("goal.reset") and ui.goal.finished_step<0 and not ui.goal.armed and ui.goal.region==ZONE,
		"retry retains map and resets progress")
	if not check(ui.toggle_pause(),"pause after grab"): return
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"settled"): return
	check(ui.actions.invoke("goal.clear") and not ui.goal.visible and not ui.applied.has(Setup.FINISH_REGION),"clear region")
	completed = true
