extends "res://tests/material_renaissance_test.gd"

# Successor application proof: actual native ownership, ordinary PAINT/history,
# authored Save/reopen and the six finite laboratory starts in real Workbench.
const Laboratory = preload("res://scripts/workbench_material_laboratory_scenes.gd")
const Help = preload("res://scripts/material_renaissance_help.gd")
var authored_transitions: Array = []

func _initialize() -> void:
	workers = 1
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	evidence = OS.get_environment("MATERIAL_RENAISSANCE_002_EVIDENCE_DIR")
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	run.call_deferred()

func laboratory_installed(scene_id: String, previous_generation: int, request_serial: int) -> bool:
	if not check(request_serial>0,"replacement has an explicit owner request: "+scene_id): return false
	if not await until(ready,"replacement reaches its owner boundary: "+scene_id): return false
	var state: Dictionary = worker.paint_state()
	var context: Dictionary = host.latest_snapshot.lab_context
	var transition := {"scene":scene_id,"previous_generation":previous_generation,
		"world_generation":int(state.generation),"request_serial":request_serial,
		"applied_request_serial":int(context.get("scenario_request_serial",-1)),
		"request_applied":bool(context.get("scenario_request_applied",false)),"native_tick":int(state.tick)}
	authored_transitions.append(transition)
	# Main clears its pending request after both success and refusal. A ready
	# previous World is therefore insufficient evidence that Load replaced it.
	return check(int(state.generation)>previous_generation and transition.applied_request_serial==request_serial \
		and transition.request_applied and host.paused and bool(state.paused) \
		and not host.latest_snapshot.simulation_failed and host.microscenario_error.is_empty(),
		"new native generation acknowledges this exact authored replacement: "+scene_id)

func laboratory_screenshot(id: String, primary: bool = true) -> bool:
	if evidence.is_empty() or DisplayServer.get_name()=="headless": return true
	var state: Dictionary = worker.paint_state()
	var generation := int(state.generation)
	var revision := int(state.revision)
	var tick := int(state.tick)
	if not check(host.paused and bool(state.paused),"gallery frame begins at a paused native boundary: "+id): return false
	# Native installation and texture publication have independent receipts.
	# Wait for this World/revision, including the final paused changes, rather
	# than assuming that one rendered frame has replaced a previous texture.
	if not await until(func() -> bool:
		var current: Dictionary = worker.paint_state()
		return int(current.generation)==generation and int(current.revision)==revision and int(current.tick)==tick \
			and host.last_uploaded_world_generation==generation and host.last_uploaded_revision>=revision,
		"current native World/revision reaches its graphical upload: "+id): return false
	var receipt := {"world_generation":generation,"native_revision":revision,"native_tick":tick,
		"uploaded_world_generation":int(host.last_uploaded_world_generation),
		"uploaded_revision":int(host.last_uploaded_revision),"render_serial":int(host.last_uploaded_render_snapshot_serial)}
	var previous_count: int = frames.size() if primary else comparison_frames.size()
	await screenshot(id,primary)
	var current_frames: Array = frames if primary else comparison_frames
	if not check(current_frames.size()==previous_count+1 and current_frames.back().name==id,
		"actual gallery framebuffer is retained: "+id): return false
	current_frames.back()["publication_witness"] = receipt
	return true

func laboratory_region_counts(region: Rect2i, material_ids: PackedInt32Array) -> Dictionary:
	var cells := await capture(region)
	if not check(cells.size()==region.get_area(),"complete bounded native gallery census "+str(region)): return {}
	var totals := PackedInt64Array()
	# This retained MR002 scene population remains confined to its original
	# 0..166 identities even though the complete current inspector has 198 rows.
	totals.resize(167)
	var valid := true
	for material: int in cells:
		if material<0 or material>=167 or material==10:
			valid = false
			break
		totals[material] += 1
	if not check(valid,"gallery census preserves the retained MR002 material roster"): return {}
	var selected: Dictionary = {}
	for material: int in material_ids: selected[str(material)] = totals[material]
	return {"region":[region.position.x,region.position.y,region.size.x,region.size.y],"counts":selected}

func laboratory_material_counts(id: String) -> Dictionary:
	var regions: Dictionary = {}
	match id:
		"mr002-crystal-garden":
			regions.seeded = await laboratory_region_counts(Rect2i(26,46,132,220),PackedInt32Array([122,161]))
			regions.unseeded = await laboratory_region_counts(Rect2i(354,46,132,220),PackedInt32Array([122,161]))
		"mr002-foam-foundry":
			regions.oil_bowl = await laboratory_region_counts(Rect2i(26,278,216,204),PackedInt32Array([16,135,136,137,163]))
		"mr002-nutrient-conservatory":
			regions.fed = await laboratory_region_counts(Rect2i(10,10,492,277),PackedInt32Array([139,140,150,154,155,166]))
			regions.unfed = await laboratory_region_counts(Rect2i(10,289,492,213),PackedInt32Array([139,140,150,154,155,166]))
	return regions

