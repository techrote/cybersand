extends SceneTree
# Shared external witness, run unchanged in frozen #922 and corrected #977.
# Observe actual Workbench native ownership; never mutate the native law.
const Setup = preload("res://scripts/workbench_setup.gd")
const EXPECTED_CANVAS := "10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276"
const STATIC_SPILL := ["enabled","parcels","full_face","fall","share_shift","draw","deep_draw","draw_head","stream","launch_min","launch_budget","launch_speed","stream_share","catch_falling","stream_draw","sheet_rate","coyote_ticks","blobs","parcels_capacity"]
const DYNAMIC_SPILL := ["falling_cells","falling_units","in_flight_units","launched_units","launched_parcels","parcels_live","parcels_peak","deposited_units","deferred_deposits","launch_capacity_skips","launch_deferrals","launch_refusals","relief_units","spill_faces","spill_units"]
var host: Control
var bench
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("CLAUDE_FIDELITY: "+reason)
	return ok

func ready_world() -> bool:
	return is_instance_valid(host) and bench != null and not bench.applied.is_empty() and not bench.busy() and host.pending_microscenario_apply.is_empty() and host.latest_snapshot != null

func generation() -> int:
	return int(host.latest_snapshot.render_world_generation) if host.latest_snapshot != null else -1

func tick() -> int:
	return int(host.latest_snapshot.tick_index) if host.latest_snapshot != null else -1

func wave() -> Dictionary:
	return host.tower_context.get("wave_flow",{})

func until(predicate: Callable, reason: String, seconds: int = 120) -> bool:
	var deadline := Time.get_ticks_msec()+seconds*1000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		if is_instance_valid(host) and host.simulation_worker != null and host.simulation_worker.has_failed(): break
		await process_frame
	return require(bool(predicate.call()),reason+" / "+str(host.microscenario_error)+" / "+str(bench.message if bench != null else ""))

func policy() -> Array:
	return bench.applied.get("liquid_policy",[]).duplicate(true)

func config() -> Dictionary:
	var w := wave()
	var spill := {}
	for k: String in STATIC_SPILL:
		spill[k] = w.get("spill",{}).get(k)
	return {"policy":policy(),"enabled":w.get("enabled"),"substeps":w.get("substeps"),"parameters":w.get("parameters",{}).duplicate(true),
		"spill":spill,"construction":w.get("construction_options",{}).duplicate(true),"transport_configured":w.get("transport_configured"),
		"scheduling_core_size":w.get("scheduling_core_size"),"workers_requested":w.get("workers_requested"),
		"pressure_gas_compartment_capacity":w.get("pressure_gas_compartment_capacity"),"rule_radius":bench.applied.get("rule_radius")}

func is_fast() -> bool:
	var w := wave()
	var s: Dictionary = w.get("spill",{})
	var water_ok := false
	for assignment: Dictionary in host.tower_context.get("liquid_solver_policy",{}).get("assignments",[]):
		if int(assignment.get("material",-1)) == Setup.WATER:
			water_ok = assignment.get("applied_family") == "freemass_v1" and assignment.get("applied_variant") == "reference"
	return ready_world() and water_ok and w.get("healthy",false) and w.get("enabled",false) and int(w.get("substeps",0)) == 3 and int(w.get("parameters",{}).get("coast",0)) == 256 and s.get("enabled",false) and s.get("parcels",false) and s.get("full_face",false) and int(s.get("launch_speed",0)) == 512 and int(s.get("launch_budget",0)) == 1024 and int(s.get("parcels_capacity",0)) == 32768

func is_pf() -> bool:
	var w := wave()
	var c: Dictionary = w.get("construction_options",{})
	return ready_world() and not w.get("enabled",true) and c.get("pressure_bulk_transport",false) and int(c.get("pressure_bulk_ballistic_pour",0)) == 8 and c.get("pressure_bulk_inertia",false)

func canvas(path: String) -> Dictionary:
	if not require(FileAccess.file_exists(path) and FileAccess.get_sha256(path) == EXPECTED_CANVAS,"exact #922 owner canvas hash"): return {}
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n",false)
	var dims := lines[0].strip_edges().split(" ",false)
	if not require(dims.size() == 2 and int(dims[0]) == 1280 and int(dims[1]) == 1024,"owner canvas dimensions"): return {}
	var result := Setup.fresh(bench._liquids.bridge.default_liquid_policy(),Vector2i(1280,1024))
	result.material = Setup.WATER
	for i: int in range(1,lines.size()):
		var words := lines[i].strip_edges().split(" ",false)
		if not require(words.size() == 5,"owner stamp "+str(i)): return {}
		var stamp: Array = []
		for word: String in words:
			if not require(word.is_valid_int(),"integer stamp"): return {}
			stamp.append(int(word))
		result.edits.append(stamp)
	if not require(result.edits.size() == 1530,"owner stamp population"): return {}
	var error := Setup.validate(result)
	if not require(error.is_empty(),"exact authored recipe admissible: "+error): return {}
	return result

