extends "res://tests/test_cableworks_play.gd"

# A stopped external controller deliberately retains a destination. It should
# be possible to discard that pending game goal without enabling movement.
var panel:Window
var send:Button
var clear:Button
var target:=Vector2(58,219)
var body:RID
var stopped:Dictionary
var first_resume:Dictionary
var before_second:Dictionary
var after_discard:Dictionary
var at_reenable:Dictionary
var final_before_send:Dictionary
var retained_note:=false
var discarded:=false
var disabled_first:=false
var disabled_second:=false
var neutral_after:=true
var same_body:=true
var stop_pos:=Vector2.INF
var idle_pos:=Vector2.INF
var fresh_end:=Dictionary()

func exercise()->void:
	if not check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","native Rapier"):return
	bench.select_instance(1)
	bench.open_actor_composition()
	panel=bench._actor_panel
	if not check(is_instance_valid(panel),"ordinary mounted authoring panel"):return
	panel.tabs.current_tab=1
	for b:Node in panel.find_children("*","Button",true,false):
		if b.text=="Send Cable NPC":send=b
		if b.text=="Cancel Cable goal":clear=b
	if not check(is_instance_valid(send) and is_instance_valid(clear),"ordinary goal actions exist"):return
	body=rig.bodies()[0].get_rid()
	panel._cable_goal_x.value=target.x
	panel._cable_goal_y.value=target.y
	send.pressed.emit()
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=430 or not controller.active(),"stop/resume then stop/discard/re-enable",120000)
	controller.turn_finished.disconnect(sample)
	check(disabled_first and disabled_second,"ordinary Decisions enabled control really stops same policy")
	check(int(first_resume.get("accepted",-1))>int(stopped.get("accepted",-1)),"retained first stop resumes ordinary decisions")
	check(retained_note,"stopped goal identified as retained in actual panel")
	check(discarded,"ordinary Cancel available while policy stopped")
	check(after_discard.get("enabled",true)==false and after_discard.get("source","")=="policy" and after_discard.get("policy","")=="external" and int(after_discard.get("generation",-1))==int(before_second.get("generation",-5))+1,"discard changes only stopped goal and fences once")
	check(neutral_after and int(final_before_send.get("accepted",-1))==int(at_reenable.get("accepted",-2)),"re-enabled discarded destination issues no new decisions")
	check(stop_pos.distance_to(idle_pos)<12.0,"re-enable after discard keeps the coasting/resting actor local")
	check(int(fresh_end.get("accepted",-1))>int(final_before_send.get("accepted",-1)) and session.get_cable_npc_decision(1).get("requested_goal",Vector2.INF)==Vector2(200,219),"only fresh destination resumes current local decisions")
	check(same_body and rig.fault.is_empty() and controller.active(),"same native RID, no session fault")
	print("CABLE_STOPPED_GOAL before=",before_second.get("accepted",-1)," discard=",discarded," note=",retained_note," reenable=",at_reenable.get("accepted",-1)," final=",final_before_send.get("accepted",-1)," stop_pos=",stop_pos," idle_pos=",idle_pos," fresh=",fresh_end.get("accepted",-1))
	panel.hide()

func sample()->void:
	turn+=1
	same_body=same_body and rig.bodies()[0].get_rid()==body
	if turn==70:
		panel.enabled.button_pressed=false
		stopped=session.workbench_control(1)
		disabled_first=not stopped.enabled and stopped.source=="policy" and stopped.lease_remaining==0
	if turn==110:panel.enabled.button_pressed=true
	if turn==160:
		first_resume=session.workbench_control(1)
		panel.enabled.button_pressed=false
		before_second=session.workbench_control(1)
		disabled_second=not before_second.enabled and before_second.source=="policy" and before_second.lease_remaining==0
	if turn==235:
		panel.refresh(true)
		retained_note=panel._cable_goal_note.text.begins_with("Controller stopped")
		discarded=not clear.disabled
		if discarded:clear.pressed.emit()
		after_discard=session.workbench_control(1)
		if discarded:
			check(clear.disabled and session.get_cable_npc_decision(1).is_empty(),"discarded stopped goal disappears")
			check(not session.clear_cable_npc_goal(1) and session.workbench_control(1).generation==after_discard.generation,"repeat stopped discard is a no-op")
	if turn==260:
		stop_pos=rig.centre()
		panel.enabled.button_pressed=true
		at_reenable=session.workbench_control(1)
	if turn>260 and turn<=360:
		neutral_after=neutral_after and session.workbench_control(1).lease_remaining==0 and session.get_cable_npc_decision(1).is_empty()
	if turn==360:
		idle_pos=rig.centre()
		final_before_send=session.workbench_control(1)
		panel._cable_goal_x.value=200
		panel._cable_goal_y.value=219
		send.pressed.emit()
	if turn==430:fresh_end=session.workbench_control(1)
	if turn%60==0:print("CABLE_STOPPED_TURN ",turn," ",rig.centre()," enabled=",session.workbench_control(1).enabled," accepted=",session.workbench_control(1).accepted," lease=",session.workbench_control(1).lease_remaining)
