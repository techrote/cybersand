extends "res://tests/test_workbench_session_lifetime.gd"

# Replace the sand bed with hard ground at the same surface height on
# the second pass. Old crop data must not follow the Scout into that World.
const SCOUT := "pixeltank_scout_virtual"
const SURFACE := 352
const FLOOR_Y := 436
var window := {}

func _process(delta: float) -> bool:
	super._process(delta)
	if window.is_empty() or physical_tick() <= window.tick: return false
	window.tick = physical_tick()
	var rig: Dictionary = ui.actor_observation(1).get("pixeltanks",{})
	if rig.get("vehicle_id","") != "scout" or not rig.get("contact_observation_valid",false): return false
	window.observed += 1
	window.max_queries = maxi(window.max_queries,rig.native_contact_queries)
	if rig.native_contact_queries > rig.native_contact_query_limit: window.over_budget += 1
	var loaded := 0
	var traction := 0.0
	for wheel: Dictionary in rig.wheels:
		if not wheel.contact or wheel.normal_load <= 0.0: continue
		if wheel.source != "cellular" or wheel.material_id != Setup.SAND:
			window.other_contacts += 1
			continue
		if not wheel.displaceable or wheel.dynamic_support or wheel.native_bearing_suppressed: continue
		loaded += 1
		traction += float(wheel.traction_force)
		window.deepest = maxf(window.deepest,wheel.point.y)
		window.max_load = maxf(window.max_load,wheel.normal_load)
	if loaded > 0:
		window.supported += 1
		window.max_wheels = maxi(window.max_wheels,loaded)
		if traction > 0.0: window.transmitting += 1
		window.peak_traction = maxf(window.peak_traction,traction)
	return false

func exercise() -> bool:
	var previous_generation := -1
	for sand: bool in [true,false]:
		var doc := Setup.fresh(ui.applied.liquid_policy,Vector2i(512,512))
		doc.edits = [[0,FLOOR_Y,512,24,Setup.WALL],[0,280,8,FLOOR_Y-280,Setup.WALL],
			[504,280,8,FLOOR_Y-280,Setup.WALL],[8,SURFACE,496,FLOOR_Y-SURFACE,Setup.SAND if sand else Setup.WALL]]
		doc.actors.append(Setup.instance(SCOUT,1,Vector2(146,321)))
		doc.selected = 1
		doc.next_id = 2
		if not check(ui.apply(doc),"apply Scout / "+str(ui.message)): return false
		if not await until(paused_publication,"bed ready"): return false
		if not check(ui.applied.actors[0].model == SCOUT and ui.applied.edits == doc.edits,"admitted requested bed"): return false
		var cast := identity()
		check(cast.generation > previous_generation,"new World generation")
		previous_generation = cast.generation
		if not check(ui.pilot_instance(1) and ui.toggle_pause(),"take Scout"): return false
		ui.set_camera(1)
		if not await advance("settle",90): return false
		check(ui._applied_camera_mode == 1,"follow pilot")
		var initial: Vector2 = ui.body_state(1).position
		var accepted := int(host.physical_actor_session.workbench_control(1).accepted)
		window = {"sand":sand,"tick":physical_tick(),"observed":0,"supported":0,"transmitting":0,
			"max_queries":0,"over_budget":0,"max_load":0.0,"max_wheels":0,"peak_traction":0.0,
			"deepest":0.0,"other_contacts":0,"start":initial}
		key(KEY_D,true)
		var done := await advance("Scout D "+("sand" if sand else "wall"),90)
		key(KEY_D,false)
		var row := window
		window = {}
		if not done: return false
		var final_position: Vector2 = ui.body_state(1).position
		row["end"] = final_position
		row["dx"] = final_position.x - initial.x
		row["commands"] = int(host.physical_actor_session.workbench_control(1).accepted) - accepted
		print("SCOUT ",JSON.stringify(row))
		evidence.append(row)
		check(row.observed > 1 and row.max_queries > 0 and row.over_budget == 0,"bounded material queries")
		check(row.commands > 0 and row.dx > 1.0,"D accepted and Scout travels")
		check(initial.y > 321.0 and initial.y < SURFACE and final_position.y < SURFACE,"chassis rides above bed")
		if sand:
			check(row.supported > 1 and row.max_wheels > 1 and row.transmitting > 1,"multiple loaded wheels transmit on sampled sand")
			check(row.deepest < FLOOR_Y and row.other_contacts == 0,"no hard floor bypass")
		else:
			check(row.other_contacts > 1 and row.supported == 0,"hard control without retained granular support")
		if not check(ui.toggle_pause(),"halt"): return false
		if not await until(paused_publication,"pause acknowledged"): return false
		check(identity() == cast,"same actor, worker, space and World throughout")
		await capture("scout-sand" if sand else "scout-hard")
	return true
