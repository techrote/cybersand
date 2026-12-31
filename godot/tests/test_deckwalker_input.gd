extends "res://tests/test_workbench_session_lifetime.gd"

# Two Acrobats in the same native World, only the first enlisted. Drive
# through the viewport and leave the existing physics lease queue intact.
const Start = preload("res://scripts/deckwalker_start.gd")
const Handling = Start.Handling


func _press(code: Key, pressed: bool) -> void:
	key(code,pressed)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_press(code,true)
	_press(code,false)


func _fixture() -> Dictionary:
	var config := Setup.fresh(ui.session_policy(),Vector2i(832,512))
	config.edits = [[0,288,832,16,Setup.WALL]]
	config.actors = [Setup.instance("acrobat",1,Vector2(280,266)),Setup.instance("acrobat",2,Vector2(580,266))]
	config.next_id = 3
	config.selected = 1
	config.start_pilot = 1
	config.deckwalker = Start.fresh(1)
	config.deckwalker.handling = Handling.rebind(config.deckwalker.handling,"jump",KEY_T)
	config.deckwalker.handling = Handling.rebind(config.deckwalker.handling,"trigger",KEY_Y)
	config.actors[0].control.usable_index = Start.Kit.first_index(config.deckwalker.kit)
	return config


func _movement(id: int = 1) -> Dictionary:
	return ui.actor_observation(id).get("player_movement",{})


