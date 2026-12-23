extends "res://tests/test_workbench_session_lifetime.gd"

var ctl: Node

func wait_for_turns(n: int) -> bool:
	var now := Time.get_ticks_usec()
	var previous: int = ctl.completed_intervals
	var turn: int = physical_tick()
	if not await until(func()->bool: return ctl.completed_intervals>=previous+n or not ctl.active() or host.paused,"run quay"): return false
	print("QUAY ",ctl.completed_intervals," ",(physical_tick()-turn)*1000000.0/(Time.get_ticks_usec()-now),
		" Hz ",ui.body_state(1).position," ",ui.body_state(2).position," ",ui.body_state(3).position," ",ctl.fault)
	return check(ctl.active() and physical_tick()-turn==ctl.completed_intervals-previous,"one clock / "+ctl.fault+" / "+str(ui.message))

func exercise() -> bool:
	host.open_workbench_mechanics()
	ctl=host.workbench_mechanics
	ctl._scenario.select(ctl._scenario.item_count-1)
	var overload := "--overload" in OS.get_cmdline_user_args()
	if overload:
		var recipe: Dictionary = ctl.Scenarios.transfer_quay(ui.applied.liquid_policy)
		recipe.edits.pop_back()
		recipe.edits.append([440,92,48,12,Setup.WOOD])
		if not check(ui.apply(recipe),"overload control"):return false
	elif not check(ctl.load_selected_scene(),"load quay"):return false
	ctl._panel.hide()
	if not await until(paused_publication,"ready"):return false
	var before:=identity()
	if not check(ui.pilot_instance(3),"select Wisp"):return false
	ctl._mixed.button_pressed=true
	var enabled: Dictionary = ctl.enable()
	if enabled.get("pending",false):
		if not await until(func()->bool:return not ctl._enable_pending,"initial step"):return false
	if not check(ctl.active(),"enable "+str(enabled)+" "+str(ui.message)): return false
	var owner: RefCounted=ctl.material._owner
	owner.shared_contact_trace_enabled=true
	if not check(ui.toggle_pause(),"play"):return false
	if not await wait_for_turns(6): return false
	var y:float=ui.body_state(3).position.y
	key(KEY_W,true)
	if not await wait_for_turns(26): return false
	key(KEY_W,false)
	check(ui.body_state(3).position.y<y,"Wisp gains altitude")
	if not check(ui.pilot_instance(1),"handoff to Runner"):return false
	if not await wait_for_turns(55):return false
	var x:float=ui.body_state(1).position.x
	key(KEY_W,true)
	if not await wait_for_turns(165):return false
	key(KEY_W,false)
	check(ui.body_state(1).position.x>x+3,"wet thrust moves hull")
	await capture("shared-quay")
	if not check(ui.pilot_instance(2),"pilot Scout"):return false
	if not await wait_for_turns(5):return false
	var scout:float=ui.body_state(2).position.x
	var start: Dictionary = ctl.material.body_summary(1)
	print("START_LOAD ",start)

	key(KEY_D,true)
	if not await wait_for_turns(95): return false
	print("SCOUT ",str(ui.actor_observation(2).get("pixeltanks",{})).left(1500)," ",host._workbench_actor_frame.get("step",-1))
	key(KEY_D,false)
	var contacts:Array=owner.shared_contact_trace()
	print("QUAY_HIT ",contacts.size()," ",contacts.front() if not contacts.is_empty() else {})
	check(contacts.any(func(h:Dictionary)->bool:return h.actor_id==2 and h.impulse.length()>0),"contact Scout")
	var dx:float=ui.body_state(2).position.x-scout
	var end: Dictionary = ctl.material.body_summary(1)
	print("LOAD ",end," travel ",dx)
	if not check(not start.is_empty() and not end.is_empty(),"timber retained"):return false
	check(start.structural==(576 if overload else 8) and end.structural==start.structural and end.id==start.id \
		and start.generation==end.generation and end.mass==start.mass and end.pose_serial>start.pose_serial,"load custody")
	if not overload:
		check(dx>2 and end.position_x>start.position_x+2,"Scout and cargo move")
		check(absf(end.position_x-ui.body_state(2).position.x)<18 and end.position_y<ui.body_state(2).position.y,"cargo stays on roof")
	else: print("OVERLOAD travel only, no mobility credit")
	check(before==identity(),"no session, RID, world or space replacement")
	check(host._workbench_actor_frame.get("step",-1)==physical_tick(),"presentation step")
	if not check(ui.toggle_pause(),"pause"):return false
	if not await until(paused_publication,"acknowledged pause"):return false
	await capture("shared-drive")
	return true
