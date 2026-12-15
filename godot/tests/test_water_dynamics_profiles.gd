extends SceneTree

# Actual Workbench owner, staged profile -> authored Load -> new native generation.
# Requires a source-matched native extension; not a simulated readback.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const ProfilePanel = preload("res://scripts/workbench_water_spray_panel.gd")
var main: Control
var panel
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("WATER_DYNAMICS: "+reason)
	return ok

func installed() -> bool:
	return panel != null and not panel.applied.is_empty() and not panel.busy() and main.pending_microscenario_apply.is_empty()

func until(predicate: Callable, reason: String) -> bool:
	var deadline := Time.get_ticks_msec()+mini(Watchdogs.milliseconds("complex_fixture_seconds"),120000)
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		if is_instance_valid(main) and main.simulation_worker.has_failed(): break
		await process_frame
	return require(false,reason+" / "+str(main.microscenario_error))

func generation() -> int:
	return int(main.latest_snapshot.render_world_generation) if main.latest_snapshot != null else -1

func matches_profile(index: int, previous_generation: int) -> bool:
	if not installed() or generation() == previous_generation: return false
	var entry: Array = ProfilePanel.WATER_PROFILES[index]
	var w: Dictionary = main.tower_context.get("wave_flow",{})
	if w.is_empty() or bool(w.get("enabled",false)) != bool(entry[1]): return false
	if bool(entry[1]):
		var spill: Dictionary = w.get("spill",{})
		if index == 11:
			return int(w.get("substeps",0)) == 1 and int(w.get("parameters",{}).get("coast",-1)) == 16 \
				and not bool(spill.get("enabled",true)) and not bool(spill.get("parcels",true)) \
				and int(spill.get("parcels_capacity",-1)) == 0 \
				and w.get("construction_options",{}).get("workbench_ballistic") == false
		if index == 12 or index == 13:
			# #1015 hybrid: gameplay rounds/coast, spill on, no parcel release.
			# Profile 12 keeps the #1015 law (slot 0); 13 adds the DISCHARGE-005 drain slot.
			return int(w.get("substeps",0)) == 2 and int(w.get("hybrid",{}).get("enabled",0)) == 1 \
				and bool(spill.get("enabled",false)) and not bool(spill.get("parcels",true)) \
				and int(spill.get("launch_budget",-1)) == 0 \
				and int(w.get("hybrid",{}).get("slot",-1)) == (ProfilePanel.HYBRID_SMOOTH_SLOT if index == 13 else 0)
		var rounds := 3 if index == 6 else 2
		var coast := 256 if index == 6 else (128 if index == 10 else 32)
		var budget := 1024 if index == 6 else (512 if index == 10 else 128)
		return int(w.get("hybrid",{}).get("enabled",0)) == 0 and int(w.get("substeps",0)) == rounds and int(w.get("parameters",{}).get("coast",-1)) == coast \
			and bool(spill.get("parcels",false)) and int(spill.get("launch_budget",-1)) == budget \
			and int(spill.get("parcels_capacity",0)) == (32768 if budget > 256 else 4096)
	var c: Dictionary = w.get("construction_options",{})
	if not c.has("pressure_bulk_transport"): return false
	return bool(c.get("pressure_bulk_transport",false)) == bool(entry[2]) \
		and int(c.get("pressure_bulk_ballistic_pour",-1)) == int(entry[3]) \
		and bool(c.get("pressure_bulk_inertia",false)) == bool(entry[4])

func _run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await until(installed,"initial workbench"):
		quit(1)
		return
	var completed := 0
	for index: int in [0,1,2,3,4,5,6,10,7,8,9,11,12,13,12,0]:
		var before := generation()
		if not require(panel.water_spray.stage_water_profile(index),"stage "+str(index)): break
		if not require(generation() == before,"stage must not replace World"): break
		if not require(panel.load_water_comparison("lip-006"),"load "+str(index)+" / "+str(panel.message)): break
		if not await until(func() -> bool: return matches_profile(index,before),"readback "+str(index)): break
		main.paused = false
		var first := int(main.latest_snapshot.tick_index)
		if not await until(func() -> bool: return main.latest_snapshot != null and int(main.latest_snapshot.tick_index) >= first+24,"ticks "+str(index)): break
		main.paused = true
		if not require(str(main.microscenario_error).is_empty(),"native error "+str(index)): break
		completed += 1
	main.queue_free()
	await process_frame
	await process_frame
	print("WATER_DYNAMICS_PROFILE_RESULT ",JSON.stringify({"completed":completed,"required":16,"failures":failures}))
	quit(0 if failures.is_empty() and completed == 16 else 1)
