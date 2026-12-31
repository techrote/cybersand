extends "res://tests/test_cableworks_play.gd"

var goal:=Vector2(48,219)
var stable:=0
var longest:=0
var hooked:=false
var spent_jet:=false
var damage:=false
var removed:=0
var rid:RID
var same_body:=true
var kept_goal:=true
var nearest:=INF
var observed_release:=false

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
	await until(func()->bool:return turn>=850 or not controller.active(),"native Sidejet deck traversal",120000)
	controller.turn_finished.disconnect(sample)
	check(same_body and kept_goal and controller.active(),"actual actor and goal retained")
	check(hooked and spent_jet,"ordinary live hook and Sidejet pulse used")
	if "--deck-cut" in OS.get_cmdline_user_args():check(damage and removed==302 and stable>=24,"real matched blast and physically stable goal")
	else:check(observed_release and stable>=24 and float(rig.observation().cable.reserve)>2.95,"live observed release, stable goal and recharged reserve")
	print("SIDEJET END ",turn," pose=",rig.centre()," nearest=",nearest," stable=",stable," longest=",longest," jet=",spent_jet," hooked=",hooked," damage=",removed)
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty() and not session.set_cable_npc_goal(1,goal),"manual retake excludes autonomous goal")

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var p:Vector2=v.position
	hooked=hooked or bool(v.rope_attached)
	observed_release=observed_release or rec.get("reason","")=="sidejet follows observed deck"
	spent_jet=spent_jet or float(v.cable.get("reserve",3))<2.9
	same_body=same_body and rig.bodies()[0].get_rid()==rid
	kept_goal=kept_goal and rec.get("target",goal)==goal
	nearest=minf(nearest,p.distance_to(goal))
	if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(goal)<9 and Vector2(v.velocity).length()<8:stable+=1
	else:stable=0
	longest=maxi(longest,stable)
	if turn==90 and "--deck-cut" in OS.get_cmdline_user_args() and hooked:
		bench.breakable.radius=12
		damage=bench.breakable.blast(Vector2i(108,200))
		removed=int(controller.last_action.get("removed_cells",0))
		print("SIDEJET CUT ",removed)
	if turn%30==0:print("SIDEJET t",turn," pose=",p," vel=",v.velocity," ground=",v.grounded," hook=",v.anchor," payout=",v.cable.payout," reserve=",v.cable.reserve," rec=",rec," landing=",rig.cable_npc_landing(goal))
