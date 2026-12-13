extends SceneTree

# Actual GDExtension actuator contract. The periodic input only alters retained
# native Wave flux; the ordinary law still owns all material transfer.
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("PIXELBOATS_WATER_DRIVER: " + message)
	return ok


func reset_pool(world: Variant, wave: bool = true, workbench: bool = false) -> bool:
	if not check(world.diagnostic_reset({"extent":Vector2i(256,128),"workers":4,
			"wave_flow":wave,"wave_substeps":2,"workbench":workbench}), "native pool reset"): return false
	world.set_simulation_window_enabled(false)
	for r: Array in [[0,0,194,1,1],[0,95,194,1,1],[0,0,1,96,1],[193,0,1,96,1],[1,48,192,47,3]]:
		if not check(world.diagnostic_fill_rect(Vector2i(r[0],r[1]),Vector2i(r[2],r[3]),r[4]),
				"native pool material construction"): return false
	return true


func run() -> void:
	if not check(ClassDB.class_exists(&"CyberNativeCellWorld"), "actual native extension loaded"):
		finish()
		return
	var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world.has_method(&"set_water_driver"), "source-matched native driver binding"):
		finish()
		return
	if not reset_pool(world):
		finish()
		return
	var initial_hash: String = world.get_physical_state_hash()
	var quantity := int(world.get_wave_flow_status().water_quantity)
	var initial: Dictionary = world.get_water_driver()
	check(initial.available and not initial.settings.enabled and initial.ticks == 0,
		"driver is opt-in and starts stopped")
	world.water_driver_before_tick()
	check(world.get_physical_state_hash() == initial_hash, "stopped driver is an exact no-op")
	var configuration := {"enabled":true,"region":Rect2i(144,48,8,16),"period_ticks":120,
		"amplitude":8.0,"current":4.0,"restart":true}
	var applied: Dictionary = world.set_water_driver(configuration)
	check(applied.accepted and applied.applied.enabled and applied.applied.period_ticks == 120,
		"bounded profile admitted with applied readback")
	check(world.get_physical_state_hash() == initial_hash, "configuration alone does not edit physics")
	var settings: Dictionary = world.get_water_driver().settings
	for invalid: Dictionary in [{"region":Rect2i(240,48,16,1)}, {"region":Rect2i(10,48,65,64)},
			{"region":Rect2i(-1,48,1,1)}, {"amplitude":64.0,"current":32.0},
			{"period_ticks":1},{"period_ticks":64.5},{"current":INF},{"enabled":1},{"surprise":true}]:
		var refused: Dictionary = world.set_water_driver(invalid)
		check(not refused.accepted and not str(refused.refusal).is_empty(), "invalid profile explicitly refused " + str(invalid))
		check(world.get_water_driver().settings == settings and world.get_physical_state_hash() == initial_hash,
			"refusal preserves live profile and Water")
	world.water_driver_before_tick()
	var first: Dictionary = world.get_water_driver()
	var forced_hash: String = world.get_physical_state_hash()
	check(first.ticks == 1 and first.changed_faces == 128 and first.last_delta_flux == 4 * 4096,
		"first semantic input changes exactly the requested wet faces")
	check(forced_hash != initial_hash and int(world.get_wave_flow_status().water_quantity) == quantity,
		"momentum changes while native Water quantity remains exact")
	world.water_driver_before_tick()
	check(world.get_water_driver().ticks == 1 and world.get_physical_state_hash() == forced_hash,
		"duplicate pre-tick or render callback cannot apply input twice")
	for tick: int in range(96):
		if not check(world.simulation_tick(), "forced native tick"): break
		world.water_driver_before_tick()
		check(int(world.get_wave_flow_status().water_quantity) == quantity, "closed pool quantity conserved")
	var active: Dictionary = world.get_water_driver()
	check(active.ticks == 97 and active.changed_faces > 128 and not active.quantity_source,
		"driver advances with semantic ticks and reports no material source")
	check(world.set_water_driver({"enabled":false}).accepted, "live stop accepted")
	var stopped_hash: String = world.get_physical_state_hash()
	world.water_driver_before_tick()
	check(world.get_physical_state_hash() == stopped_hash, "stop preserves residual waves without new input")
	check(world.set_water_driver({"enabled":true,"restart":true}).accepted, "restart accepted")
	check(world.get_water_driver().ticks == 0 and world.get_water_driver().phase_ticks == 0,
		"restart resets actuator phase and diagnostics")
	if reset_pool(world):
		var reset: Dictionary = world.get_water_driver()
		var clean_hash: String = world.get_physical_state_hash()
		check(not reset.settings.enabled and reset.ticks == 0, "native replacement immediately revokes old driver")
		world.water_driver_before_tick()
		check(world.get_physical_state_hash() == clean_hash, "stale actuator cannot force a replacement World")
	if reset_pool(world, false):
		var refusal: Dictionary = world.set_water_driver(configuration)
		check(not refusal.accepted and "Wave Flow" in str(refusal.refusal),
			"earlier Water families refuse unsupported forcing explicitly")
	wet_surface_wake(world)
	print("PIXELBOATS_WATER_DRIVER observations: ", JSON.stringify(active))
	finish()


