extends "res://tests/test_deckwalker_input.gd"

const GripPanel = preload("res://scripts/industry_grip_panel.gd")


func release_keys() -> void:
	for code: Key in [KEY_L,KEY_N,KEY_U,KEY_R,KEY_W,KEY_SHIFT]: _press(code,false)


func _hand() -> Dictionary:
	return ui.actor_observation(1).grip


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.deckwalker.industry = Start.Industry.fresh()
	var options: Dictionary = config.deckwalker.industry.grip
	options.key = KEY_L
	options.force = 5100
	var panel := GripPanel.new()
	root.add_child(panel)
	panel.size = Vector2(395,210)
	panel.configure(options)
	check(panel.value()==options,"opening and applying without a frame preserves all settings")
	await process_frame
	var saved: Dictionary = JSON.parse_string(JSON.stringify(panel.value()))
	var problem := Start.Industry.Grip.problem(saved)
	check(problem=="" and Start.Industry.Grip.canonical(saved)==options,"controls survive JSON / "+problem+" / "+str(options)+" -> "+str(saved))
	check(panel.get_combined_minimum_size().x<395 and panel.get_combined_minimum_size().y<310,"compact handling controls / "+str(panel.get_combined_minimum_size()))
	panel.queue_free()
	saved.haul = 8
	check(not Start.Industry.Grip.problem(saved).is_empty(),"inconsistent capacities refused")
	if not check(ui.apply(config),"runner / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	check(not host.industry_pulse("refill"),"no paused pulse")
	ui._set_view(Vector2(120,180),Vector2i(320,180))
	ui.set_camera(1)
	if not check(ui.toggle_pause(),"play"): return false
	if not await advance("land",34): return false
	var session: Node = host.physical_actor_session
	var rig: Node = session._rigs[0]
	var piece: int = rig._mounts[0].held_part
	var source: RID = rig._parts[piece].get_rid()
	check(not session.submit_local(1,{"grip":true},&"human"),"no grip on a guest")
	check(not session.submit_local(0,{"grip":1},&"human"),"no target ids in policy command")
	check(not host.industry_pulse("grip"),"grip is a hold")
	check(host.industry_pulse("refill") and not host.industry_pulse("refill"),"single click cannot duplicate an edge")
	if not await advance("one pulse",5): return false
	_tap(KEY_N)
	if not await advance("released chassis",16): return false
	var dropped: Vector2 = rig._transforms[piece].origin
	check(_item().state=="released" and _hand().tool_load==0.0,"released head leaves the mount")
	_press(KEY_L,true)
	if not await advance("manual grip",9): return false
	check(_hand().held and _hand().kind=="tool" and _hand().id==piece,"catch the detached head / "+str(_hand()))
	_press(KEY_W,true)
	if not await advance("raise",11): return false
	_press(KEY_W,false)
	check(_hand().held and rig._transforms[piece].origin.y < dropped.y-2.0,"raise the same body")
	_tap(KEY_U)
	if not await advance("pickup",4): return false
	check(_item().state=="held" and not _hand().held and _hand().tool_load>0.0,"remount clears hand constraints")
	check(rig._parts[piece].get_rid()==source,"real head retained")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await advance("focus",4): return false
	check(host._actor_input_rearm and not _hand().held and not host.industry_pulse("machine_use"),"focus rearm")
	_press(KEY_L,false)
	if not await advance("neutral",3): return false
	_press(KEY_R,true)
	if not await advance("reserve key",3): return false
	check(ui.pilot_instance(2),"transfer")
	if not await advance("held across pilots",3): return false
	check(host._actor_input_rearm and session.workbench_control(2).lease_remaining==0,"held R cannot leak")
	_press(KEY_R,false)
	if not await advance("released",4): return false
	check(not host.industry_pulse("refill"),"guest cannot use owner actions")
	return true
