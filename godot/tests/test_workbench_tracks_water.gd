extends "res://tests/test_workbench_session_lifetime.gd"

# Identical input, spawn and shoreline height. Replace the deep water with
# solid ground to check that the propulsor cannot help a beached vehicle.
const AMPHIBIAN := "pixeltank_amphibian_virtual"
var window := {}

func _process(delta: float) -> bool:
	super._process(delta)
	if window.is_empty() or physical_tick() <= window.tick: return false
	window.tick = physical_tick()
	var rig: Dictionary = ui.actor_observation(1).get("pixeltanks",{})
	if rig.get("vehicle_id","") != "amphibian" or not rig.get("contact_observation_valid",false): return false
	window.observed += 1
	if rig.contact_count > 0: window.grounded += 1
	# This is the receipt consumed by the drive, not the latest available
	# worker publication. A retained observation counts only once.
	var water: Dictionary = rig.get("water",{})
	if not water.get("accepted",false) or int(water.sample) <= window.last_sample: return false
	window.last_sample = int(water.sample)
	window.receipts += 1
	if water.wet_area > 0.0 and water.buoyancy_impulse.y < 0.0: window.lift += 1
	if water.propulsor_wetness > 0.0: window.wet += 1
	if water.control_active:
		window.active += 1
		if water.propulsor_wetness <= 0.0: window.dry_thrust += 1
		if water.thrust_force > 0.0 and water.thrust_impulse.x > 0.0 and rig.contact_count == 0:
			window.free_thrust += 1
			window.forward_impulse += water.thrust_impulse.x
	return false

func measure(wet: bool, drive: bool) -> Dictionary:
	var position: Vector2 = ui.body_state(1).position
	var prior: Dictionary = ui.actor_observation(1).pixeltanks.get("water",{})
	var control: Dictionary = host.physical_actor_session.workbench_control(1)
	window = {"wet_arm":wet,"drive":drive,"tick":physical_tick(),"observed":0,"grounded":0,
		"last_sample":int(prior.get("sample",-1)),"receipts":0,"lift":0,"wet":0,"active":0,
		"dry_thrust":0,"free_thrust":0,"forward_impulse":0.0,"start":position,
		"solver":Config.applied_solver(host.tower_context,Setup.WATER,host.last_uploaded_world_generation)}
	if drive: key(KEY_D,true)
	var done := await advance("amphibian "+("wet" if wet else "beached")+(" D" if drive else " idle"),90)
	if drive: key(KEY_D,false)
	var row := window
	window = {}
	if not done: return {}
	row["end"] = ui.body_state(1).position
	row["dx"] = row.end.x - position.x
	row["commands"] = int(host.physical_actor_session.workbench_control(1).accepted) - int(control.accepted)
	print("AMPHIBIAN ",JSON.stringify(row))
	evidence.append(row)
	check(row.observed > 1 and row.receipts > 1 and row.dry_thrust == 0,"fresh accepted Water samples and no dry thrust")
	check(row.solver == "wave","actual WaveFlow publication")
	if drive: check(row.commands > 0 and row.dx > 1.0,"D reaches the pilot and moves the chassis")
	else: check(row.active == 0,"neutral propulsor")
	if wet:
		check(row.lift > 1 and row.wet > 1 and row.grounded == 0 and row.end.y < 400.0,"afloat away from the bed")
		if drive: check(row.free_thrust > 1 and row.forward_impulse > 0.0,"wet drive transmits forward impulses without track support")
	else:
		check(row.lift == 0 and row.wet == 0 and row.active == 0 and row.grounded > 1,"beached on tracks without thrust")
	return row

func exercise() -> bool:
	for wet: bool in [false,true]:
		var doc := Setup.fresh(ui.applied.liquid_policy,Vector2i(512,512))
		doc.pixelboats = Config.with_sea(Config.defaults(),"harbour")
		doc.pixelboats.enabled = false
		doc.edits = [[0,448,512,16,Setup.WALL],[0,240,8,208,Setup.WALL],[504,240,8,208,Setup.WALL],
			[8,300,496,148,Setup.WATER if wet else Setup.WALL]]
		doc.actors.append(Setup.instance(AMPHIBIAN,1,Vector2(146,270)))
		doc.selected = 1
		doc.next_id = 2
		if not check(ui.apply(doc),"apply amphibian / "+str(ui.message)): return false
		if not await until(paused_publication,"shore ready"): return false
		if not check(ui.applied.actors[0].model == AMPHIBIAN and ui.applied.edits == doc.edits,"admitted requested shoreline"): return false
		var cast := identity()
		if not check(ui.pilot_instance(1) and ui.toggle_pause(),"take amphibian"): return false
		ui.set_camera(1)
		if not await advance("settle",120): return false
		check(ui._applied_camera_mode == 1,"follow pilot")
		var idle := await measure(wet,false)
		if idle.is_empty(): return false
		var powered := await measure(wet,true)
		if powered.is_empty(): return false
		if wet: check(powered.dx > idle.dx + 1.0,"powered travel exceeds neutral drift")
		if not check(ui.toggle_pause(),"halt"): return false
		if not await until(paused_publication,"pause acknowledged"): return false
		check(identity() == cast,"same actor, worker, space and World throughout")
		await capture("amphibian-wet" if wet else "amphibian-dry")
	return true
