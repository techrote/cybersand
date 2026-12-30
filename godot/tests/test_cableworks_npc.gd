extends "res://tests/test_cableworks_play.gd"

var start := Vector2.ZERO
var goal := Vector2.ZERO
var minimum := INF
var attached := false
var invalidated := false
var block_case := "--block-catch" in OS.get_cmdline_user_args()
var initial_anchor := Vector2.INF
var alternate := false
var sidejet := "--sidejet" in OS.get_cmdline_user_args()
var spent_jet := false
var hauler := "--hauler" in OS.get_cmdline_user_args()
var winchbug := "--winchbug" in OS.get_cmdline_user_args()
var used_brake := false
var winchbug_drive := false
var airborne_brace := false
var landing_case := "--landing-left" in OS.get_cmdline_user_args() or "--landing-right" in OS.get_cmdline_user_args() or "--landing-low" in OS.get_cmdline_user_args()
var missing_case := "--missing-landing" in OS.get_cmdline_user_args()
var mirror_case := "--cable-npc-mirror" in OS.get_cmdline_user_args()
var alternate_target := Vector2.INF
var stable_ticks := 0
var longest_stable := 0

func exercise() -> void:
	if sidejet:
		host.command = {"cw_slot":2}
		if host.paused: bench.toggle_pause()
		if not await until(func() -> bool: return rig.observation().cable.get("profile","") == "cw_sidejet", "real hotkey action switched rider", 10000): return
		host.command = {}
	start = rig.centre()
	goal = start + Vector2(78,-24)
	if "--landing-left" in OS.get_cmdline_user_args(): goal = start + Vector2(-20,3)
	if "--landing-right" in OS.get_cmdline_user_args(): goal = start + Vector2(10,3)
	if "--landing-low" in OS.get_cmdline_user_args(): goal = Vector2(796 if mirror_case else 228,270)
	var config: Dictionary = session.workbench_configuration(1)
	config.source = "policy"
	config.policy = "external"
	config.decision_ticks = 3
	check(session.set_workbench_control(1,config), "grant existing external policy lease")
	if "--landing-low" in OS.get_cmdline_user_args():
		# Exercise the actual mounted Configuration controls; the prior draft
		# declared these but never created them, causing a visible UI fault.
		check(bench.set_actor_control(1,config), "configure live policy via Workbench")
		bench.open_actor_composition()
		var panel: Window = bench._actor_panel
		panel.tabs.current_tab = 1
		check(is_instance_valid(panel._cable_goal_controls) and panel._cable_goal_controls.visible, "goal controls mounted")
		check(is_instance_valid(panel._cable_goal_note), "goal receipt mounted")
		var send: Button
		for button: Node in panel.find_children("*","Button",true,false):
			if button.text == "Send Cable NPC": send = button
		if not check(is_instance_valid(send), "real Send Cable NPC button"): return
		panel._cable_goal_x.value = goal.x
		panel._cable_goal_y.value = goal.y
		send.pressed.emit()
		panel.hide()
	else:
		check(session.set_cable_npc_goal(1,goal), "set finite goal")
	check(not session.set_cable_npc_goal(1,Vector2.INF), "reject non-finite goal")
	controller.turn_finished.connect(sample)
	if host.paused: bench.toggle_pause()
	var limit := 650 if winchbug and "--landing-low" in OS.get_cmdline_user_args() else (360 if landing_case else 155)
	await until(func() -> bool: return turn >= limit or not controller.active(), "NPC drive", 90000 if limit==650 else 60000)
	controller.turn_finished.disconnect(sample)
	check(controller.active(), controller.fault)
	if not landing_case or mirror_case or missing_case: check(attached, "ordinary rig actually hooked")
	if sidejet: check(spent_jet,"Sidejet spent its ordinary tank")
	if hauler: check(used_brake and rig.observation().cable.profile == "cw_hauler", "Hauler uses ordinary grounded brake")
	if winchbug:
		check(used_brake and rig.observation().cable.profile == "cw_winchbug", "Winchbug uses ordinary grounded brake")
		check(winchbug_drive and not airborne_brace, "Winchbug drives on a real deck and never brakes unsupported")
	if landing_case:
		check(longest_stable >= 24 and stable_ticks >= 24,"goal or alternate supported and slow for 24 successive turns through endpoint")
		if missing_case: check(alternate_target.is_finite() and alternate_target.distance_to(goal) >= 13.0, "missing deck recovered on distinct nearby support")
	elif block_case:
		check(invalidated and alternate, "broken anchor replaced through a different local catch")
	else:
		check(minimum < start.distance_to(goal) - 20.0, "progress from real physics")
	config.source = "human"
	check(session.set_workbench_control(1,config), "manual reacquires control")
	check(not session.set_cable_npc_goal(1,goal), "manual owner excludes NPC")
	check(session.get_cable_npc_decision(1).is_empty(), "no active policy receipt under manual")
	print("NPC start=",start," goal=",goal," best=",minimum," first=",initial_anchor," damaged=",invalidated," alternate=",alternate," longest_stable=",longest_stable)

func sample() -> void:
	turn += 1
	var view: Dictionary = rig.observation()
	minimum = minf(minimum,rig.centre().distance_to(goal))
	if landing_case:
		var receipt: Dictionary = session.get_cable_npc_decision(1)
		var target: Vector2 = receipt.get("target",goal)
		if missing_case and target != goal and str(receipt.get("reason","")).contains("alternate"): alternate_target = target
		if bool(view.grounded) and not view.rope_attached and rig.centre().distance_to(target)<9.0 and Vector2(view.velocity).length() <= 8.0 and (not missing_case or target != goal):
			stable_ticks += 1
			longest_stable = maxi(longest_stable,stable_ticks)
		else: stable_ticks = 0
	if (hauler or winchbug) and bool(view.cable.braced): used_brake = true
	if winchbug:
		if bool(view.cable.braced) and not bool(view.grounded): airborne_brace = true
		if str(session.get_cable_npc_decision(1).get("reason","")) == "winchbug drives on supported deck": winchbug_drive = true
	if sidejet and float(view.cable.reserve) < float(view.cable.capacity) - 0.5: spent_jet = true
	if bool(view.rope_attached):
		attached = true
		if not initial_anchor.is_finite():
			initial_anchor = view.anchor
		elif invalidated and initial_anchor.distance_to(view.anchor) > 7.0:
			alternate = true
	if block_case and initial_anchor.is_finite() and not invalidated:
		bench.breakable.radius = 11
		invalidated = bench.breakable.blast(Vector2i(initial_anchor.round()))
	if turn in [1,12,36,72,120,155,220,300,360,400,450,500,600,650]:
		print("NPC turn=",turn," p=",rig.centre()," vel=",view.velocity," grounded=",view.grounded," rope=",view.rope_attached," decision=",session.get_cable_npc_decision(1))
