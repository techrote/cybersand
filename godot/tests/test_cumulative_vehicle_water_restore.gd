extends "res://tests/test_cumulative_vehicle_water_controls.gd"

# Actual ordinary boat Reset/Restore distinguishes accepted native construction
# from new unsubmitted controls and from a deliberate fresh maritime scenario.
func applied_water_identity() -> Dictionary:
	var wave: Dictionary = host.tower_context.get("wave_flow",{})
	var spill: Dictionary = wave.get("spill",{})
	return {"wave":wave.get("enabled",false),"rounds":wave.get("substeps",-1),
		"coast":wave.get("parameters",{}).get("coast",-1),
		"throw_speed":spill.get("launch_speed",-1),"launch_budget":spill.get("launch_budget",-1),
		"parcel_capacity":spill.get("parcels_capacity",-1),"spill":spill.get("enabled",false),
		"parcels":spill.get("parcels",false),"workers":wave.get("workers_requested",-1),
		"construction":wave.get("construction_options",{}).duplicate(true)}

func run() -> void:
	set_meta("cybersand_launch_args_consumed",true)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","flotation")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	bench = host.shared_workbench
	if not await until(ready_owner,"ordinary marine start acknowledged"):
		await finish(); return
	bench.water_spray.stage_fast_lip_drain()
	bench.water_spray._worker_threads.value = 2
	if not await apply_and_wait("boat-accepted-fast-lip"):
		await finish(); return
	var accepted := applied_water_identity()
	check(accepted.wave and accepted.rounds == 3 and accepted.coast == 256 \
		and accepted.throw_speed == 512 and accepted.launch_budget == 1024 \
		and accepted.parcel_capacity > 0 and accepted.workers == 2,"actual native Fast Lip has original rounds, coast, throw, budget, capacity and requested workers")
	records.append({"phase":"accepted-fast-lip","native":accepted.duplicate(true)})
	# Change real controls without pressing Apply. The accepted owner must
	# remain authoritative across both ordinary forms of reset.
	bench.water_spray._wave_fields["workbench_wave_substeps"].value = 4
	bench.water_spray._wave_fields["workbench_wave_coast"].value = 128
	bench.water_spray._spill_fields["workbench_wave_spill_launch_speed"].value = 96
	bench.water_spray._spill_fields["workbench_wave_spill_launch_budget"].value = 32
	bench.water_spray._worker_threads.value = 1
	check(applied_water_identity() == accepted and host.workbench_water_options.workbench_wave_substeps == 4,
		"unsubmitted ordinary widgets differ without changing native Fast Lip")
	if not check(bench.pixelboats.reset_boat(),"boat Reset selected admits accepted Water construction"):
		await finish(); return
	if not await until(ready_owner,"Reset selected acknowledged"):
		await finish(); return
	check(applied_water_identity() == accepted,"boat Reset selected preserves all actual Fast Lip and worker settings")
	records.append({"phase":"reset-selected-fast-lip","native":applied_water_identity()})
	if not check(bench.restore_start(),"boat Restore start admits accepted Water construction"):
		await finish(); return
	if not await until(ready_owner,"Restore start acknowledged"):
		await finish(); return
	check(applied_water_identity() == accepted,"boat Restore start preserves Fast Lip3 rather than maritime2 or unsubmitted4")
	check(host.workbench_water_options.workbench_wave_substeps == 4 and host.workbench_water_options.workbench_worker_threads == 1,
		"Restore leaves unapplied Water controls staged while native readback stays accepted")
	records.append({"phase":"restore-start-fast-lip","native":applied_water_identity(),
		"staged_rounds":host.workbench_water_options.workbench_wave_substeps})
	if not check(bench.pixelboats.load_scene("flotation",{},Vector2i(768,512)),"explicit fresh maritime environment requested"):
		await finish(); return
	if not await until(ready_owner,"fresh maritime environment acknowledged"):
		await finish(); return
	check(applied_water_identity().rounds == 2,"explicit fresh maritime scene retains its original two-round default")
	if not await fresh_pressure():
		await finish(); return
	bench.water_spray._pf_pour_rate.value = 8
	bench.water_spray._pf_inertia.button_pressed = true
	bench.water_spray._pf_fast_gas.button_pressed = true
	bench.water_spray._worker_threads.value = 2
	if not await apply_and_wait("boat-accepted-cumulative-b2-gas"):
		await finish(); return
	accepted = applied_water_identity()
	check(accepted.construction.pressure_bulk_transport and accepted.construction.pressure_bulk_ballistic_pour == 8 \
		and accepted.construction.pressure_bulk_inertia and accepted.construction.pressure_gas_cadence > 1 \
		and accepted.workers == 2,"actual cumulative B2, approximate gas and worker choices are applied in the boat environment")
	bench.water_spray._pf_pour_rate.value = 0
	bench.water_spray._pf_inertia.button_pressed = false
	bench.water_spray._pf_fast_gas.button_pressed = false
	bench.water_spray._worker_threads.value = 1
	if not check(bench.restore_start(),"boat Restore start admits accepted cumulative B2 construction"):
		await finish(); return
	if not await until(ready_owner,"cumulative B2 Restore start acknowledged"):
		await finish(); return
	check(applied_water_identity() == accepted,"Restore preserves accepted B2/pour/inertia/gas/capacity/workers instead of maritime defaults or staged values")
	records.append({"phase":"restore-start-b2-gas","accepted":accepted,"native":applied_water_identity()})
	await finish()
