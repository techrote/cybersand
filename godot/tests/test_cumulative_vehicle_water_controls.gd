extends SceneTree

# The actual cumulative Main/Workbench and native prepared replacements.
# Verify that historical maritime admission never shadows later Water choices.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
var host: Control
var bench: Control
var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("CUMULATIVE_VEHICLE_WATER: "+label)
	return ok

func ready_owner() -> bool:
	return is_instance_valid(bench) and not bench.applied.is_empty() and not bench.busy() \
		and host.pending_microscenario_apply.is_empty() and not bench.pixelboats.pending()

func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker.has_failed(): break
		await process_frame
	return check(false,label+" / "+str(bench.message if is_instance_valid(bench) else "no Workbench"))

func construction() -> Dictionary:
	return host.tower_context.get("wave_flow",{}).get("construction_options",{})

func record(label: String) -> void:
	records.append({"phase":label,"generation":host.last_uploaded_world_generation,
		"native_tick":int(host.latest_snapshot.tick_index),"construction":construction().duplicate(true),
		"native_wave":host.tower_context.get("wave_flow",{}).get("enabled",false),
		"vessel_solver":bench.applied.get("pixelboats",{}).get("solver",""),
		"request":host.workbench_water_options.duplicate(true),"message":bench.message})

func fresh_pressure() -> bool:
	var requested := Config.defaults("flotation")
	requested.solver = "pressure_bulk"
	requested.enabled = true
	if not check(bench.pixelboats.load_scene("flotation",requested,Vector2i(768,512)),"fresh original PressureFlow basin requested"): return false
	if not await until(ready_owner,"fresh PressureFlow marine owner acknowledged"): return false
	var applied := construction()
	check(bool(applied.get("pressure_bulk_transport",false)),"historical marine B2 bulk is actually applied")
	check(applied.get("pressure_bulk_ballistic_pour",-1) == 0 and applied.get("pressure_bulk_inertia",true) == false,"marine reference cannot inherit later pour or inertia")
	check(applied.get("pressure_gas_compartment_capacity",-1) == 1024 and applied.get("pressure_gas_cadence",-1) == 1 and applied.get("pressure_gas_atmosphere_recheck",-1) == 0,"marine reference restores historical exact C1024 gas settings")
	check(bool(host.microscenario_liquid_setup.get("workbench_pressure_voyages",false)),"only historical marine profile has voyage admission")
	check(bench.water_spray._pf_bulk.button_pressed and not bench.water_spray._pf_pour.button_pressed and not bench.water_spray._pf_inertia.button_pressed and not bench.water_spray._pf_c2048.button_pressed,"fresh Water controls show accepted maritime construction")
	check(host.workbench_water_options.get("pressure_bulk_transport") == host.workbench_water_options.get("workbench_pressure_bulk"),"fresh alias and canonical bulk requests agree")
	record("fresh-pressure-marine")
	return true

func apply_and_wait(label: String) -> bool:
	if not check(bench.apply_liquids(),label+": ordinary Apply admitted: "+str(bench.message)): return false
	if not await until(ready_owner,label+": native replacement acknowledged"): return false
	record(label)
	return check(host.microscenario_error.is_empty(),label+": no stale maritime capability refusal: "+host.microscenario_error)

