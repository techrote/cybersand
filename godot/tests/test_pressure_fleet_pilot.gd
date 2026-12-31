extends "res://tests/test_pressure_fleet.gd"


func _check_count(air: int, automatic: int, direct: int, label: String) -> bool:
	var view: Dictionary = dispatch.snapshot()
	return check(view.airborne==air and view.auto==automatic and view.pilot==direct \
		and view.human==int(direct!=0),"%s / air %d auto %d direct %d" % [label,view.airborne,view.auto,view.pilot])


func _pointer() -> bool:
	# Exercise the actual published camera transform with an in-viewport
	# gesture. Headless builds without a submitted frame must refuse it.
	dispatch._press("move")
	if not check(dispatch.snapshot().picking==3,"armed Move for selected Midge"): return false
	_tap(KEY_ESCAPE)
	check(dispatch.snapshot().picking==0,"Escape cancels targeting")
	dispatch._press("move")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await advance("focus during targeting",3): return false
	check(dispatch.snapshot().picking==0,"loss of focus cancels targeting")
	var frame: Dictionary = host.workbench_presentation_frame
	if not frame.has("camera_mapping") or not ui._submitted_pick_frame_valid(frame):
		evidence.append({"pointer":"no submitted headless frame"})
		check(DisplayServer.get_name()=="headless","no presented camera")
		return true
	var target := Vector2(383,237)
	var local: Vector2 = host._world_view_screen_transform().affine_inverse()*frame.camera_mapping*target
	if not check(host.view_content_rect().has_point(local),"target in content"): return false
	var pos: Vector2 = host.world_view.get_global_transform_with_canvas()*local
	host.world_view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed: _paint_events += 1)
	var before := _paint_events
	dispatch._press("move")
	for pressed: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.global_position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		root.push_input(click,true)
		await process_frame
	check(dispatch.snapshot().units[3].target.distance_to(target)<1.0,"actual viewport Move")
	evidence.append({"pointer":"submitted","target":dispatch.snapshot().units[3].target,"paint_presses":_paint_events-before})
	return check(_paint_events==before and ui._drag_button==0,"no paint stroke")


func _pilots() -> bool:
	var session: Node = host.physical_actor_session
	if not check(dispatch.command(3,"hold") and dispatch.command(4,"hold"),"two autopilots"): return false
	if not await advance("guided departure",48): return false
	if not check(dispatch.command(5,"pilot"),"third flight under direct control"): return false
	if not await advance("transfer",4): return false
	if not _check_count(3,2,5,"three including direct"): return false
	check(not ui.pilot_instance(6) and ui.pilot_id()==5,"cast also refuses the fourth")
	check(not dispatch.command(5,"hold") and ui.pilot_id()==5,"third autopilot refused without losing direct")
	_press(KEY_W,true)
	if not await advance("manual climb",26): return false
	_report(5,"manual")
	check(ui.actor_observation(5).velocity.y<-11.0,"manual thrust through the ordinary lease")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await advance("focus loss",3): return false
	check(session.workbench_control(5).lease_remaining==0 and host._actor_input_rearm,"manual cancelled while W held")
	_press(KEY_W,false)
	if not await advance("neutral",4): return false
	check(not host._actor_input_rearm,"neutral after focus")
	dispatch._roster.show_popup()
	await process_frame
	if not check(dispatch.picking(),"flight roster is open"): return false
	_press(KEY_W,true)
	if not await advance("roster navigation",3): return false
	check(session.workbench_control(5).lease_remaining==0 and host._actor_input_rearm,"menu owns input")
	dispatch._roster.get_popup().hide()
	if not await advance("key carried out of roster",3): return false
	check(session.workbench_control(5).lease_remaining==0 and host._actor_input_rearm,"no thrust on menu close")
	_press(KEY_W,false)
	if not await advance("released after roster close",3): return false
	_tap(KEY_QUOTELEFT)
	if not await advance("return to runner",3): return false
	check(ui.pilot_id()==1 and session.workbench_control(5).lease_remaining==0,"only runner has human input")
	if not _check_count(3,2,0,"third descends without a third autopilot"): return false
	if not await advance("gravity landing",165): return false
	if not _check_count(2,2,0,"landing frees a slot"): return false
	_tap(KEY_1)
	if not await advance("number binding",4): return false
	if not _check_count(2,1,3,"take over Midge"): return false
	_tap(KEY_4)
	check(ui.pilot_id()==3 and not ui.busy(),"absent model never replaces an actor in flight")
	check(ui.deckwalker.pressure.order_notice.get("id",0)==-1,"absent model refusal has no hull")
	check(dispatch.command(4,"pilot") and dispatch.command(3,"pilot"),"two rapid transfers")
	if not _check_count(2,1,3,"handover returns previous flyer to hold"): return false
	if not await advance("handover rearm",4): return false
	_press(KEY_W,true)
	if not check(dispatch.command(3,"runner"),"hand back while held"): return false
	if not await advance("held through handoff",3): return false
	check(host._actor_input_rearm and session.workbench_control(1).lease_remaining==0,"runner ignores carried input")
	_press(KEY_W,false)
	if not await advance("rearmed runner",4): return false
	if not _check_count(2,2,0,"autopilot available"): return false
	if not await _pointer(): return false
	if not check(dispatch.command(4,"pilot"),"take over Needle"): return false
	if not await advance("direct Needle",4): return false
	if not check(dispatch.hit(4,100),"damage to direct craft"): return false
	check(ui.pilot_id()==1 and dispatch.snapshot().units[4].stock==1,"automatic safe handback with exactly one hull spent")
	check(not ui.pilot_instance(4),"disabled vehicle cannot acquire a human")
	if not await advance("finite repair",168): return false
	_report(4,"Needle serviced")
	check(dispatch.snapshot().units[4].mode=="parked" and dispatch.command(4,"hold"),"redeploy repaired Needle")
	return true


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var airfield := _airfield()
	if not check(ui.apply(airfield.setup),"airfield / "+str(ui.message)): return false
	if not await until(paused_publication,"airfield installed"): return false
	dispatch = ui.deckwalker.pressure.fleet
	baseline = identity()
	ui.set_camera(2)
	if not check(ui.toggle_pause(),"play"): return false
	if not await advance("settle pads",32): return false
	if not await _pilots(): return false
	check(identity()==baseline,"no change in worker, epoch, bodies or spaces")
	check(ui.authored_start().deckwalker.pressure.fleet==airfield.fleet,"sorties and spending stay out of editable start")
	if not check(ui.toggle_pause(),"pause to apply a different authored limit"): return false
	if not await until(paused_publication,"paused"): return false
	var revised: Dictionary = airfield.setup.duplicate(true)
	revised.deckwalker.pressure.fleet.airborne = 1
	revised.deckwalker.pressure.fleet.auto = 0
	if not check(ui.apply(revised),"apply one manual slot"): return false
	if not await until(paused_publication,"manual-only airfield installed"): return false
	if not _check_count(0,0,0,"restart resets every sortie"): return false
	check(dispatch.snapshot().units[4].stock==2,"start restores authored Needle stock")
	if not check(ui.toggle_pause(),"test manual-only airfield"): return false
	if not await advance("restart",12): return false
	check(not dispatch.command(3,"hold") and dispatch.command(3,"pilot"),"zero autopilots still admits direct flight")
	check(not ui.pilot_instance(4) and ui.pilot_id()==3,"one-slot limit enforced through the ordinary cast")
	return true
