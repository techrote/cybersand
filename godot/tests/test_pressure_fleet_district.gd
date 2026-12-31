extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting. Real owner turns,
# ordinary camera and contacts, no scripted positioning or forced outcomes.
func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	# Exercise Course serialization, both eligible pad controller types
	# and retained encounters whose decisions have been switched off.
	var setup: Dictionary = start.setup
	setup.deckwalker.pressure.threats.enabled = false
	setup[Setup.ROUTE_EVENTS] = [{"label":"Relay","actor":1,"region":[1620,742,24,24],"action":"mark","target":0}]
	setup.actors[2].control = Setup.ActorCatalog.control_for(setup.actors[2])
	setup.actors[2].control.source = "passive"
	if not check(Setup.validate(setup)=="","Course and passive pad / "+Setup.validate(setup)):
		finish()
		return
	check(Setup.validate(setup.merged({"start_pilot":4},true)).contains("parked"),"enrolled pad cannot bypass departure")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func exercise() -> void:
	var session: Node = host.physical_actor_session
	var roster: Control = bench.deckwalker.pressure.fleet
	var epoch: int = session.epoch
	var run_id: String = session.run_id
	var hulls := {}
	check(roster.snapshot().units.keys()==[3,4,5,6,10],"five real pads")
	check(root.get_visible_rect().encloses(roster.get_global_rect()),"flight strip is visible")
	var authored: Dictionary = bench.authored_start().duplicate(true)
	if not check(authored.has(Setup.ROUTE_EVENTS) and not authored.deckwalker.pressure.threats.enabled,"Course and suspended encounters installed"): return
	var human := Setup.ActorCatalog.control_for(bench.actor(authored,7))
	human.source = "human"
	check(not bench.pilot_instance(7) and not bench.set_actor_control(7,human),"disabled encounter role retains its controller")
	check(not bench.choose_start_pilot(4) and bench.authored_start()==authored,"refusals preserve the starting roster")
	if not check(bench.pilot_id()==1 and bench.toggle_pause(),"runner starts"): return
	if not await turns(18): return
	for id: int in [3,4,5,6,10]:
		hulls[id] = session._rigs[session.slot_for_instance(id)].bodies()[0].get_rid()
		var view: Dictionary = bench.actor_observation(id)
		records.append({"id":id,"pos":view.position,"ceiling":view.ceiling_distance,"floor":view.ground_distance})
		check(roster.allow_pilot(id),"clear departure #%d / %s" % [id,bench.message])
	if not check(roster.command(3,"follow"),"Midge follow"): return
	if not check(roster.command(4,"hold"),"Needle lift"): return
	if not await turns(20): return
	check(not roster.command(5,"hold"),"third autopilot refused")
	if not check(roster.command(5,"pilot"),"manual Kestrel"): return
	if not await turns(4): return
	var initial_y: float = bench.actor_observation(5).position.y
	controller.turn_finished.connect(record)
	key(KEY_W,true)
	if not await turns(24): return
	key(KEY_W,false)
	var status: Dictionary = roster.snapshot()
	records.append({"pilot":bench.pilot_id(),"air":status.airborne,"auto":status.auto,
		"follow":bench.actor_observation(3).position,"manual":bench.actor_observation(5).position})
	check(status.airborne==3 and status.auto==2 and status.pilot==5,"independent and manual control together")
	check(bench.actor_observation(5).position.y<initial_y-1.5,"Kestrel rises")
	check(bench.actor_observation(3).position.y<542 and bench.actor_observation(4).position.y<434,"autopilots lift through normal leases")
	check(not roster.command(6,"pilot") and bench.pilot_id()==5,"no fourth airborne")
	await capture("pressure-three-flights")
	tap(KEY_QUOTELEFT)
	if not await turns(5): return
	check(bench.pilot_id()==1 and roster.snapshot().auto==2 and roster.snapshot().units[5].mode=="coast","return to runner")
	if not await turns(28): return
	check(bench.actor_observation(3).position.x<1084,"follow banks toward runner")
	for id: int in [4,3]:
		check(bench.live_control(bench.actor(bench.applied,id)).source=="policy","active autopilot #%d" % id)
		if not check(roster.command(id,"pilot") and bench.pilot_id()==id,"take over #%d" % id): return
		if not await turns(3): return
		var direct: Dictionary = bench.authored_start()
		check(Setup.validate(direct)=="" and direct.actors==authored.actors and direct.start_pilot==1,"preserve Course while piloting #%d" % id)
		if not check(roster.command(id,"runner") and bench.pilot_id()==1,"hand back #%d" % id): return
		if not await turns(3): return
		var returned: Dictionary = bench.authored_start()
		check(Setup.validate(returned)=="" and returned.actors==authored.actors and returned.start_pilot==1,"preserve Course after returning #%d" % id)
	check(session.run_id==run_id and session.epoch==epoch and session==host.physical_actor_session,"one physical session")
	for id: int in hulls:
		check(hulls[id]==session._rigs[session.slot_for_instance(id)].bodies()[0].get_rid(),"same body #%d" % id)
	# The service-deck Helix owns its cargo independently of both the
	# runner's finite rack and the pad's spare hull. Lift before dispensing.
	for i: int in 15:
		if roster.snapshot().airborne<3: break
		if not await turns(12): return
	if not check(roster.snapshot().units[5].mode=="parked","Kestrel landed before replacement flight"): return
	if not check(roster.command(10,"pilot"),"launch Helix / "+bench.message): return
	if not await turns(4): return
	key(KEY_W,true)
	if not await turns(21): return
	key(KEY_W,false)
	var before: int = bench.actor_observation(10).pixelflyers.payload.stock
	key(KEY_V,true)
	if not await turns(13): return
	key(KEY_V,false)
	if not await turns(6): return
	var after: int = bench.actor_observation(10).pixelflyers.payload.stock
	print("CARGO ",before," ",after," ",roster.hint(10)," ",bench.actor_observation(10).position)
	check(before==96 and after<before and roster.hint(10).contains("Cargo "+str(after)),"visible Sand transfer")
	check(roster.snapshot().units[10].stock==2,"cargo expenditure leaves hulls intact")
	# Once the runner is back, wait for an ordinary landing, then order a
	# loaded PixelFlyer to lift with a free controller on this same map.
	if not check(roster.command(10,"runner"),"hand back loaded Helix"): return
	if not check(roster.command(4,"park"),"land Needle"): return
	for i: int in 28:
		if roster.snapshot().auto<2 and roster.snapshot().units[10].mode=="parked": break
		if not await turns(15): return
	if not check(roster.snapshot().auto<2 and roster.snapshot().units[10].mode=="parked","free slot and grounded hauler"): return
	var pad: Vector2 = bench.actor_observation(10).position
	if not check(roster.command(10,"hold"),"lift hauler · "+bench.message): return
	if not await turns(135): return
	var raised: Vector2 = bench.actor_observation(10).position
	print("HAULER ",pad," ",raised," ",roster.snapshot().units[10])
	check(raised.y<pad.y-12 and bench.actor_observation(10).pixelflyers.payload.stock==after,"Helix rises off camera with remaining cargo")
	times.sort()
	if not times.is_empty():
		records.append({"samples":times.size(),"median_us":times[times.size()/2],"p95_us":times[int(times.size()*0.95)]})