func _item() -> Dictionary:
	return ui.actor_observation(1).equipment


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	root.size = Vector2i(1280,720)
	var config := _fixture()
	var issue := Setup.validate(config)
	if not check(issue.is_empty(),"start validates / "+issue): return false
	if not check(ui.apply(config),"ordinary setup / "+str(ui.message)): return false
	if not await until(paused_publication,"runner installed"): return false
	ui._set_view(Vector2(120,180),Vector2i(320,180))
	ui.set_camera(1)
	if not check(ui.pilot_id() == 1 and ui.toggle_pause(),"pilot and play"): return false
	if not await advance("settle",50): return false
	var session: Node = host.physical_actor_session
	var before := identity()
	var start: Vector2 = ui.body_state(1).position
	if not check(_movement().get("profile") == "arcade" and _movement(2).get("profile") == "original",
			"one authored Acrobat, original neighbour / "+str(_movement())): return false
	if not check(_movement().grounded,"floor reached"): return false
	_tap(KEY_SPACE)
	if not await advance("rebound Space",3): return false
	check(_movement().grounded,"old key does not launch")
	_tap(KEY_T)
	check(session._button_edges[0].size()==2,"same-tick press and release are both captured")
	if not await advance("short jump",8): return false
	check(ui.body_state(1).position.y < start.y-2.0 and _movement().air_jump_available,
		"one jump, no duplicate impulse")
	if not await advance("land",50): return false
	_press(KEY_T,true)
	if not await advance("full jump",43): return false
	_press(KEY_T,false)
	if not await advance("full landing",43): return false
	check(_movement().grounded and ui.deckwalker.health == config.deckwalker.health,
		"standard full-height jump lands without applying injury")
	_press(KEY_D,true)
	if not await advance("accelerate",16): return false
	check(ui.body_state(1).position.x > start.x+10.0,"real run in ordinary world")
	await capture("deckwalker-run")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await advance("focus lost with held movement",4): return false
	check(host._actor_input_rearm and session.workbench_control(1).lease_remaining == 0,"focus cancels lease")
	_press(KEY_D,false)
	if not await advance("release",3): return false
	var field := LineEdit.new()
	root.add_child(field)
	field.grab_focus()
	_press(KEY_T,true)
	if not await advance("typing",3): return false
	field.release_focus()
	field.queue_free()
	if not await advance("held from editor",3): return false
	check(host._actor_input_rearm and _movement().mode == "cancelled","editor cannot pass held jump into play")
	_press(KEY_T,false)
	if not await advance("release in play",3): return false
	_press(KEY_D,true)
	if not await advance("drive",3): return false
	if not check(ui.pilot_instance(2),"hand off to retained Acrobat"): return false
	var accepted: int = session.workbench_control(2).accepted
	if not await advance("held during handoff",5): return false
	check(session.workbench_control(1).lease_remaining == 0 and session.workbench_control(2).accepted == accepted,
		"held key steers neither actor on handoff")
	_press(KEY_D,false)
	if not await advance("neutral second pilot",3): return false
	_press(KEY_D,true)
	if not await advance("fresh second pilot",4): return false
	check(session._rigs[1]._action.move == Vector2.RIGHT,"fresh key reaches original actor")
	_press(KEY_D,false)
	if not check(ui.pilot_instance(1),"return to authored Acrobat"): return false
	if not await advance("recover",6): return false
	if DisplayServer.get_name() != "headless":
		var area: Rect2 = host.view_content_rect()
		var target := area.get_center()+area.size*Vector2(0.29,-0.20)
		var aim := InputEventMouseMotion.new()
		aim.position = host.world_view.get_global_transform_with_canvas() * target
		aim.global_position = aim.position
		Input.parse_input_event(aim)
		Input.flush_buffered_events()
		if not await advance("aim into open air",22): return false
	_press(KEY_COMMA,true)
	if not await advance("rack cycle",4): return false
	var lance := _item()
	check(lance.usable_index == Start.Kit.Catalog.index_for(&"water_lance"),"held cycle advances once")
	_press(KEY_COMMA,false)
	if not await advance("cycle released",3): return false
	_press(KEY_Y,true)
	if not await advance("fire",4): return false
	_press(KEY_Y,false)
	if not await advance("receipt",6): return false
	var fired := _item()
	var receipt: Dictionary = fired.get("last_receipt",{})
	evidence.append({"kit":receipt})
	# The meter recharges in play. Match the actual spend to the accepted
	# native use and its changed-cell count, even after the meter recovers.
	check(receipt.get("accepted",false) and receipt.charge < lance.charge and receipt.changed_cells > 0 \
			and fired.instance_id == lance.instance_id,
		"bound use spends on the original body / "+str(fired.last_result))
	_press(KEY_ALT,true)
	if not await advance("Alt not yet committed",2): return false
	check(_item().accepted_uses == fired.accepted_uses,"no alternate before release")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_press(KEY_ALT,false)
	if not await advance("release after focus loss",4): return false
	check(_item().accepted_uses == fired.accepted_uses,"focus loss discards Alt tap")
	_tap(KEY_ALT)
	if not await advance("standalone Alt",8): return false
	check(_item().accepted_uses == fired.accepted_uses+1 and _item().last_receipt.operation == "alternate",
		"standalone Alt queues exactly one alternate on release / "+str(_item().last_result))
	_press(KEY_Y,true)
	if not check(ui.toggle_pause(),"pause on trigger"): return false
	if not await until(paused_publication,"pause acknowledged"): return false
	if not check(ui.toggle_pause(),"resume"): return false
	if not await advance("trigger held across pause",6): return false
	check(host._actor_input_rearm and session.workbench_control(1).lease_remaining == 0,"held trigger cannot fire on resume")
	_press(KEY_Y,false)
	if not await advance("trigger released",4): return false
	_tap(KEY_N)
	if not await advance("drop",4): return false
	check(_item().released,"physical release")
	_tap(KEY_U)
	if not await advance("pick up",4): return false
	check(not _item().released and _item().body_id == fired.body_id,"same physical item recovered / "+str(_item().last_result))
	_tap(KEY_BACKSLASH)
	if not await advance("A/B",4): return false
	check(_movement().profile == "physical" and identity() == before,"A/B preserves the session, bodies and world")
	return check(ui.toggle_pause(),"return to edit")