func sample() -> Dictionary:
	var before := tick()
	var request: Dictionary = host.simulation_worker.material_capture_request(generation())
	if not require(request.get("ok",false),"native material capture "+str(request)): return {}
	var token: int = int(request.token)
	var result := {}
	var deadline := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec() < deadline and result.is_empty():
		result = host.simulation_worker.material_capture_poll(token)
		if result.is_empty(): await process_frame
	var ended: Dictionary = host.simulation_worker.material_capture_finish(token,false)
	if not require(result.get("ok",false) and ended.get("ok",false),"complete read-only native material capture "+str(result.get("error",""))): return {}
	if not require(tick() == before,"paused capture exact tick"): return {}
	var w := wave()
	var dynamic := {}
	for k: String in DYNAMIC_SPILL:
		dynamic[k] = w.get("spill",{}).get(k)
	return {"tick":before,"material_sha256":result.get("sha256"),"material_bytes":result.cells.size(),"quantity":str(w.get("water_quantity")),"water_cells":w.get("water_cells"),"spill":dynamic,"rounds":w.get("rounds")}

func run() -> void:
	root.size = Vector2i(1280,720)
	# --workbench launches the real feature through its deferred startup.
	# Do not manually launch it a second time.
	change_scene_to_file("res://feature_launcher.tscn")
	var deadline := Time.get_ticks_msec()+120000
	while Time.get_ticks_msec() < deadline:
		if current_scene != null and current_scene.scene_file_path == "res://main.tscn": break
		await process_frame
	if not require(current_scene != null and current_scene.scene_file_path == "res://main.tscn","ordinary --workbench auto-launch"):
		await finish()
		return
	host = current_scene
	bench = host.shared_workbench
	if not await until(ready_world,"initial Workbench"):
		await finish()
		return
	host.paused = true
	var mode := OS.get_environment("CLAUDE_PARITY_MODE")
	if mode == "pf-default":
		if await until(is_pf,"accepted ordinary PF launch unchanged"):
			print("CLAUDE_FIDELITY_PF_DEFAULT "+JSON.stringify(config()))
		await finish()
		return
	if not await until(is_fast,"exact Fast Lip initial Workbench launch"):
		await finish()
		return
	var initial := config()
	print("CLAUDE_FIDELITY_LAUNCH "+JSON.stringify(initial))
	# Set six workers through the same UI control for both frozen sources.
	bench.water_spray._worker_threads.value = 6
	var setup := canvas(OS.get_environment("CLAUDE_PARITY_FIXTURE"))
	if setup.is_empty():
		await finish()
		return
	# The actual ordinary named Load route, not a private benchmark World.
	var save_error: String = Setup.write_named("claude-water-silly-adv2",setup)
	if not require(save_error.is_empty(),"write authentic owner fixture: "+save_error):
		await finish()
		return
	var export_path := OS.get_environment("CLAUDE_PARITY_SETUP_EXPORT")
	if not export_path.is_empty():
		if not require(DirAccess.copy_absolute(ProjectSettings.globalize_path(Setup._path("claude-water-silly-adv2")),export_path) == OK,"export exact tested named setup"):
			await finish()
			return
	bench._name.text = "claude-water-silly-adv2"
	var before := generation()
	if not require(bench.load_setup(),"load original exact owner canvas"):
		await finish()
		return
	if not await until(func() -> bool: return is_fast() and generation() > before and int(wave().get("workers_requested",0)) == 6,"owner canvas and six native workers"):
		await finish()
		return
	host.paused = true
	if mode == "pf-return":
		# Nonempty, still representable state; the original direct button
		# must stage before enabling Wave in both reference and correction.
		if not require(bench.water_spray._stage_solver("pressure_flow_v1","cached_dormant"),"stage PF carrier"):
			await finish()
			return
		host.workbench_water_options["pressure_bulk_transport"] = true
		host.workbench_water_options["pressure_bulk_ballistic_pour"] = 8
		host.workbench_water_options["pressure_bulk_inertia"] = true
		before = generation()
		if not require(bench.water_spray._apply_wave(),"apply PF"):
			await finish()
			return
		if not await until(func() -> bool: return is_pf() and generation() > before,"applied PF reference"):
			await finish()
			return
		bench.water_spray.stage_fast_lip_drain()
		before = generation()
		if not require(bench.water_spray._apply_wave(),"apply original Fast Lip direct button"):
			await finish()
			return
		if not await until(func() -> bool: return is_fast() and generation() > before,"returned to exact Fast Lip"):
			await finish()
			return
	print("CLAUDE_FIDELITY_CANVAS_CONFIG "+JSON.stringify(config()))
	var base := tick()
	var first: Dictionary = await sample()
	if not require(not first.is_empty() and int(first.quantity) == 29325255,"authentic owner Water quantity"):
		await finish()
		return
	var records := [first]
	for offset: int in [60,120,300]:
		while tick() < base+offset:
			var previous := tick()
			if not require(bench.step_once(),"one exact Workbench step"):
				await finish()
				return
			if not await until(func() -> bool: return ready_world() and tick() >= previous+1,"exact step acknowledgement",60):
				await finish()
				return
			if not require(tick() == previous+1,"no skipped native tick"):
				await finish()
				return
		var receipt: Dictionary = await sample()
		if not require(not receipt.is_empty() and receipt.quantity == first.quantity,"exact owner canvas quantity conserved"):
			await finish()
			return
		records.append(receipt)
	for row: Dictionary in records:
		row.tick = int(row.tick)-base
	print("CLAUDE_FIDELITY_TRAJECTORY "+JSON.stringify(records))
	await finish()

func finish() -> void:
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("CLAUDE_FIDELITY_RESULT "+JSON.stringify({"failures":failures,"mode":OS.get_environment("CLAUDE_PARITY_MODE")}))
	quit(0 if failures.is_empty() else 1)
