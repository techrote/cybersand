extends "res://tests/test_cableworks_play.gd"

# Actual mounted Workbench and native actor; inspect admission only, not a route.
func exercise() -> void:
	bench.select_instance(1)
	bench.open_actor_composition()
	var panel: Window = bench._actor_panel
	if not check(is_instance_valid(panel),"actual Workbench panel"): return
	panel.tabs.current_tab=1
	var send: Button
	for button: Node in panel.find_children("*","Button",true,false):
		if button.text=="Send Cable NPC": send=button
	if not check(is_instance_valid(send),"actual goal button"): return
	var extent: Vector2i=session._definitions[session.slot_for_instance(1)].canvas_extent
	var target: Vector2=rig.centre()+Vector2(35,-12)
	var body: RID=rig.bodies()[0].get_rid()
	check(Rect2(Vector2.ZERO,Vector2(extent)).has_point(target),"valid in-world target")
	var initial: Dictionary=session.workbench_control(1)
	panel._cable_goal_x.value=extent.x
	panel._cable_goal_y.value=target.y
	send.pressed.emit()
	var after_bad: Dictionary=session.workbench_control(1)
	check(after_bad.source=="human" and after_bad.generation==initial.generation and bench.pilot_id()==1,"out-of-world button does not revoke manual owner")
	check(session.get_cable_npc_decision(1).is_empty(),"invalid manual send creates no decision")
	# Recover the exact ordinary human source on the old implementation so both arms
	# independently exercise a normal valid goal and a second malformed submission.
	if bench.pilot_id()!=1: check(bench.pilot_instance(1),"manual recovery for second arm")
	panel.refresh(true)
	panel._cable_goal_x.value=target.x
	panel._cable_goal_y.value=target.y
	target=Vector2(panel._cable_goal_x.value,panel._cable_goal_y.value)
	send.pressed.emit()
	check(session.workbench_control(1).source=="policy" and bench.pilot_id()!=1,"valid goal obtains ordinary external owner")
	if host.paused:bench.toggle_pause()
	if not await until(func()->bool:return int(session.workbench_control(1).lease_remaining)>0 and not session.get_cable_npc_decision(1).is_empty(),"one live policy decision",12000): return
	var before:Dictionary=session.workbench_control(1)
	var receipt:Dictionary=session.get_cable_npc_decision(1)
	check(receipt.requested_goal==target,"actual valid goal receipt")
	panel._cable_goal_y.value=extent.y
	send.pressed.emit()
	var after:Dictionary=session.workbench_control(1)
	check(after.generation==before.generation and after.lease_remaining==before.lease_remaining and after.last_sequence==before.last_sequence,"invalid edit retains live lease and sequence")
	check(session.get_cable_npc_decision(1)==receipt,"invalid edit retains prior live goal receipt")
	var rejects:=0
	for invalid:Vector2 in [Vector2(-1,target.y),Vector2(target.x,-1),Vector2(extent.x,target.y),Vector2(target.x,extent.y),Vector2.INF]:
		if not session.set_cable_npc_goal(1,invalid): rejects+=1
	check(rejects==5,"session rejects negative, exact upper bounds and non-finite destination")
	check(session.get_cable_npc_decision(1)==receipt,"direct invalid setters cannot retire current valid goal")
	check(rig.bodies()[0].get_rid()==body,"same native body")
	check(bench.pilot_instance(1),"ordinary manual retake")
	check(session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,target),"manual owner excludes further external goals")
	print("CABLE_GOAL_BOUNDS extent=",extent," manual_generation=",initial.generation," -> ",after_bad.generation," valid_target=",target," lease=",before.lease_remaining," -> ",after.lease_remaining," direct_rejects=",rejects)
	panel.hide()
