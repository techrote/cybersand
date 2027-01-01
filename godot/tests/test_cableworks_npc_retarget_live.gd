extends "res://tests/test_cableworks_play.gd"

var goal:=Vector2(48,219)
var second:=Vector2(145,219)
var first_rid:RID
var switched:=false
var switch_tick:=-1
var first_retreat_tick:=-1
var stable:=0
var max_error_after_arrival:=0.0
var min_x:=INF
var body_kept:=true
var target_kept:=true
var config:Dictionary

func exercise()->void:
	if not check(rig.rig_id==&"cw_pure","actual native Pure Rope"):return
	first_rid=rig.bodies()[0].get_rid()
	config=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config) and session.set_cable_npc_goal(1,goal),"grant real walking goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=1600 or not controller.active(),"native live retarget",120000)
	controller.turn_finished.disconnect(sample)
	check(switched and first_retreat_tick>=switch_tick and first_retreat_tick<=switch_tick+9,"new live goal starts within ordinary policy cadence")
	check(max_error_after_arrival<9.0,"sustained post-arrival positional hold")
	check(stable>=24 and body_kept and target_kept and controller.active(),"original native actor settles at new destination")
	print("RETARGET RESULT switch=",switch_tick," new=",first_retreat_tick," stable=",stable," min_x=",min_x," max_error=",max_error_after_arrival," end=",rig.centre())
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"manual retake clears goal")

func sample()->void:
	turn+=1
	var v:Dictionary=rig.observation()
	var r:Dictionary=session.get_cable_npc_decision(1)
	body_kept=body_kept and rig.bodies()[0].get_rid()==first_rid
	min_x=minf(min_x,Vector2(v.position).x)
	if not switched and bool(v.grounded) and Vector2(v.position).x<115 and Vector2(v.velocity).x<-4:
		switched=session.set_cable_npc_goal(1,second)
		switch_tick=turn
		check(switched,"retarget the already travelling native actor")
	if switched:
		if r.get("target",Vector2.INF)==second and first_retreat_tick<0:first_retreat_tick=turn
		if turn>switch_tick+9:target_kept=target_kept and r.get("target",second)==second
		if bool(v.grounded) and not bool(v.rope_attached) and Vector2(v.position).distance_to(second)<9 and Vector2(v.velocity).length()<4:stable+=1
		else:stable=0
	if turn>600:max_error_after_arrival=maxf(max_error_after_arrival,Vector2(v.position).distance_to(second))
	if turn%60==0:print("RETARGET ",turn," ",v.position," ",v.velocity," ",r)
