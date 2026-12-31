extends "res://tests/test_deckwalker_input.gd"

const Flight = preload("res://scripts/pressure_fleet.gd")
const Author = preload("res://scripts/pressure_fleet_panel.gd")
const Campaign = preload("res://scripts/pressure_campaign.gd")
var dispatch: Control
var baseline := {}


func release_keys() -> void:
	for keycode: Key in [KEY_W,KEY_A,KEY_D,KEY_CTRL]: _press(keycode,false)


func _airfield() -> Dictionary:
	var config := _fixture()
	var roster := Flight.fresh()
	# The fifth pad has insufficient clearance. All craft are installed once,
	# and begin in the same physical World as the two ordinary actors.
	config.edits.append([668,275,1,6,Setup.WALL])
	for row: Array in [["midge",360,285,0],["needle",436,285,2],["kestrel",510,284,1],
			["midge",608,285,0],["midge",670,285,0],[WISP,108,265,2]]:
		var why := Flight.enlist(config,roster,row[0],Vector2(row[1],row[2]),row[3])
		check(why.is_empty(),"enrol "+str(why))
	var editor := Author.new()
	root.add_child(editor)
	editor.configure(roster,config)
	check(editor.value()==roster,"round trip enrolled hulls and slot limits")
	editor._air.value = 1
	check(editor.value().airborne==1 and editor.value().auto==1,"editable caps stay consistent")
	editor.queue_free()
	check(Flight.problem(roster,config).is_empty(),"valid roster")
	var stale := roster.duplicate(true)
	stale.human = 2
	check(not Flight.problem(stale,config).is_empty(),"only one direct pilot")
	stale = roster.duplicate(true)
	stale.auto = 4
	check(not Flight.problem(stale,config).is_empty(),"autopilots cannot outnumber slots")
	stale = roster.duplicate(true)
	stale.units[0].id = 1
	check(not Flight.problem(stale,config).is_empty(),"cannot enrol the runner")
	stale = roster.duplicate(true)
	stale.units.append(stale.units[0])
	check(not Flight.problem(stale,config).is_empty(),"duplicate hull")
	stale = roster.duplicate(true)
	stale.units[1].stock = 0
	check(not Flight.problem(stale,config).is_empty(),"no infinite Needle")
	stale = roster.duplicate(true)
	stale.units[1].stock = 1.5
	check(not Flight.problem(stale,config).is_empty(),"no fractional hull")
	check(Flight.canonical(JSON.parse_string(JSON.stringify(roster)))==roster,"canonical JSON values")
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.pressure = Campaign.fresh()
	config.deckwalker.pressure.fleet = roster
	return {"setup":config,"fleet":roster}


func _report(id: int, phase: String) -> void:
	var status: Dictionary = dispatch.snapshot()
	var u: Dictionary = status.units[id]
	var view: Dictionary = ui.actor_observation(id)
	var row := {"phase":phase,"id":id,"tick":physical_tick(),"mode":u.mode,"count":u.accepted,"pos":view.position,
		"vel":view.velocity,"target":u.target,"angle":view.rotation,"floor":view.get("ground_distance",-1),
		"air":status.airborne,"auto":status.auto,"stock":u.stock,"pilot":ui.pilot_id()}
	print("FLEET ",JSON.stringify(row))
	evidence.append(row)


