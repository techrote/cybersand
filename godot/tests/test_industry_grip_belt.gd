extends "res://tests/test_deckwalker_input.gd"

# Idle standing on an active, machine-owned conveyor. No transform writes.
var contact := {}
var progression := []


func release_keys() -> void:
	_press(KEY_I,false)


func _sample() -> void:
	var view: Dictionary = ui.actor_observation(1)
	if not view.has("grip"): return
	if not view.grip.impact.is_empty() and contact.is_empty(): contact = view.grip.impact
	if view.traversal.support=="belt":
		progression.append([physical_tick(),view.position,view.traversal.velocity,view.traversal.surface])


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.actors[0].spawn = [282.0,232.0]
	config.deckwalker.handling.profile = "physical"
	var industry := Start.Industry.fresh()
	industry.grip.enabled = false
	industry.grip.damage = false
	industry.grip.shock = 70
	var row := Start.Industry.Layout.unit(1,"conveyor",Vector2i(280,286),{"existing":true,"period":2,"inlet":[4,-2],"outlet":[-5,-2]})
	industry.machines.units = [row]
	industry.machines.next_id = 2
	config.edits.append(Start.Industry.Layout.stamp(row))
	config.deckwalker.industry = industry
	config.deckwalker.health = 0
	if not check(ui.apply(config),"author / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"machine owner"): return false
	var ctl: Node = host.workbench_mechanics
	ctl.turn_finished.connect(_sample)
	if not check(ui.toggle_pause(),"play"): return false
	var session: Node = host.physical_actor_session
	if not await until(func() -> bool: return physical_tick()>68 or not ctl.active(),"ride"): return false
	if not check(ctl.active(),"owner / "+str(ctl.fault)): return false
	check(not session.submit_local(0,{"grip":true},&"human"),"disabled grip closes the wire")
	check(not contact.is_empty() and contact.severity>0.0 and _item().jam==0.0,"shock preserved with damage disabled")
	if not check(progression.size()>2,"actual foot on machine"): return false
	var first: Array = progression.front()
	var last: Array = progression.back()
	evidence.append({"begin":first,"end":last,"landing":contact})
	check(first[2]==Vector2(-30,0) and first[3]=="belt-1","active speed and stable device identity")
	check(last[1].x<first[1].x-1.0,"accepted motion moves an idle runner")
	return true
