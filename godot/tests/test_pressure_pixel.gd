extends "res://tests/test_industry_hud.gd"

# Two authored PixelFlyers on the ordinary shared Structures owner. Inputs
# and policy packets use the production dispatcher throughout the handoff.
const Campaign = preload("res://scripts/pressure_campaign.gd")
var dispatch: Control


func release_keys() -> void:
	_press(KEY_W,false)
	_press(KEY_QUOTELEFT,false)


func _read(id: int, stage: String) -> Dictionary:
	var unit: Dictionary = dispatch.snapshot().units[id]
	var view: Dictionary = ui.actor_observation(id)
	var row := {"stage":stage,"id":id,"mode":unit.mode,"accepted":unit.accepted,
		"position":view.position,"velocity":view.velocity,"target":unit.target,
		"stock":unit.stock,"cargo":view.pixelflyers.payload.stock,"mass":view.pixelflyers.mass}
	evidence.append(row)
	print("PIXEL ",row)
	return row


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.pressure = Campaign.fresh()
	var pads: Dictionary = config.deckwalker.pressure.fleet
	check(Campaign.Fleet.enlist(config,pads,WISP,Vector2(120,264),2).is_empty(),"enrol Wisp")
	check(Campaign.Fleet.enlist(config,pads,"pxf_helix",Vector2(410,264),3).is_empty(),"enrol loaded Helix")
	if not check(ui.apply(config),"two PixelFlyers / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	dispatch = ui.deckwalker.pressure.fleet
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"activated"): return false
	ctl = host.workbench_mechanics
	var session: Node = host.physical_actor_session
	var baseline := identity()
	if not check(ui.toggle_pause(),"play"): return false
	if not await _turns(48): return false
	var first := _read(4,"before")
	var inventory: Dictionary = _item().stock.amounts.duplicate()
	for id: int in [3,4]:
		if not check(dispatch.command(id,"hold"),"launch #%d / %s" % [id,ui.message]): return false
	if not await _turns(160): return false
	for id: int in [3,4]:
		var hover := _read(id,"hover")
		check(hover.accepted>60 and hover.mode=="hold" and hover.position.y<265.0
			and hover.position.distance_to(hover.target)<7 and hover.velocity.length()<10,"guided hover #%d" % id)
	var view: Dictionary = session.workbench_policy_observation(4)
	var stale: Dictionary = session.make_command(view,view.last_sequence+1,{"pixelflyers":{"thrust":1.0}},3)
	if not check(dispatch.command(4,"pilot"),"take Helix"): return false
	check(not session.submit_workbench_policy(4,stale),"retired policy cannot steer")
	if not await _turns(5): return false
	check(dispatch.snapshot().auto==1 and dispatch.snapshot().pilot==4,"one guided, one piloted")
	_press(KEY_W,true)
	if not await _turns(15): return false
	check(_read(4,"climb").velocity.y< -12.0,"manual thrust")
	_tap(KEY_QUOTELEFT)
	if not await _turns(3): return false
	check(ui.pilot_id()==1 and host._actor_input_rearm and session.workbench_control(1).lease_remaining==0,
		"held thrust cannot move the runner")
	_press(KEY_W,false)
	if not await _turns(170): return false
	var after := _read(4,"return")
	check(after.mode=="hold" and dispatch.snapshot().auto==2 and after.position.distance_to(after.target)<7
		and after.velocity.length()<10,"autopilot arrests climb after handback")
	check(first.stock==3 and first.cargo==96 and after.stock==first.stock and after.cargo==first.cargo
		and is_equal_approx(after.mass,first.mass),"hulls, Sand and cargo mass intact")
	check(identity()==baseline and _item().stock.amounts==inventory,"same physical assemblies and runner stock")
	return check(ui.toggle_pause(),"pause")
