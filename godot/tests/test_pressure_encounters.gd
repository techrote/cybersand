extends "res://tests/test_deckwalker_play.gd"

# Launch the ordinary authored Pressure District in the Pilot harness so
# headless runs can supply local input. Change only the saved start position
# before the physical and material owners exist. Do not reposition live rigs.
var contacts: Array[Dictionary] = []


func run() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	Maps.asked(self) # This fixture supplies its own edited copy of Pressure.
	var row := Maps.read("pressure")
	if not check(row.has("actors"),"pressure map opens"):
		finish()
		return
	row.actors[0].x = 531
	row.actors[0].y = 324
	row.start_breakable = true
	var start := Maps.make(row,bridge.default_liquid_policy())
	if not check(Setup.validate(start.setup).is_empty(),"inspection spawn validated"):
		finish()
		return
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":start.setup,
		"workbench_water_options":{"workbench_worker_threads":1},
		"workbench_sources":{"material_baseline":start.baseline,
			"carried":{"layers":start.document,"map":row}}})
	await super.run()


func _report(stage: String) -> void:
	var rows := []
	for id: int in [1,7,8,9]:
		var v: Dictionary = bench.actor_observation(id)
		rows.append([id,v.position,v.equipment.aim_direction,v.equipment.accepted_uses,v.equipment.last_result])
	print("PRESSURE FIGHT ",stage," ",rows," ",contacts)


func exercise() -> void:
	if not check(bench.applied.deckwalker.has("pressure"),"ordinary pressure start"): return
	var session: Node = host.physical_actor_session
	session.industry_impact.connect(func(hit: Dictionary) -> void: contacts.append(hit))
	if not check(bench.toggle_pause(),"run Cold Berths"): return
	if not await turns(48): return
	_report("wake")
	if not check(host._actor_window_has_focus() and not host._actor_input_rearm,"Pilot armed"): return
	var item: Dictionary = bench.actor_observation(1).equipment
	var amount: int = item.stock.amounts[3]
	key(KEY_M,true)
	if not await turns(3): return
	key(KEY_M,false)
	if not await turns(32): return
	_report("pod")
	item = bench.actor_observation(1).equipment
	check(item.accepted_uses==1 and item.stock.amounts[3]<amount and item.stock.in_flight.is_empty(),
		"held Water pod emits actual liquid and settles its reservation")
	var hit := false
	for event: Dictionary in contacts:
		if event.owner==session.slot_for_instance(1) and event.target==session.slot_for_instance(7):
			hit = event.get("damage")==14 and event.impulse.length()>0
	check(hit,"live Water impact and recoil on a district opponent")
	var roster: Dictionary = bench.deckwalker.pressure.threats.snapshot()
	check(roster.units[0].active and roster.units[0].health==26,
		"one physical contact reaches the assigned Warden")
	check(not roster.units[1].active and roster.units[2].state=="waiting",
		"other floors retain their own arrival and job gates")
	for i: int in 3:
		if not await turns(48): return
	_report("response")
	roster = bench.deckwalker.pressure.threats.snapshot()
	check(roster.units[0].accepted>0,"warden acquires a real shot to the left")
	check(bench.toggle_pause(),"pause after contact")
