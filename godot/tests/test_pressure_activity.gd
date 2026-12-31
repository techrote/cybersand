extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --desk --pilot-by-instance --lighting
# One paired observation, no speed threshold. Same authored start, camera,
# natural input and valve requests. Only flight dispatch differs. The retry
# between arms replaces the World, its inventory and all five physical pads.
const ORIGIN := Vector2(1240,407)
const SIZE := Vector2i(320,180)
var _turns := PackedInt64Array()
var _frames := PackedInt64Array()
var _last_draw := 0
var _fleet: Control
var _flight_turns := 0
var _coast_turns := 0


func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	# An author starts the pump and places the runner beside the mill.
	# The normal interaction edge still has to start the feed.
	start.setup.actors[0].spawn = [1437,536]
	for machine: Dictionary in start.setup.deckwalker.industry.machines.units:
		if machine.id==7: machine.enabled = true
	if not check(Setup.validate(start.setup)=="","authored workload"):
		finish()
		return
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func _turn() -> void:
	record()
	_turns.append(controller.last_interval.public_turn_usec)
	if _fleet._units[3].mode=="hold" and _fleet._units[4].mode=="hold":
		match _fleet._units[5].mode:
			"direct": _flight_turns += 1
			"coast": _coast_turns += 1


func _drawn() -> void:
	var now := Time.get_ticks_usec()
	if _last_draw>0: _frames.append(now-_last_draw)
	_last_draw = now


func _stats(values: PackedInt64Array) -> Dictionary:
	if values.is_empty(): return {}
	values.sort()
	return {"count":values.size(),"median":values[values.size()/2],
		"p95":values[int(values.size()*0.95)],"max":values[-1]}


func _arm(flying: bool) -> bool:
	_fleet = bench.deckwalker.pressure.fleet
	if not check(bench.pilot_id()==1 and _fleet.snapshot().airborne==0 and
			bench.foreground.state("header-gallery").phase=="attached","cold start"): return false
	if not check(bench.toggle_pause(),"play"): return false
	if not await turns(15): return false
	# Launch through the ordinary dispatcher. Keep the same view of the
	# switch, line, Kestrel pad and nearby patrol in both measurements.
	if flying and not check(_fleet.command(3,"hold") and _fleet.command(4,"hold"),"two autos"): return false
	tap(KEY_I)
	if not await turns(8): return false
	# Check switch admission at the original boundary. The reclaimer and
	# finisher run every 11 and 6 turns, independently of that input edge.
	var gear: Dictionary = bench.actor_observation(1).equipment
	var request: Dictionary = gear.last_receipt
	print("MILL INPUT ",request," batches ",gear.machines.units[4].cycles)
	if not check(request.get("accepted",false) and request.get("consumed",false)
			and request.operation=="interact" and request.target.id==2 and gear.machines.units[1].enabled,
			"switch #2 accepted and enabled"): return false
	if gear.machines.units[4].cycles==0 and not check(bench.deckwalker.pressure.jobs[1]=="",
			"switch alone cannot earn production"): return false
	for i: int in 6:
		if bench.deckwalker.pressure.jobs[1]!="": break
		if not await turns(3): return false
	var line: Array = bench.actor_observation(1).equipment.machines.units
	print("MILL RECEIPT ",line[3].cycles," into ",line[4].cycles," at ",host.physical_actor_session.tick)
	if not check(bench.deckwalker.pressure.jobs[1]=="line running" and line[3].cycles>0 and line[4].cycles>0,
			"interaction started mill and both processors produced"): return false
	if flying and not check(_fleet.command(5,"pilot"),"direct Kestrel"): return false
	if not await turns(4): return false
	bench.set_camera(0)
	bench._set_view(ORIGIN,SIZE)
	if not await turns(5): return false
	if not check(bench.equipment.toggle("valve",0) and bench.equipment.toggle("valve",1),"release gates"): return false
	_turns.clear()
	times.clear()
	_frames.clear()
	_last_draw = 0
	last = -1
	_flight_turns = 0
	_coast_turns = 0
	RenderingServer.frame_post_draw.connect(_drawn)
	controller.turn_finished.connect(_turn)
	if flying: key(KEY_W,true)
	var ok := await turns(25)
	if flying: key(KEY_W,false)
	var at: Vector2 = bench.actor_observation(5).position
	if ok and flying: ok = check(_fleet.command(5,"runner"),"return to runner with coasting craft")
	if ok:
		bench.set_camera(0)
		bench._set_view(ORIGIN,SIZE)
		ok = await turns(56)
	controller.turn_finished.disconnect(_turn)
	RenderingServer.frame_post_draw.disconnect(_drawn)
	if not ok: return false
	var liquid: Dictionary = host.tower_context.workbench_equipment
	var units: Array = bench.actor_observation(1).equipment.machines.units
	var release: Dictionary = bench.foreground.state("header-gallery")
	var report := {"flight":flying,"public_turn_us":_stats(_turns),"turn_interval_us":_stats(times),
		"frame_interval_us":_stats(_frames),"direct_plus_two":_flight_turns,"coast_plus_two":_coast_turns,
		"kestrel":at,"concrete":units[5].stored,"water_drained":liquid.drain.drained_water,
		"water_unit":liquid.water_unit,"release_turn":release.release_turn,"camera":host.camera_origin}
	print("PRESSURE ACTIVITY ",JSON.stringify(report))
	records.append(report)
	check(release.phase=="physical" and liquid.valves[0].opened_cells==58 and liquid.valves[1].opened_cells==24,
		"admitted gallery and actual apertures")
	check(units[5].stored>=2 and liquid.drain.drained_water>0,"material throughput")
	if flying:
		check(at.y<436.5 and _flight_turns>=20 and _coast_turns>0,"direct then coasting beside two autos")
		check(bench.actor_observation(3).position.y<542 and bench.actor_observation(4).position.y<434,"two physical climbs")
	else:
		check(_flight_turns==0 and _coast_turns==0 and _fleet.snapshot().airborne==0,"passive pads")
	return true


func exercise() -> void:
	if not await _arm(false): return
	var old: int = host.get_instance_id()
	if not check(bench.deckwalker.retry(),"rebuild authored workload"): return
	if not await replacement(old): return
	await _arm(true)
