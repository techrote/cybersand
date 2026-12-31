extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --pilot-by-instance --desk --lighting. Real owner turns,
# ordinary camera and contacts, no scripted positioning or forced outcomes.
func exercise() -> void:
	var session: Node = host.physical_actor_session
	var roster: Control = bench.deckwalker.pressure.fleet
	var epoch: int = session.epoch
	var run_id: String = session.run_id
	var hulls := {}
	check(roster.snapshot().units.keys()==[3,4,5,6],"four real pads")
	check(root.get_visible_rect().encloses(roster.get_global_rect()),"flight strip is visible")
	if not check(bench.pilot_id()==1 and bench.toggle_pause(),"runner starts"): return
	if not await turns(18): return
	for id: int in [3,4,5,6]:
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
	check(session.run_id==run_id and session.epoch==epoch and session==host.physical_actor_session,"one physical session")
	for id: int in hulls:
		check(hulls[id]==session._rigs[session.slot_for_instance(id)].bodies()[0].get_rid(),"same body #%d" % id)
	times.sort()
	if not times.is_empty():
		records.append({"samples":times.size(),"median_us":times[times.size()/2],"p95_us":times[int(times.size()*0.95)]})
