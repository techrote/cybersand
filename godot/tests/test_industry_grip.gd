extends "res://tests/test_deckwalker_input.gd"

const Structures = preload("res://scripts/workbench_structures_document.gd")

var target := 0
var ctl: Node


func release_keys() -> void:
	for code: Key in [KEY_G,KEY_D,KEY_A,KEY_SHIFT,KEY_W]: _press(code,false)


func _piece() -> Dictionary:
	return ctl.material.body_summary(target)


func _runner() -> Dictionary:
	return ui.actor_observation(1)


func _steps(count: int) -> bool:
	var first := physical_tick()
	var ok := await until(func() -> bool: return physical_tick()>=first+count or not ctl.active(),"tick %d" % (first+count))
	var hand: Dictionary = _runner().grip
	evidence.append({"tick":physical_tick(),"runner":_runner().position,"mode":hand.mode,
		"load":Vector2(_piece().position_x,_piece().position_y),"impulse":hand.impulse})
	return ok and check(ctl.active(),"mechanical owner / "+str(ctl.fault))


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.edits = [[0,320,832,14,7],[200,201,12,119,7]]
	config.actors[0].spawn = [280.0,301.0]
	config.actors[1] = Setup.instance("cw_hauler",2,Vector2(255,301))
	config.deckwalker.health = 0
	config.deckwalker.handling = Handling.stock()
	config.deckwalker.industry = Start.Industry.fresh()
	var doc := Structures.fresh()
	doc.regions = [{"id":"fixed","box":[180,200,240,138],"fixed":true}]
	doc.joins = [{"id":"left","a":[205,217],"b":[205,238],"ma":7,"mb":7}]
	doc.foreground = [{"id":"crate","box":[291,308,4,4],"material":7,"physical":true,"joins":["left"]}]
	config.structures = doc
	var issue := Setup.validate(config)
	if not check(issue.is_empty(),"authored handling / "+issue): return false
	if not check(ui.apply(config),"author / "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui._set_view(Vector2(120,210),Vector2i(320,180))
	ui.set_camera(1)
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"activated"): return false
	ctl = host.workbench_mechanics
	if not check(ctl.structures.cut_join("left"),"release a real foreground piece"): return false
	var state: Dictionary = ui.foreground.state("crate")
	if not check(state.phase=="physical","ObjectShard / "+str(state)): return false
	target = state.body_id
	if not check(ui.toggle_pause(),"play"): return false
	if not await _steps(40): return false
	var first := _piece()
	var view := _runner()
	check(first.structural==16 and view.grip.candidate.get("id")==target,"reachable sixteen-cell shard")
	check(not ui.actor_observation(2).has("grip"),"nearby Cableworks rig keeps its own controls")
	_press(KEY_G,true)
	if not await _steps(12): return false
	var hand: Dictionary = _runner().grip
	check(hand.held and hand.id==target and hand.kind=="shard" and hand.mode=="carry","grip the same live body")
	check(hand.impulse.length()>1.0 and (hand.impulse+hand.reaction+hand.bearing).length()<0.001,"reciprocal impulses")

	_press(KEY_W,true)
	if not await _steps(15): return false
	_press(KEY_W,false)
	check(_piece().position_y<first.position_y-0.5,"vertical control lifts the loose assembly")
	_press(KEY_D,true)
	if not await _steps(20): return false
	_press(KEY_D,false)
	check(_runner().grip.mode=="push" and _piece().position_x>first.position_x+3.0,"push the real shard forward")
	await capture("industry-carry")
	_press(KEY_SHIFT,true)
	_press(KEY_A,true)
	if not await _steps(16): return false
	hand = _runner().grip
	check(hand.mode=="pull" and hand.braced and hand.impulse.x<0.0,"brace and pull against real inertia")
	_press(KEY_A,false)
	_press(KEY_G,false)
	if not await _steps(2): return false
	_press(KEY_SHIFT,false)
	if not await _steps(7): return false
	check(not _runner().grip.held and _runner().grip.impulse==Vector2.ZERO and _movement().mode!="roll",
			"release breaks contact without a phantom roll")
	check(_piece().has_body and _piece().structural==16 and _piece().id==target,"no replacement, rewind or cell loss")
	return true
