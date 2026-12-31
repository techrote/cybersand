extends "res://tests/test_deckwalker_input.gd"

const Orders = preload("res://scripts/workbench_work_orders.gd")


func _devices() -> void:
	var orders := Orders.new()
	var area := Rect2(4,5,10,10)
	var machine := {"position":Vector2(6,7),"cycles":3}
	var item := {"instance_id":"rig-a","body_id":7,"equipment_epoch":4,"state":"deployed","processor_state":machine}
	check(not orders.device("process",item,1,area).accepted,"pre-existing cycles")
	check(not orders.device("process",item,2,area).accepted,"blocked output")
	machine.cycles += 1
	check(not orders.device("process",item,4,area).accepted,"skipped frame")
	item.equipment_epoch += 1
	machine.cycles += 1
	check(not orders.device("process",item,5,area).accepted,"new mount epoch")
	machine.cycles += 1
	check(orders.device("process",item,6,area).accepted,"same physical processor advanced")
	orders.reset()
	var receipt := {"operation":"interact","request_id":"old","equipment_epoch":5,"body_id":7,
		"target":{"cell":Vector2i(5,6)},"accepted":true,"consumed":true}
	item.last_receipt = receipt
	check(not orders.device("operate",item,7,area).accepted,"no retained request at stage entry")
	receipt.request_id = "refused"
	receipt.accepted = false
	check(not orders.device("operate",item,8,area).accepted,"refused operation")
	receipt.request_id = "stale"
	receipt.accepted = true
	receipt.equipment_epoch = 4
	check(not orders.device("operate",item,9,area).accepted,"stale epoch")
	receipt.equipment_epoch = 5
	receipt.request_id = "outside"
	check(not orders.device("operate",item,10,Rect2(90,90,10,10)).accepted,"other device")
	receipt.request_id = "new"
	check(orders.device("operate",item,11,area).accepted,"fresh local accepted request")
	check(not orders.device("operate",item,12,area).accepted,"cannot count twice")


func exercise() -> bool:
	_devices()
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	for change: Dictionary in [{"version":2},{"actor":0},{"health":13},{"seconds":0.25},{"extra":1},{"hud":0}]:
		var wrong := config.duplicate(true)
		wrong.deckwalker.merge(change,true)
		check(not Setup.validate(wrong).is_empty(),"reject "+str(change))
	var legacy := config.duplicate(true)
	legacy.erase("deckwalker")
	check(Setup.validate(legacy).is_empty() and not Setup.canonical_start(legacy).has("deckwalker"),"no silent migration")
	config.deckwalker.recovery = 0
	config.deckwalker.impact = 60
	config.actors[0].spawn = [280.0,183.0]
	config[Setup.ROUTE_EVENTS] = [{"actor":1,"action":"checkpoint","label":"Landing","target":0,"region":[305,245,90,43]}]
	if not check(ui.apply(config),"install "+str(ui.message)) or not await until(paused_publication,"installed"): return false
	if not check(ui.toggle_pause(),"play") or not await advance("fall",96): return false
	var state: Dictionary = ui.actor_observation(1).gameplay
	check(state.health==2 and state.stage==0 and state.failure.is_empty(),"one hard impact "+str(state))
	_press(KEY_D,true)
	if not await advance("through checkpoint",27): return false
	_press(KEY_D,false)
	state = ui.actor_observation(1).gameplay
	check(state.stage==1 and state.checkpoint=="Landing" and state.health==3,"checkpoint recovery "+str(state))
	check(ui.route.receipts.size()==1 and ui.route.receipts[0].action=="checkpoint","one authenticated split")
	state.health = 0
	check(ui.actor_observation(1).gameplay.health==3,"observer cannot mutate health")
	return true
