extends "res://tests/test_workbench_tideworks.gd"

# One six-actor start and ordinary keys across all arms. Timing includes
# drawing and gameplay. Do not capture or write files in the window.
func exercise() -> bool:
	var arm := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--arm="): arm = arg.trim_prefix("--arm=")
	if not check(arm in ["plain","scene","drive","record"],"Comparison arm"): return false
	if not ui.yard.create("tideworks") or not await until(paused_publication,"Ready"): return false
	if arm!="plain": ui.workspace_layout.open_scene(arm!="scene")
	await process_frame
	var fingerprint := JSON.stringify(ui.applied,"",true,true).sha256_text()
	if not ui.toggle_pause() or not await advance("Settle",60): return false
	var origin := pose(2)
	var desk: Control = ui.run_desk
	if arm=="record" and not desk.arm(): return false
	var times := PackedInt64Array()
	var native := native_tick()
	var step := physical_tick()
	var manual: int = host.physical_actor_session.bridge.manual_step_count()
	var drawn := Engine.get_frames_drawn()
	var started := Time.get_ticks_usec()
	var last := started
	key(KEY_D,true)
	var brake := -1
	var helm := -1
	var depart := 0.0
	var throttle := false
	while physical_tick()<step+420:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now-last)
		last = now
		if now-started>30000000: return false
		var clock := physical_tick()-step
		if brake<0 and pose(2).x>=pose(1).x-10:
			key(KEY_D,false)
			key(KEY_H,true)
			brake = clock
		if brake>=0 and clock==brake+8: key(KEY_H,false)
		if clock>=255 and helm<0:
			helm = clock
			depart = pose(2).x
			key(KEY_H,false)
			if not ui.pilot_instance(1): return false
		if helm>=0 and clock>=helm+6 and not throttle:
			key(KEY_W,true)
			throttle = true
	var dt := float(last-started)*0.000001
	var ticks := native_tick()-native
	var steps := physical_tick()-step
	var accepted: int = host.physical_actor_session.bridge.manual_step_count()-manual
	var frames := Engine.get_frames_drawn()-drawn
	key(KEY_W,false)
	if arm=="record": desk.record_or_stop()
	var ordered := times.duplicate()
	ordered.sort()
	var stats := {"arm":arm,"elapsed":dt,"native_ticks":ticks,"steps":steps,"manual":accepted,"frames":frames,
		"native_hz":ticks/dt,"actor_hz":steps/dt,"fps":frames/dt if DisplayServer.get_name()!="headless" else -1,
		"p95_ms":ordered[ceili(ordered.size()*0.95)-1]*0.001,"p99_ms":ordered[ceili(ordered.size()*0.99)-1]*0.001,
		"load":pose(2),"deck":pose(1),"board":absf(depart)-origin.x,"ship":pose(2).x-absf(depart),
		"brake":brake,"helm":helm,"view":host.current_view_size,"recipe":fingerprint,"target":Engine.physics_ticks_per_second}
	if arm=="record":
		var capture: Dictionary = desk.recorder.last.duplicate()
		capture.erase("raw")
		stats["recorder"] = capture
	print("HARBOUR_PACE ",JSON.stringify(stats))
	stats["frame_us"] = times
	evidence.append(stats)
	return check(brake>0 and brake+10<helm and steps>=420 and steps==accepted and stats.board>50 and stats.ship>8 and absf(pose(2).x-pose(1).x)<22 and pose(2).y<pose(1).y,"Crossed pier and stayed on moving deck")
