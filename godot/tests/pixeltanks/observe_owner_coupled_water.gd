extends SceneTree

# The original Amphibious Transition Laboratory and ordinary Mechanogenesis
# raycast vehicle. This measures executed stages; it does not change Water or
# use target rates as evidence of achieved rates.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Settings = preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
var checks := 0
var failures: Array[String] = []
var report := {}

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func distribution(values: Array[float]) -> Dictionary:
	if values.is_empty(): return {}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value: float in values: total += value
	return {"count":values.size(),"mean":total/values.size(),"p50":sorted[(sorted.size()-1)/2],
		"p95":sorted[mini(sorted.size()-1,ceili(sorted.size()*0.95)-1)],"max":sorted.back()}

func run() -> void:
	var profile := 1
	var workers := 1
	var ticks := 900
	var gas := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--profile="): profile = int(argument.trim_prefix("--profile="))
		if argument.begins_with("--workers="): workers = int(argument.trim_prefix("--workers="))
		if argument.begins_with("--ticks="): ticks = int(argument.trim_prefix("--ticks="))
		if argument == "--gas": gas = true
	var request: Dictionary = Settings.profile(profile)
	request.gas = gas
	var runtime := Runtime.new()
	root.add_child(runtime)
	var config := {"vehicle":"amphibian","architecture":"raycast_virtual","environment":"amphibious",
		"extent":Vector2i(1024,512),"workers":workers,"water":request}
	var configured: bool = runtime.configure(config)
	check(configured,"original authored Amphibious Transition Laboratory configures")
	var trace: Array[Dictionary] = []
	var samples := {"native":[] as Array[float],"rapier":[] as Array[float],"coupled":[] as Array[float],
		"collider":[] as Array[float],"machinery":[] as Array[float],"projection":[] as Array[float]}
	var initial := {}
	var final := {}
	var wet_ticks := 0
	var first_wet := -1
	var participant_histogram := {}
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var started := Time.get_ticks_usec()
	var final_state := {}
	if configured:
		initial = Settings.applied(runtime.world)
		check(int(initial.workers)==workers,"native readback matches the requested worker count")
		for turn: int in ticks:
			var input := {"drive":1.0 if turn>=180 and turn<ticks-120 else 0.0}
			var before: int = runtime.tick
			runtime.step(input,true)
			if runtime.failed or runtime.tick != before+1:
				check(false,"coupled interval refused: "+runtime.last_error)
				break
			final_state = runtime.observation(false)
			var fluid: Dictionary = final_state.vehicle.get("water",{})
			if float(fluid.get("wet_area",0.0))>0.01:
				wet_ticks += 1
				if first_wet<0: first_wet=runtime.tick
			check(Vector2(final_state.position).is_finite() and Vector2(final_state.velocity).is_finite(),"finite actual vehicle state")
			if turn>=180:
				for pair: Array in [["native","native_ms"],["rapier","physics_ms"],["coupled","step_ms"],
					["collider","collider_ms"],["machinery","machinery_ms"],["projection","contact_projection_ms"]]:
					samples[pair[0]].append(float(final_state[pair[1]]))
			if turn%30==0 or turn==ticks-1:
				var statistics: Dictionary = bridge.inspect_statistics(runtime.world)
				var observed := int(statistics.get("values",{}).get("worker_threads_observed",-1))
				participant_histogram[observed] = int(participant_histogram.get(observed,0))+1
				trace.append({"native_tick":runtime.world.get_tick_index(),"coupled_tick":runtime.tick,
					"rapier_steps":runtime.bridge.manual_step_count(),"position":final_state.position,"velocity":final_state.velocity,
					"wet_area":fluid.get("wet_area",0.0),"worker_participants":observed,"native_ms":final_state.native_ms,
					"rapier_ms":final_state.physics_ms,"coupled_ms":final_state.step_ms})
			if Time.get_ticks_usec()-started>180000000:
				check(false,"explicit180-second observation budget reached; partial record retained")
				break
		final = Settings.applied(runtime.world)
		check(runtime.tick==ticks and int(runtime.world.get_tick_index())==ticks and runtime.bridge.manual_step_count()==ticks,"native, semantic and Rapier clocks complete the same requested population")
		check(str(initial.wave.water_quantity)==str(final.wave.water_quantity),"all native Water including parcels is conserved")
		check(is_equal_approx(runtime.bridge.fixed_delta(),1.0/60.0),"actual coupled timestep remains1/60 second")
	var seconds := (Time.get_ticks_usec()-started)/1000000.0
	var timings := {}
	for key: String in samples: timings[key] = distribution(samples[key])
	var native_path := "res://addons/cybersand_native/bin/"+("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")
	report = {"ok":failures.is_empty(),"checks":checks,"failures":failures,"profile":profile,
		"profile_name":Settings.Shared.WATER_PROFILES[profile][0],"gas":gas,"requested_workers":workers,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"native_sha256":FileAccess.get_sha256(native_path),
		"observer_sha256":FileAccess.get_sha256("res://tests/pixeltanks/observe_owner_coupled_water.gd"),
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"configuration":config,"actual_initial":initial,"actual_final":final,"input_trace":"180neutral; drive1.0; final120neutral",
		"completed_coupled_ticks":runtime.tick,"actual_fixed_delta":runtime.bridge.fixed_delta() if configured else 0.0,
		"elapsed_seconds":seconds,"achieved_unthrottled_coupled_hz":runtime.tick/maxf(seconds,0.001),
		"timing_ms_after180_warmup":timings,"first_wet_tick":first_wet,"wet_ticks":wet_ticks,
		"worker_participant_histogram":participant_histogram,"trace":trace,"final_state":final_state,
		"physical_acceptance":false,"pressureflow_redevelopment":false,"rendering_measured":false,
		"scope":"Unthrottled actual coupled cost, not renderer FPS. Same authored world/input at matched workers; native/Rapier/coupled clocks measured. Worker participants are task claimants, not utilization. Concurrent host load must be recorded externally."}
	var output := OS.get_environment("CYBERSAND_OWNER_WATER_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("coupled-water-%d-%d-%s.json" % [profile,workers,"gas" if gas else "no-gas"]),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(report,"\t",true,true)); file.close()
	print("OWNER_COUPLED_WATER ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"profile":profile,"workers":workers,
		"gas":gas,"ticks":runtime.tick,"elapsed_seconds":seconds,"timing_ms":timings,"output":output}))
	runtime.close()
	runtime.free()
	quit(0 if failures.is_empty() else 1)
