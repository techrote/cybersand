extends "res://tests/test_deckwalker_input.gd"

var contact := {}
var wet := false
var recoveries := {}


func release_keys() -> void:
	for code: Key in [KEY_W,KEY_D,KEY_M]: _press(code,false)


func _sample() -> void:
	var view: Dictionary = ui.actor_observation(1)
	if not view.has("grip"): return
	wet = wet or view.grip.wet
	if not view.grip.impact.is_empty() and contact.is_empty():
		contact = view.grip.impact
		evidence.append({"contact":contact,"jam":_item().get("jam",-1)})
	if view.traversal.recovery!="" and not recoveries.has(view.traversal.recovery):
		recoveries[view.traversal.recovery] = [physical_tick(),view.position]


func _watch(count: int) -> bool:
	var first := physical_tick()
	var ok := await until(func() -> bool:
		_sample()
		return physical_tick() >= first+count,"motion")

	return ok


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.edits = [[0,320,832,14,7],[250,305,5,15,7],[300,317,42,3,7],[342,305,64,15,7],[255,317,45,3,Setup.WATER]]
	config.actors[0].spawn = [280.0,247.0]
	config.deckwalker.health = 0
	config.deckwalker.handling = Handling.stock()
	config.deckwalker.industry = Start.Industry.fresh()
	config.deckwalker.industry.grip.shock = 80
	if not check(ui.apply(config),"author / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui._set_view(Vector2(120,210),Vector2i(320,180))
	ui.set_camera(1)
	if not check(ui.toggle_pause(),"play"): return false
	if not await _watch(32): return false
	check(contact.is_empty() and _item().jam==0.0,"fall alone cannot jam equipment")
	if not await _watch(22): return false
	check(contact.get("kind")=="landing" and contact.speed>120.0 and _item().jam>0.0,"hard bearing contact jams the tool")
	check(wet and _item().wet,"standing on real native Water changes grip")
	_tap(KEY_M)
	if not await _watch(5): return false
	check(_item().last_result=="impact_jam","temporary refusal after impact")
	if not await _watch(13): return false
	_press(KEY_D,true)
	if not await _watch(36): return false
	check(_item().jam==0.0,"shock clears during normal play")
	_press(KEY_W,true)
	if not await _watch(54): return false
	_press(KEY_W,false)
	_press(KEY_D,false)
	evidence.append({"recovery":recoveries,"end":ui.actor_observation(1).position})
	check(recoveries.has("step") and recoveries.has("mantle"),"low step and deliberate high mantle")
	check(ui.actor_observation(1).position.x>348.0 and ui.actor_observation(1).position.y<301.0,"walked onto raised deck")
	check(not ui.actor_observation(1).grip.wet,"dry landing clears wet traction")
	return true
