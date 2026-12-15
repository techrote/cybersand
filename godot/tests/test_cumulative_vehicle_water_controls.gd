extends SceneTree

# The actual cumulative Main/Workbench and native prepared replacements.
# Verify that historical maritime admission never shadows later Water choices.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const Boats = preload("res://scripts/pixelboat_profile.gd")
const MechanicalScenes = preload("res://scripts/workbench_mechanical_scenarios.gd")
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

func mechanical_to_marine_replacement() -> bool:
	# Exercise the same authoring and navigation boundaries used by owners.
	# A retained Water Apply must not encode a coherent material registry in a
	# native-only replacement; a deliberate new map must acknowledge retirement.
	var policy: PackedInt32Array = bench._liquids.bridge.default_liquid_policy()
	var candidate := MechanicalScenes.create("authoring",policy)
	if not check(bench.apply(candidate),"ordinary mechanical authoring map requested from the boating application"): return false
	if not await until(ready_owner,"actor-free native map installed before mechanical admission"): return false
	host.open_workbench_mechanics()
	var controller: Node = host.workbench_mechanics
	controller._panel.hide()
	var admission: Dictionary = controller.enable()
	if not check(admission.get("accepted",false) or admission.get("pending",false),"full material owner admission requested"): return false
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty() \
		or (not controller._enable_pending and not controller.last_action.is_empty()),"full material owner admission completes"): return false
	if not check(controller.active(),"four ordinary coherent bodies own material before replacement: "+controller.fault): return false
	check(controller.material.frame().shards.size() == 4,"replacement witness uses actual coherent material custody")
	var original_identity: int = host.simulation_worker._world.get_instance_id()
	var before_hash: String = host.simulation_worker._world.get_physical_state_hash()
	var before_tick: int = host.simulation_worker._world.get_tick_index()
	check(not bench.apply_liquids() and bench.message.contains("End mechanics / Restore start"),"retained Water Apply gives actionable mechanical custody refusal")
	var checkpoint: Dictionary = host.simulation_worker._world.capture_pixelboats_checkpoint()
	check(not checkpoint.get("ok",false) and str(checkpoint.get("error","")).contains("coherent"),"direct voyage capture cannot omit the full material registry")
	check(controller.active() and host.simulation_worker._world.get_instance_id() == original_identity \
		and host.simulation_worker._world.get_physical_state_hash() == before_hash \
		and host.simulation_worker._world.get_tick_index() == before_tick,"refused Apply and capture preserve exact native authority and clock")
	var retired := {"receipt":{},"checkpoint":{}}
	var old_host: WeakRef = weakref(host)
	var old_world: WeakRef = weakref(host.simulation_worker._world)
	controller.tree_exiting.connect(func() -> void:
		retired.receipt = controller.last_retirement.duplicate(true)
		var native: Object = old_world.get_ref()
		if native != null: retired.checkpoint = native.capture_pixelboats_checkpoint())
	var settings := Config.defaults("flotation")
	if not check(bench.pixelboats.load_scene("flotation",settings,Vector2i(768,512)),"ordinary marine map requests acknowledged retirement of full material owner"): return false
	host = null
	bench = null
	controller = null
	if not await until(func() -> bool: return old_host.get_ref() == null and current_scene != null,
		"prior Main exits only after native owner acknowledgement"): return false
	host = current_scene
	bench = host.shared_workbench
	if not await until(ready_owner,"fresh ordinary marine World and physical actor installed"): return false
	check(retired.receipt.get("closed",false) and retired.receipt.get("native_release",{}).get("accepted",false),"map switch records acknowledged material and worker lease retirement")
	check(not retired.checkpoint.get("ok",true) and str(retired.checkpoint.get("error","")).contains("coherent"),"retired material registry still refuses voyage capture until World replacement")
	check(old_world.get_ref() == null and host.simulation_worker._world.get_instance_id() != original_identity,"full material World is released before fresh marine authority")
	check(not host.workbench_mechanical_active() and not host.workbench_mechanical_replacement_required() \
		and not host.simulation_worker._world.mechanical_interval_status().get("owner_bound",true),"ordinary marine actor does not require full or compact M5 custody")
	var expected_parts: int = Boats.definition(&"pixelboat_motor").parts.size()
	check(expected_parts == 5,"original motorboat retains its hull, two payloads, anchor and drogue")
	check(host.simulation_worker._thread.is_started() and bench.applied.actors.size() == 1 \
		and host.physical_actor_session.bodies().size() == expected_parts,"fresh marine owner has one worker and one complete five-part vessel")
	var previous_parts: Array[int] = []
	for part: RigidBody2D in host.physical_actor_session.bodies(): previous_parts.append(part.get_instance_id())
	records.append({"phase":"coherent-to-marine-replacement","old_native_instance":original_identity,
		"new_native_instance":host.simulation_worker._world.get_instance_id(),"retirement":retired.receipt.duplicate(true)})
	var generation: int = host.last_uploaded_world_generation
	var previous_session: WeakRef = weakref(host.physical_actor_session)
	if not check(bench.pixelboats.reset_boat(),"ordinary dry vessel Reset selected requested"): return false
	if not await until(ready_owner,"reset physical vessel owner acknowledged"): return false
	if not await until(func() -> bool: return previous_session.get_ref() == null,"retired physical session leaves the scene tree"): return false
	check(host.last_uploaded_world_generation > generation and bench.applied.actors.size() == 1 \
		and host.physical_actor_session.bodies().size() == expected_parts \
		and previous_session.get_ref() == null,"dry vessel reset retires old physical owner without duplicate bodies")
	for part: RigidBody2D in host.physical_actor_session.bodies():
		check(part.get_instance_id() not in previous_parts,"reset publishes a new part instead of retaining a retired body")
	generation = host.last_uploaded_world_generation
	if not check(bench.restore_start(),"ordinary boat Restore start requested"): return false
	if not await until(ready_owner,"fresh boat authored start acknowledged"): return false
	check(host.last_uploaded_world_generation > generation and int(host.latest_snapshot.tick_index) == 0,"boat Restore start publishes fresh generation at its original native frontier")
	generation = host.last_uploaded_world_generation
	if not check(bench.pixelboats.load_scene("mechanical_basin",Config.defaults("mechanical_basin"),Vector2i(768,512)),"original Mechanical basin map switch requested"): return false
	if not await until(ready_owner,"original Mechanical basin map switch acknowledged"): return false
	check(host.last_uploaded_world_generation > generation and bench.applied.pixelboats.scene == "mechanical_basin","ordinary marine map selection follows acknowledged new generation")
	if not await apply_and_wait("post-retirement-marine-water-apply"): return false
	var tick: int = host.latest_snapshot.tick_index
	if not check(bench.step_once(),"fresh maritime owner accepts an actual native interval after reset and Apply"): return false
	if not await until(func() -> bool: return not bench.step_pending and host.latest_snapshot.tick_index > tick,"fresh maritime native interval completed"): return false
	record("marine-reset-switch-apply")
	return true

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
	check(bench.water_spray._profile_picker.item_count == 14,"all pre-existing reference profiles plus Wave Hybrid and its smooth-drain profile remain accessible")
	# Hybrid remains format 0: ordinary voyage refusal must preserve a previous
	# file and the live owner, rather than waiting to discard unsupported state.
	check(bench.water_spray.stage_water_profile(13),"stage smooth-drain Hybrid on the actual boat")
	if not await apply_and_wait("boat-smooth-hybrid"):
		await finish(); return
	check(int(host.tower_context.get("wave_flow",{}).get("hybrid",{}).get("slot",-1)) == 8,"boat applies the actual drain slot")
	var refusal_path := "user://drain-slot-save-refusal-%d.cyboat" % Time.get_ticks_usec()
	var sentinel := "retained voyage fixture bytes".to_utf8_buffer()
	if check(not FileAccess.file_exists(refusal_path),"save-refusal fixture uses an unoccupied path"):
		var file := FileAccess.open(refusal_path,FileAccess.WRITE)
		if check(file != null,"save-refusal fixture file opens"):
			file.store_buffer(sentinel)
			file.close()
			var saved_generation: int = host.last_uploaded_world_generation
			var saved_tick := int(host.latest_snapshot.tick_index)
			var saved_pause: bool = host.paused
			check(not bench.pixelboats.persistence.request_save(refusal_path) and str(bench.pixelboats.persistence.last_report.get("reason","")).contains("Hybrid"),"ordinary Hybrid voyage save returns its explicit unsupported-state refusal")
			check(FileAccess.get_file_as_bytes(refusal_path) == sentinel,"refused Hybrid voyage leaves existing file bytes untouched")
			check(host.last_uploaded_world_generation == saved_generation and int(host.latest_snapshot.tick_index) == saved_tick and host.paused == saved_pause \
				and not bench.pixelboats.persistence.busy(),"refused save leaves owner, clock and pause state unchanged without capture")
			DirAccess.remove_absolute(ProjectSettings.globalize_path(refusal_path))
	await mechanical_to_marine_replacement()
	await finish()

func finish() -> void:
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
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
