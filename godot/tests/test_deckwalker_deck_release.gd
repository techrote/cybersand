extends "res://tests/test_deckwalker_input.gd"

# A real Workbench foreground release. Two independent keys support the
# same deck. The falling piece reaches a raised pier and tilts under load.
const Structures = preload("res://scripts/workbench_structures_document.gd")
var observations := []


func _sample() -> void:
	var view: Dictionary = ui.actor_observation(1)
	if view.is_empty(): return
	var foot: Dictionary = view.traversal
	if foot.support in ["moving","loose"]:
		observations.append([physical_tick(),view.position,foot.normal,foot.velocity])


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var config := _fixture()
	config.edits = [[0,320,832,14,7],[200,201,12,119,7],[390,201,12,119,7],[239,304,18,16,7]]
	config.actors[0].spawn = [280.0,225.0]
	config.actors[1] = Setup.instance("cw_hauler",2,Vector2(303,225))
	config.deckwalker.health = 0
	var doc := Structures.fresh()
	doc.regions = [{"id":"fixed","box":[180,200,240,138],"fixed":true}]
	doc.joins = [{"id":"left","a":[205,217],"b":[205,238],"ma":7,"mb":7},
		{"id":"right","a":[395,217],"b":[395,238],"ma":7,"mb":7}]
	doc.foreground = [{"id":"upper","box":[243,240,114,4],"material":7,"physical":true,
		"joins":["left","right"],"traversal":"drop"}]
	config.structures = doc
	var legacy := config.duplicate(true)
	legacy.erase("deckwalker")
	legacy.structures.foreground[0].erase("traversal")
	if not check(ui.apply(legacy),"old pass-through start"): return false
	if not await until(paused_publication,"old session installed"): return false
	var old: Node = host.physical_actor_session
	var field: RefCounted = ui.foreground.traversal
	if not check(field.surfaces.is_empty() and not old.deckwalker and old._rigs[0]._traversal == null,
			"legacy maps have no new filters or motor"): return false
	var masks := [old._rigs[0]._parts[0].collision_mask,old._rigs[1]._parts[0].collision_mask]
	ui.foreground.install(doc.foreground)
	var prior: StaticBody2D = field.surfaces.upper.body
	ui.foreground.install(doc.foreground)
	check(field.surfaces.upper.body == prior and field.near(280).size() == 1,"unchanged install keeps one lip")
	ui.foreground.install(legacy.structures.foreground)
	check(prior.collision_layer == 0 and field.near(280).is_empty(),"undo retires immediately")
	for slot: int in 2:
		check(old._rigs[slot]._traversal == null and old._rigs[slot]._parts[0].collision_mask == masks[slot],
			"undo restores original filters and motor")
	ui.foreground.install(doc.foreground)
	var replaced: int = field.surfaces.upper.body.get_instance_id()
	if not check(ui.apply(config),"author · "+str(ui.message)): return false
	if not await until(paused_publication,"installed"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"activated"): return false
	var ctl: Node = host.workbench_mechanics
	var id: int = field.surfaces.upper.body.get_instance_id()
	check(id != replaced and field.surfaces.upper.body.get_parent() == host.physical_actor_session
		and field.near(280).size() == 1,"replacement session owns one fresh lip")
	if not check(ctl.structures.cut_join("left"),"first anchor cuts"): return false
	check(field.surfaces.upper.body.get_instance_id() == id,"remaining anchor retains exact support")
	if not check(ctl.structures.cut_join("right"),"last anchor cuts"): return false
	var state: Dictionary = ui.foreground.state("upper")
	if not check(not field.surfaces.has("upper") and state.phase == "physical","released deck enters Play once · "+str(state)): return false
	ui.foreground.install(doc.foreground)
	check(not field.surfaces.has("upper") and not ctl.structures.release("upper"),"reinstall cannot resurrect released contact or duplicate a body")
	ctl.turn_finished.connect(_sample)
	if not check(ui.toggle_pause(),"start"): return false
	if not await until(func() -> bool: return physical_tick() > 96 or not ctl.active(),"drop"): return false
	if not check(ctl.active(),"no owner hold · "+str(ctl.fault)): return false
	var body: Dictionary = ctl.material.body_summary(state.body_id)
	var runner: Dictionary = ui.actor_observation(1)
	print("DECK_RELEASE ",body," ",runner.traversal," ",runner.position," ",ui.actor_observation(2).position," ",observations.slice(0,3))
	check(observations.any(func(sample: Array) -> bool: return sample[3].y > 5.0),"real falling ObjectShard supports the runner")
	check(observations.any(func(sample: Array) -> bool: return absf(sample[2].x)>0.05),"senses the tilted contact normal")
	check(body.get("structural",0) == 456 and body.position_y > 270,"same 456 physical cells reached the pier")
	var cast := identity()
	var session: Node = host.physical_actor_session
	if runner.position.distance_to(ui.actor_observation(2).position) >= ui.deckwalker.REACH:
		_tap(KEY_QUOTELEFT)
		check(ui.pilot_id() == 1,"out of reach refuses handoff")
	_press(KEY_D,true)
	var first := physical_tick()
	if not await until(func() -> bool: return physical_tick() > first+36 or \
		ui.actor_observation(1).position.distance_to(ui.actor_observation(2).position)<22.0,"fresh stride"): return false
	_tap(KEY_QUOTELEFT)
	first = physical_tick()
	if not await until(func() -> bool: return physical_tick() >= first+3,"change pilot"): return false
	check(ui.pilot_id() == 2 and session.workbench_control(1).lease_remaining == 0,"single lease changes to the nearby Hauler")
	check(session.workbench_control(2).lease_remaining == 0,"held movement does not cross the handoff")
	_press(KEY_D,false)
	first = physical_tick()
	if not await until(func() -> bool: return physical_tick() >= first+4,"neutral"): return false
	_tap(KEY_QUOTELEFT)
	first = physical_tick()
	if not await until(func() -> bool: return physical_tick() >= first+3,"return"): return false
	check(ui.pilot_id() == 1 and session.workbench_control(2).lease_remaining == 0,"single lease returns to runner")
	check(cast == identity(),"no assembly replacement on transfer")
	evidence.append({"changing_support":observations.slice(0,3),"piece":body})
	return true
