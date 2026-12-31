extends "res://tests/test_deckwalker_play.gd"

# Exercise the same untyped nested values as an imported start.
func _check_links(setup: Dictionary) -> void:
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(setup,"",true,true))
	check(Setup.validate(parsed)=="","valid Pressure document before canonicalization")
	for bad: Variant in [null,[],parsed.equipment.merged({"valves":null},true),parsed.equipment.merged({"valves":[null]},true)]:
		var candidate := parsed.duplicate()
		candidate.equipment = bad
		check(Setup.validate(candidate).begins_with("Liquid equipment:"),"malformed valve plan rejected before link lookup")
	parsed.erase("equipment")
	check(Setup.validate(parsed)!="","linked valve needs equipment")
	var config: Dictionary = parsed.deckwalker.pressure
	for key: String in ["gate","spill","left","right"]: config[key] = -1
	check(Setup.validate(parsed)=="","unlinked Pressure rules allow an omitted liquid plan")
	for key: String in ["fleet","threats"]:
		var roster: Dictionary = config[key]
		config[key] = null
		check(Setup.validate(parsed)!="","null "+key+" block refused")
		config[key] = roster.merged({"units":[null]},true)
		check(Setup.validate(parsed)!="","null "+key+" member refused")
		config[key] = roster


# A full basin at the runner spawn and a remote pilot exercise unattended
# damage, failure, restart and the optional mission boundary in one start.
func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	start.setup.actors[0].spawn = [734,799]
	start.setup.deckwalker.health = 2
	start.setup.deckwalker.recovery = 0
	if not check(Setup.validate(start.setup)=="","admitted basin spawn"):
		finish()
		return
	_check_links(start.setup)
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func exercise() -> void:
	var strip: Control = bench.deckwalker
	var game: Control = strip.pressure
	var baseline: PackedByteArray = bench._material_baseline.cells
	if not check(bench.toggle_pause(),"run"): return
	if not await turns(12): return
	print("WET ",strip.health," ",host.physical_actor_session.pressure_sample," ",bench.goal.accepted_root(1))
	if not check(game.fleet.command(3,"pilot"),"pilot #3"): return
	for i: int in 15:
		if host.paused: break
		var target: int = host.physical_actor_session.tick+7
		if not await until(func() -> bool: return host.paused or host.physical_actor_session.tick>=target,"physical turn or unattended failure",6000): return
		print("FLOOD ",strip.health," ",host.physical_actor_session.pressure_sample.around," ",bench.pilot_id())
	if not check(host.paused and strip.health==0 and strip.failed!="" and bench.pilot_id()==3,"remote does not protect runner"): return
	check(not bench.toggle_pause(),"failure holds until restart")
	await capture("pressure-failure")
	var old: int = host.get_instance_id()
	if not check(strip.retry(),"Again"): return
	if not await replacement(old): return
	strip = bench.deckwalker
	game = strip.pressure
	check(bench.pilot_id()==1 and strip.health==2 and strip.failed=="" and not game.fleet.snapshot().airborne and baseline==bench._material_baseline.cells,"complete authored restart")
	if not check(game.open(),"rules available"): return
	var panel: Window = game.panel
	check(bench.modal_input_blocked(),"rules take focus")
	panel._tabs.current_tab = 1
	for frame in 3: await process_frame
	await capture("pressure-pads",panel)
	panel._fleet._air.value = 1
	check(panel._fleet._auto.value==1 and panel._fleet._auto.max_value==1,"control prevents two autopilots in one flight slot")
	var invalid: Dictionary = bench.authored_start().duplicate(true)
	invalid.deckwalker.pressure.fleet.airborne = 1
	check(Setup.validate(invalid)!="","refuse two autopilots in a saved single flight slot")
	panel._controls.gate.value = 7
	check(not panel.apply_start() and panel.visible,"missing valve refused without reinstall")
	panel._controls.gate.value = 0
	panel._controls.hazards.button_pressed = false
	panel._controls.mission.button_pressed = false
	panel._mode.select(0)
	old = host.get_instance_id()
	if not check(panel.apply_start(),"apply authoring changes · "+panel._info.text): return
	if not await replacement(old): return
	strip = bench.deckwalker
	game = strip.pressure
	check(game.config.fleet.airborne==1 and not game.config.mission and not game.config.hazards,"custom fleet and free exploration")
	if host.paused: bench.toggle_pause()
	if not await turns(60): return
	check(strip.health==2 and game.count()==0 and not game.won,"no health loss or required jobs in this authored free roam")
	check(bench.actor_observation(1).equipment.stock.mode=="creative","Creative readback")
