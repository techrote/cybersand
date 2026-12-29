extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	if not ui.yard.create("twins") or not await until(paused_publication,"Two scouts"): return false
	ui.workspace_layout.open_scene(true)
	var desk: Control = ui.run_desk
	var before := identity()
	desk.shortcut.pressed.emit()
	await process_frame
	if not check(desk.visible and desk.record_or_stop() and desk.recorder.active and not desk.recorder.recording,"Arm on pause"): return false
	desk.trail.button_pressed = true
	if not ui.toggle_pause() or not await advance("Settle",52): return false
	key(KEY_D,true)
	if not await advance("Run A",98): return false
	key(KEY_D,false)
	await capture("running")
	if not ui.toggle_pause() or not await until(paused_publication,"Pause to finish"): return false
	if not await until(func() -> bool: return desk.history.size()==1,"Run results"): return false
	var a: Dictionary = desk.history[0]
	if not check(a.result.actor_steps==a.result.manual_steps and a.result.actor_steps>100 and a.result.native_ticks>0 \
			and a.path.size()>10 and a.result.p95_ms>=0,"Capture both clocks and pilot path"): return false
	desk.compare.pressed.emit()
	if not check(desk.pinned.number==a.number and desk.arm(1.5),"Pin A and time B"): return false
	ui.workspace_layout.toggle_canvas()
	if not check(not desk.visible and desk.recorder.active,"Focus on play"): return false
	if not ui.toggle_pause(): return false
	key(KEY_A,true)
	if not await until(func() -> bool: return not desk.recorder.active,"Timed sample"): return false
	key(KEY_A,false)
	ui.workspace_layout.toggle_canvas()
	if not ui.toggle_pause() or not await until(paused_publication,"Finish B"): return false
	await process_frame
	await capture("compare")
	if not check(desk.history.size()==2 and desk.visible and desk.save() and FileAccess.file_exists(desk.exported),"Return and export"): return false
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(desk.exported))
	check(saved.reference.number==a.number and saved.run.result.actor_steps>0 and saved.run.result.native_ticks>0 and not saved.run.result.raw.is_empty(),"Comparison includes reference and samples")
	for item: Dictionary in desk.history:
		var stats: Dictionary = item.result.duplicate()
		stats.erase("raw")
		evidence.append({"run":item.number,"samples":item.path.size(),"stats":stats})
	return check(before==identity() and desk.arm() and desk.record_or_stop() and not desk.recorder.active,"Cancel an arm without touching play state")
