extends SceneTree

# PERF-ENGINE-001: time CyberNativeCellWorld.simulation_tick() for a Workbench
# World prepared through the production prepare_liquid_world path with the
# gameplay Water bundle (exactly what the owner Workbench requests), inside a
# headless Godot process. Separates GDExtension/World cost from in-game
# contention. Copy into godot/tests temporarily (run_gd_tick_probe.ps1).
const Setup = preload("res://scripts/workbench_setup.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")

func mixed(side: int) -> Dictionary:
	var setup: Dictionary = Setup.fresh(ClassDB.instantiate(&"CyberDemoBridge").default_liquid_policy(),Vector2i(side,side))
	setup.edits = [[0,side-16,side,16,58],[0,0,16,side,58],[side-16,0,16,side,58],
		[32,side-240,112,224,3],[160,side-80,144,64,3],[320,side-48,side-336,32,3],
		[256,side-112,8,96,58],[112,side-272,112,8,58],
		[768,side-192,192,176,CyberCellWorld.SAND],[1104,side-256,16,240,58],[1120,side-224,224,208,3],
		[600,900,40,3]]
	return setup

func run_case(side: int, workers: int, gameplay: bool, warm: int, ticks: int, gap_usec: int = 0) -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var checked: Dictionary = Contract.validate(Contract.parse(FileAccess.get_file_as_string(
		"res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")).definition)
	var setup := mixed(side)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	world.diagnostic_reset({"workers":workers})
	var options := {"workbench_extent":Vector2i(side,side),"workbench_response":str(setup.response),
		"workbench_sample":{"session":1,"epoch":1,"states":PackedFloat64Array(),
			"geometry":PackedFloat64Array(),"bodies":[],"emitters":[]},
		"region":PackedInt32Array([0,0,side,side]),"intent":"exploratory","definition_hash":checked.hash,
		"workbench_worker_threads":workers}
	if gameplay:
		var water: Dictionary = ClassDB.class_call_static(&"CyberNativeCellWorld",&"gameplay_water_options")
		for key: String in water: options[key] = water[key]
	var token: int = bridge.prepare_liquid_world(world,PackedInt32Array(Setup.rectangles(setup).runs),checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),PackedInt32Array(),PackedInt32Array(setup.liquid_policy),options)
	if token <= 0 or not bridge.commit_liquid_world(world,token):
		print("PROBE refused %s" % bridge.get_last_error()); return
	for _i: int in range(warm): world.simulation_tick()
	var times: Array[int] = []
	for _i: int in range(ticks):
		if gap_usec > 0: OS.delay_usec(gap_usec)
		var t := Time.get_ticks_usec()
		world.simulation_tick()
		times.append(Time.get_ticks_usec()-t)
	times.sort()
	print("PROBE headless=%s gap=%d side=%d workers=%d gameplay=%s observed_workers=%s p50=%.2fms p95=%.2fms max=%.2fms" % [str(DisplayServer.get_name() == "headless"),gap_usec,side,workers,gameplay,
		str(world.get("worker_threads")),times[times.size()/2]/1000.0,times[int(times.size()*0.95)]/1000.0,times[-1]/1000.0])

func _initialize() -> void:
	run_case(2048,6,true,200,150)
	run_case(2048,6,true,50,150,40000)
	run_case(2048,1,true,50,60)
	quit(0)
