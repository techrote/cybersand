extends "res://tests/test_deckwalker_input.gd"

# Autonomous installations, independently of the currently held head.
const Machines = preload("res://scripts/industry_machines.gd")
const Industry = preload("res://scripts/industry_start.gd")


func _row(id: int, kind: String, x: int, settings: Dictionary) -> Dictionary:
	return Machines.unit(id,kind,Vector2i(x,286),settings)


func _state(id: int) -> Dictionary:
	for item: Dictionary in _item().get("machines",{}).get("units",[]):
		if item.id == id: return item
	return {}


func _turns(count: int) -> bool:
	var first := physical_tick()
	var ctl: Node = host.workbench_mechanics
	if not await until(func() -> bool: return physical_tick()>=first+count or not ctl.active(),"installation cycle"): return false
	return check(ctl.active() and ctl.settle_for_pause(),"joined owner · "+str(ctl.fault))


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	var industry := Industry.fresh()
	industry.tools.mode = "finite"
	industry.tools.stock.start = {"28":30,"2":4}
	industry.machines.units = [_row(1,"switch",292,{"enabled":false,"existing":true}),
		_row(2,"hopper",320,{"flow":"out","material":13,"stored":4,"links":[1],"period":3}),
		_row(3,"stone_grinder",326,{"period":3}),
		_row(4,"hopper",332,{"flow":"in","period":3})]
	industry.machines.next_id = 5
	config.edits.append(Machines.stamp(industry.machines.units[0]))
	config.deckwalker.industry = industry
	config[Setup.ROUTE_EVENTS] = [{"label":"Start","region":[288,280,10,9],"actor":1,"action":"operate","target":0},
		{"label":"Grind","region":[323,280,8,9],"actor":1,"action":"produce","target":0}]
	if not check(ui.apply(config),"author · "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"admitted"): return false
	if not check(ui.toggle_pause(),"play"): return false
	if not await _turns(45): return false
	var head := _item()
	if not check(_state(2).get("state","")=="interlocked" and _state(3).cycles==0,
			"quiet line, preinstalled switch · "+str(head.get("machines",{}))): return false
	check(ui.route.progress==0,"no idle work credit")
	_tap(KEY_I)
	if not await _turns(22): return false
	evidence.append({"switch":_state(1).state,"cycles":_state(3).cycles,"stored":_state(4).stored})
	check(_state(1).enabled and _state(3).cycles==4 and _state(4).stored==4,"accepted switch runs the same native line")
	check(ui.route.progress==2,"operate and fresh process receipts")
	check(_item().instance_id==head.instance_id and _item().body_id==head.body_id,"held tool still available")
	_tap(KEY_K)
	if not await _turns(6): return false
	check(_state(1).packed_by>=0 and _state(2).state=="disconnected","machine packed and interlock open")
	_tap(KEY_COMMA)
	if not await _turns(6): return false
	check(_item().usable_index!=head.usable_index and _state(3).stock==12,"swap neither erases nor refills the installed grinder")
	host.industry_kind = "switch"
	_tap(KEY_J)
	if not await _turns(8): return false
	check(_state(1).packed_by<0 and _state(1).generation==3,"reinstall the same switch")
	check(ui.applied.deckwalker.industry.machines==industry.machines,"live state never rewrites the start")
	return true

