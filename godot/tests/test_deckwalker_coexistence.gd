extends "res://tests/test_deckwalker_input.gd"

# Enable a runner on a pre-existing layered map. Keep the original map's
# paint, visual layers, finish and cast through restarts and Test copy.
const Aviary = preload("res://scripts/depth/workbench_aviary.gd")


func _panel() -> Window:
	if not check(ui.deckwalker.open(),"open authoring in ordinary Workbench"): return null
	return ui.deckwalker.panel


func _paint_button(pressed: bool) -> void:
	var area: Rect2 = host.view_content_rect()
	var point: Vector2 = area.get_center()+area.size*Vector2(0.21,-0.20)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = host.world_view.get_global_transform_with_canvas() * point
	event.global_position = event.position
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	var source := Aviary.make(ui.session_policy())
	source.setup.actors[0].control.usable_index = 1
	source.setup.actors.append(Setup.instance("acrobat",2,Vector2(536,267)))
	source.setup.next_id = 3
	if not check(ui.ensure_strata().load_document(source),"ordinary layered map"): return false
	if not await until(paused_publication,"Aviary admitted"): return false
	var layers: Dictionary = ui.strata.document().duplicate(true)
	if not check(not ui.applied.has("deckwalker") and not ui.deckwalker.visible,"no default changes"): return false
	var panel := _panel()
	if panel == null: return false
	check(Start.Kit.first_index(panel._draft.kit) == 1,"existing mount remains the first head")
	check(panel._test.disabled and not panel._apply.disabled,"preview cannot test an unapplied runner")
	panel._fields.health.value = 7
	panel._feel._section.select(2)
	panel._feel._actions.select(Handling.KEYS.keys().find("jump"))
	panel._feel._refresh()
	panel._feel._rebind(panel._feel._codes.get_item_index(KEY_D))
	if not check(panel.apply_start(),"apply on existing layered map / "+panel._message.text): return false
	if not await until(paused_publication,"runner mounted"): return false
	var authored: Dictionary = ui.authored_start().duplicate(true)
	check(ui.pilot_id()==1 and authored.deckwalker.health==7 and authored.deckwalker.handling.bindings.jump == KEY_D
		and authored.deckwalker.handling.bindings.right == KEY_SPACE,"rebound runner admitted")
	check(ui.strata.document()==layers and ui.applied.edits==source.setup.edits,"retained Play and decorative layers")
	if "--guest" in OS.get_cmdline_user_args() and DisplayServer.get_name() == "headless":
		var owner := identity()
		if not await until(func() -> bool: return ui.test_play.reason().is_empty(),"guest ready"): return false
		if not check(ui.test_play.request(),"disposable copy"): return false
		if not await until(func() -> bool: return not ui.test_play.running(),"guest returns"): return false
		check(ui.test_play.last_result.get("ok",false) and ui.test_play.last_result.cleaned and
			ui.test_play.last_result.start_pilot==1 and ui.test_play.last_result.can_return,
			"guest receipt / "+str(ui.test_play.last_result))
		check(host.paused and identity()==owner and ui.authored_start()==authored and ui.strata.document()==layers,
			"guest preserves the paused editor")
	panel = _panel()
	panel._runner.select(1)
	panel._runner.item_selected.emit(1)
	check(panel._draft.actor == 2 and panel._draft.handling == authored.deckwalker.handling and panel._draft.health == 7
		and panel._draft.kit == authored.deckwalker.kit and panel._test.disabled,"preview keeps map settings on reassignment")
	if not check(panel.apply_start(),"switch starting runner"): return false
	if not await until(paused_publication,"switch admitted"): return false
	if not check(ui.pilot_id()==2 and ui.applied.start_pilot==2 and ui.applied.deckwalker.actor==2,
			"runner identity drives actual pilot"): return false
	ui.set_camera(1)
	host.set_workbench_toggle_hold(true)
	if not check(ui.toggle_pause(),"play"): return false
	if not await advance("settle",36): return false
	var first: Dictionary = ui.actor_observation(2).equipment
	_tap(KEY_D)
	if not await advance("jump through rebound direction",6): return false
	check(_movement(2).last_move=="jump" and host.workbench_latched_movement().is_empty(),
		"a key rebound from D cannot also enable Helm movement")
	_tap(KEY_SPACE)
	if not await advance("latched right",4): return false
	check(host.workbench_latched_movement()=="D" and host.physical_actor_session._rigs[1]._action.move==Vector2.RIGHT,
		"rebound direction reaches the original movement latch")
	_tap(KEY_RIGHT)
	if not await advance("release alias",4): return false
	check(host.workbench_latched_movement().is_empty(),"arrow releases rebound movement latch")
	host.set_workbench_toggle_hold(false)
	if not await advance("release toggle",5): return false
	_paint_button(true)
	if not await advance("paint hold",3): return false
	_paint_button(false)
	if not await advance("paint release",3): return false
	var after: Dictionary = ui.actor_observation(2).equipment
	var edited: Array = ui.applied.edits.duplicate(true)
	check(edited.size() > authored.edits.size() and edited.slice(0,authored.edits.size()) == authored.edits,
		"live brush appends an authored stamp to Play")
	check(first.instance_id == after.instance_id and first.accepted_uses == after.accepted_uses
		and after.refused_uses == first.refused_uses,"paint cannot use a physical item")
	if not check(ui.toggle_pause(),"pause after paint"): return false
	if not await until(paused_publication,"retire brush"): return false
	panel = _panel()
	check(not panel._test.disabled and panel._runner.get_selected_id()==2,"active runner readback")
	if not check(panel.disable(),"disable / "+panel._message.text): return false
	if not await until(paused_publication,"disable settled"): return false
	check(not ui.applied.has("deckwalker") and not ui.deckwalker.visible and
		not ui.foreground.fade and not host.physical_actor_session.deckwalker,"no stale HUD, fade or gameplay")
	check(ui.applied.edits == edited and ui.strata.document() == layers
		and ui.applied[Setup.FINISH_REGION] == Aviary.GOAL and ui.applied.actors.size() == 2,
		"legacy layers, finish and cast survive opt-in and disable")
	if not check(ui.toggle_pause(),"original controls"): return false
	if not await advance("original actor",4): return false
	check(_movement(2).profile == "original" and not ui.actor_observation(2).equipment.has("rack"),
		"disable restores original controller and physical equipment")
	return check(ui.toggle_pause(),"return to edit")
