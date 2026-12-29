extends "res://tests/test_art_undo.gd"

# Real native readback and the mounted ordinary Workbench. The inherited
# capture/Undo helpers use the existing serialized PAINT owner and receipts.
const Renaissance = preload("res://scripts/workbench_material_renaissance_scenes.gd")
const Scenes = preload("res://scripts/workbench_material_audition_scenes.gd")
const Catalogue = preload("res://scripts/material_lab_catalogue.gd")
const Profiles = preload("res://scripts/material_audition_profile.gd")
var frames: Array = []
var comparison_frames: Array = []
var recipe_trials: Array = []
var named_profiles: Array = []
var evidence := ""
var native_backend := false

func _initialize() -> void:
	workers = 1
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	evidence = OS.get_environment("MATERIAL_RENAISSANCE_EVIDENCE_DIR")
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	run.call_deferred()

func counts(world: Variant, extent: Vector2i) -> PackedInt64Array:
	var result := PackedInt64Array()
	result.resize(256)
	for x: int in range(0,extent.x,512):
		var packet: Dictionary = world.diagnostic_snapshot(Vector2i(x,0),Vector2i(mini(512,extent.x-x),extent.y))
		if not check(packet.has("counts") and packet.counts.size() >= 161,"complete native recipe readback"):
			return PackedInt64Array()
		for id: int in range(161): result[id] += int(packet.counts[id])
	return result

func native_recipes(policy: PackedInt32Array) -> void:
	for id: String in Renaissance.IDS:
		var setup: Dictionary = Scenes.create(id,policy)
		check(Setup.validate(setup).is_empty(),"ordinary recipe validates: "+id)
		var extent := Vector2i(setup.extent[0],setup.extent[1])
		var world: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
		check(world.diagnostic_reset({"workers":1,"extent":extent,"liquid_policy":policy}),"actual native recipe World constructed")
		world.set_simulation_window_enabled(true)
		world.set_simulation_window(Vector2i.ZERO,extent,0,0)
		var filled := true
		for edit: Array in setup.edits:
			filled = bool(world.diagnostic_fill_rect(Vector2i(edit[0],edit[1]),Vector2i(edit[2],edit[3]),edit[4])) and filled
		check(filled,"all authored rectangles admitted: "+id)
		var before := counts(world,extent)
		var quantity_before: Dictionary = world.get_wave_flow_status()
		check(quantity_before.get("healthy",false),"native quantity ledger is healthy before recipe")
		var complete := true
		for tick: int in range(900): complete = bool(world.simulation_tick()) and complete
		check(complete and int(world.tick_index)==900,"900 actual native recipe ticks: "+id)
		var after := counts(world,extent)
		var quantity_after: Dictionary = world.get_wave_flow_status()
		check(quantity_after.get("healthy",false),"native quantity ledger is healthy after recipe")
		if before.is_empty() or after.is_empty(): continue
		match id:
			"material-industrial-bench":
				check(after[35] >= 12,"isolated default MoltenGlass pockets eventually cool to actual Glass")
				check(after[136] > before[136],"actual Resin cure produces additional CuredResin")
				check(after[137] < before[137],"actual Aerogel contact is consumed by sorption")
			"material-programmable-garden":
				check(after[143] > before[143]+40,"finite feed produces visible Branchite growth")
				check(after[145] >= before[145]+4 and after[144] >= 1,"fed repair slits seal while feed-free control remains gel")
				for index: int in range(5):
					check(world.stored_material_at(522+index*26,201)==(145 if index<4 else 144),
						"actual fed/unfed repair cell: "+str(index))
				check(after[149] == 0,"finite authored GreyGoo reaches exhaustion")
				check(after[146] == before[146],"excitable circuitry preserves its fixed material population")
			"material-living-terrarium":
				for plant: int in range(150,156):
					check(after[plant] > before[plant],"actual living form grows in its authored habitat: "+str(plant))
				check(quantity_before.water_quantity==quantity_after.water_quantity,"terrarium growth preserves exact Water quantity including partial cells")
			"material-mixed-playground":
				check(after[143] > before[143] and after[154] > before[154],"mixed scene contains both nano and living growth")
				check(quantity_before.water_quantity==quantity_after.water_quantity,"mixed growth preserves exact Water quantity including partial cells")
		recipe_trials.append({"scene":id,"rectangles":setup.edits.size(),"extent":setup.extent,
			"ticks":int(world.tick_index),"before":Array(before),"after":Array(after),
			"water_quantity_before":quantity_before.water_quantity,"water_quantity_after":quantity_after.water_quantity})

