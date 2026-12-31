extends "res://tests/test_deckwalker_play.gd"

# A compact authoring variation. Arm the plant, berth two Midge hulls
# inside the relay alcoves and let both relay contacts bypass salvage.
# All credit still requires ordinary owners, orders, outputs and contact.
var cpu := PackedInt64Array()
var frames := PackedInt64Array()
var last_draw := 0


func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	var config: Dictionary = start.setup.deckwalker.pressure
	config.bypass = 1
	start.setup.actors[0].spawn = [1450,766]
	start.setup.actors[2].spawn = [484,242]
	start.setup.actors[5].spawn = [1514,242]
	for machine: Dictionary in start.setup.deckwalker.industry.machines.units:
		if machine.id in [2,7]: machine.enabled = true
	if not check(Setup.validate(start.setup)=="","valid variation"):
		finish()
		return
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func _frame() -> void:
	var now := Time.get_ticks_usec()
	if last_draw>0: frames.append(now-last_draw)
	last_draw = now


func _turn() -> void:
	cpu.append(controller.last_interval.public_turn_usec)
	record()


func _summary(values: PackedInt64Array) -> Array:
	if values.is_empty(): return []
	values.sort()
	return [values.size(), values[values.size()/2],values[int(values.size()*0.95)],values[-1]]


func exercise() -> void:
	var strip: Control = bench.deckwalker
	var game: Control = strip.pressure
	if not check(bench.toggle_pause(),"run"): return
	if not await turns(18): return
	print("PORT ",bench.goal.accepted_root(1)," ",game.jobs," ",game.relays," ",game.wet)
	check(not game.restored and not game.relays.has(true),"parked craft grant no credit")
	controller.turn_finished.connect(_turn)
	RenderingServer.frame_post_draw.connect(_frame)
	if not check(game.fleet.command(3,"hold"),"lift west · "+bench.message): return
	if not await turns(8): return
	check(game.relays==[true,false] and game.jobs[0]=="","one relay cannot bypass")
	if not check(game.fleet.command(6,"hold"),"lift east · "+bench.message): return
	if not await turns(8): return
	check(game.jobs[0]=="relay bypass" and game.relays==[true,true],"physical paired contact")
	for i: int in 15:
		if game.restored: break
		if not await turns(20): return
	# turns() joins the public interval before Main necessarily presents it.
	var publication := host.simulation_worker.take_latest_snapshot(-1) as CyberSimulationSnapshot
	var liquid: Dictionary = publication.lab_context.workbench_equipment
	print("GATE ",game.jobs," ",game.relays," ",game.wet," ",liquid.get("valves",[])," ",bench.message)
	if not check(game.restored and game.count()==3 and not game.won,"three jobs open lock but do not finish"): return
	check(liquid.valves[0].opened_cells==58 and liquid.valves[1].opened_cells==24,"worker opened bulkhead and header")
	var session: Node = host.physical_actor_session
	var pending := liquid.duplicate(true)
	pending.valves[0].waiting = 1
	check(not game._valve("gate",session,pending),"pending gate cannot confirm opening")
	pending.valves[0].waiting = 0
	pending.serial -= 1
	check(not game._valve("gate",session,pending),"stale configuration cannot confirm opening")
	if not await turns(60): return
	var display: Dictionary = host.tower_context.workbench_equipment
	check(display.valves[0].opened_cells==58 and display.valves[1].opened_cells==24,"presentation adopted both open gates")
	check(bench.foreground.state("header-gallery").phase=="physical" and bench.foreground.state("cargo-gallery").phase=="attached","only local gallery releases")
	await capture("pressure-release")
	key(KEY_D,true)
	key(KEY_SPACE,true)
	if not await turns(16): return
	key(KEY_SPACE,false)
	for i: int in 22:
		if game.won or host.paused: break
		if not await turns(10): break
	key(KEY_D,false)
	print("HAZARD ",host.physical_actor_session.pressure_sample)
	print("ARRIVED ",bench.goal.accepted_root(1)," ",game.outcome," ",strip.failed)
	check(game.won and game.outcome!="","actual runner reached transit")
	controller.turn_finished.disconnect(_turn)
	RenderingServer.frame_post_draw.disconnect(_frame)
	records.append({"turn_us":_summary(cpu),"turn_interval_us":_summary(times),"frame_interval_us":_summary(frames)})
	# Let the presentation consume the successful turn and the camera settle.
	for frame: int in 10: await process_frame
	await capture("pressure-result")
	var old: int = host.get_instance_id()
	if not check(strip.retry(),"Again"): return
	if not await replacement(old): return
	game = bench.deckwalker.pressure
	check(game.count()==0 and not game.won and not game.relays.has(true) and not game.restored and game.fleet.snapshot().airborne==0,"reset mission and roster")
	check(bench.pilot_id()==1 and bench.deckwalker.health==6 and bench.foreground.state("header-gallery").phase=="attached","restore runner and gallery")