func _orders() -> bool:
	check(not dispatch.command(7,"hold") and dispatch.snapshot().airborne==0,"blocked roof costs no slot")
	if not check(dispatch.command(3,"hold"),"Midge lift / "+str(ui.message)): return false
	if not check(dispatch.command(4,"hold"),"Needle lift / "+str(ui.message)): return false
	if not await advance("departure",100): return false
	_report(3,"depart")
	_report(4,"depart")
	check(ui.actor_observation(3).position.y<269 and ui.actor_observation(4).position.y<269,"real lift")
	check(dispatch.snapshot().auto==2 and dispatch.snapshot().units[3].accepted>24,"two leased policies")
	check(not dispatch.command(5,"hold") and dispatch.snapshot().auto==2,"third policy refused")
	var session: Node = host.physical_actor_session
	var view: Dictionary = session.workbench_policy_observation(4)
	var stale: Dictionary = session.make_command(view,view.last_sequence+1,{"move":Vector2.UP},3)
	if not check(ui.toggle_pause(),"pause"): return false
	check(not dispatch.command(5,"pilot"),"cannot issue a flight order during pause")
	if not check(ui.toggle_pause(),"resume"): return false
	check(not session.submit_workbench_policy(4,stale),"no stale policy packet across resume")
	if not await advance("fresh guidance",6): return false
	check(dispatch.snapshot().auto==2 and session.workbench_control(4).lease_remaining>0,"guidance reacquires a fresh lease")
	if not check(dispatch.command(3,"move",Vector2(389,231)),"point target"): return false
	check(not dispatch.command(3,"move",Vector2(783,54)),"far pointer target refused")
	if not await advance("bank",130): return false
	_report(3,"bank")
	if not await advance("brake",120): return false
	_report(3,"brake")
	check(ui.actor_observation(3).position.distance_to(Vector2(389,231))<6,"bank, brake and hold")
	check(dispatch.command(3,"home"),"request home")
	check(dispatch.command(4,"park"),"request local park")
	if not await advance("land",310): return false
	_report(3,"land")
	_report(4,"land")
	check(dispatch.snapshot().auto==0 and dispatch.snapshot().airborne==0,"two touchdown receipts return slots")
	return true


func _recover() -> bool:
	if not check(dispatch.command(3,"hold") and dispatch.command(5,"hold"),"lift Midge and finite Kestrel"): return false
	if not await advance("second departure",82): return false
	var session: Node = host.physical_actor_session
	var issued: Dictionary = session.workbench_policy_observation(3)
	var packet: Dictionary = session.make_command(issued,issued.last_sequence+1,{"move":Vector2.UP},3)
	check(dispatch.hit(3,100.0) and dispatch.hit(5,100.0),"two hull failures")
	check(not dispatch.hit(3,4.0) and not dispatch.hit(1,4.0),"wreck and stranger reject damage")
	check(not dispatch.allow_pilot(3) and not dispatch.command(5,"hold"),"no immediate reactivation")
	check(not session.submit_workbench_policy(3,packet),"pre-impact lease revoked")
	check(dispatch.snapshot().auto==0 and dispatch.snapshot().airborne==2,"descent still occupies airspace")
	if not await advance("land wrecks and service",171): return false
	_report(3,"recovered")
	_report(5,"spent")
	check(dispatch.snapshot().units[3].mode=="parked" and dispatch.snapshot().units[3].health==100.0,"free Midge service")
	check(not dispatch.command(5,"hold") and dispatch.snapshot().units[5].mode=="empty","last Kestrel hull spent")
	check(dispatch.command(3,"hold"),"same Midge launched after refit")
	check(dispatch.command(8,"hold"),"Wisp vertical takeoff through aircraft wire")
	if not await advance("two actuator families",120): return false
	_report(3,"redeployed")
	_report(8,"Wisp")
	check(ui.actor_observation(8).position.y<261,"real thrust-axis aircraft lift")
	check(dispatch.command(3,"park") and dispatch.command(8,"park"),"two local landing orders")
	if not await advance("local landing",196): return false
	_report(8,"Wisp parked")
	check(dispatch.snapshot().airborne==0,"both landed")
	return true


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var airfield := _airfield()
	if not check(ui.apply(airfield.setup),"airfield / "+str(ui.message)): return false
	if not await until(paused_publication,"airfield installed"): return false
	dispatch = ui.deckwalker.pressure.fleet
	baseline = identity()
	check(dispatch.get_combined_minimum_size().x<=750,"compact flight strip")
	if not check(ui.toggle_pause(),"play"): return false
	if not await advance("settle pads",32): return false
	_report(3,"initial")
	if not await _orders(): return false
	if not await _recover(): return false
	check(identity()==baseline,"same World, bodies, spaces, slots and epoch")
	return true
