extends "res://tests/test_cableworks_npc_sidejet_deck.gd"

var first_yield:=0
var wait_ticks:=0
var release_after_yield:=true
var first_pos:=Vector2.ZERO
var final_grounded:=0

func exercise()->void:
	if not check(rig.rig_id==&"cw_sidejet","actual Sidejet"):return
	rid=rig.bodies()[0].get_rid()
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"external goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=280 or not controller.active(),"falling shelf local avoidance",120000)
	controller.turn_finished.disconnect(sample)
	check(same_body and kept_goal and controller.active(),"actual actor and goal retained")
	check(hooked and spent_jet,"ordinary live hook and Sidejet pulse used")
	check(damage and removed==302 and first_yield>60 and first_yield<90,"actual shelf cut and pre-contact yield")
	check(wait_ticks>=24 and release_after_yield and final_grounded>=24 and rig.centre().x>first_pos.x+12.0,"retreat onto supported deck and wait without rehooking")
	print("SIDEJET SHELF ",turn," yield=",first_yield," origin=",first_pos," final=",rig.centre()," wait=",wait_ticks," grounded=",final_grounded," removed=",removed," completed_goal=",stable>=24)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake excludes autonomous goal")

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	hooked=hooked or bool(v.rope_attached)
	spent_jet=spent_jet or float(v.cable.get("reserve",3))<2.9
	same_body=same_body and rig.bodies()[0].get_rid()==rid
	kept_goal=kept_goal and rec.get("target",goal)==goal
	if turn==60 and hooked:
		bench.breakable.radius=12
		damage=bench.breakable.blast(Vector2i(108,200))
		removed=int(controller.last_action.get("removed_cells",0))
	var reason:String=rec.get("reason","")
	if reason=="sidejet yields to falling shelf" and first_yield==0:
		first_yield=turn
		first_pos=p
	if first_yield!=0 and turn>first_yield+3:release_after_yield=release_after_yield and not bool(v.rope_attached)
	if reason=="sidejet waits beside material shelf":wait_ticks+=1
	if bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.velocity).length()<8:final_grounded+=1
	else:final_grounded=0
	if bool(v.grounded) and p.distance_to(goal)<9 and Vector2(v.velocity).length()<8:stable+=1
	else:stable=0
