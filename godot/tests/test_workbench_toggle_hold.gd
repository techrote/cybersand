extends "res://tests/test_workbench_session_lifetime.gd"

# Use the same flags as test_workbench_overdue.gd. Exercise short live transfers
# independent of the radio itinerary. All keys go through the viewport.
var _watch_pilot := 0
var _last_step := -1

func _axes(action: Dictionary) -> Vector2:
	if action.has("pixelflyers"):
		var flight: Dictionary = action.pixelflyers
		return Vector2(flight.torque,-flight.thrust)
	return action.get("move",Vector2.ZERO)

func _read_drive() -> Dictionary:
	var session: Node = host.physical_actor_session
	var slot: int = ui.pilot_slot
	return {"pilot":ui.pilot_id(),"model":session._definitions[slot].model,
		"step":session.tick,"rapier":session.bridge.manual_step_count(),
		"generation":session._generations[slot],"sequence":session._sequences[slot],
		"admitted":_axes(session._commands[slot]),"applied":_axes(session._rigs[slot]._action),
		"focus":host._actor_window_has_focus(),"rearm":host._actor_input_rearm,"modal":ui.modal_input_blocked(),"latch":host.workbench_latched_movement()}

func _observe_transfer() -> void:
	if _watch_pilot == 0 or physical_tick() == _last_step: return
	var row := _read_drive()
	evidence.append(row)
	check(row.step == _last_step+1 and row.pilot == _watch_pilot and row.latch.is_empty()
		and row.admitted == Vector2.ZERO and row.applied == Vector2.ZERO,
		"Every pre-tap step is neutral, including any drift / "+str(row))
	_last_step = row.step

