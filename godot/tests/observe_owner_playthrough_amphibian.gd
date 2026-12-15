extends SceneTree

# Actual ordinary Machinery runtime, Amphibian and raycast tracks. This preserves
# the owner's positive comparator, including selected Wave variants, without
# transplanting the tank's geometry or sampler into a boat.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Settings = preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("OWNER_AMPHIBIAN: "+label)
	return ok

func run() -> void:
	var requested := OS.get_environment("CYBERSAND_OWNER_AMPHIBIAN_WATER")
	if requested.is_empty(): requested = "wave-boating"
	if not check(requested in ["current","wave","wave-boating","fast-lip","pressure-flow"],"known retained Water comparator"):
		quit(1)
		return
	var profile := 0 if requested=="current" else 6 if requested=="fast-lip" else 1 if requested=="pressure-flow" else 5
	var water: Dictionary = Settings.profile(profile)
	if requested=="wave-boating": water.options.workbench_wave_substeps = 2
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	if not check(runtime.configure({"vehicle":"amphibian","architecture":"raycast_virtual",
		"environment":"amphibious","extent":Vector2i(1024,512),"workers":1,"water":water}),"ordinary Amphibian configured: "+runtime.last_error):
		runtime.free()
		quit(1)
		return
	var spray_request := OS.get_environment("CYBERSAND_OWNER_AMPHIBIAN_SPRAY")
	if not spray_request.is_empty():
		var spray := {"enabled":spray_request=="full","launch_scale":1.4,"threshold":0.25,
			"budget":96,"upward_bias":0.65,"reaction_gain":0.0,"jet_enabled":false,"submerged_lift":true}
		if not check(spray_request in ["full","disabled"] and bool(runtime.world.set_water_spray(spray).get("accepted",false)),"explicit boating spray control admitted"):
			runtime.close()
			runtime.free()
			quit(1)
			return
	var initial: Dictionary = Settings.applied(runtime.world)
	var initial_spray: Dictionary = runtime.world.get_water_spray()
	var start_water := str(initial.wave.get("water_quantity",""))
	var wet := 0
	var supported_float := 0
	var trace: Array[Dictionary] = []
	var late: Array[Dictionary] = []
	var failure_interval := {}
	for turn: int in range(1800):
		var controls := {} if turn<180 or turn>=1200 else {"drive":1.0}
		var state: Dictionary = runtime.step(controls,true)
		if runtime.failed:
			failure_interval = {"attempted_turn":turn+1,"tick":runtime.tick,"native_tick":runtime.world.get_tick_index(),
				"physics_count":runtime.bridge.manual_step_count(),"error":runtime.last_error,"observation":state,
				"native_packet":runtime.world.workbench_coupling_results(),"physics_application":runtime.bridge.last_application}
			break
		var vehicle: Dictionary = state.vehicle
		var receipt: Dictionary = runtime.bridge.hydromechanics_receipt(0)
		var fluid: Dictionary = vehicle.water
		if float(fluid.get("wet_area",0.0))>0.01: wet += 1
		if int(vehicle.contact_count)==0 and float(fluid.get("wet_area",0.0))>0.01 \
			and Vector2(fluid.get("buoyancy_impulse",Vector2.ZERO)).y<0.0 and absf(Vector2(vehicle.linear_velocity).y)<5.0:
			supported_float += 1
		var row := {"tick":runtime.tick,"native_tick":state.native_tick,"physics_count":runtime.bridge.manual_step_count(),
			"input":controls,"position":vehicle.position,"rotation":vehicle.rotation,"velocity":vehicle.linear_velocity,
			"angular_velocity":vehicle.get("angular_velocity",0.0),"mass":vehicle.mass,"effective_weight":vehicle.effective_weight,
			"contacts":vehicle.contact_count,"water":fluid,"receipt":receipt,"physics_ms":state.physics_ms,
			"native_ms":state.native_ms,"coupled_ms":state.step_ms,"dt":Runtime.DT}
		if turn>=1560: late.append(row)
		if turn%10==0 or turn in [179,1199,1799]: trace.append(row)
	var final: Dictionary = Settings.applied(runtime.world)
	check(runtime.tick==1800 and runtime.bridge.manual_step_count()==1800 and int(final.tick)==1800,
		"all 1800 actual native and Rapier intervals completed")
	check(not start_water.is_empty() and str(final.wave.get("water_quantity",""))==start_water,"closed native Water conserved")
	check(wet>0 and supported_float>0,"actual route enters Water and retains buoyant support clear of terrain")
	var late_result := {}
	if not late.is_empty():
		var y_low := INF
		var y_high := -INF
		var pitch_low := INF
		var pitch_high := -INF
		var vy_peak := 0.0
		var contact_intervals := 0
		for row: Dictionary in late:
			y_low = minf(y_low,Vector2(row.position).y)
			y_high = maxf(y_high,Vector2(row.position).y)
			pitch_low = minf(pitch_low,float(row.rotation))
			pitch_high = maxf(pitch_high,float(row.rotation))
			vy_peak = maxf(vy_peak,absf(Vector2(row.velocity).y))
			if int(row.contacts)>0: contact_intervals += 1
		late_result = {"intervals":late.size(),"y_range":Vector2(y_low,y_high),"pitch_range":Vector2(pitch_low,pitch_high),
			"peak_abs_vy":vy_peak,"horizontal_progress":Vector2(late.back().position).x-Vector2(late.front().position).x,
			"contact_intervals":contact_intervals,"scope":"last 240 of 600 neutral intervals after actual driven Water entry"}
	var result := {"schema":"cybersand.owner-amphibian-comparator.v1","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"godot":Engine.get_version_info(),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+
			("cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so")),
		"request":requested,"spray_request":spray_request,"dt":Runtime.DT,"settings":runtime.config.water,
		"initial":initial,"initial_spray":initial_spray,"final":final,"final_spray":runtime.world.get_water_spray(),
		"wet_intervals":wet,"supported_float_intervals":supported_float,"late":late_result,"trace":trace,
		"late_intervals":late,"failure_interval":failure_interval,"error":runtime.last_error,
		"scope":"actual positive-comparator route; completion checks alone do not qualify every Water profile or boat flotation"}
	var output := OS.get_environment("CYBERSAND_OWNER_AMPHIBIAN_OUTPUT")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output.get_base_dir())
		var file := FileAccess.open(output,FileAccess.WRITE)
		if check(file != null,"source-bound comparator output writable"):
			result["checks"] = checks
			result["failures"] = failures
			file.store_string(JSON.stringify(Catalog._json_value(result),"  ")+"\n")
	print("OWNER_AMPHIBIAN_COMPARATOR ",JSON.stringify(Catalog._json_value({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"tick":runtime.tick,"wet":wet,"supported_float":supported_float,"late":late_result})))
	runtime.close()
	runtime.free()
	quit(0 if failures.is_empty() else 1)
