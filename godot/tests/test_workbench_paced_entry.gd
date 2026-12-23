extends "res://tests/test_workbench_ferry.gd"

# Cost control only. The Relay ferry and the whole harbour stay in place.
# Identical freshly authored drop above open Water. Hold neutral from start.
# No pose/force injection and no course score for this comparison.
var meter := preload("res://tests/workbench_pace_meter.gd").new()

func exercise() -> bool:
	var doc := Ferry.build(ui.applied.liquid_policy)
	var model := "pixeltank_amphibian_virtual" if "--amphibian" in OS.get_cmdline_user_args() else Ferry.SCOUT
	doc.actors[1] = Setup.instance(model,2,Vector2(383,224))
	if not check(ui.apply(doc),"apply matched hull / "+ui.message): return false
	if not await until(paused_publication,"Harbour ready"): return false
	if not check(ui.pilot_instance(2) and ui.tracked_pilot() and physical_tick()==0,"same dry start"): return false
	ui.workspace_layout.open_scene(true)
	if "--share" in OS.get_cmdline_user_args():
		ui.scene_composer.live.share.pressed.emit()
		if not await until(func() -> bool: return host.workbench_mechanics.active(),"lease"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(88,196),Vector2i(336,194))
	if not await meter.start(host,ui,"relay"): return false
	var owners := identity()
	var step := physical_tick()
	var begin: Vector2 = ui.body_state(2).position
	meter.mark("entry")
	if not check(ui.toggle_pause(),"play"): return false
	if not await until(func()->bool: return physical_tick()>=step+120 or host.paused,"splash"): return false
	var wet: Vector2 = ui.body_state(2).position
	meter.mark("immersed")
	if not await until(func()->bool: return physical_tick()>=step+480 or host.paused,"aftermath"): return false
	var end: Vector2 = ui.body_state(2).position
	meter.stop()
	if not host.paused: ui.toggle_pause()
	evidence.append({"model":model,"start":begin,"entry":wet,"end":end,"steps":physical_tick()-step})
	await capture(model)
	return check(owners==identity() and physical_tick()-step>=480 and begin.y<Ferry.WATERLINE and end.y>Ferry.WATERLINE-12,
		"same owners and Water entry")
