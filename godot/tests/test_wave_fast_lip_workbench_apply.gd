extends SceneTree

# Wave fast lip drain (2026-12-04): the Water panel's Fast lip drain preset
# stages gameplay Wave with coast 256, three rounds, double-speed throws and
# 1024 throws per tick. Apply must reach the native World with those values,
# a 32768-slot Ballistic pool, and the World must then run.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const WaterPanel = preload("res://scripts/workbench_water_spray_panel.gd")

var main: Control
var panel
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _require(ok: bool, reason: String) -> bool:
	if not ok:
		failures.append(reason)
		push_error("WAVE_FAST_LIP: " + reason)
	return ok


func _until(predicate: Callable, reason: String) -> bool:
	var deadline_ms: int = Time.get_ticks_msec() + mini(Watchdogs.milliseconds("complex_fixture_seconds"), 120000)
	while not predicate.call() and Time.get_ticks_msec() < deadline_ms:
		await process_frame
	return _require(bool(predicate.call()), "timeout: " + reason + "; " + str(main.microscenario_error))


func _installed() -> bool:
	return panel != null and not panel.applied.is_empty() and not panel.busy() \
		and main.pending_microscenario_apply.is_empty()


func _wave() -> Dictionary:
	return main.tower_context.get("wave_flow", {})


func _fast_lip_applied() -> bool:
	var w := _wave()
	var spill: Dictionary = w.get("spill", {})
	return _installed() and bool(w.get("enabled", false)) and int(w.get("substeps", 0)) == 3 \
		and int(w.get("parameters", {}).get("coast", -1)) == 256 and bool(spill.get("parcels", false)) \
		and int(spill.get("launch_speed", 0)) == 512 and int(spill.get("launch_budget", 0)) == 1024 \
		and int(spill.get("parcels_capacity", 0)) >= 32768


func _run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	panel = main.shared_workbench
	if not await _until(_installed, "initial workbench"):
		quit(1)
		return
	_require(WaterPanel.FAST_LIP_DRAIN.size() == 4, "fast lip bundle changed shape")
	panel.water_spray.stage_fast_lip_drain()
	for key: String in WaterPanel.FAST_LIP_DRAIN:
		_require(int(main.workbench_water_options.get(key, -1)) == int(WaterPanel.FAST_LIP_DRAIN[key]), "not staged: " + key)
	_require(bool(main.workbench_water_options.get("workbench_wave_flow", false)), "Wave not staged")
	_require(bool(main.workbench_water_options.get("workbench_wave_spill_parcels", false)), "spill release not staged")
	if _require(panel.water_spray._apply_wave(), "Apply refused: " + str(panel.message)):
		await _until(_fast_lip_applied, "native World reads back the fast lip drain")
		print("WAVE_FAST_LIP stage: applied ", JSON.stringify(_wave().get("spill", {}).get("parcels_capacity", 0)))
		main.paused = false
		var start: int = int(main.latest_snapshot.tick_index) if main.latest_snapshot != null else 0
		await _until(func() -> bool:
			return main.latest_snapshot != null and int(main.latest_snapshot.tick_index) >= start + 120,
			"fast lip Wave World advances 120 native ticks")
		_require(str(main.microscenario_error).is_empty(), "workbench error: " + str(main.microscenario_error))
		_require(bool(_wave().get("healthy", false)), "Wave World unhealthy")
	main.queue_free()
	await process_frame
	await process_frame
	if failures.is_empty():
		print("WAVE_FAST_LIP: 0 failures")
	else:
		print("WAVE_FAST_LIP_FAILURES ", JSON.stringify(failures))
	quit(0 if failures.is_empty() else 1)
