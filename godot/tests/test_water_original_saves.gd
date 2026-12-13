extends SceneTree

# Supplemental compatibility/custody observation. An explicit safe refusal is
# recorded as such, never as a successfully recovered original map. The loader,
# generator fingerprint, original policy and original files are not modified.
const Setup = preload("res://scripts/workbench_setup.gd")
const CASES := [
	{"file":"setup-water-wall.json","sha256":"925096d1e9984b855b5465309ef12869a47e29052e0cabd5a25788a051b77107","generated":true},
	{"file":"setup-oil-impinge.json","sha256":"1fef170c458ea3928706a05d67295ff1da7ecf5923b498b990bde32b9b6b4ed2","generated":false},
]
var main: Control
var bench
var checks := 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func require(ok: bool, reason: String) -> bool:
	checks += 1
	if not ok:
		failures.append(reason)
		push_error("WATER_ORIGINAL_SAVES: "+reason)
	return ok

func ready() -> bool:
	return bench != null and not bench.applied.is_empty() and not bench.busy() \
		and main.pending_microscenario_apply.is_empty() and main.latest_snapshot != null \
		and main.paused and main.latest_snapshot.paused

func generation() -> int:
	return int(main.latest_snapshot.render_world_generation) if main.latest_snapshot != null else -1

func until(predicate: Callable, reason: String) -> bool:
	var deadline := Time.get_ticks_msec()+180000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		if main.simulation_worker.has_failed(): break
		await process_frame
	return require(bool(predicate.call()),reason+" / "+str(main.microscenario_error))

func capture() -> Dictionary:
	var request: Dictionary = main.simulation_worker.material_capture_request(generation())
	if not require(request.get("ok",false),"native read-only capture accepted"): return {}
	var result := {}
	var token := int(request.token)
	var deadline := Time.get_ticks_msec()+60000
	while result.is_empty() and Time.get_ticks_msec() < deadline:
		result = main.simulation_worker.material_capture_poll(token)
		if result.is_empty(): await process_frame
	var ended: Dictionary = main.simulation_worker.material_capture_finish(token,false)
	if not require(result.get("ok",false) and ended.get("ok",false),"native read-only capture completed"): return {}
	return {"generation":generation(),"tick":int(main.latest_snapshot.tick_index),"material_sha256":result.get("sha256"),
		"water_quantity":str(main.tower_context.get("wave_flow",{}).get("water_quantity"))}

func observe(entry: Dictionary, index: int) -> void:
	var source := ProjectSettings.globalize_path("res://").path_join("../native/bench/data/water_fidelity_original/"+str(entry.file)).simplify_path()
	if not require(FileAccess.file_exists(source) and FileAccess.get_sha256(source) == entry.sha256,"exact original source "+str(entry.file)): return
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(source))
	var setup: Dictionary = original.starting_setup if entry.generated else original
	var label := "010a-original-"+str(OS.get_process_id())+"-"+str(index)
	var path: String = Setup._path(label)
	if not require(not FileAccess.file_exists(path),"isolated original-save name is unused"): return
	if not require(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Setup.DIRECTORY)) == OK,"original-save directory available"): return
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not require(file != null,"original-save copy opened"): return
	file.store_buffer(FileAccess.get_file_as_bytes(source))
	file.close()
	if not require(FileAccess.get_sha256(path) == entry.sha256,"original named save retains exact raw bytes"): return
	var before: Dictionary = await capture()
	var authored_before: Dictionary = bench.applied.duplicate(true)
	var record := {"file":entry.file,"source_sha256":entry.sha256,"before":before,"outcome":"incomplete",
		"original_policy":setup.liquid_policy,"original_extent":setup.extent}
	if entry.generated: record["original_generator_fingerprint"] = original.generation.generator_fingerprint
	bench._name.text = label
	var requested: bool = bench.load_setup()
	record["load_request_accepted"] = requested
	var generator = bench._generated_dialog
	var refusal := ""
	if requested and entry.generated:
		if not await until(func() -> bool: return generator._phase == "ready" or generator._status.text.begins_with("Refused"),"original generated preview terminal"):
			observations.append(record)
			return
		if generator._phase == "ready":
			require(generation() == int(before.generation),"generated preview does not replace native owner")
			generator.confirmed.emit()
		else:
			refusal = generator._status.text
		generator.hide()
	if not await until(ready,"original loader owner settled"):
		observations.append(record)
		return
	var after: Dictionary = await capture()
	record["after"] = after
	record["message"] = bench.message
	record["native_wave"] = main.tower_context.get("wave_flow",{}).duplicate(true)
	if generation() != int(before.generation):
		record["outcome"] = "loaded"
		require(requested,"native replacement belongs to an accepted Load request")
		require(bench.applied.extent == setup.extent and bench.applied.edits == setup.edits,"loaded original authored dimensions and ordered stamps")
		record["applied_policy"] = bench.applied.liquid_policy
		record["original_policy_equal"] = bench.applied.liquid_policy == setup.liquid_policy
		require(record.original_policy_equal,"loaded original material policy remains exact")
		require(int(main.latest_snapshot.tick_index) == 0,"loaded original remains paused at tick zero")
	else:
		if refusal.is_empty(): refusal = str(bench.message)
		record["outcome"] = "safe_refusal"
		record["refusal"] = refusal
		require(refusal.begins_with("Refused") and refusal.length() > 12,"original save has explicit refusal, not staged success")
		require(before == after and authored_before == bench.applied,"refusal preserves native generation, tick, material, Water and authored owner")
	require(not main.simulation_worker.has_failed(),"original compatibility outcome leaves healthy native owner")
	require(FileAccess.get_sha256(source) == entry.sha256 and FileAccess.get_sha256(path) == entry.sha256,"source and named-save bytes remain unchanged after actual Load")
	observations.append(record)
	require(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK,"owned temporary named save removed")

func _run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	bench = main.shared_workbench
	if await until(ready,"initial paused Workbench"):
		for index: int in CASES.size():
			await observe(CASES[index],index)
			if not failures.is_empty(): break
	require(observations.size() == 2,"both exact original saves have terminal observations")
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
		await process_frame
	print("WATER_ORIGINAL_SAVES_RESULT "+JSON.stringify({"checks":checks,"failures":failures,"cases":observations,
		"scope":"Actual cumulative ordinary Load compatibility/custody only; safe_refusal is not a successfully loaded original map."}))
	quit(0 if failures.is_empty() else 1)
