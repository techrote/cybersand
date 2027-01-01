extends "res://tests/test_cableworks_play.gd"

var goal := Vector2.ZERO
var start := Vector2.ZERO
var best := INF
var rise := 0.0
var planted := 0
var burst := false
var claw := false
var struck := false
var phases: Array[String] = []
var low_reserve := 3.0
var goal_lower := false
var stable := 0
var longest := 0
var throat := "--throat" in OS.get_cmdline_user_args()

func exercise() -> void:
	if not check(rig.rig_id == &"cw_trihex", "trihex in actual Workbench"): return
	start = rig.centre()
	goal = start + Vector2(-20,-27)
	var config: Dictionary = session.workbench_configuration(1)
	config.source = "policy"
	config.policy = "external"
	config.decision_ticks = 3
	check(session.set_workbench_control(1,config),"external policy lease")
	check(session.set_cable_npc_goal(1,goal),"goal assigned")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= 180 or not controller.active(),"actual policy drive",90000)
	controller.turn_finished.disconnect(sample)
	check(controller.active() and rig.fault.is_empty(),"finite native articulated motion")
	check(planted >= 2 and burst and low_reserve < 2.9,"contact-dependent jump spends finite native reserve")
	check(best < start.distance_to(goal)-8.0,"actual progress toward elevated goal")
	if throat: check(struck and "scrabble" in phases and claw,"actual obstruction response with native claw impulse")
	print("TRIHEX NPC throat=",throat," start=",start," goal=",goal," best=",best," rise=",rise," reserve=",low_reserve," phases=",phases," claw=",claw," struck=",struck)
	goal_lower = true
	goal = Vector2(105 if throat else 130,219)
	check(session.set_cable_npc_goal(1,goal),"retarget to real lower deck")
	controller.turn_finished.connect(sample)
	await until(func() -> bool: return turn >= 360 or not controller.active(),"actual retarget",90000)
	controller.turn_finished.disconnect(sample)
	check(stable >= 24,"retarget settles on local deck for 24 turns through endpoint")
	print("TRIHEX NPC retarget ",goal," longest=",longest," final_stable=",stable)
	config.source="human"
	check(session.set_workbench_control(1,config),"manual retake")
	check(session.get_cable_npc_decision(1).is_empty(),"no lease receipt under manual")

func sample() -> void:
	turn+=1
	var view: Dictionary=rig.observation()
	var state: Dictionary=view.player_movement
	var pos: Vector2=view.position
	if goal_lower:
		if int(state.feet)>=2 and int(state.claw)<0 and not bool(view.rope_attached) and pos.distance_to(goal)<9.0 and Vector2(view.velocity).length()<5.0:
			stable += 1
			longest = maxi(longest,stable)
		else: stable=0
	best=minf(best,pos.distance_to(goal))
	rise=maxf(rise,start.y-pos.y)
	planted=maxi(planted,int(state.feet))
	low_reserve=minf(low_reserve,float(state.reserve))
	burst=burst or float(state.thrust)>0.0
	claw=claw or (int(state.claw)>=0 and Vector2(state.grip_impulse).length()>0.001)
	struck=struck or bool(state.struck)
	if not state.phase in phases: phases.append(state.phase)
	if turn%12==0: print("TRIHEX NPC ",turn," ",pos," ",state.phase," feet=",state.feet," claw=",state.claw," reserve=",state.reserve," decision=",session.get_cable_npc_decision(1))
