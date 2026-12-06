extends "res://tests/pixeltanks/test_distributed_berm_comparison.gd"
# Diagnostic-only continuation beyond the already-qualified 22%-world waypoint.
# Exact authored landscape, V3 bearing profile, original vehicle/controller.

var extended_rows: Array[Dictionary] = []

func _run() -> void:
	var before: int = root.get_child_count()
	var id: String = OS.get_environment("CYBERSAND_EXTENDED_ROUTE")
	if id not in ["mountain_excavation","cargo_route"]:
		check(false,"extended route id must be one of the two adverse retained landscapes")
	else:
		await _extended_route(id)
	check(root.get_child_count()==before,"extended route runtime retires")
	print("PRESSURE_SUPPORT_EXTENDED_ROUTE "+JSON.stringify({
		"schema":1,
		"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA"),
		"checks":checks,
		"failures":failures,
		"route":id,
		"results":extended_rows,
		"scope":"diagnostic continuation beyond qualified 22% waypoint; exact authored landscape; no full-expedition claim unless 94% observation is reached",
		"owner_physically_qualified":false,
	}))
	quit(0 if failures.is_empty() else 1)

func _extended_route(id: String) -> void:
	var extent: Vector2i = Engineering.RECOMMENDED[Engineering.IDS.find(id)]
	var model: String = "mammoth" if id=="cargo_route" else "scout"
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var admitted: bool = runtime.configure({
		"vehicle":model,
		"architecture":"raycast_virtual",
		"environment":id,
		"extent":extent,
		"workers":4,
		"consolidated_shear":false,
		"pressure_consolidation":true,
		"gravity_bounded_berms":true,
		"bearing_redistribution":true,
	})
	check(admitted,id+" selected bearing extended-route admission")
	if not admitted:
		runtime.free()
		return
	var initial: Vector2 = runtime.observation().position
	var stats: Dictionary = _stats()
	var milestones: Array[float] = [0.22,0.35,0.50,0.70,0.90,0.94]
	var reached: Dictionary = {}
	var trace: Array[Dictionary] = []
	var farthest: float = initial.x
	var max_rise: float = 0.0
	var hard_contact_turns: int = 0
	var max_hard_contacts: int = 0
	var max_turns: int = 30000 if id=="cargo_route" else 20000
	var started: int = Time.get_ticks_usec()
	for turn: int in range(max_turns):
		var command: Dictionary = {"drive":0.0 if turn<120 else 0.8,"brake":turn<120,"terrain_assist":true}
		if not _turn(runtime,command,stats,false,true,false,true,true):
			break
		var observed: Dictionary = runtime.observation(false)
		var position: Vector2 = observed.position
		farthest = maxf(farthest,position.x)
		max_rise = maxf(max_rise,initial.y-position.y)
		var body: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(runtime.vehicle.chassis_body().get_rid())
		var hard: int = body.get_contact_count() if body!=null else -1
		if hard>0: hard_contact_turns += 1
		max_hard_contacts = maxi(max_hard_contacts,hard)
		for fraction: float in milestones:
			var key: String = str(fraction)
			if not reached.has(key) and farthest>=extent.x*fraction:
				reached[key] = {
					"turn":runtime.tick,
					"position":position,
					"travel":position.x-initial.x,
					"rise":max_rise,
					"moves":stats.moves,
					"bearing_moves":stats.bearing_redistribution_moves,
					"hard_contact_turns":hard_contact_turns,
				}
		if turn%240==0:
			trace.append({
				"turn":runtime.tick,
				"position":position,
				"farthest_x":farthest,
				"rise":max_rise,
				"slip":observed.vehicle.slip_ratio,
				"hard_contacts":hard,
				"moves":stats.moves,
				"bearing_moves":stats.bearing_redistribution_moves,
				"peak_examined":stats.peak_examined,
			})
			runtime.set_view(Rect2i(Vector2i(position)-Vector2i(256,144),Vector2i(512,288)))
			await process_frame
		if farthest>=extent.x*0.94:
			break
	var final: Dictionary = runtime.observation()
	var waypoint: bool = farthest>=extent.x*0.22
	check(waypoint,id+" preserves the already-qualified 22%-world waypoint in extended execution")
	extended_rows.append({
		"case":id,
		"profile":"bearing",
		"vehicle":model,
		"extent":extent,
		"start":initial,
		"final":final.position,
		"farthest_x":farthest,
		"farthest_fraction":farthest/float(extent.x),
		"travel":farthest-initial.x,
		"max_rise":max_rise,
		"turns":runtime.tick,
		"max_turns":max_turns,
		"qualified_waypoint_22":waypoint,
		"observed_94_percent":farthest>=extent.x*0.94,
		"milestones":reached,
		"hard_contact_turns":hard_contact_turns,
		"max_hard_contacts":max_hard_contacts,
		"stats":stats,
		"trace":trace,
		"elapsed_ms":(Time.get_ticks_usec()-started)/1000.0,
		"metrics":final.metrics,
	})
	print("PRESSURE_SUPPORT_EXTENDED_ROUTE_CASE "+JSON.stringify({
		"case":id,
		"farthest_fraction":extended_rows[-1].farthest_fraction,
		"turns":runtime.tick,
		"observed_94_percent":extended_rows[-1].observed_94_percent,
		"hard_contact_turns":hard_contact_turns,
		"moves":stats.moves,
		"bearing_moves":stats.bearing_redistribution_moves,
	}))
	runtime.close()
	runtime.free()
	await process_frame
