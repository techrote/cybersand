extends "res://tests/test_industry_hud.gd"

# The same operator keys and native masks as ordinary Workbench. No synthetic
# emission, inserted cell, fixture flight action or forged receipt.
const Flight = preload("res://scripts/pressure_fleet.gd")
const Campaign = preload("res://scripts/pressure_campaign.gd")
const Nozzle = preload("res://scripts/pressure_fleet_emitter.gd")
var dispatch: Control
var ledger := {}
var packets: Array = []
var validated := false


func release_keys() -> void:
	for code: Key in [KEY_Q,KEY_E,KEY_W,KEY_S]: _press(code,false)


func _observe() -> void:
	for receipt: Dictionary in host.tower_context.get("workbench_emitters",[]):
		if receipt.get("instance_id") not in [3,4] or not receipt.has("changed_cells"): continue
		var key := "%s/%s/%s" % [receipt.instance_id,receipt.nozzle,receipt.tick]
		if ledger.has(key): continue
		ledger[key] = receipt.duplicate()
		print("PORT ",JSON.stringify(receipt))


func _watch() -> void:
	var sample: Dictionary = ctl.material._owner.shared_sample
	if sample.has("pressure_emitters"):
		packets.append(sample.pressure_emitters.duplicate(true))
		if not validated:
			validated = true
			# Re-check copies of an actual accepted packet at the exact joined
			# turn. The admission helper never calls the cell owner itself.
			var session: Node = host.physical_actor_session
			var current := sample.duplicate()
			Nozzle.approve(session,current,ui.pilot_id(),true)
			check(current.has("pressure_emitters"),"current joined sample")
			for mode: String in ["generation","sequence","target","duplicate","park","pause"]:
				var copy := sample.duplicate()
				copy.pressure_emitters = sample.pressure_emitters.duplicate(true)
				var row: Dictionary = copy.pressure_emitters[0]
				match mode:
					"generation","sequence": row[mode] -= 1
					"target": row.target += Vector2.RIGHT
					"duplicate": copy.pressure_emitters.append(row)
				Nozzle.approve(session,copy,0 if mode=="park" else ui.pilot_id(),mode!="pause")
				check(not copy.has("pressure_emitters"),"refuse changed "+mode)


func _find(id: int, material: int, inserted: bool) -> bool:
	for row: Dictionary in ledger.values():
		if row.instance_id==id and row.material==material and bool(row.changed_cells)==inserted:
			if inserted and row.reason=="": return true
			if not inserted and row.reason in ["blocked","occupied"]: return true
	return false


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	# The Midge's left-facing acid nozzle points at a solid wall. Lava on
	# its right has a free mouth. The larger Kestrel must lift to drop powder.
	config.edits.append([355,280,2,8,Setup.WALL])
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.pressure = Campaign.fresh()
	var pads: Dictionary = config.deckwalker.pressure.fleet
	check(Flight.enlist(config,pads,"midge",Vector2(360,285),0).is_empty(),"Midge pad")
	check(Flight.enlist(config,pads,"kestrel",Vector2(480,284),2).is_empty(),"Kestrel pad")
	if not check(ui.apply(config),"Pressure / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	dispatch = ui.deckwalker.pressure.fleet
	check(dispatch.enlisted(3) and host.physical_actor_session.pressure_fleet_ports.size()==2,"both physical ports enrolled")
	var ordinary := config.duplicate(true)
	ordinary.deckwalker.erase("pressure")
	if not check(ui.apply(ordinary),"remove flight orders / "+str(ui.message)): return false
	if not await until(paused_publication,"ordinary replacement"): return false
	var replacement: Node = host.physical_actor_session
	check(replacement.pressure_fleet_ports.is_empty() and replacement.pressure_fleet_pilot==0 \
		and not dispatch.enlisted(3),"restore ordinary flyer actors without retained Pressure fire")
	if not check(ui.apply(config),"apply again / "+str(ui.message)): return false
	if not await until(paused_publication,"new epoch"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"activated"): return false
	ctl = host.workbench_mechanics
	var session: Node = host.physical_actor_session
	var before := identity()
	var epoch: int = session.epoch
	ctl.turn_finished.connect(_watch)
	process_frame.connect(_observe)
	if not check(ui.toggle_pause(),"play"): return false
	if not await _turns(18): return false
	if not check(dispatch.command(3,"pilot"),"Midge / "+str(ui.message)): return false
	if not await _turns(4): return false
	check(dispatch.hint(3).contains("Q acid"),"physical nozzle hint")
	_press(KEY_Q,true)
	_press(KEY_E,true)
	if not await _turns(17): return false
	_observe()
	check(_find(3,12,false) and not _find(3,12,true),"wall blocks acid")
	check(_find(3,8,true),"right nozzle inserts real lava")
	check(dispatch.hint(3).contains("Acid") and dispatch.hint(3).contains("Lava"),"player sees outcomes")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var count := packets.size()
	if not await _turns(10): return false
	check(host._actor_input_rearm and count==packets.size(),"focus loss cancels both held nozzles")
	_press(KEY_Q,false)
	_press(KEY_E,false)
	if not await _turns(3): return false
	_press(KEY_W,true)
	if not await _turns(29): return false
	_press(KEY_W,false)
	_press(KEY_Q,true)
	if not await _turns(12): return false
	_press(KEY_Q,false)
	_observe()
	check(_find(3,12,true),"left dispenser works after flying clear")
	if not check(dispatch.command(4,"pilot"),"Kestrel"): return false
	if not await _turns(4): return false
	check(dispatch.hint(4).contains("S powder"),"rear dispenser hint")
	_press(KEY_W,true)
	if not await _turns(32): return false
	_press(KEY_W,false)
	_press(KEY_S,true)
	if not await _turns(15): return false
	_observe()
	check(_find(4,26,true),"airborne Kestrel deposits powder behind it")
	if not check(dispatch.command(4,"runner"),"hand back"): return false
	count = packets.size()
	if not await _turns(12): return false
	check(session.pressure_fleet_pilot==0 and packets.size()==count,"no post-transfer nozzle")
	_press(KEY_S,false)
	check(epoch==session.epoch and identity()==before,"same physical owner")
	check(validated and not packets.is_empty(),"sampled nozzle receipts")
	for packet: Array in packets:
		check(packet.size()<=3 and packet.front().tick%6==0,"bounded ports")
	evidence.append({"nozzles":ledger.values(),"turns":packets.size()})
	process_frame.disconnect(_observe)
	ctl.turn_finished.disconnect(_watch)
	return check(ui.toggle_pause(),"pause")