func _echo(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = true
	Input.parse_input_event(event)

func _transfer(id: int, held: Key) -> bool:
	var old: int = ui.pilot_id()
	if not check(ui.pilot_instance(id) and ui.pilot_id()==id
			and host.physical_actor_session.workbench_control(old).lease_remaining==0
			and host.workbench_latched_movement().is_empty(),"Pilot change clears old lease and latch"): return false
	_watch_pilot = id
	_last_step = physical_tick()
	physics_frame.connect(_observe_transfer)
	_echo(held)
	var ok := await advance("Repeat while held on pilot %d"%id,7)
	key(held,false)
	if ok: ok = await advance("Released but no fresh tap on pilot %d"%id,5)
	_observe_transfer()
	physics_frame.disconnect(_observe_transfer)
	_watch_pilot = 0
	return ok and failures.is_empty() and check(not host._actor_input_rearm,"Ready for a fresh tap")

func _expect(label: String, axes: Vector2) -> bool:
	if not await advance(label,4): return false
	var row := _read_drive()
	row["label"] = label
	evidence.append(row)
	print("HELM ",row)
	return check(axes.is_equal_approx(row.admitted) and axes.is_equal_approx(row.applied),
		label+" / "+str(row))

func _tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func exercise() -> bool:
	if not await until(paused_publication,"Initial World"): return false
	if not await until(func() -> bool: return is_instance_valid(ui.playbook) and ui.playbook.visible,"Playbook"): return false
	if not check(ui.playbook.select_map("overdue") and ui.playbook.launch(),"Select night post"): return false
	ui.wideworld.confirm.hide()
	ui.wideworld.confirm.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and ui.route._rows.size()==12,"Install expedition"): return false
	await process_frame
	if not check(ui.route.radio.focus_job() and ui.pilot_id()==1,"Pilot Scout"): return false
	for frame: int in 6: await process_frame
	root.size = Vector2i(1280,720)
	var toggle: CheckButton = ui.scene_composer.live.toggle_hold
	if not check(not toggle.button_pressed and not host.workbench_toggle_hold,"Hold to move by default"): return false
	if not check(ui.toggle_pause(),"Play") or not await advance("Neutral",6): return false
	key(KEY_D,true)
	if not await _expect("Ordinary held D",Vector2.RIGHT): return false
	key(KEY_D,false)
	if not await _expect("Ordinary release",Vector2.ZERO): return false
	toggle.button_pressed = true
	ui.helm._log.pressed.emit()
	if not check(host.workbench_toggle_hold,"Drive toggle enabled") or not await advance("Rearm",4): return false
	_tap(KEY_D)
	if not await _expect("Scout tap persists",Vector2.RIGHT): return false
	if not check(ui.helm.visible and ui.helm.get_global_rect().end.x<=1280 and ui.helm._goal.size.x>120,"Compact Helm fits"): return false
	await capture("scout")
	_tap(KEY_A)
	if not await _expect("Opposite replaces direction",Vector2.LEFT): return false
	_tap(KEY_LEFT)
	if not await _expect("Alias releases axis",Vector2.ZERO): return false
	key(KEY_S,true)
	if not await _expect("Momentary brake",Vector2.DOWN): return false
	key(KEY_S,false)
	if not await _expect("Brake released",Vector2.ZERO): return false
	key(KEY_D,true)
	if not await _expect("Drive into pause",Vector2.RIGHT): return false
	if not check(ui.toggle_pause() and host.workbench_latched_movement().is_empty(),"Pause clears latch"): return false
	if not await until(paused_publication,"Paused") or not check(ui.toggle_pause(),"Resume"): return false
	_echo(KEY_D)
	if not await _expect("Held repeat after resume",Vector2.ZERO): return false
	key(KEY_D,false)
	if not await _expect("Neutral until new press",Vector2.ZERO): return false
	_tap(KEY_D)
	if not await _expect("Fresh press after resume",Vector2.RIGHT): return false
	var field := LineEdit.new()
	root.add_child(field)
	field.grab_focus()
	key(KEY_A,true)
	if not await _expect("Typing cancels drive",Vector2.ZERO): return false
	if not check(field.has_focus() and host.workbench_latched_movement().is_empty(),"Editor owns input"): return false
	field.release_focus()
	field.queue_free()
	_echo(KEY_A)
	if not await _expect("Typing key still held",Vector2.ZERO): return false
	key(KEY_A,false)
	if not await _expect("After typing",Vector2.ZERO): return false
	key(KEY_D,true)
	if not await _expect("Scout before takeover",Vector2.RIGHT) or not await _transfer(2,KEY_D): return false
	_tap(KEY_W)
	if not await _expect("Wisp thrust persists",Vector2.UP): return false
	key(KEY_D,true)
	if not await _expect("Wisp independent torque",Vector2(1,-1)) or not await _transfer(3,KEY_D): return false
	_tap(KEY_W)
	if not await _expect("Runner thrust persists",Vector2.UP): return false
	_tap(KEY_A)
	if not await _expect("Runner independent steering",Vector2(-1,-1)): return false
	_tap(KEY_W)
	if not await _expect("Runner releases thrust alone",Vector2.LEFT): return false
	ui.helm._release.pressed.emit()
	if not await _expect("Release all",Vector2.ZERO): return false
	ui.helm._keys[KEY_W].pressed.emit()
	if not await _expect("Mouse tap thrust",Vector2.UP): return false
	await capture("runner")
	host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not await _expect("Focus loss",Vector2.ZERO): return false
	_tap(KEY_W)
	if not await _expect("After focus",Vector2.UP): return false
	toggle.button_pressed = false
	if not await _expect("Disable clears remaining drive",Vector2.ZERO): return false
	if not check(ui.toggle_pause(),"Pause to retry"): return false
	if not await until(paused_publication,"Paused for retry"): return false
	var prior: Node = host.physical_actor_session
	var before: int = prior.get_instance_id()
	if not check(ui.route.retry(),"Retry"): return false
	if not await until(func() -> bool: return paused_publication() and host.physical_actor_session.get_instance_id()!=before,"Reinstalled"): return false
	if not check(ui.pilot_id()==1 and host.workbench_latched_movement().is_empty(),"Fresh Scout"): return false
	ui.helm._log.pressed.emit()
	return check(not ui.helm.trace.rows.is_empty() and FileAccess.file_exists(ui.helm.trace.file),"Trace saved")
