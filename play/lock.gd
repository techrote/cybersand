
const TIMBER := Vector2(232,212)
func water(r: Rect2i) -> int: return int(host.simulation_worker._world.water_experiment_observation(r.position,r.size).water_integer)
func spots() -> String: return str([1,2,3].map(func(i: int) -> Vector2: return ui.body_state(i).get("position",Vector2.ZERO).round()))
func seen(at: Vector2) -> bool: return Rect2(host.camera_origin,Vector2(host.current_view_size)).has_point(at)
func rows_(label: String) -> void: print("HAND ",label," port ",water(Rect2i(267,310,481,114))," above ",water(Rect2i(60,90,200,122))," at ",spots()," pilot ",ui.pilot_id()," course ",ui.route.status()," sees the timber ",seen(TIMBER)," view ",host.current_view_size," fps ",Engine.get_frames_per_second()," fault '",host.workbench_mechanics.fault,"'")
func play_lock() -> bool:
	print("HAND controls ",str(controls("BaseButton").map(func(c: Control) -> String: return str(c.get("text"))).filter(func(t: String) -> bool: return not t.is_empty())).left(1500))
	await shot("start"); rows_("start")
	if not await click("Share Structures"): return false
	var m: Node = host.workbench_mechanics
	if not await until(func() -> bool: return m.active(),"Structures takes the harbour",15000): print("HAND ",m.last_action); return false
	await wait(20); await key(KEY_P)
	if not await until(func() -> bool: return ui.pilot_id()==2,"Wisp lands and the ferry has the helm",15000): rows_("no landing"); return false
	await key(KEY_P); await wait(20); rows_("landed"); await shot("landed")
	if not await click("Pick"): return false
	click_at(cell(TIMBER)); await wait(12); await shot("picked")
	if not await click("Split"): return false
	await wait(12); print("HAND split ",str(m.last_action).left(200)); await key(KEY_P); await wait(90); rows_("pouring"); await shot("pouring")
	if not await click("Follow pilot"): return false
	for i: int in 5: click_wheel(cell(ui.body_state(2).position),true); await wait(3)
	await wait(20); rows_("close on the ferry"); say(not seen(TIMBER),"the pouring timber is out of sight"); await shot("ferry")
	press(KEY_W,true); var t := Time.get_ticks_msec(); var worst := 0.0; var last := Time.get_ticks_usec()
	while not host.paused and Time.get_ticks_msec()-t < 25000:
		await process_frame; var now := Time.get_ticks_usec(); worst = maxf(worst,(now-last)/1000.0); last = now
	press(KEY_W,false); await wait(25); rows_("docked"); print("HAND crossing took ",Time.get_ticks_msec()-t," ms, longest frame %.0f ms" % worst); await shot("docked")
	if not say(ui.route.progress==2,"Wisp carried east on the ferry"): return false
	await click("Overview"); await wait(30); rows_("looking back"); await shot("back")
	for leg: Array in [[1,KEY_D,3],[3,KEY_W,4]]:
		if not await cast(leg[0]) or not await click("Pilot"): print("HAND selected ",ui._selected if "_selected" in ui else "?"," busy ",ui.busy()," reason ",find("Pilot").tooltip_text); await shot("nopilot"); return false
		await wait(6); await key(KEY_P); await wait(10); press(leg[1],true); t = Time.get_ticks_msec()
		await until(func() -> bool: return host.paused,"leg %d" % leg[2],20000); press(leg[1],false); await wait(25); rows_("leg %d after %d ms" % [leg[2],Time.get_ticks_msec()-t])
		if not say(ui.route.progress==leg[2],"leg %d" % leg[2]): await shot("stuck"); return false
	await shot("end"); return true
func cast(id: int) -> bool: # The row of the cast list that carries this number.
	for l: Control in controls("ItemList")+controls("Tree"):
		if l is ItemList:
			for i: int in l.item_count:
				if ("  #%d " % id) in l.get_item_text(i) and not "bearing" in l.get_item_text(i): click_at(l.get_global_transform_with_canvas()*(l.get_item_rect(i).get_center()-Vector2(0,l.get_v_scroll_bar().value))); await wait(6); return true
	return say(false,"cast row #%d" % id)
