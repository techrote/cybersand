extends "res://tests/test_industry_service_district.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting
# Choose short starting positions via Setup. Never relocate a live rig.
func exercise() -> void:
	var start: Dictionary = bench.authored_start().duplicate(true)
	var game: Control = bench.deckwalker.pressure
	if not check(start.deckwalker.has("pressure") and start.actors.size()==10,"complete Pressure start"): return
	var cfg: Dictionary = start.deckwalker.pressure
	var cells: PackedByteArray = bench._material_baseline.cells
	var layer: Dictionary = bench.strata.document()
	var label := "Pressure-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var problem := Doc.write_named(label,start,{},bench._material_baseline,layer,false)
	if not check(problem.is_empty(),"save "+problem): return
	var restored := Doc.read_named(label)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Setup._path(label)))
	if not check(restored.get("layered",false),"saved start decoded"): return
	check(restored.document==layer and restored.baseline.cells==cells,"every Play and layer byte")
	check(restored.setup==Setup.canonical_start(JSON.parse_string(JSON.stringify(start,"",true,true))),"every actor, pressure contract, stock and machine")
	for bad: Dictionary in [{"dry":0},{"dry":17},{"basin":[2040,550,50,50]},{"gate":999},{"spill":0},{"store":999},{"collect":1},{"bypass":4},{"extra":0}]:
		var broken := start.duplicate(true)
		broken.deckwalker.pressure.merge(bad,true)
		check(Setup.validate(broken)!="","refuse "+str(bad))
	if not await until(func() -> bool: return not bench.busy() and controller.active(),"Structures available"): return
	for frame: int in 8: await process_frame
	await capture("pressure-arrival")
	if not check(game.open(),"open rules"): return
	for frame: int in 3: await process_frame
	await capture("pressure-rules",game.panel)
	game.panel.hide()
	if "--guest" in OS.get_cmdline_user_args():
		var guest: Node = bench.test_play
		if not await until(func() -> bool: return guest.reason().is_empty(),"Test ready"): return
		if not check(guest.request(),"Test opened"): return
		if DisplayServer.get_name()!="headless":
			if not await until(func() -> bool: return not guest.running() or not guest._receipt().is_empty(),"editor guest",WAIT): return
			guest._stop_guest()
		if not await until(func() -> bool: return not guest.running(),"Test returned",WAIT): return
		check(not guest.last_result.is_empty() and bench.authored_start()==start and host.paused,"return leaves editor intact · "+bench.message)
	if not check(bench.toggle_pause(),"play"): return
	if not await turns(28): return
	print("ARRIVAL ",bench.goal.accepted_root(1)," ",host.physical_actor_session.pressure_sample," ",game.jobs," ",host.tower_context.get("workbench_equipment",{}).get("serial",-1))
	check(game.count()==0 and game.wet>=cfg.dry and not game.won,"no false start, basin wet")
	tap(KEY_I)
	if not await turns(8): return
	check(game.count()==0,"out of reach cannot clear a job")
	await capture("pressure-running")
	var kit: Dictionary = bench.actor_observation(1).equipment
	var heads: PackedInt32Array = kit.rack
	game._rack.show_popup()
	for frame: int in 3: await process_frame
	check(game.picking() and game._rack.get_popup().item_count==6,"six separate rack choices")
	game._rack.get_popup().hide()
	game.choose(heads[3])
	if not await turns(6): return
	var chosen: Dictionary = bench.actor_observation(1).equipment
	check(chosen.usable_index==heads[3] and chosen.body_id==kit.body_id and chosen.equipment_epoch>kit.equipment_epoch,"direct rack selection keeps the physical mount")
	check(chosen.stock.amounts==kit.stock.amounts,"selection preserves inventory")
	var pointer := InputEventMouseButton.new()
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.position = host.view_content_rect().get_center()+Vector2(70,0)
	pointer.pressed = true
	bench._world_input(pointer)
	check(game.trigger and bench._drag_button==0,"use edge excludes painting")
	bench._cancel()
	check(not game.trigger,"focus cancellation clears pointer")
	if not await turns(6): return
	check(bench.actor_observation(1).equipment.accepted_uses==kit.accepted_uses,"withdrawn shot spends nothing")
	bench._world_input(pointer)
	if not await turns(6): return
	pointer.pressed = false
	bench._input(pointer)
	if not await turns(6): return
	check(not game.trigger and bench._drag_button==0,"release clears pointer without starting a stroke")
	if "--arrival" in OS.get_cmdline_user_args(): return
	for room: Array in [[493,324,KEY_8,0],[1437,536,KEY_I,1],[776,768,KEY_I,2]]:
		if not await _start(room[0],room[1]): return
		if not await turns(26): return
		game = bench.deckwalker.pressure
		print("ROOM ",room[3]," ",bench.goal.accepted_root(1)," ",bench.actor_observation(1).equipment.interaction)
		tap(room[2])
		if not await turns(8): return
		print("REQUEST ",bench.actor_observation(1).equipment.last_receipt)
		for i: int in 6:
			if game.jobs[room[3]]!="": break
			if not await turns(35): return
		print("JOB ",game.jobs," ",game.wet," ",_unit(5).cycles," ",_unit(7).enabled)
		check(game.count()==1 and game.jobs[room[3]]!="" and not game.restored,"only the observed job "+str(room[3]))
		await capture("pressure-"+["berths","mill","ballast"][room[3]])
