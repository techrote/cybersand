extends "res://tests/test_cableworks_play.gd"

var goal := Vector2(160,219)
var stale := 0
var stable := 0
var recovering := false
var alternate := Vector2.INF
var crossing := false
var missing := "--missing-landing" in OS.get_cmdline_user_args()
var serial := 0
var short_release := false
var retarget_turn := 1800 if "--late-retarget" in OS.get_cmdline_user_args() else 120

func exercise() -> void:
	if not check(rig.rig_id == &"cw_hauler", "Hauler in actual Workbench"): return
	var config: Dictionary = session.workbench_configuration(1)
	config.source = "policy"
	config.policy = "external"
	config.decision_ticks = 3
	check(session.set_workbench_control(1,config),"external policy lease")
	check(session.set_cable_npc_goal(1,goal),"initial local goal")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	await until(func() -> bool: return turn >= retarget_turn or not controller.active(),"initial goal",120000)
	check(stable >= 24,"initial deck settled")
	goal=Vector2(228,270)
	check(session.set_cable_npc_goal(1,goal),"retarget lower deck")
	stable=0
	await until(func() -> bool: return turn >= retarget_turn + 520 or not controller.active(),"lower deck recovery",90000)
	controller.turn_finished.disconnect(sample)
	check(controller.active(),"finite native motion")
	check(recovering and crossing,"uses live shaft and reaches lower level")
	check(stable>=24,"supported lower landing settled through endpoint")
	if missing: check(alternate.is_finite() and alternate.distance_to(goal)>=13.0,"missing deck selects genuinely different support")
	print("HAULER RECOVERY stable=",stable," stale=",stale," recovering=",recovering," alternate=",alternate," crossing=",crossing," rope_events=",serial," short_release=",short_release)
	config.source="human"
	check(session.set_workbench_control(1,config),"manual takeover")
	check(session.get_cable_npc_decision(1).is_empty(),"manual clears policy receipt")

func sample() -> void:
	turn+=1
	var view: Dictionary=rig.observation()
	var receipt: Dictionary=session.get_cable_npc_decision(1)
	var target: Vector2=receipt.get("target",goal)
	var pos: Vector2=view.position
	if bool(view.grounded) and not bool(view.rope_attached) and pos.distance_to(target)<9.0 and Vector2(view.velocity).length()<=8.0:
		stable += 1
	else: stable=0
	if turn>retarget_turn:
		if target != goal: alternate=target
		if bool(view.rope_attached) and Vector2(view.velocity).length()<5.0 and pos.distance_to(goal)>30: stale+=1
		if str(receipt.get("reason","")).contains("hauler lowers through observed shaft"): recovering=true
		if str(receipt.get("reason","")).contains("hauler releases stale short catch"): short_release=true
		if pos.y>245 and pos.x>180: crossing=true
	serial=maxi(serial,int(view.cable.serial))
	if turn%30==0: print("HAULER ",turn," ",pos," vel=",view.velocity," hook=",view.rope_attached," serial=",serial," receipt=",receipt)
