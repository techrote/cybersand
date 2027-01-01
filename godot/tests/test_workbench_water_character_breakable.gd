extends "res://tests/test_workbench_worlds.gd"
## The same live Water laws while Structures holds the World and Main owns its turns:
## changed at once, ramped by turns, refused with a reason, and with distance detail.
const Laws = preload("res://scripts/workbench_water_laws.gd")

func exercise() -> bool:
	current_scene = host
	take(host)
	var setup: Dictionary = Setup_.fresh(ui._liquids.bridge.default_liquid_policy(),Vector2i(1024,512))
	setup.edits.append([0,488,1024,24,Setup_.WALL])
	setup.edits.append([0,200,8,288,Setup_.WALL])
	setup.edits.append([1016,200,8,288,Setup_.WALL])
	setup.edits.append([8,340,1008,148,Setup_.WATER])
	setup.edits.append([8,280,200,60,Setup_.WATER])
	setup.edits.append([500,240,12,248,31])
	setup.edits.append([440,230,140,10,31])
	if not check(ui.apply(setup),"a pool with a bridge in it / "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.busy() and not ui.applied.is_empty() and ui.applied.extent == [1024,512] and host.pending_microscenario_apply.is_empty(),"it opens"): return false
	ui.breakable.want(true)
	if not await until(func() -> bool: return ui.breakable.awake,"it is breakable / "+str(ui.message)): return false
	ctl = host.workbench_mechanics
	var shipped := Laws.gameplay()
	var water := str(wave().water_quantity)
	if not check(host.workbench_mechanical_active() and Laws.differences(law(),shipped).is_empty(),"Structures holds a World under the shipped law"): return false
	# Paused: Main owns the World and nothing is under way, so the answer is immediate.
	if not host.paused: ui.toggle_pause()
	if not await until(func() -> bool: return not ctl.material.pending(),"the turn ends"): return false
	var lively := Laws.shaped(shipped,{"spray":70,"flow":-50})
	check(ask(lively,0).get("accepted",false) and Laws.differences(law(),lively).is_empty(),"a law is taken at once while paused")
	check(ask(shipped,40).get("accepted",false) and left() == 40,"a ramp waits while paused")
	for i: int in 20: await process_frame
	check(left() == 40,"and does not move")
	var turns: int = ctl.completed_intervals
	check(ui.step_once(),"one step / "+str(ui.message))
	if not await until(func() -> bool: return ctl.completed_intervals == turns+1 and not ctl.material.pending(),"one turn"): return false
	check(left() == 39,"one turn moves one tick: %d left" % left())
	# Playing, with the bridge cut so that it falls through the Water.
	if not await until(func() -> bool: return not ui.step_pending and not ui.busy(),"the step is over"): return false
	check(ui.toggle_pause() and not host.paused,"it plays / "+str(ui.message))
	ui.breakable.radius = 12
	check(ui.breakable.blast(Vector2i(505,300)),"the post is cut / "+str(ui.message))
	if host.paused: check(ui.toggle_pause(),"it plays on / "+str(ui.message))
	if not await until(func() -> bool: return ctl.completed_intervals >= turns+60,"sixty turns, fault '%s', paused %s" % [ctl.fault,host.paused]): return false
	check(Laws.differences(law(),shipped).is_empty() and left() == 0,"the ramp ended at the shipped law: %s" % [Laws.differences(law(),shipped)])
	var detailed := Laws.changed(lively,{"workbench_wave_lod":1,"workbench_wave_lod_near":64,"workbench_wave_lod_far":256,"workbench_wave_lod_band":0,"workbench_wave_lod_hold":5})
	ui._set_view(Vector2(0,200),Vector2i(128,128))
	var id: int = host.request_wave_law(detailed,10)
	if not await until(func() -> bool: return int(host.wave_law_state().receipt.get("request_id",0)) == id,"an answer while playing"): return false
	check(host.wave_law_state().receipt.accepted,"a law is taken while turns are under way")
	turns = ctl.completed_intervals
	if not await until(func() -> bool: return ctl.completed_intervals >= turns+40,"forty turns"): return false
	check(Laws.differences(law(),detailed).is_empty(),"it runs")
	var tiers: Dictionary = wave().detail
	check(int(tiers.near) > 0 and int(tiers.coarse)+int(tiers.far) > 0,"far Water is under the cheaper laws: %s" % tiers)
	check(int(str(wave().water_quantity)) <= int(water),"no Water appears: %s of %s" % [wave().water_quantity,water])
	ui.toggle_pause()
	if not await until(func() -> bool: return host.paused and not ctl.material.pending(),"paused"): return false
	check(str(ask({"workbench_wave_flow":true,"workbench_wave_gain":100000},0).get("refusal","")).contains("gains outside"),"a refusal has its reason")
	check(Laws.differences(law(),detailed).is_empty(),"and changes nothing")
	return check(ctl.fault.is_empty() and ask(shipped,0).get("accepted",false) and Laws.differences(law(),shipped).is_empty(),"back to the shipped law")

func wave() -> Dictionary: return host.wave_law_state().wave
func law() -> Dictionary: return wave().get("law",{})
func left() -> int: return int(wave().get("ramp",{}).get("left",-1))

func ask(options: Dictionary, ticks: int) -> Dictionary:
	return host.wave_law_state().receipt if check(host.request_wave_law(options,ticks) > 0,"it can be asked") else {}
