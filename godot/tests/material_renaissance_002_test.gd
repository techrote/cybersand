extends "res://tests/material_renaissance_test.gd"

# Successor application proof: actual native ownership, ordinary PAINT/history,
# authored Save/reopen and the six finite laboratory starts in real Workbench.
const Laboratory = preload("res://scripts/workbench_material_laboratory_scenes.gd")
const Help = preload("res://scripts/material_renaissance_help.gd")

func _initialize() -> void:
	workers = 1
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	evidence = OS.get_environment("MATERIAL_RENAISSANCE_002_EVIDENCE_DIR")
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	run.call_deferred()

func laboratory_authoring() -> bool:
	if not await fresh(): return false
	var ids: PackedInt32Array = worker.paint_materials()
	check(ids.size()==166 and 0 in ids and 166 in ids and 10 not in ids,"all six laboratory IDs admitted by actual PAINT owner")
	var pixels := PackedInt32Array()
	for id: int in range(161,167): pixels.append_array(PackedInt32Array([32+(id-161)*5,80,id]))
	if not check(editor.commit_cells(pixels,"Experimental material palette"),"ordinary PAINT admits all six experimental identities"): return false
	if not await until(settled,"six-material paint acknowledgement"): return false
	var region := Rect2i(32,80,26,1)
	var actual := await capture(region)
	for id: int in range(161,167): check(actual[(id-161)*5]==id,"exact native material identity "+str(id))
	if not await reverse("undo"): return false
	check(uniform(await capture(region),26,0),"Undo restores every laboratory cell")
	if not await reverse("redo"): return false
	check(await capture(region)==actual,"Redo restores all six laboratory identities")
	bench._name.text = "material-renaissance-002-native-start"
	if not check(bench.save_setup(),"laboratory authored start saves: " + str(bench.message)): return false
	if not check(bench.load_setup(),"laboratory authored start reopens: " + str(bench.message)): return false
	if not await until(ready,"laboratory save/reopen acknowledgement"): return false
	check(await capture(region)==actual,"authored save/reopen retains all six identities")
	bench.open_materials_lab()
	await process_frame
	var lab: Variant = bench._materials_lab_panel
	check(lab.catalogue.native_available and lab.catalogue.materials.size()==167,"source-matched 167-slot inspector")
	for id: int in range(161,167):
		lab.select_material(id)
		check(lab.catalogue.inspect(id).get("ok",false),"native Inspect laboratory "+str(id))
		check(Help.for_material(id).contains("Experimental"),"experimental material has Try/Watch/Limit help "+str(id))
	bench._materials_lab_window.hide()
	return failures.is_empty()

func laboratory_play(id: String, start_tick: int) -> bool:
	var began := Time.get_ticks_usec()
	var previous := began
	var intervals: Array[float] = []
	while host.latest_snapshot.tick_index < start_tick+1024 and Time.get_ticks_usec()-began < 240000000:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous)/1000.0)
		previous = now
		if worker.has_failed(): break
	var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
	var ticks := int(host.latest_snapshot.tick_index)-start_tick
	intervals.sort()
	if not intervals.is_empty():
		measurements.append({"scene":id,"scope":"ordinary Workbench Play, advisory hosted timing",
			"display":DisplayServer.get_name(),"frames":intervals.size(),"elapsed_seconds":elapsed,
			"semantic_ticks":ticks,"semantic_ticks_per_second":float(ticks)/maxf(elapsed,0.000001),
			"frame_ms_p50":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.50)-1)],
			"frame_ms_p95":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.95)-1)],
			"frame_ms_max":intervals.back(),"physical_owner_acceptance":false})
	return check(ticks>=1024,"1024 actual native gallery ticks: "+id)

func run() -> void:
	root.size = Vector2i(1600,1000)
	source_identity = identity()
	check(ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_exists(&"CyberDemoBridge"),"actual native extension loaded")
	var entries: Array = Laboratory.descriptions()
	check(entries.size()==6,"all six authored laboratory scenes discovered")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher loads")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if check(editor != null,"ordinary PAINT mounted") and await until(ready,"initial laboratory native Workbench",180000):
			native_backend = int(worker.paint_state().generation)>0
			if await laboratory_authoring():
				var policy := PackedInt32Array(bench.applied.liquid_policy)
				for entry: Dictionary in entries:
					var id: String = entry.id
					var opened: Dictionary = bench.load_material_audition_demo(id)
					if not check(opened.get("ok",false),"ordinary gallery scene loads: "+id+" / "+str(opened.get("error",""))): break
					if not await until(ready,"gallery replacement acknowledgement"): break
					check(editor.material_id == int(entry.selected_material) and editor.radius() == int(entry.brush),"gallery selects its native paint material and fine brush")
					check(PackedInt32Array(bench.applied.liquid_policy)==policy,"gallery preserves applied Water policy")
					check(Setup.validate(bench.applied).is_empty(),"gallery is an ordinary valid authored start")
					await screenshot(id+"-before",false)
					var tick: int = host.latest_snapshot.tick_index
					if not check(bench.toggle_pause() and not host.paused,"ordinary gallery Play starts"): break
					if not await laboratory_play(id,tick): break
					if not await pause_ack(): break
					await screenshot(id)
					var recipe_readback: Dictionary = {}
					if id == "mr002-boundary-atelier":
						for point: Array in [[160,419,145],[192,419,164],[193,419,0],[210,299,164],[366,299,164],[139,404,140]]:
							var cell := await capture(Rect2i(point[0],point[1],1,1))
							var actual_id := int(cell[0]) if cell.size()==1 else -1
							recipe_readback[str(point[0])+","+str(point[1])] = actual_id
							check(actual_id == int(point[2]),"actual paid-construction endpoint/control "+str(point))
					witnesses.append({"scene":id,"native_ticks":host.latest_snapshot.tick_index,
						"ordinary_workbench":true,"extent":bench.applied.extent,"rectangles":bench.applied.edits.size(),"recipe_readback":recipe_readback})
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check(identity()==source_identity,"source and native runtime unchanged during gallery execution")
	var gallery_witnesses: Array = []
	for witness: Dictionary in witnesses:
		if witness.has("scene"): gallery_witnesses.append(witness)
	var result := {"checks":checks,"failures":failures,"native_backend":native_backend,
		"display":DisplayServer.get_name(),"godot":Engine.get_version_info().string,
		"frames":frames,"comparison_frames":comparison_frames,"source_identity":source_identity,
		"native_material_witnesses":gallery_witnesses,"authoring_readbacks":witnesses.filter(func(row: Dictionary) -> bool: return row.has("region")),"workbench_frame_observations":measurements,
		"test_sha256":FileAccess.get_sha256("res://tests/material_renaissance_002_test.gd"),"owner_acceptance":"PENDING"}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("readback.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")+"\n")
	print("MATERIAL_RENAISSANCE_002_RESULT ",JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
