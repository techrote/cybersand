extends "res://tests/test_workbench_tideworks.gd"

func wait_stage(count: int, ticks: int) -> bool:
	var end := physical_tick()+ticks
	if not await until(func() -> bool: return ui.route.progress>=count or physical_tick()>=end or host.paused,"Stage %d" % count): return false
	var points := []
	for a: Dictionary in ui.applied.actors: points.append(pose(a.id))
	evidence.append({"poses":points,"at":physical_tick(),"route":ui.route.receipts.duplicate(true),"status":ui.route.status()})
	print("ORDER ",physical_tick()," ",ui.route.status()," ",points," ",ui.route.receipts)
	return check(ui.route.progress==count, "Stage %d · %s" % [count,ui.route.status()])

func exercise() -> bool:
	var id := "dispatch"
	if "--airmail" in OS.get_cmdline_user_args(): id = "airmail"
	if "--lifeline" in OS.get_cmdline_user_args(): id = "lifeline"
	if "--copperlight" in OS.get_cmdline_user_args(): id = "copperlight"
	if "--skyletter" in OS.get_cmdline_user_args(): id = "skyletter"

	if not check(ui.yard.create(id),"Open shift · "+str(ui.message)) or not await until(paused_publication,"Ready"): return false
	ui.workspace_layout.open_scene(true)
	await process_frame
	ui.route.show_progress()
	if id in ["copperlight","skyletter"]:
		ui.navigator.set_compact(true)
		for frame: int in 8: await process_frame
		if not check(ui.strata.enabled(),"Layered dispatch"): return false
		await capture("copperlight")
		if not ui.compare_play(): return false
		await capture("play-only")
		if not ui.compare_play(): return false

	var owner := identity()
	if id == "lifeline":
		if not ui.select_instance(2) or not ui.toggle_pause() or not await advance("Settle vessels",48): return false
		var deck: Control = ui.scene_composer.live
		deck.refresh()
		deck.gear.attach.button_down.emit()
		deck.gear.attach.pressed.emit()
		key(KEY_W,true)
		var towed := await wait_stage(1,230)
		key(KEY_W,false)
		await capture("rescue")
		if not towed: return false
		var tow: Dictionary = ui.route.receipts[0].evidence
		return check(identity()==owner and tow.loaded_steps>1 and tow.load>0 and tow.travel>=6 and host.paused,"Tow skiff under tension")
	var air := id in ["airmail","skyletter"]
	if not ui.toggle_pause(): return false
	if not air:
		if not await advance("Settle",60): return false
		key(KEY_D,true)
		if not await until(func() -> bool: return pose(2).x>=pose(1).x-10 or physical_tick()>240,"Drive on"): return false
		key(KEY_D,false)
		if not await pulse([KEY_H],8,"Brake"): return false
	var boarded := await wait_stage(1 if air else 2,220)
	await capture("on-deck")
	if not boarded: return false
	var board: Dictionary = ui.route.receipts.back().evidence
	if not check(board.bearing_steps==10 and board.slide<=1 and ui.pilot_id()==(3 if air else 1),"Physical transfer"): return false
	if not await advance("Helm",6): return false
	key(KEY_W,true)
	var delivered := await wait_stage(2 if air else 3,320)
	key(KEY_W,false)
	await capture("delivery")
	if not delivered: return false
	var carry: Dictionary = ui.route.receipts.back().evidence
	if not check(carry.coverage>=0.85 and carry.bearing_steps>=24 and carry.travel>=8.0 and host.paused,"Deck still carrying the load at arrival"): return false
	if not await until(paused_publication,"Unload"): return false
	if air: return check(identity()==owner,"One harbour")
	var drive: Control = ui.scene_composer.live
	drive.refresh()
	drive._stage.pressed.emit()
	if not check(ui.pilot_id()==5,"Take the next pilot in Drive") or not ui.toggle_pause() or not await advance("Atlas",6): return false
	if not await pulse([KEY_H,KEY_G],80,"Feet") or not await pulse([KEY_M],6,"Grapple"): return false
	key(KEY_K,true)
	var lifted := await wait_stage(4,85)
	key(KEY_K,false)
	await capture("night-shift")
	if not lifted: return false
	if not check(identity()==owner and ui.route.receipts.back().evidence.raised>=5 and host.paused,"Freight secured in same session"): return false
	if not await until(paused_publication,"Wrap up"): return false
	drive.refresh()
	drive._retry.pressed.emit()
	drive._retry_prompt.hide()
	drive._retry_prompt.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and identity().generation!=owner.generation,"Restart"): return false
	return check(ui.pilot_id()==2 and ui.route.receipts.is_empty() and ui.route.progress==0,"First pilot ready for replay")
