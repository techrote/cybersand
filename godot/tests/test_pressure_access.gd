extends "res://tests/test_deckwalker_play.gd"

# -- --map=pressure --desk --pilot-by-instance --lighting
# No overrides to the start or the mission. Check local approaches in the
# authored Play cells, then fly both ducts together from the installed pads.
const Machines = preload("res://scripts/industry_machines.gd")
var game: Control
var fleet: Control
var cells: PackedByteArray
var width: int


func _patch(box: Rect2i, material := 0) -> bool:
	for y: int in range(box.position.y,box.end.y):
		for x: int in range(box.position.x,box.end.x):
			if cells.decode_u16((y*width+x)*3)!=material: return false
	return true


func _stand(x: int, floor_y: int) -> bool:
	return _patch(Rect2i(x,floor_y-18,12,18)) and _patch(Rect2i(x,floor_y,12,1),62)


func _approaches() -> void:
	cells = bench._material_baseline.cells
	width = bench.applied.extent[0]
	check(_patch(Rect2i(963,526,152,24)) and _stand(1024,550),"Arrival has a landing and lateral clearance")
	var machines := {}
	for unit: Dictionary in bench.actor_observation(1).equipment.machines.units:
		machines[unit.id] = unit
	# One runner-wide clear stance immediately beside each live frame. A
	# geometry check only, with no injected actor poses or synthetic uses.
	var cfg: Dictionary = game.config
	for id: int in [cfg.hopper,2,cfg.store,13,7,8,9,10,11]:
		if not check(machines.has(id),"installed station #%d" % id): return
		var unit: Dictionary = machines[id]
		var p := Vector2i(unit.cell[0],unit.cell[1])
		var x := p.x-14 if id in [2,7,8,11] else p.x+3
		var stance := Vector2(x+6,p.y-8)
		check(unit.built and _stand(x,p.y+2) and stance.distance_to(Vector2(p))<=Machines.REACH,
			"clear supported stance beside #%d at %s" % [id,p])
		if id==cfg.hopper:
			check(unit.stored==1 and game.Rules.area(cfg.cache).has_point(Vector2(p)),
				"one component inside the configured locker area")
	check(_patch(Rect2i(548,430,6,8),cfg.material) and _stand(570,442),"spare vein and boring stance")
	check(_patch(Rect2i(703,800,5,14),35) and _patch(Rect2i(687,800,16,70)) and _stand(688,870),
		"utility floor has a clear shot to the lower Ballast pane")
	check(_stand(1492,782) and _patch(Rect2i(1514,724,1,58),58),"closed Transit approach")
	check(_patch(Rect2i(1515,759,175,23)) and _stand(1650,782)
		and game.Rules.area(cfg.exit).has_point(Vector2(1656,772)),"headroom from door to Transit landing")


func _valves(opened: bool) -> void:
	var publication := host.simulation_worker.take_latest_snapshot(-1) as CyberSimulationSnapshot
	var liquid: Dictionary = publication.lab_context.workbench_equipment
	var cfg: Dictionary = game.config
	if not check(liquid.configured and liquid.serial==bench.equipment.serial,"current valve publication"): return
	for index: int in [cfg.left,cfg.right]:
		var v: Dictionary = liquid.valves[index]
		check(v.waiting==0 and v.state==("open" if opened else "closed") and v.opened_cells==(58 if opened else 0),
			"relay shortcut #%d open=%s" % [index,opened])
	for index: int in [cfg.gate,cfg.spill]:
		check(liquid.valves[index].state=="closed","Transit and header stay shut")


func exercise() -> void:
	game = bench.deckwalker.pressure
	fleet = game.fleet
	if not check(bench.pilot_id()==1 and bench.toggle_pause(),"launch stock runner"): return
	if not await turns(22): return
	var pads := {1:Vector2(1030,536),4:Vector2(760,439),5:Vector2(1330,438)}
	for id: int in pads:
		var origin: Variant = bench.goal.accepted_root(id)
		if not check(origin is Vector2 and origin.distance_to(pads[id])<10,"stock pad #%d" % id): return
	tap(KEY_I)
	if not await turns(6): return
	_approaches()
	_valves(false)
	check(game.count()==0 and not game.relays.has(true) and game.wet>=game.config.dry,
		"no remote use from Arrival, pads give no credit")
	if not failures.is_empty(): return

	# Each Move is an ordinary local order. Wait for the accepted hull to
	# slow at each bend. No obstacle search, direct steering or re-spawning.
	var legs := {4:[Vector2(773,327),Vector2(600,327),Vector2(599,237),Vector2(486,237)],
		5:[Vector2(1449,425),Vector2(1449,237),Vector2(1515,237)]}
	var current := {4:0,5:0}
	for id: int in legs:
		if not check(fleet.command(id,"move",legs[id][0]),"pad lift %d" % id): return
	var single := false
	for i: int in 50:
		if not await turns(26): return
		if not check(bench.pilot_id()==1,"runner retains pilot lease"): return
		if game.relays==[true,true]: break
		if not single and game.relays.count(true)==1:
			single = true
			check(game.count()==0,"one relay alone cannot bypass a job")
		for id: int in legs:
			if current[id]+1>=legs[id].size(): continue
			var view: Dictionary = bench.actor_observation(id)
			var target: Vector2 = legs[id][current[id]]
			if view.position.distance_to(target)>4.0 or view.velocity.length()>7.0: continue
			current[id] += 1
			if not check(fleet.command(id,"move",legs[id][current[id]]),"admitted turn at %s" % target): return
	if not await turns(10): return
	print("PRESSURE ACCESS ",host.physical_actor_session.tick," ",bench.goal.accepted_root(4)," ",
		bench.goal.accepted_root(5)," ",game.relays," ",game.jobs)
	var craft: Dictionary = fleet.snapshot().units
	for id: int in legs:
		var area: Rect2 = game.Rules.area(game.config.west if id==4 else game.config.east)
		var root_cell: Variant = bench.goal.accepted_root(id)
		check(root_cell is Vector2 and craft[id].accepted>0 and area.has_point(root_cell),
			"accepted flight into relay #%d" % id)
	check(single and game.relays==[true,true] and game.jobs==["","relay bypass",""],
		"both contacts bypass only Cinder Mill")
	check(bench.pilot_id()==1 and not game.restored and not game.won,"runner keeps lease and must finish")
	_valves(true)
