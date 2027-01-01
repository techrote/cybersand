extends "res://tests/test_cableworks_play.gd"
# Actual native input policy at the ordinary authored apprentice-hoist deck.
var goal:=Vector2(58,219)
var body: RID
var walked:=0
var attached_ticks:=0
var stable:=0
var kept:=true
var first_pos:=Vector2.INF
var last_walk:=Vector2.INF

func exercise()->void:
	if not check(rig.rig_id==&"cw_pure","actual Pure Rope"):return
	body=rig.bodies()[0].get_rid()
	if host.paused:bench.toggle_pause()
	if not await until(func()->bool:return bool(rig.observation().get("grounded",false)),"settle on authored deck before goal",30000):return
	var config: Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"ordinary distant requested goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=540 or not controller.active(),"pure walks across distant static deck",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and kept and rig.bodies()[0].get_rid()==body,"same native actor and goal")
	check(walked>=24 and first_pos.is_finite() and last_walk.is_finite() and first_pos.x-last_walk.x>24.0,"meaningful actual foot approach before local goal")
	check(stable>=24,"physically settled at requested goal")
	print("PURE WALK ",turn," walk=",walked," first=",first_pos," last=",last_walk," hooks=",attached_ticks," final=",rig.centre()," stable=",stable)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual lease restores ordinary pilot")

func sample()->void:
	turn+=1
	var v: Dictionary=rig.observation()
	var receipt: Dictionary=session.get_cable_npc_decision(1)
	kept=kept and receipt.get("target",goal)==goal
	if bool(v.rope_attached):attached_ticks+=1
	if receipt.get("reason","")=="pure walks on observed deck":
		if bool(v.grounded) and not bool(v.rope_attached):
			walked+=1
			if not first_pos.is_finite():first_pos=v.position
			last_walk=v.position
	if bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(goal)<9.0 and Vector2(v.velocity).length()<8:stable+=1
	else:stable=0
	if turn%30==0:print("PURE WALK STEP ",turn," ",v.position," ground=",v.grounded," hook=",v.rope_attached," receipt=",receipt)
