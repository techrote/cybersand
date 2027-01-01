extends "res://tests/test_cableworks_play.gd"

var goal := Vector2(228,270)
var damage_turn := -1
var replan := -1
var removed := 0
var stable := 0
var stable_target := Vector2.INF
var alternate_footing := false
var unsupported_brace := false
var actual_hook := false

func exercise() -> void:
	if not check(rig.rig_id==&"cw_winchbug","actual Winchbug"): return
	var config:Dictionary=session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config),"external grant")
	check(session.set_cable_npc_goal(1,goal),"original lower-deck goal")
	controller.turn_finished.connect(sample)
	if host.paused:bench.toggle_pause()
	await until(func()->bool:return turn>=800 or not controller.active(),"Winchbug real deck damage and recovery",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and rig.fault.is_empty(),"native actor stays active")
	check(actual_hook and damage_turn>0 and removed>0,"normal rope and actual live terrain removal")
	check(replan>damage_turn and replan<=damage_turn+24,"promptly selected different support")
	check(stable>=24 and stable_target.distance_to(goal)>=13.0 and alternate_footing,"physically settled on another verified deck")
	check(not unsupported_brace,"never braces without contact")
	config.source="human"
	check(session.set_workbench_control(1,config) and session.get_cable_npc_decision(1).is_empty(),"manual retake retires goal")
	print("WINCH DYNAMIC damage=",damage_turn," replan=",replan," removed=",removed," stable=",stable," alternate=",stable_target," final=",rig.centre())

func sample() -> void:
	turn+=1
	var v:Dictionary=rig.observation()
	var p:Vector2=v.position
	var rec:Dictionary=session.get_cable_npc_decision(1)
	var target:Vector2=rec.get("target",goal)
	actual_hook=actual_hook or bool(v.rope_attached)
	unsupported_brace=unsupported_brace or (bool(v.cable.braced) and not bool(v.grounded))
	if damage_turn<0 and target==goal and p.y>238 and p.y<267 and absf(p.x-goal.x)<46 and not bool(v.grounded) and Vector2(v.velocity).y>15:
		var landing:Dictionary=rig.cable_npc_landing(goal)
		if not landing.is_empty() and not landing.has("alternate") and absf(float(landing.floor_y)-284.0)<1:
			damage_turn=turn
			bench.breakable.radius=10
			check(bench.breakable.blast(Vector2i(228,289)),"blast observed genuine nominal floor during descent")
			removed=int(controller.last_action.get("removed_cells",0))
			print("WINCH DYNAMIC BLAST t",turn," pos=",p," floor=",landing," removed=",removed)
	if damage_turn>0 and target!=goal and target.is_finite():
		if replan<0:replan=turn
		if bool(v.grounded) and not bool(v.rope_attached) and p.distance_to(target)<9 and Vector2(v.velocity).length()<=8:
			if stable_target!=target:stable=0
			stable_target=target
			stable+=1
			var local:Dictionary=rig.cable_npc_landing(goal)
			alternate_footing=not local.is_empty() and local.get("alternate",goal)==target and absf(float(local.floor_y)-284.0)<1
		else:stable=0
	else:stable=0
	if turn%30==0:print("WINCH DYNAMIC t",turn," pos=",p," velocity=",v.velocity," ground=",v.grounded," payout=",v.cable.payout," stable=",stable," record=",rec)