func pause_ack() -> bool:
	if not host.paused and not check(bench.toggle_pause(),"ordinary Workbench Pause admitted"): return false
	var request: int = worker.workbench_pause_request_serial()
	return await until(func() -> bool: return host.paused and host.latest_snapshot.paused and \
		int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1)) >= request,
		"native owner acknowledges Pause")

func screenshot(id: String, primary: bool = true) -> void:
	if evidence.is_empty() or DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels: Image = root.get_texture().get_image()
	if not check(pixels != null and pixels.get_width() >= 400 and pixels.get_height() >= 300,"actual Workbench framebuffer: "+id): return
	var path := evidence.path_join(id+".png")
	check(pixels.save_png(path)==OK,"save actual Workbench frame: "+id)
	var receipt := {"name":id,"file":path.get_file(),"width":pixels.get_width(),
		"height":pixels.get_height(),"sha256":FileAccess.get_sha256(path)}
	if primary: frames.append(receipt)
	else: comparison_frames.append(receipt)

func observed_play(id: String, start_tick: int) -> bool:
	var target := 900 if id == "material-industrial-bench" else 384
	var began := Time.get_ticks_usec()
	var previous := began
	var intervals: Array[float] = []
	while host.latest_snapshot.tick_index < start_tick+target and Time.get_ticks_usec()-began < 180000000:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous)/1000.0)
		previous = now
		if worker.has_failed(): break
	var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
	var ticks := int(host.latest_snapshot.tick_index)-start_tick
	intervals.sort()
	if not intervals.is_empty():
		measurements.append({"scene":id,"scope":"observed Workbench process-frame intervals during ordinary Play",
			"display":DisplayServer.get_name(),"configured_renderer":ProjectSettings.get_setting("rendering/renderer/rendering_method","unknown"),
			"frames":intervals.size(),"elapsed_seconds":elapsed,"semantic_ticks":ticks,
			"semantic_ticks_per_second":float(ticks)/maxf(elapsed,0.000001),
			"frame_ms_p50":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.50)-1)],
			"frame_ms_p95":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.95)-1)],
			"frame_ms_p99":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.99)-1)],
			"frame_ms_max":intervals.back(),"physical_owner_acceptance":false})
	return check(ticks>=target,"ordinary showcase completes observed native motion: "+id)

func export_named_profiles(lab: Variant) -> bool:
	if evidence.is_empty(): return true
	lab._tabs.current_tab = 5
	if not await until(func() -> bool: lab.audition_panel.refresh_scene(); return lab.audition_panel._available(),"native profile export readback"): return false
	var state: Dictionary = lab.audition_panel.active_state.duplicate(true)
	var directory := evidence.get_base_dir().path_join("profiles")
	if not check(DirAccess.make_dir_recursive_absolute(directory)==OK,"named trial directory is writable"): return false
	for amount: int in [0,128,255]:
		var profile := Profiles.defaults("renaissance-viscosity-%d" % amount)
		for material_id: int in [135,142,144,149]:
			profile.materials.append({"material_id":material_id,"viscosity":amount})
		var filename := "renaissance-viscosity-%d.json" % amount
		var path := directory.path_join(filename)
		var saved := Profiles.save(path,profile,state,"Renaissance lateral viscosity %d" % amount,
			"Resin, Morph Gel, Repair Gel and Grey Goo. Restore the same start, Load named profile, then Apply draft. Vertical falling is unchanged; Revert restores configuration, not simulation.")
		if not check(saved.get("ok",false),"source-bound named profile saves: "+filename): return false
		var reopened := Profiles.load_file(path,state)
		if not check(reopened.get("ok",false) and reopened.get("profile",{})==profile,"named profile reopens exact admitted values: "+filename): return false
		named_profiles.append({"file":"profiles/"+filename,"sha256":FileAccess.get_sha256(path),
			"source_identity":state.source_identity,"native_compatibility":state.native_compatibility,
			"profile_id":profile.profile_id,"materials":profile.materials})
	lab.audition_panel.refresh_scene()
	var after: Dictionary = lab.audition_panel.active_state
	return check(after.get("profile",{})==state.profile and after.get("revision",-1)==state.revision \
		and after.get("world_id","")==state.world_id,"exporting profiles preserves current native defaults, revision and World")

