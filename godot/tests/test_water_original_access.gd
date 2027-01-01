extends SceneTree

# The real Water Lab route, confirmation and native owner. Requires the
# resulting-source GDExtension; the input-only parser test is separate.
const Original = preload("res://scripts/workbench_water_original_fixture.gd")
const Gallery = preload("res://scripts/workbench_water_comparison_scenes.gd")
var main: Control
var bench
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, reason: String) -> bool:
	checks += 1
	if not ok:
		failures.append(reason)
		push_error("WATER_ORIGINAL_ACCESS: "+reason)
	return ok

func ready() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() \
		and main.pending_microscenario_apply.is_empty() and main.latest_snapshot != null

func generation() -> int:
	return int(main.latest_snapshot.render_world_generation) if main.latest_snapshot != null else -1

func until(predicate: Callable, reason: String) -> bool:
	var deadline := Time.get_ticks_msec()+120000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		if main.simulation_worker.has_failed(): break
		await process_frame
	return require(bool(predicate.call()),reason+" / "+str(main.microscenario_error))

func _run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	bench = main.shared_workbench
	if not await until(ready,"initial Workbench"):
		await finish()
		return
	main.paused = true
	bench.water_lab.open()
	bench.water_lab.tabs.current_tab = 0
	await process_frame
	var controls = bench.water_spray
	var picker: OptionButton = controls._scene_picker
	var index := -1
	for i in range(Gallery.SCENES.size()):
		if Gallery.SCENES[i].id == Original.ID: index = i
	require(bench.water_lab.window.visible and picker.is_visible_in_tree(),"ordinary Water Lab exposes scene selector")
	require(picker.item_count == 23 and index == 15 and picker.get_item_text(index) == Gallery.description(Original.ID).label,"appended original scene is selectable")
	picker.select(index)
	var before := generation()
	require(controls.stage_water_profile(6),"stage complete Fast Lip profile")
	require(generation() == before,"staging retains current owner")
	require(controls._request_comparison(),"ordinary scene load requests confirmation")
	require(controls._comparison_confirmation.visible and controls._comparison_confirmation.dialog_text.contains("Claude #922 owner canvas"),"confirmation identifies actual original scene")
	controls._comparison_confirmation.canceled.emit()
	controls._comparison_confirmation.hide()
	require(controls._pending_comparison.is_empty() and generation() == before,"cancel retains original owner")
	require(controls._request_comparison(),"confirmed reset can be requested again")
	controls._comparison_confirmation.confirmed.emit()
	controls._comparison_confirmation.hide()
	if await until(func() -> bool: return ready() and generation() != before,"original canvas native installation"):
		require(bench.applied.extent == [1280,1024] and bench.applied.edits == Original.read_start().edits,"exact ordered original stamps reach ordinary native owner")
		require(main.paused and int(main.latest_snapshot.tick_index) == 0,"original reset stays paused at tick zero")
		var wave: Dictionary = main.tower_context.get("wave_flow",{})
		var spill: Dictionary = wave.get("spill",{})
		require(wave.get("enabled",false) and int(wave.get("substeps",0)) == 3 and int(wave.get("parameters",{}).get("coast",0)) == 256,"applied native Fast Lip Wave settings")
		require(spill.get("enabled",false) and spill.get("parcels",false) and spill.get("full_face",false) and int(spill.get("launch_speed",0)) == 512 and int(spill.get("launch_budget",0)) == 1024 and int(spill.get("parcels_capacity",0)) == 32768,"applied native spill settings")
		require(int(wave.get("water_quantity",0)) == 29325255,"native original Water inventory")
		require(bench._name.text == "water-claude-922-original","ordinary authored name identifies original scene")
	await finish()

func finish() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
		await process_frame
	print("WATER_ORIGINAL_ACCESS "+JSON.stringify({"checks":checks,"failures":failures,"source":Original.SOURCE,"source_sha256":Original.SHA256}))
	quit(0 if failures.is_empty() else 1)