func run() -> void:
	set_meta("cybersand_launch_args_consumed",true)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","flotation")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	bench = host.shared_workbench
	if not await until(ready_owner,"ordinary marine Workbench starts"):
		await finish(); return
	# Stage the actual cumulative widgets before selecting a fresh historical
	# marine scenario. None of these unsubmitted choices may redefine its name.
	bench.water_spray._pf_bulk.button_pressed = true
	bench.water_spray._pf_pour_rate.value = 8
	bench.water_spray._pf_inertia.button_pressed = true
	bench.water_spray._pf_fast_gas.button_pressed = true
	bench.water_spray._pf_c2048.button_pressed = true
	if not await fresh_pressure():
		await finish(); return
	bench.water_spray._pf_bulk.button_pressed = false
	check(host.workbench_water_options.get("pressure_bulk_transport") == false and host.workbench_water_options.get("workbench_pressure_bulk") == false,"ordinary PF bulk toggle updates both identities atomically")
	if not await apply_and_wait("marine-bulk-to-pressure-kernel"):
		await finish(); return
	check(construction().get("pressure_bulk_transport",true) == false,"native readback confirms ordinary PF bulk toggle")
	var prior_generation: int = host.last_uploaded_world_generation
	bench.water_spray._pf_c2048.button_pressed = true
	var admitted: bool = bench.apply_liquids()
	if admitted: await until(func() -> bool: return host.pending_microscenario_apply.is_empty() and not bench.busy(),"C2048 retained request resolves")
	check(host.last_uploaded_world_generation == prior_generation and construction().get("pressure_gas_compartment_capacity",0) == 1024,"existing native fresh-World capacity fence preserves active C1024 owner")
	check(not host.microscenario_error.contains("Pressure voyages") and not bench.message.contains("Pressure voyages"),"C2048 refusal is not caused by stale voyage admission")
	record("retained-capacity-refusal")
	bench.water_spray._pf_c2048.button_pressed = false
	bench.water_spray._choose_studio_solver(1)
	if not await apply_and_wait("pressure-to-wave"):
		await finish(); return
	check(bool(host.tower_context.get("wave_flow",{}).get("enabled",false)),"actual Wave Flow after ordinary solver selection")
	check(host.microscenario_liquid_setup.get("workbench_pressure_voyages",true) == false and host.microscenario_liquid_setup.get("workbench_pressure_large_repair",true) == false,"Wave has no stale PressureFlow-only save or repair admission")
	check(bench.applied.get("pixelboats",{}).get("solver","") == "wave","boating controls follow accepted native Wave identity")
	check(bool(host.tower_context.get("water_driver",{}).get("settings",{}).get("enabled",false)),"requested Wave forcing is active only after actual Wave admission")
	bench.water_spray._choose_studio_solver(4)
	if not await apply_and_wait("wave-to-pressure"):
		await finish(); return
	check(bench.applied.get("pixelboats",{}).get("solver","") == "pressure" and not bool(host.tower_context.get("water_driver",{}).get("settings",{}).get("enabled",true)),"retained Wave to PressureFlow updates boat law and disables Wave forcing")
	bench.water_spray._choose_studio_solver(1)
	if not await apply_and_wait("pressure-back-to-wave"):
		await finish(); return
	check(bench.applied.get("pixelboats",{}).get("solver","") == "wave" and bool(host.tower_context.get("water_driver",{}).get("settings",{}).get("enabled",false)),"retained return to Wave restores requested forcing with native acknowledgement")
	bench.water_spray._choose_studio_solver(0)
	if not await apply_and_wait("wave-to-freemass"):
		await finish(); return
	check(not bool(host.tower_context.get("wave_flow",{}).get("enabled",true)) and bench.applied.get("pixelboats",{}).get("solver","") == "current","actual FreeMass selected in the same boat environment")
	check(not bench.pixelboats.persistence.request_save("user://unsupported-cumulative-water.cyboat"),"unsupported live-voyage law returns a clear ordinary save refusal")
	check(bench.water_spray._profile_picker.item_count == 12,"all pre-existing reference profiles remain accessible")
	await finish()

func finish() -> void:
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"real_cumulative_native_application":true,"owner_hardware_performance_qualified":false}
	var output := OS.get_environment("CYBERSAND_COUPLED_VEHICLES_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("cumulative-vehicle-water-controls.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(result,"\t")); file.close()
	if is_instance_valid(host): host.queue_free()
	current_scene = null
	await process_frame
	await process_frame
	print("CUMULATIVE_VEHICLE_WATER_CONTROLS ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