func mounted_authoring(policy: PackedInt32Array) -> bool:
	if not await fresh(): return false
	var material_ids: PackedInt32Array = worker.paint_materials()
	var expected_roster := preload("res://tests/district_catalogue.gd").expected_paint_palette()
	check(material_ids == expected_roster and 0 in material_ids and 166 in material_ids and 185 in material_ids and 197 in material_ids and 10 not in material_ids,
		"ordinary native PAINT exposes all 328 valid slots, including eraser")
	var pixels := PackedInt32Array()
	for id: int in range(132,161): pixels.append_array(PackedInt32Array([32+(id-132)*4,80,id]))
	if not check(editor.commit_cells(pixels,"Renaissance palette"),"ordinary PAINT admits all29 new identities together"): return false
	if not await until(settled,"new-material ordinary paint receipt"): return false
	var region := Rect2i(32,80,113,1)
	var actual := await capture(region)
	for id: int in range(132,161): check(actual[(id-132)*4]==id,"native stored paint identity "+str(id))
	if not await reverse("undo"): return false
	check(uniform(await capture(region),113,0),"ordinary Undo restores pre-paint material cells")
	if not await reverse("redo"): return false
	check(await capture(region)==actual,"ordinary Redo restores all29 identities exactly")
	bench._name.text = "material-renaissance-native-start"
	if not check(bench.save_setup(),"new-material authored start saves"): return false
	if not check(bench.load_setup(),"new-material authored start reopens"): return false
	if not await until(ready,"reopened native authored start"): return false
	check(await capture(region)==actual,"authored save/reopen preserves all29 material identities")
	bench.open_materials_lab()
	await process_frame
	var lab: Variant = bench._materials_lab_panel
	check(lab.catalogue.native_available and lab.catalogue.materials.size()==329,"mounted Materials Lab discovers the complete native catalogue")
	for id: int in [132,135,142,144,149,150,155,160]:
		lab.select_material(id)
		check(lab.catalogue.inspect(id).get("ok",false),"Lab inspects appended material "+str(id))
	if not await export_named_profiles(lab): return false
	bench._materials_lab_window.hide()
	for id: String in Renaissance.IDS:
		var opened: Dictionary = bench.load_material_audition_demo(id)
		if not check(opened.get("ok",false),"ordinary showcase loads: "+id): return false
		if not await until(ready,"showcase native replacement acknowledgement"): return false
		check(PackedInt32Array(bench.applied.liquid_policy)==policy,"showcase preserves applied liquid policy")
		await screenshot(id+"-before",false)
		var tick: int = host.latest_snapshot.tick_index
		if not check(bench.toggle_pause() and not host.paused,"ordinary showcase Play starts"): return false
		if not await observed_play(id,tick): return false
		if not await pause_ack(): return false
		await screenshot(id)
		if id == "material-living-terrarium":
			bench._set_view(Vector2(480,386),Vector2i(224,126))
			await screenshot(id+"-fungal-detail",false)
			bench._set_view(Vector2(330,138),Vector2i(192,108))
			await screenshot(id+"-bloom-detail",false)
			bench.set_camera(2)
		if id == "material-programmable-garden":
			bench._set_view(Vector2(334,280),Vector2i(128,128))
			await screenshot(id+"-circuit-detail",false)
			bench.set_camera(2)
		witnesses.append({"scene":id,"native_ticks":host.latest_snapshot.tick_index,
			"ordinary_workbench":true,"extent":bench.applied.extent})
	return true

func run() -> void:
	root.size = Vector2i(1600,1000)
	source_identity = identity()
	if check(ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_exists(&"CyberDemoBridge"),"source native extension loaded"):
		var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
		var catalogue: Dictionary = bridge.inspect_material_catalogue()
		check(catalogue.allocated_slots==329 and catalogue.materials.size()==329,"compiled native registry has all 329 allocated slots")
		for id: int in range(132,161):
			var material: Dictionary = catalogue.materials[id]
			check(material.valid and not str(material.kernel_name).is_empty(),"new native descriptor and kernel label "+str(id))
		var policy: PackedInt32Array = bridge.default_liquid_policy()
		native_recipes(policy)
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
			if check(editor != null,"ordinary Workbench PAINT mounted") and await until(ready,"initial native Workbench",180000):
				native_backend = int(worker.paint_state().generation) > 0
				check(await mounted_authoring(policy),"complete mounted Renaissance authoring and showcase campaign")
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check(identity()==source_identity,"observed source and native runtime remain unchanged during execution")
	var result := {"checks":checks,"failures":failures,"native_backend":native_backend,
		"display":DisplayServer.get_name(),"godot":Engine.get_version_info().string,"frames":frames,"comparison_frames":comparison_frames,
		"source_identity":source_identity,"recipe_trials":recipe_trials,"named_profiles":named_profiles,"native_material_witnesses":witnesses,
		"workbench_frame_observations":measurements}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("readback.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")+"\n")
	print("MATERIAL_RENAISSANCE_RESULT ",JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
