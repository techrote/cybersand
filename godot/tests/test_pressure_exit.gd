extends "res://tests/test_deckwalker_play.gd"

# One-health service drop. Both relays are in the descent shaft.
# The first hard landing is also the first chance to extract.
func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var row := Maps.read("pressure")
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	var deck: Dictionary = start.setup.deckwalker
	deck.health = 1
	deck.impact = 40
	deck.recovery = 0
	deck.pressure.merge({"required":1,"heal":false,"gate":-1,"spill":-1,"left":-1,"right":-1,
		"west":[1650,735,40,20],"east":[1650,755,40,15],"exit":[1650,773,40,9]},true)
	start.setup.actors[0].spawn = [1672,744]
	if not check(Setup.validate(start.setup)=="","valid shaft extraction"):
		finish()
		return
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func exercise() -> void:
	var strip: Control = bench.deckwalker
	var game: Control = strip.pressure
	if not check(bench.toggle_pause(),"run"): return
	if not await until(func() -> bool: return host.paused or strip._step>95,"fall"): return
	print("LAND ",strip._step," ",game._exit_tick," ",bench.goal.accepted_root(1)," ",strip.failed)
	check(game.restored and game._exit_tick==strip._step,"runner arrived on the damaging turn")
	check(strip.failed=="Out of health" and strip.health==0 and not game.won and game.outcome=="","fatal landing takes priority over extraction")
