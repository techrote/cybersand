extends "res://tests/test_cableworks_play.gd"

var goal := Vector2(160,219)
var stable := 0
var damaged := false
var damage_turn := -1
var observed := false
var alternate := Vector2.INF
var final_alternate := Vector2.INF
var retargeted := false
var rep_seen := -1
var crossing := false
var clearing_seen := false
var edit_removed := 0
var stable_target := Vector2.INF

func exercise() -> void:
	if not check(rig.rig_id == &"cw_hauler","Hauler uses native pilot"): return
	var config: Dictionary = session.workbench_configuration(1)
	config.source="policy"
	config.policy="external"
	config.decision_ticks=3
	check(session.set_workbench_control(1,config),"external policy lease")
	check(session.set_cable_npc_goal(1,goal),"initial local goal")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	if not await until(func() -> bool: return turn >=120 or not controller.active(),"first deck",120000): return
	check(stable >=24,"initial deck settled")
	goal=Vector2(228,270)
	check(session.set_cable_npc_goal(1,goal),"retarget intact lower deck")
	retargeted=true
	stable=0
	await until(func() -> bool: return turn>=970 or not controller.active(),"live deck loss recovery",120000)
	controller.turn_finished.disconnect(sample)
	check(controller.active(),"native controller stays active")
	check(observed and damaged and edit_removed > 0,"destroyed genuinely observed landing in motion")
	check(rep_seen>damage_turn and rep_seen<=damage_turn+24,"later policy promptly saw a different support")
	check(crossing and final_alternate.is_finite() and final_alternate.distance_to(goal)>=13.0 and stable>=24,"settled on different live support")
	print("DYNAMIC LANDING damage=",damage_turn," replan=",rep_seen," alternate=",alternate," final=",final_alternate," stable=",stable," clearing_seen=",clearing_seen," edit_removed=",edit_removed)
	config.source="human"
	check(session.set_workbench_control(1,config),"manual retake")
	check(session.get_cable_npc_decision(1).is_empty(),"manual removes NPC receipt")

func sample() -> void:
	turn+=1
	var view: Dictionary=rig.observation()
	var receipt: Dictionary=session.get_cable_npc_decision(1)
	var target: Vector2=receipt.get("target",goal)
	var pos: Vector2=view.position
	if not damaged and retargeted and target == goal and pos.y>226 and pos.y<258 and absf(pos.x-goal.x)<18 and Vector2(view.velocity).y>18 and not bool(view.grounded) and str(receipt.get("reason","")).contains("hauler lowers"):
		var landing: Dictionary=rig.cable_npc_landing(goal)
		observed=not landing.is_empty() and not landing.has("alternate") and absf(float(landing.floor_y)-284.0)<1
		if observed:
			damaged=true
			damage_turn=turn
			bench.breakable.radius=10
			check(bench.breakable.blast(Vector2i(228,289)),"ordinary live Breakable blast accepted")
			edit_removed=int(controller.last_action.get("removed_cells",0))
			print("DYNAMIC BLAST t",turn," from ",pos," vel=",view.velocity," previous landing=",landing," removed=",edit_removed," native_tick=",controller.last_action.get("installation",{}).get("native_tick",-1))
	if damaged and target != goal and target.is_finite():
		alternate=target
		if rep_seen<0: rep_seen=turn
	if damaged and pos.y>245 and pos.x>180: crossing=true
	if damaged and receipt.get("reason","") == "hauler clears obstructed alternate": clearing_seen=true
	if bool(view.grounded) and not bool(view.rope_attached) and pos.distance_to(target)<9.0 and Vector2(view.velocity).length()<=8.0:
		if stable_target != target: stable=0
		stable_target=target
		stable+=1
		if damaged and target !=goal: final_alternate=target
	else:
		stable=0
		final_alternate=Vector2.INF
	if turn%30==0: print("DYNAMIC ",turn," ",pos," vel=",view.velocity," hook=",view.rope_attached," ground=",view.grounded," payout=",view.cable.payout," receipt=",receipt)