func laboratory_material_witness(id: String, before: Dictionary, after: Dictionary) -> bool:
	for name: String in before:
		if not check(before[name].has("counts") and after.get(name,{}).has("counts"),
			"both real native gallery counts are available: "+id+" / "+name): return false
	match id:
		"mr002-crystal-garden":
			var first: Dictionary = before.seeded.counts
			var final: Dictionary = after.seeded.counts
			check(first["122"]==1 and first["122"]+first["161"]==132*220,"seeded bath starts full with exactly one real Quartz seed")
			check(final["122"]>first["122"] and final["161"]<first["161"] \
				and final["122"]+final["161"]==first["122"]+first["161"],"native seeded bath converts finite Crystal Solution into additional Quartz")
			check(before.unseeded.counts["122"]==0 and after.unseeded.counts==before.unseeded.counts,
				"unseeded sealed bath remains the actual no-precipitation control")
		"mr002-foam-foundry":
			var first: Dictionary = before.oil_bowl.counts
			var final: Dictionary = after.oil_bowl.counts
			check(first["163"]>0 and first["16"]>0 and first["135"]+first["136"]+first["137"]==0,
				"Oil bowl starts with real Foam and Oil, without prepainted products")
			check(final["163"]==0 and final["136"]>first["163"],"actual foam expansion and cure leave a larger Cured Resin shell")
			check(final["16"]+final["135"]+final["136"]==first["16"],"every retained Resin product accounts for one consumed Oil cell")
		"mr002-nutrient-conservatory":
			var fed_total := 0
			var unfed_total := 0
			for material: String in ["150","154","155"]:
				check(before.fed.counts[material]==1 and before.unfed.counts[material]==1,"matched original flora starters: "+material)
				check(after.fed.counts[material]>before.fed.counts[material] \
					and after.unfed.counts[material]>before.unfed.counts[material],"both rows spend their original finite flora budget: "+material)
				fed_total += int(after.fed.counts[material])
				unfed_total += int(after.unfed.counts[material])
			check(before.fed.counts["139"]==3 and after.fed.counts["139"]==0 \
				and before.fed.counts["140"]==0 and after.fed.counts["140"]==3,"three finite inlet feed pellets become exactly three native waste cells")
			check(before.unfed.counts["139"]==0 and after.unfed.counts["139"]==0 \
				and after.unfed.counts["140"]==0 and fed_total>unfed_total,"fed conservatory produces additional visible growth beside its unfed control")
	return failures.is_empty()

func laboratory_authoring() -> bool:
	if not await fresh(): return false
	var ids: PackedInt32Array = worker.paint_materials()
	var expected_roster := preload("res://tests/district_catalogue.gd").expected_paint_palette()
	check(ids == expected_roster and 0 in ids and 166 in ids and 185 in ids and 10 not in ids,"current native PAINT roster retains all six laboratory IDs")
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
	var generation := int(worker.paint_state().generation)
	if not check(bench.load_setup(),"laboratory authored start reopens: " + str(bench.message)): return false
	var request_serial := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("laboratory-authored-reopen",generation,request_serial): return false
	check(await capture(region)==actual,"authored save/reopen retains all six identities")
	bench.open_materials_lab()
	await process_frame
	var lab: Variant = bench._materials_lab_panel
	check(lab.catalogue.native_available and lab.catalogue.materials.size()==310,"source-matched 310-slot inspector")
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
					var previous_generation := int(worker.paint_state().generation)
					var opened: Dictionary = bench.load_material_audition_demo(id)
					if not check(opened.get("ok",false),"ordinary gallery scene loads: "+id+" / "+str(opened.get("error",""))): break
					var request_serial := int(host.pending_microscenario_apply.get("serial",0))
					if not await laboratory_installed(id,previous_generation,request_serial): break
					var generation := int(worker.paint_state().generation)
					check(editor.material_id == int(entry.selected_material) and editor.radius() == int(entry.brush),"gallery selects its native paint material and fine brush")
					check(PackedInt32Array(bench.applied.liquid_policy)==policy,"gallery preserves applied Water policy")
					check(Setup.validate(bench.applied).is_empty(),"gallery is an ordinary valid authored start")
					var before_counts := await laboratory_material_counts(id)
					if not failures.is_empty() or not await laboratory_screenshot(id+"-before",false): break
					var tick := int(worker.paint_state().tick)
					if not check(bench.toggle_pause() and not host.paused,"ordinary gallery Play starts"): break
					if not await laboratory_play(id,tick): break
					if not await pause_ack(): break
					var last_tick := int(worker.paint_state().tick)
					if not check(int(worker.paint_state().generation)==generation,"gallery Play retains its installed native World"): break
					var after_counts := await laboratory_material_counts(id)
					if not laboratory_material_witness(id,before_counts,after_counts): break
					if not await laboratory_screenshot(id): break
					var recipe_readback: Dictionary = {}
					if id == "mr002-boundary-atelier":
						for point: Array in [[160,419,145],[192,419,164],[193,419,0],[210,299,164],[366,299,164],[139,404,140]]:
							var cell := await capture(Rect2i(point[0],point[1],1,1))
							var actual_id := int(cell[0]) if cell.size()==1 else -1
							recipe_readback[str(point[0])+","+str(point[1])] = actual_id
							check(actual_id == int(point[2]),"actual paid-construction endpoint/control "+str(point))
					witnesses.append({"scene":id,"native_ticks":last_tick-tick,"first_tick":tick,"last_tick":last_tick,
						"world_generation":generation,"ordinary_workbench":true,"extent":bench.applied.extent,
						"rectangles":bench.applied.edits.size(),"recipe_readback":recipe_readback,
						"material_id_counts":{"before":before_counts,"after":after_counts}})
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
		"authored_transitions":authored_transitions,
		"native_material_witnesses":gallery_witnesses,"authoring_readbacks":witnesses.filter(func(row: Dictionary) -> bool: return row.has("region")),"workbench_frame_observations":measurements,
		"test_sha256":FileAccess.get_sha256("res://tests/material_renaissance_002_test.gd"),"owner_acceptance":"PENDING"}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("readback.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t")+"\n")
	print("MATERIAL_RENAISSANCE_002_RESULT ",JSON.stringify(result))
	quit(1 if not failures.is_empty() else 0)
