extends SceneTree
const Settings=preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
const Runtime=preload("res://scripts/machinery_lab/machinery_runtime.gd")
var checks: int=0
var failures: Array[String]=[]
var profiles: Array[Dictionary]=[]
var runtime_steps: int=0

func _initialize() -> void: call_deferred("_run")
func check(value: bool, message: String) -> void:
	checks+=1
	if not value:
		failures.append(message)
		printerr("PIXELTANKS_WATER_FAIL: "+message)

func _run() -> void:
	var began: int=Time.get_ticks_usec()
	check(Settings.Shared.WATER_PROFILES.size()==14,"all historical profile indices retained plus the #1015 hybrid and appended smooth-drain profile")
	var slot_key: String=Settings.Shared.HYBRID_SLOT_KEY
	for invalid: Variant in [-1,33,1.5,true,"8"]:
		var request: Dictionary=Settings.profile(13)
		request.options[slot_key]=invalid
		check(not bool(Settings.native_options(request).get("ok",true)),"invalid drain slot refused: "+str(invalid))
	for required: String in ["workbench_wave_flow","workbench_wave_hybrid","workbench_wave_spill"]:
		var request: Dictionary=Settings.profile(13)
		request.options[required]=false
		check(not bool(Settings.native_options(request).get("ok",true)),"drain slot refuses disabled "+required)
	for index: int in range(Settings.Shared.WATER_PROFILES.size()):
		var request: Dictionary=Settings.profile(index)
		var translated: Dictionary=Settings.native_options(request)
		check(bool(translated.get("ok",false)),"profile %d admitted by native catalogue" % index)
		if not bool(translated.get("ok",false)): continue
		var world: Object=ClassDB.instantiate(&"CyberNativeCellWorld")
		var options: Dictionary=translated.options.duplicate(true)
		options.merge({"extent":Vector2i(128,128),"mechanical_world":true,"workbench":true,"workers":1,"telemetry":false},true)
		var admitted: bool=world.diagnostic_reset(options)
		check(admitted,"profile %d native construction: %s" % [index,world.get_last_tick_error()])
		if not admitted: continue
		var native: Dictionary=Settings.applied(world)
		var wave: Dictionary=native.wave
		var construction: Dictionary=wave.construction_options
		var expected_wave: bool=bool(Settings.Shared.WATER_PROFILES[index][1])
		check(bool(wave.enabled)==expected_wave,"profile %d applied solver" % index)
		var assignment: Dictionary={}
		for row: Dictionary in native.policy.assignments:
			if int(row.material)==3: assignment=row
		check(assignment.get("applied_family") == ("freemass_v1" if index==0 or expected_wave else "pressure_flow_v1"),
			"profile %d actual policy family" % index)
		check(bool(construction.pressure_bulk_transport)==bool(Settings.Shared.WATER_PROFILES[index][2]),"profile %d native PF bulk" % index)
		check(int(construction.pressure_bulk_ballistic_pour)==int(Settings.Shared.WATER_PROFILES[index][3]),"profile %d native PF pour" % index)
		check(bool(construction.pressure_bulk_inertia)==bool(Settings.Shared.WATER_PROFILES[index][4]),"profile %d native PF inertia" % index)
		if expected_wave:
			for spec: Array in Settings.Shared.WAVE_SPINS:
				var key: String=str(spec[0]).trim_prefix("workbench_wave_")
				var applied: int=int(wave.substeps) if key=="substeps" else int(wave.parameters[key])
				check(applied==int(request.options[spec[0]]),"profile %d native Wave %s" % [index,key])
			check(bool(wave.spill.enabled)==(index!=11),"profile %d exact spill reference" % index)
			if index!=11:
				for spec: Array in Settings.Shared.SPILL_SPINS:
					check(int(wave.spill[spec[6]])==int(request.options[spec[0]]),"profile %d native spill %s" % [index,spec[6]])
		if expected_wave:
			check(int(wave.get("hybrid",{}).get("enabled",-1))==(1 if index in [12,13] else 0),"profile %d hybrid selection" % index)
			check(int(wave.get("hybrid",{}).get("slot",-1))==(Settings.Shared.HYBRID_SMOOTH_SLOT if index==13 else 0),"profile %d exact drain slot" % index)
		if index==12 or index==13:
			check(int(wave.spill.launch_budget)==0 and not bool(wave.spill.full_face) and int(wave.parameters.flux_smoothing)==64,"Wave Hybrid has no supplementary release")
			check(not bool(wave.get("physical_save_supported",true)) and not bool(wave.get("pixelboats_checkpoint_supported",true)),"Hybrid exposes unsupported exact continuation instead of omitting its state")
		if index==6:
			check(int(wave.substeps)==3 and int(wave.parameters.coast)==256 and int(wave.spill.launch_speed)==512 and int(wave.spill.launch_budget)==1024,"Fast Lip exact owner reference")
		check(world.diagnostic_fill_rect(Vector2i(0,120),Vector2i(128,8),58),"profile floor")
		check(world.diagnostic_fill_rect(Vector2i(24,70),Vector2i(24,32),3),"profile real native Water")
		var before: String=str(world.get_wave_flow_status().water_quantity)
		for step: int in range(8): check(world.simulation_tick(),"profile %d real native tick %d" % [index,step])
		var after: Dictionary=world.get_wave_flow_status()
		check(int(world.get_tick_index())==8 and bool(after.healthy),"profile %d completed native progression" % index)
		check(str(after.water_quantity)==before,"profile %d conserved native Water quantity" % index)
		profiles.append({"index":index,"name":Settings.Shared.WATER_PROFILES[index][0],"native_ticks":int(world.get_tick_index()),
			"water_quantity":after.water_quantity,"native_tick_ms":after.native_tick_ms})
		var generation: int=int(world.get_liquid_policy_session_generation())
		var bad: Dictionary=options.duplicate(true)
		bad["pressure_gas_cadence"]=17
		check(not world.diagnostic_reset(bad),"profile %d invalid configuration refused" % index)
		check(int(world.get_liquid_policy_session_generation())==generation and int(world.get_tick_index())==8 and not world.has_failed(),
			"profile %d refusal retains running authority" % index)
		world=null
	# The same vehicle and original native map also operate with all three
	# supported solver families; construction tests above do not prove coupling.
	for index: int in [0,1,6]:
		var runtime: Node=Runtime.new()
		root.add_child(runtime)
		var admitted: bool=runtime.configure({"vehicle":"scout","architecture":"raycast_virtual",
			"environment":"granular","extent":Vector2i(512,512),"workers":1,"water":Settings.profile(index)})
		check(admitted,"coupled tank configures Water profile %d" % index)
		if admitted:
			check(not bool(runtime.world.mechanical_interval_status().get("owner_bound",true)),"private tank World has no second bound material owner")
			for step: int in range(60):
				var previous: int=runtime.tick
				runtime.step({"drive":0.4},true)
				if runtime.failed or runtime.tick!=previous+1: break
				runtime_steps+=1
			check(not runtime.failed and runtime.tick==60 and int(runtime.world.get_tick_index())==60,"coupled tank profile %d advances actual native and physics turns" % index)
			runtime.set_paused(true)
			var saved: Dictionary=runtime.capture_state()
			if index==6:
				check(not bool(saved.get("ok",false)) and "Wave" in str(saved.get("reason","")),"native Wave continuation refusal is explicit")
			else:
				check(bool(saved.get("ok",false)) and saved.get("water",{})==runtime.config.water,"continuation retains applied Water request")
				var old_world: WeakRef=weakref(runtime.world)
				var old_generation: int=runtime.machinery_generation
				check(runtime.restore_state(saved),"coupled tank profile %d restores exact native continuation" % index)
				check(runtime.config.water.profile==index,"restored profile %d identity" % index)
				check(old_world.get_ref()==null and runtime.machinery_generation>old_generation,"restore retires the prior World and fences commands with a new generation")
			for scenario: String in ["granular","traction"]:
				var previous_world: WeakRef=weakref(runtime.world)
				var previous_generation: int=runtime.machinery_generation
				var replacement: Dictionary=runtime.config.duplicate(true)
				replacement.environment=scenario
				check(runtime.configure(replacement),"profile %d resets or changes original map to %s" % [index,scenario])
				check(previous_world.get_ref()==null,"reset/map retires the old native World")
				check(runtime.machinery_generation>previous_generation and runtime.tick==0,"reset/map fences commands and starts a fresh native clock")
				check(not bool(runtime.world.mechanical_interval_status().get("owner_bound",true)),"replacement has no second bound material owner")
		runtime.close()
		check(runtime.world==null and runtime.bridge==null,"profile %d runtime retires both owners" % index)
		runtime.free()
	print("PIXELTANKS_CUMULATIVE_WATER "+JSON.stringify({"checks":checks,"failures":failures,"profiles":profiles,
		"coupled_turns":runtime_steps,"elapsed_seconds":(Time.get_ticks_usec()-began)/1000000.0,
		"scope":"actual native configurations and conservative Water ticks; coupled tank lifecycle on the original Granular Laboratory, not a complete hydrodynamic acceptance"}))
	quit(0 if failures.is_empty() else 1)
