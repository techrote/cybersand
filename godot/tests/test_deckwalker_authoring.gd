extends "res://tests/test_deckwalker_input.gd"

# Use the ordinary Ctrl+Shift+D editor on a mixed cast. Never hand text, keys or a
# test-play request through to the runner while start changes are pending.
func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	root.size = Vector2i(1280,720)
	if not check(ui.apply(_fixture()),"install start"): return false
	if not await until(paused_publication,"ready"): return false
	var initial := identity()
	for down: bool in [true,false]:
		var chord := InputEventKey.new()
		chord.keycode = KEY_D
		chord.physical_keycode = KEY_D
		chord.ctrl_pressed = true
		chord.shift_pressed = true
		chord.pressed = down
		Input.parse_input_event(chord)
		Input.flush_buffered_events()
	for i: int in 6: await process_frame
	var panel: Window = ui.deckwalker.panel
	if not check(is_instance_valid(panel) and panel.visible and ui.modal_input_blocked(),
			"Ctrl+Shift+D opens exclusive authoring controls"): return false
	await capture("deckwalker-start",panel)
	check(panel.size.x <= 1280 and panel.size.y <= 720,"window fits desktop")
	check(panel._body.size.x+20 <= panel.size.x,"both columns fit without horizontal scrolling")
	check(panel._runner.item_count == 2 and panel._runner.get_selected_id() == 1,"two distinct pilots")
	panel._fields.health.get_line_edit().grab_focus()
	_tap(KEY_BACKSLASH)
	_tap(KEY_T)
	_tap(KEY_Y)
	for i: int in 3: await process_frame
	check(ui.applied.deckwalker.handling.profile == "arcade" and host.paused and physical_tick() == 0,
		"focus excludes live hotkeys and simulation")
	panel._fields.health.get_line_edit().release_focus()
	panel._feel._fields.speed[1].value = 99
	check(ui.applied.deckwalker.handling.arcade.speed == 99 and identity() == initial,
		"live speed edit changes the applied bank without replacing a single body")
	panel._feel._section.select(2)
	panel._feel._refresh()
	panel._feel._actions.select(Handling.KEYS.keys().find("jump"))
	panel._feel._refresh()
	check(panel._feel._codes.get_selected_id() == KEY_T,"shows the rebound Jump key")
	check(panel._legend.text.contains("T jump") and panel._legend.text.contains("Y use"),
		"current keys are visible together")
	await capture("deckwalker-keys",panel)
	panel.size = Vector2i(660,420)
	for i: int in 3: await process_frame
	check(panel._body.vertical and panel._body.size.x + 20 <= panel.size.x,
		"narrow window stacks the two sections without horizontal scrolling")
	panel._fields.health.value = 5
	panel._fields.x.value = 272
	check(panel._dirty and ui.applied.deckwalker.health != 5,"health and spawn are staged")
	panel._runner.select(1)
	panel._runner.item_selected.emit(1)
	check(panel._draft.actor == 1 and panel._runner.get_selected_id() == 1 and panel._dirty,
		"changing pilot cannot discard staged edits")
	panel._launch(ui.test_play.request)
	check(panel.visible and identity() == initial,"no Test copy from dirty controls")
	if not check(panel.apply_start(),"author acknowledges start / "+panel._message.text): return false
	if not await until(paused_publication,"restart admitted"): return false
	check(ui.applied.deckwalker.health == 5 and ui.applied.actors[0].spawn[0] == 272
		and ui.applied.deckwalker.handling.arcade.speed == 99 and ui.deckwalker.health == 5,
		"one accepted start contains both live and staged edits")
	return check(identity().session != initial.session and ui.pilot_id() == 1,"new owner installed with authored pilot")