func wet_surface_wake(world: Variant) -> void:
	if not reset_pool(world, true, true): return
	var quantity := int(world.get_wave_flow_status().water_quantity)
	var states := PackedFloat64Array([1,100,54,0,24,8,30,0,0,2,1,100,100,54,0.5,1.0/60.0,1])
	var geometry := PackedFloat64Array([0,0,24,8])
	var owners := [{"id":1,"instance_id":1,"generation":1,"first_proxy":1,"count":1,
		"budget":20.0,"gravity":156.0,"external_drive":true,
		"hydromechanics":{"density":0.02,"drag":1.0,"slam":1.0},
		"hydromechanical_probe":Vector2(-14,4)}]
	if not check(world.prepare_workbench_coupling(states,geometry,owners,1,1,true),
			"ordinary opted-in physical sample admitted"): return
	var wake: Dictionary = world.get_water_driver().wake
	check(wake.samples == 1 and wake.last_changed_faces > 0 and wake.last_sample_points <= 1024,
		"moving wet hull gives bounded actual Water momentum feedback")
	check(int(world.get_wave_flow_status().water_quantity) == quantity,
		"hull displacement and wake preserve native Water quantity")
	var sampled_hash: String = world.get_physical_state_hash()
	for observation: int in range(3):
		world.get_water_driver()
		world.workbench_coupling_results()
	check(world.get_physical_state_hash() == sampled_hash and world.get_water_driver().wake == wake,
		"repeated water and body observations never emit additional wake")
	check(not world.prepare_workbench_coupling(states,geometry,owners,1,1,true),
		"duplicate physical sample is refused")
	check(world.get_physical_state_hash() == sampled_hash and world.get_water_driver().wake == wake,
		"duplicate sample cannot inject Water momentum twice")
	states[10] = 2
	check(world.prepare_workbench_coupling(states,geometry,owners,1,1,true), "next physical sample admitted")
	check(world.get_water_driver().wake.samples == 2, "wake follows actual accepted physical sample cadence")
	check(world.simulation_tick() and int(world.get_wave_flow_status().water_quantity) == quantity,
		"reciprocal wake survives ordinary conserving Water tick")
	if not reset_pool(world, true, true): return
	check(world.get_water_driver().wake.samples == 0, "World replacement retires prior wake counters")
	owners[0].erase("hydromechanics")
	owners[0].erase("hydromechanical_probe")
	states[10] = 1
	check(world.prepare_workbench_coupling(states,geometry,owners,1,1,true), "legacy physical owner admitted")
	check(world.get_water_driver().wake.samples == 0 and world.get_water_driver().wake.changed_faces == 0,
		"ordinary non-opted-in body preserves prior Water coupling")
	print("PIXELBOATS_WATER_WAKE observations: ", JSON.stringify(wake))


func finish() -> void:
	print("PIXELBOATS_WATER_DRIVER: %s (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(int(failures > 0))
