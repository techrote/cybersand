extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	if not await until(paused_publication,"ready"): return false
	if not check(ui.yard.create("relay"),"relay route"): return false
	if not await until(paused_publication,"relay installed"): return false
	if not check(ui.route.progress==0 and ui.pilot_id()==2,"Scout control"): return false
	var cast := identity()
	if not ui.toggle_pause() or not await advance("floating ferry",60): return false
	key(KEY_D,true)
	if not await until(func() -> bool: return ui.body_state(2).position.x>=258 or physical_tick()>300,"reach deck"): return false
	var miss := "--miss" in OS.get_cmdline_user_args()
	if not miss: key(KEY_H,true)
	key(KEY_D,false)
	await advance("latch",5)
	key(KEY_H,false)
	var ok := await until(func() -> bool: return ui.route.progress>=2 or physical_tick()>425,"board")
	key(KEY_D,false)

	if not check(ok and ui.route.progress==2 and ui.pilot_id()==1 and identity()==cast,"relay to hull / "+ui.route.status()): return false
	var before: Vector2 = ui.body_state(2).position
	await capture("relay-transfer")
	key(KEY_W,true)
	ok = await until(func() -> bool: return host.paused or physical_tick()>850,"east pier")
	key(KEY_W,false)
	if miss:
		evidence.append({"actor":ui.body_state(2).position,"boat":ui.body_state(1).position,"progress":ui.route.progress})
		return check(ok and not host.paused and ui.route.progress==2 and ui.body_state(2).position.y>315 and ui.body_state(1).position.x>=329,
			"an overboard Scout earns no arrival even when the boat crosses")
	if not check(ok and host.paused and ui.route.progress==3,"pause at east pier / "+ui.route.status()): return false
	if not await until(paused_publication,"all ticks published"): return false
	var after: Vector2 = ui.body_state(2).position
	var hull: Vector2 = ui.body_state(1).position
	evidence.append({"events":ui.route.receipts,"before":before,"after":after,"ferry":hull})
	await capture("relay-arrival")
	return check(cast==identity() and absf(after.x-hull.x)<40 and after.y<hull.y and after.x-before.x>25,
		"original Scout rides aboard to the checkpoint / "+str(after)+" "+str(hull))
