extends "res://tests/test_cableworks_play.gd"

var mirror := "--cable-npc-mirror" in OS.get_cmdline_user_args()
var original := "--trihex-original-stage" in OS.get_cmdline_user_args()
var high_goal := Vector2(94,187) if original else Vector2(98,192)
var stable_goal := Vector2(90,187) if original else Vector2(94,192)
var goal := Vector2(1024-high_goal.x,high_goal.y) if mirror else high_goal
var stable := 0
var initial_stable := 0
var lowest := INF
var min_reserve := 3.0
var staged := false
var transfer := false
var waypoint_separate := true
var shoulder_matches := true
var damage := "--stage-damage" in OS.get_cmdline_user_args()
var damaged := false
var invalidated := false
var removed := 0
var retargeted := false
var stale_stage := false
var saw_transfer_after_damage := false

func exercise() -> void:
	if not check(rig.rig_id == &"cw_trihex", "Trihex model"): return
	var config: Dictionary = session.workbench_configuration(1)
	config.source = "policy"
	config.policy = "external"
	config.decision_ticks = 6 if "--six-ticks" in OS.get_cmdline_user_args() else 3
	check(session.set_workbench_control(1,config),"external policy lease")
	check(session.set_cable_npc_goal(1,goal),"supported goal assigned")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	await until(func()->bool:return turn>=600 or not controller.active(),"native staged arrival or damage",120000)
	controller.turn_finished.disconnect(sample)
	check(staged and shoulder_matches,"actual approach selects appropriate forward shoulder lift")
	check(staged and waypoint_separate,"typed airborne waypoint never replaces public landing goal")
	if damage:
		check(damaged and removed>0 and invalidated and not saw_transfer_after_damage,"real lost support invalidates stage before lateral burst")
		check(retargeted and stable>=24,"normal lower goal recovery after stage invalidation")
	else:
		check(transfer and min_reserve<=1.1 and lowest<(191 if original else 196),"observed two-dose vertical and lateral movement")
		check(initial_stable>=24,"actual elevated floor arrival stable before retarget")
		check(retargeted and stable>=24,"normal supported retarget remains stable")
	check(not stale_stage,"retarget retires staging record")
	print("TRIHEX STAGED damage=",damage," initial_stable=",initial_stable," stable=",stable," highest=",lowest," min_reserve=",min_reserve," removed=",removed," invalidated=",invalidated," pose=",rig.centre())
	config.source="human"
	check(session.set_workbench_control(1,config),"manual retake")
	check(session.get_cable_npc_decision(1).is_empty(),"manual clears policy receipt")

func sample() -> void:
	turn+=1
	var v: Dictionary = rig.observation()
	var p: Vector2 = v.position
	var m: Dictionary = v.player_movement
	var rec: Dictionary = session.get_cable_npc_decision(1)
	var stage: Dictionary = rec.get("air_stage",{})
	if not retargeted:
		if stage.get("phase","")=="lift":
			staged=true
			shoulder_matches=shoulder_matches and absf(float(stage.get("lift_drive",0.0))-(0.12 if original else 0.30))<0.001
			waypoint_separate=waypoint_separate and stage.get("kind","")=="airborne_waypoint" and Vector2(stage.waypoint).is_finite() and stage.waypoint!=goal and rec.target==goal
			if damage and not damaged and m.phase=="burst":
				damaged=true
				bench.breakable.radius=10
				check(bench.breakable.blast(Vector2i(94,199) if original else Vector2i(98,204)),"ordinary Breakable blast during actual lift")
				removed=int(controller.last_action.get("removed_cells",0))
				print("TRIHEX STAGE BLAST t",turn," from ",p," velocity=",v.velocity," removed=",removed)
		if stage.get("phase","")=="transfer":
			transfer=true
			if damaged: saw_transfer_after_damage=true
		if damaged and rec.get("reason","")=="trihex staged support changed":
			invalidated=true
			goal=Vector2(56 if original else 64,219)
			retarget()
		lowest=minf(lowest,p.y)
		min_reserve=minf(min_reserve,float(m.reserve))
	elif not stage.is_empty(): stale_stage=true
	var goal_floor := 230.0 if damage else (197.0 if original else 202.0)
	if int(m.feet)>=2 and int(m.claw)<0 and not bool(v.rope_attached) and p.distance_to(goal)<9 and p.y<goal_floor and Vector2(v.velocity).length()<5:
		stable+=1
	else:stable=0
	if not damage and not retargeted and stable>=64:
		initial_stable=stable
		goal=Vector2(1024-stable_goal.x,stable_goal.y) if mirror else stable_goal
		retarget()
	if turn%30==0:print("TRIHEX STAGE ",turn," pose=",p," feet=",m.feet," phase=",m.phase," reserve=",m.reserve," rec=",rec)

func retarget() -> void:
	retargeted=true
	stable=0
	check(session.set_cable_npc_goal(1,goal),"new supported goal")
	check(session.get_cable_npc_decision(1).is_empty(),"retarget clears prior air-stage decision")
