extends "res://tests/test_cableworks_play.gd"

# Actual ordinary game Workbench panel button and live lease, no route replay.
func exercise() -> void:
	bench.select_instance(1)
	bench.open_actor_composition()
	var panel: Window = bench._actor_panel
	if not check(is_instance_valid(panel),"real panel mounted"): return
	panel.tabs.current_tab = 1
	var send: Button
	for button: Node in panel.find_children("*","Button",true,false):
		if button.text == "Send Cable NPC": send = button
	if not check(is_instance_valid(send),"real goal button mounted"): return
	var target: Vector2 = rig.centre() + Vector2(48,-16)
	panel._cable_goal_x.value = target.x
	panel._cable_goal_y.value = target.y
	target = Vector2(panel._cable_goal_x.value,panel._cable_goal_y.value)
	send.pressed.emit()
	var first: Dictionary = session.workbench_control(1)
	check(first.source=="policy" and first.policy=="external" and first.enabled,"explicit first Send owns ordinary external goal")
	check(bench.pilot_id()!=1,"explicit Send relinquishes that pilot only")
	if host.paused: bench.toggle_pause()
	if not await until(func() -> bool: return int(session.workbench_control(1).lease_remaining)>0 and not session.get_cable_npc_decision(1).is_empty(),"live ordinary goal decision",12000):return
	panel.refresh(true)
	var before: Dictionary = session.workbench_control(1)
	var decision: Dictionary = session.get_cable_npc_decision(1)
	var body: RID = rig.bodies()[0].get_rid()
	send.pressed.emit()
	var after: Dictionary = session.workbench_control(1)
	check(after.generation==before.generation,"same goal UI refresh retains input generation")
	check(after.lease_remaining==before.lease_remaining and after.last_sequence==before.last_sequence,"same goal UI refresh retains live lease and sequence")
	check(session.get_cable_npc_decision(1)==decision,"same goal UI refresh retains decision receipt")
	check(rig.bodies()[0].get_rid()==body,"same actual native body")
	panel._cable_goal_x.value = target.x+8
	send.pressed.emit()
	var changed: Dictionary = session.workbench_control(1)
	check(changed.generation==before.generation and changed.lease_remaining==before.lease_remaining,"new destination does not reassign same live controller")
	check(session.get_cable_npc_decision(1).is_empty(),"new destination retires old goal receipt pending next decision")
	check(await until(func() -> bool: return not session.get_cable_npc_decision(1).is_empty(),"new goal observed",12000),"new goal obtains ordinary decision")
	check(bench.pilot_instance(1),"manual pilot takeover remains authoritative")
	var manual: Dictionary=session.workbench_control(1)
	check(manual.source=="human" and manual.generation>before.generation,"real manual handoff revokes generation")
	check(session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,target),"manual owner excludes old goal")
	print("CABLE PANEL REFRESH generation ",before.generation," -> ",after.generation," -> ",changed.generation," manual ",manual.generation,", lease ",before.lease_remaining," -> ",after.lease_remaining," -> ",changed.lease_remaining)
	panel.hide()

