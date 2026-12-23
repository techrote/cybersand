extends "res://tests/test_workbench_dispatch.gd"

# --drift runs a longer matched unpowered crossing as well. The shorter test
# drives the real east platform under Wisp and checks the arrival receipt.
const Power = preload("res://scripts/workbench_powered_order.gd")


func _bounds() -> bool:
	if not check(Power.supports(Tracked.ID) and Power.supports("pixelboat_motor") and Power.supports("pixelboat_platform") \
			and Power.supports(WISP) and not Power.supports("pxf_zephyr") and not Power.supports("reference_barrel"),
			"Only supported propulsion channels offered"): return false
	# Isolate the arithmetic from the live Workbench below. Neither input nor
	# motion is sufficient, and reversing direction must start a fresh run.
	var counter := Power.new()
	for vectors: Array in [[0.0,Vector2.RIGHT,Vector2.RIGHT],[1.0,Vector2.ZERO,Vector2.RIGHT],
			[1.0,Vector2.UP,Vector2.DOWN],[1.0,Vector2.RIGHT,Vector2.ZERO]]:
		for k: int in 7:
			if not check(not counter._credit("test","",vectors[0],vectors[1],vectors[2]).accepted,
					"Reject coast, input-only, opposite and stationary"): return false
	for k: int in 6:
		if not check(not counter._credit("test","",1.0,Vector2.RIGHT,Vector2.RIGHT*0.125).accepted,"Below one cell"): return false
	for k: int in 6:
		var result := counter._credit("test","",-1.0,Vector2.LEFT,Vector2.LEFT*0.25)
		if not check(result.accepted==(k==5) and result.steps==k+1,"Sustained reverse after changing sign"): return false
	return check(not counter._credit("test","",0.0,Vector2.LEFT,Vector2.LEFT).accepted,"No stored credit after release")


func _restore_airmail() -> bool:
	var prior := identity()
	if not check(ui.restore_start(),"Restore mail"): return false
	if not await until(func() -> bool: return paused_publication() and identity().generation!=prior.generation,"Clean start"): return false
	return check(ui.pilot_id()==4 and physical_tick()==0 and ui.route.receipts.is_empty(),"Fresh pilot and course")


func _drift_control(rows: Array) -> bool:
	# Ordinary Air Mail can arrive under passive drift. Repeat that same
	# accepted interval with ONLY the powered flag added.
	if not ui.toggle_pause() or not await wait_stage(2,1100): return false
	if not await until(paused_publication,"Passive arrival"): return false
	var end: int = ui.route.receipts.back().tick
	var first: Vector2 = ui.route.receipts.back().position
	if not check(not ui.route.receipts.back().evidence.has("power"),"Existing unpowered course unchanged"): return false
	if not await _restore_airmail() or not ui.route.replace(rows) or not ui.toggle_pause(): return false
	if not await until(func() -> bool: return physical_tick()>=end or host.paused,"Same drift interval"): return false
	evidence.append({"drift":physical_tick(),"legacy_root":first,"powered_root":pose(3),"status":ui.route.status()})
	if not check(ui.route.progress==1 and ui.pilot_id()==3 and not host.paused and pose(3).distance_to(first)<2.0,
			"Matched passive carriage cannot earn powered delivery"): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Pause after drift"): return false
	return await _restore_airmail()


func exercise() -> bool:
	if not _bounds() or not check(ui.yard.create("airmail"),"Open Air Mail") or not await until(paused_publication,"Ready"): return false
	ui.workspace_layout.open_scene(true)
	await process_frame
	var rows: Array = ui.applied.route_events.duplicate(true)
	rows[1].powered = true
	var proposal: Dictionary = ui.applied.duplicate(true)
	proposal.route_events = rows.duplicate(true)
	proposal.route_events[0].powered = true
	if not check(not Setup.validate(proposal,false).is_empty(),"Boarding never accepts a power requirement"): return false
	if "--drift" in OS.get_cmdline_user_args() and not await _drift_control(rows): return false
	if "--save-parcel" in OS.get_cmdline_user_args():
		rows[0].brief = "P to board. Leave Wisp alone until the ferry takes the helm."
		rows[0].reply = "Parcel aboard. Please do not fold the aircraft."
		rows[1].brief = "Hold W to carry Wisp east under power. Letting the tide do your job earns no stamp."
		rows[1].reply = "SIGNED FOR   /   One flying machine, delivered by sea. Perfectly efficient."
	if not check(ui.route.replace(rows),"Apply powered Carry · "+str(ui.message)): return false
	if "--save-parcel" in OS.get_cmdline_user_args():
		ui._name.text = "Powered-parcel"
		if not check(ui.save_setup(),"Save cargo example"): return false
		if not check(ui.load_setup(),"Reopen cargo example") or not await until(paused_publication,"Cargo ready"): return false
		if not check(ui.route._rows==rows and ui.pilot_id()==4,"Powered order and pilot retained"): return false
	var owner := identity()
	if not ui.toggle_pause() or not await wait_stage(1,220) or not await advance("Helm",6): return false
	if not check(ui.pilot_id()==3 and ui.route.receipts[0].evidence.bearing_steps==10,"Passenger aboard before driving"): return false
	key(KEY_W,true)
	var arrived := await wait_stage(2,320)
	key(KEY_W,false)
	if not arrived or not await until(paused_publication,"Delivery"): return false
	await capture("powered-carry")
	var order: Dictionary = ui.route.receipts[1]
	var power: Dictionary = order.evidence.get("power",{})
	return check(identity()==owner and order.evidence.travel>=8 and order.evidence.coverage>=0.85 \
		and power.get("accepted",false) and power.channel=="propeller" and power.command>0 and power.step==order.tick \
		and power.first_step>ui.route.receipts[0].tick and power.steps>=6 and power.projected_cells>=1.0 \
		and power.drive.dot(power.displacement)>0.0,"Sustained actuation, displacement and carriage on the arrival step")
