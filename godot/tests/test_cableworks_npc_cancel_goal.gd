extends "res://tests/test_cableworks_play.gd"

# Actual authored Workbench movement, cancel the inspected destination without
# taking over its pilot, coast without further policy decisions, then resend.
var panel:Window
var send:Button
var clear:Button
var target:=Vector2(58,219)
var body:RID
var before:Dictionary
var cancelled:Dictionary
var resumed:Dictionary
var at_cancel:=Vector2.INF
var at_resume:=Vector2.INF
var coast_speed:=INF
var stable:=0
var best_stable:=0
var no_lease:=true
var no_receipt:=true
var same_body:=true

func exercise()->void:
	if not check(PhysicsServer2D.get_class()=="RapierPhysicsServer2D","native Rapier"):return
	bench.select_instance(1)
	bench.open_actor_composition()
	panel=bench._actor_panel
	if not check(is_instance_valid(panel),"actual authoring panel"):return
	panel.tabs.current_tab=1
	for b:Node in panel.find_children("*","Button",true,false):
		if b.text=="Send Cable NPC":send=b
		if b.text=="Cancel Cable goal":clear=b
	if not check(is_instance_valid(send),"ordinary send control"):return
	body=rig.bodies()[0].get_rid()
	if is_instance_valid(clear):
		check(clear.disabled,"manual actor has no active goal to cancel")
		var human:Dictionary=session.workbench_control(1)
		check(not session.clear_cable_npc_goal(1) and session.workbench_control(1).generation==human.generation,"inactive manual control remains untouched")
	panel._cable_goal_x.value=target.x
	panel._cable_goal_y.value=target.y
	send.pressed.emit()
	check(session.workbench_control(1).source=="policy" and bench.pilot_id()!=1,"send grants ordinary policy")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=820 or not controller.active(),"move, stop, and resume from same body",120000)
	controller.turn_finished.disconnect(sample)
	check(is_instance_valid(clear),"cancel goal UI available")
	check(not before.is_empty() and int(before.accepted)>0 and at_cancel.x<130.0,"real moving policy before cancel")
	if is_instance_valid(clear):
		check(cancelled.source=="policy" and cancelled.policy=="external" and cancelled.enabled and int(cancelled.generation)==int(before.generation)+1 and int(cancelled.lease_remaining)==0,"cancel neutralizes lease without changing configured owner")
		check(no_receipt and no_lease and int(resumed.accepted)==int(cancelled.accepted),"no new decisions during cancelled physical coast")
		check(at_cancel.distance_to(at_resume)<28.0 and coast_speed<5.0,"same live body coast settles, not driven to retired goal")
		check(best_stable>=30,"ordinary resubmission physically settles on requested destination")
	else:
		check(false,"old panel has no goal cancellation without switching owner")
	check(same_body and rig.fault.is_empty() and controller.active(),"same native actor through cancel and resume")
	if is_instance_valid(clear):
		check(session.get_cable_npc_decision(1).get("requested_goal",Vector2.INF)==target,"same goal can be sent as fresh journey")
		check(bench.pilot_instance(1) and session.get_cable_npc_decision(1).is_empty(),"normal manual retake still authoritative")
		print("CABLE_CANCEL_FINAL cancelled_gen=",cancelled.generation," accepted=",cancelled.accepted," resumed_accepted=",resumed.accepted," coast_speed=",coast_speed," stable=",best_stable)
	print("CABLE_CANCEL_PHYSICAL before=",at_cancel," after=",at_resume," final=",rig.centre()," stable=",best_stable," clear=",is_instance_valid(clear))
	panel.hide()

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	same_body=same_body and rig.bodies()[0].get_rid()==body
	if turn==120:
		at_cancel=v.position
		before=session.workbench_control(1)
		if is_instance_valid(clear):
			panel.refresh(true)
			check(not clear.disabled,"active goal can be cancelled while running")
			clear.pressed.emit()
			cancelled=session.workbench_control(1)
			check(clear.disabled,"retired goal disables cancel button")
			check(not session.clear_cable_npc_goal(1) and session.workbench_control(1).generation==cancelled.generation,"repeat cancel does not revoke another generation")
	if turn>120 and turn<300 and is_instance_valid(clear):
		no_lease=no_lease and int(session.workbench_control(1).lease_remaining)==0
		no_receipt=no_receipt and session.get_cable_npc_decision(1).is_empty()
	if turn==300:
		at_resume=v.position
		coast_speed=Vector2(v.velocity).length()
		resumed=session.workbench_control(1)
		if is_instance_valid(clear):
			send.pressed.emit()
			check(not clear.disabled,"fresh same target enables cancel control")
	if turn>300:
		if bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(target)<9.0 and Vector2(v.velocity).length()<4.0:stable+=1
		else:stable=0
		best_stable=maxi(best_stable,stable)
	if turn%60==0:print("CABLE_CANCEL_TURN ",turn," ",v.position," speed=",Vector2(v.velocity).length()," lease=",session.workbench_control(1).lease_remaining," receipt=",session.get_cable_npc_decision(1).get("reason","none"))
