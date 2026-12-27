extends "res://tests/test_workbench_worlds.gd"

## A full-size scripted pass through the same Breakable switch, five local
## blasts and Again available on the Tide Mill map. No scenery becomes Play.
func exercise() -> bool:
	current_scene = host
	node_added.connect(func(node: Node) -> void:
		if node.name == "Main" and node.get_script() != null and not node is FocusHost: node.set_script(FocusHost))
	take(host)
	if not check(Maps._install(ui,"tidemill",""),"Open Tide Mill"): return false
	if not await until(func() -> bool:
		return not ui.busy() and ui._name.text == "tidemill" and ui.applied.get("art_receipts",[]).size() == 2,
		"Foundry and rear pumps"): return false
	for frame: int in 10: await process_frame
	# Exercise the ordinary Desk choice without relying on --desk across a rebuild.
	ui.navigator.set_compact(true)
	if not check(ui.navigator.compact,"Compact Desk before cuts"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"Breakable live"): return false
	ctl = host.workbench_mechanics
	ui.set_camera(2)
	ui.breakable.radius = 14
	if host.paused: ui.toggle_pause()
	await spend(90)
	if not check(ctl.gave == 0 and loose() == 0 and ui.pilot_id() == 1,"Intact gallery"): return false
	await capture("mill-start")
	for cut: Array in [[1024,498,42,"drain"],[1024,262,85,"header"],[781,828,40,"west"],
			[1346,623,24,"east"],[1556,623,61,"gallery"]]:
		ctl.settle_for_pause()
		if not check(ui.breakable.blast(Vector2i(cut[0],cut[1])),"Blast "+cut[3]): return false
		await spend(cut[2])
		if not check(ctl.fault.is_empty(),"No hold · "+ctl.fault): return false
		evidence.append({"part":cut[3],"turn":ctl.completed_intervals,"broken":ctl.gave,"loose":loose()})
		await capture("mill-"+cut[3])
	if not check(ctl.gave > 0 and loose() > 0,"Broken mill has loose structure"): return false
	await spend(214)
	await capture("mill-landing")
	ctl.settle_for_pause()
	var old: int = current_scene.get_instance_id()
	if not check(ui.breakable.again(),"Again"): return false
	if not await until(func() -> bool:
		return is_instance_valid(current_scene) and current_scene.get_instance_id() != old \
			and current_scene.get("shared_workbench") != null and current_scene.shared_workbench.breakable.awake,
		"Fresh mill"): return false
	take(current_scene)
	if not check(ui.navigator.compact and not is_instance_valid(ui.playbook),"Again keeps Desk without Maps"): return false
	if host.paused: ui.toggle_pause()
	await spend(30)
	await capture("mill-again")
	ctl.settle_for_pause()
	return check(ctl.fault.is_empty() and loose() == 0 and ctl.gave == 0 and ui.pilot_id() == 1 \
		and ui.applied.get("art_receipts",[]).size() == 2,"Restored structure, pilot and pump records")
