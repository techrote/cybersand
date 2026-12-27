extends "res://tests/material_renaissance_002_test.gd"

# Actual source-matched GDExtension + mounted ordinary Workbench. No GDScript
# simulation fallback, synthetic final flora or substitute renderer is accepted.
const MegafloraStarts = preload("res://scripts/megaflora_starts.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const FIRST_FLORA := 167
const LAST_FLORA := 197
const ALLOCATED_SLOTS := 310
const DEFAULT_PLAY_TICKS := 512
var direct_native_smoke: Dictionary = {}
var expected_native_sha256 := ""

func _initialize() -> void:
	workers = 1
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	evidence = OS.get_environment("MEGAFLORA_APP_EVIDENCE_DIR")
	expected_native_sha256 = OS.get_environment("MEGAFLORA_EXPECTED_NATIVE_SHA256").to_lower()
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	run.call_deferred()

func identity() -> Dictionary:
	var observed: Dictionary = super.identity()
	for name: String in ["megaflora_starts.gd","megaflora_help.gd","material_renaissance_help.gd",
		"workbench_material_audition_scenes.gd","material_appearance_lut.gd"]:
		observed[name] = FileAccess.get_sha256("res://scripts/"+name)
	observed.megaflora_app_sha256 = FileAccess.get_sha256("res://tests/test_megaflora_app.gd")
	observed.expected_native_sha256 = expected_native_sha256
	observed.source_sha = OS.get_environment("MEGAFLORA_SOURCE_SHA")
	return observed

func native_endpoint_smoke(bridge: Variant,policy: PackedInt32Array) -> bool:
	var packet: Dictionary = bridge.inspect_material_catalogue()
	if not check(int(packet.get("allocated_slots",-1)) == ALLOCATED_SLOTS \
		and packet.get("materials",[]).size() == ALLOCATED_SLOTS,"actual native catalogue has 310 slots"):
		return false
	var palette: Image = Appearance.create_texture().get_image()
	var program: Image = Appearance.create_program_image()
	check(palette != null and palette.get_height() >= ALLOCATED_SLOTS,"real palette includes all native flora rows")
	check(program != null and program.get_height() >= ALLOCATED_SLOTS,"appearance instructions include all native flora rows")
	for id: int in range(FIRST_FLORA,LAST_FLORA+1):
		var descriptor: Dictionary = packet.materials[id]
		check(bool(descriptor.get("valid",false)) and bool(descriptor.get("current_rule_available",false)) \
			and str(descriptor.get("kernel_name","")) == "Megaflora","native species kernel endpoint "+str(id))
		check(bridge.inspect_interaction(id,id,0).get("ok",false),"native interaction inspector admits species "+str(id))
		var help := Help.for_material(id)
		check(help.contains("Try:") and help.contains("Watch:") and help.contains("Limit:"),"complete owner recipe "+str(id))
		if palette != null:
			var color := palette.get_pixel(0,id)
			check(color.a > 0.99 and not color.is_equal_approx(Color(1,0,1,1)),"non-placeholder palette row "+str(id))
	# One real native diagnostic world, with isolated wet seed cups. This checks
	# the adapter's new-ID path independently of PAINT and scene-tree presentation.
	var native: Variant = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(native != null and native.diagnostic_reset({"workers":1,"extent":Vector2i(512,256),"liquid_policy":policy}),
		"native endpoint specimen world constructs"): return false
	native.set_simulation_window_enabled(true)
	native.set_simulation_window(Vector2i.ZERO,Vector2i(512,256),0,0)
	check(native.diagnostic_fill_rect(Vector2i(1,210),Vector2i(510,20),56),"finite endpoint soil admitted")
	for id: int in range(FIRST_FLORA,LAST_FLORA+1):
		var x := 22+(id-FIRST_FLORA)*15
		check(native.diagnostic_fill_rect(Vector2i(x,209),Vector2i.ONE,id),"actual native seed admitted "+str(id))
		if id in [174,178,179,182,192,196]:
			check(native.diagnostic_fill_rect(Vector2i(x+1,209),Vector2i.ONE,3) \
				and native.diagnostic_fill_rect(Vector2i(x+2,209),Vector2i.ONE,100),"real wet endpoint cup "+str(id))
	# Hanging epiphyte establishes below an actual overhead host, not in soil.
	var epiphyte_x := 22+(193-FIRST_FLORA)*15
	check(native.diagnostic_fill_rect(Vector2i(epiphyte_x,209),Vector2i.ONE,0),"remove misplaced drape seed")
	check(native.diagnostic_fill_rect(Vector2i(epiphyte_x-2,78),Vector2i(5,2),100),"real overhead drape support")
	check(native.diagnostic_fill_rect(Vector2i(epiphyte_x,80),Vector2i.ONE,193),"actual hanging epiphyte seed")
	var first: Dictionary = native.diagnostic_snapshot(Vector2i.ZERO,Vector2i(512,256))
	if not check(first.get("counts",[]).size() == ALLOCATED_SLOTS,"full native endpoint census"): return false
	for id: int in range(FIRST_FLORA,LAST_FLORA+1):
		check(first.counts[id] == 1,"one actual seed before native growth "+str(id))
	var complete := true
	for tick: int in range(96): complete = bool(native.simulation_tick()) and complete
	var after: Dictionary = native.diagnostic_snapshot(Vector2i.ZERO,Vector2i(512,256))
	if not check(complete and not after.get("failed",true) and int(after.get("completed_ticks",-1))==96,
		"96 actual source-native growth ticks"): return false
	for id: int in range(FIRST_FLORA,LAST_FLORA+1):
		check(int(after.counts[id]) > int(first.counts[id]),"native adapter evolves species "+str(id))
	check(first.water_mass == after.water_mass,"all31 native species preserve exact shared Water quantity")
	direct_native_smoke = {"ticks":96,"before":first.counts,"after":after.counts,
		"water_before":first.water_mass,"water_after":after.water_mass,"hash":after.hash,
		"active_chunks":after.active_chunks,"native_backend":"CyberNativeCellWorld"}
	return failures.is_empty()

func megaflora_authoring() -> bool:
	if not await fresh(): return false
	var ids: PackedInt32Array = worker.paint_materials()
	var expected_roster := preload("res://tests/district_catalogue.gd").expected_paint_palette()
	check(ids == expected_roster and 0 in ids and LAST_FLORA in ids and 10 not in ids,
		"actual PAINT owner exposes 309 valid slots including eraser")
	var points := PackedInt32Array()
	for id: int in range(FIRST_FLORA,LAST_FLORA+1): points.append_array(PackedInt32Array([32+(id-FIRST_FLORA)*5,80,id]))
	if not check(editor.commit_cells(points,"Megaflora species palette"),"ordinary PAINT admits all31 species"): return false
	if not await until(settled,"new flora PAINT receipt"): return false
	var region := Rect2i(32,80,151,1)
	var painted := await capture(region)
	if not check(painted.size()==151,"complete independently captured species row"): return false
	for id: int in range(FIRST_FLORA,LAST_FLORA+1): check(painted[(id-FIRST_FLORA)*5]==id,"stored native species "+str(id))
	if not await reverse("undo"): return false
	check(uniform(await capture(region),151,0),"Undo removes all31 species exactly")
	if not await reverse("redo"): return false
	check(await capture(region)==painted,"Redo restores all31 species exactly")
	if not await human(Vector2i(42,104),LAST_FLORA): return false
	if not await reverse("undo"): return false
	check(await capture(Rect2i(42,104,1,1))==PackedInt32Array([0]),"one-cell brush Undo restores its empty source")
	bench._name.text = "megaflora-native-authored-start"
	if not check(bench.save_setup(),"flora authored start saves: "+str(bench.message)): return false
	var generation := int(worker.paint_state().generation)
	if not check(bench.load_setup(),"flora authored start reopens: "+str(bench.message)): return false
	var request := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed("megaflora-authored-reopen",generation,request): return false
	check(await capture(region)==painted,"authored save/reopen preserves all31 exact native identities")
	bench.open_materials_lab()
	await process_frame
	var lab: Variant = bench._materials_lab_panel
	check(lab.catalogue.native_available and lab.catalogue.materials.size()==ALLOCATED_SLOTS,
		"mounted Materials Lab reads the 310-slot source-native catalogue")
	for id: int in range(FIRST_FLORA,LAST_FLORA+1):
		lab.select_material(id)
		check(lab.catalogue.inspect(id).get("ok",false),"mounted native Inspect flora "+str(id))
		check(str(lab._summary.tooltip_text).contains(Help.for_material(id)),"mounted Inspect exposes owner recipe "+str(id))
	bench._materials_lab_window.hide()
	return failures.is_empty()

func flora_census(extent: Vector2i) -> Dictionary:
	var cells := await capture_tiled(Rect2i(Vector2i.ZERO,extent))
	if not check(cells.size()==extent.x*extent.y,"complete real native landscape census"): return {}
	var totals := PackedInt64Array()
	totals.resize(ALLOCATED_SLOTS)
	for id: int in cells:
		if id<0 or id>=ALLOCATED_SLOTS or id==10:
			check(false,"landscape contains an invalid native material")
			return {}
		totals[id] += 1
	var living := 0
	for id: int in range(FIRST_FLORA,LAST_FLORA+1): living += totals[id]
	return {"extent":[extent.x,extent.y],"counts":Array(totals),"megaflora_cells":living}

func megaflora_play_target(id: String) -> int:
	match id:
		"megaflora-forest-succession": return 4096
		"megaflora-kelp-forest", "megaflora-fungal-cavern": return 2048
		"megaflora-young-woodland": return 1024
	return DEFAULT_PLAY_TICKS

func megaflora_play_timeout(id: String) -> int:
	return 480 if id=="megaflora-forest-succession" else 240

func megaflora_play(id: String,start_tick: int) -> bool:
	var began := Time.get_ticks_usec()
	var previous := began
	var intervals: Array[float] = []
	var target_ticks := megaflora_play_target(id)
	var timeout_seconds := megaflora_play_timeout(id)
	while int(worker.paint_state().tick)<start_tick+target_ticks and Time.get_ticks_usec()-began<timeout_seconds*1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous)/1000.0)
		previous = now
		if worker.has_failed(): break
	var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
	var ticks := int(worker.paint_state().tick)-start_tick
	intervals.sort()
	if not intervals.is_empty():
		measurements.append({"scene":id,"scope":"ordinary Workbench Play; hosted observation",
			"target_semantic_ticks":target_ticks,"timeout_seconds":timeout_seconds,"completed_window":ticks>=target_ticks,
			"elapsed_seconds":elapsed,"semantic_ticks":ticks,"semantic_ticks_per_second":float(ticks)/maxf(elapsed,0.000001),
			"frames":intervals.size(),"frame_ms_p50":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.50)-1)],
			"frame_ms_p95":intervals[mini(intervals.size()-1,ceili(intervals.size()*0.95)-1)],
			"frame_ms_max":intervals.back(),"physical_owner_acceptance":false})
	return check(ticks>=target_ticks and not worker.has_failed(),"ordinary Play evolves "+str(target_ticks)+" native ticks: "+id)

func megaflora_gallery(entries: Array) -> bool:
	var policy := PackedInt32Array(bench.applied.liquid_policy)
	for entry: Dictionary in entries:
		var id: String = entry.id
		var previous_generation := int(worker.paint_state().generation)
		var opened: Dictionary = bench.load_material_audition_demo(id)
		if not check(opened.get("ok",false),"existing Workbench loads ecological start: "+id): return false
		var serial := int(host.pending_microscenario_apply.get("serial",0))
		if not await laboratory_installed(id,previous_generation,serial): return false
		var generation := int(worker.paint_state().generation)
		check(editor.material_id==int(entry.selected_material) and editor.radius()==int(entry.brush),"seed start selects actual material and one-cell brush")
		check(Setup.validate(bench.applied).is_empty(),"source-native ordinary start validates: "+id)
		check(PackedInt32Array(bench.applied.liquid_policy)==policy,"ecological start preserves applied Water law")
		check(bench.applied.actors.is_empty() and bench.applied.source.is_empty(),"landscape has no plant entities or free emitters")
		var seed_edits := 0
		for edit: Array in bench.applied.edits:
			if int(edit[4])>=FIRST_FLORA:
				check(edit[2]==1 and edit[3]==1,"authored megaflora is a one-cell seed")
				seed_edits += 1
		var extent := Vector2i(bench.applied.extent[0],bench.applied.extent[1])
		if not check(extent == Vector2i(int(entry.width),int(entry.height)),"installed native start retains declared world dimensions: "+id): return false
		var before := await flora_census(extent)
		if before.is_empty(): return false
		check(before.megaflora_cells>0 and before.megaflora_cells<=seed_edits,"real native start contains only its authored seed population")
		bench.set_camera(2)
		if not await laboratory_screenshot(id+"-before",false): return false
		var first_tick := int(worker.paint_state().tick)
		if not check(bench.toggle_pause() and not host.paused,"ordinary landscape Play starts"): return false
		if not await megaflora_play(id,first_tick): return false
		if not await pause_ack(): return false
		check(int(worker.paint_state().generation)==generation,"Play retains the installed landscape native World")
		var after := await flora_census(extent)
		if after.is_empty(): return false
		check(after.megaflora_cells>before.megaflora_cells,"actual living landscape grows beyond its seed cells: "+id)
		if not await laboratory_screenshot(id): return false
		witnesses.append({"scene":id,"extent":bench.applied.extent,"world_generation":generation,
			"first_tick":first_tick,"last_tick":int(worker.paint_state().tick),"target_semantic_ticks":megaflora_play_target(id),"seed_edits":seed_edits,
			"ordinary_workbench":true,"native_backend":"CyberNativeCellWorld","counts_before":before,"counts_after":after})
	return failures.is_empty()

func scene_entries() -> Array:
	return MegafloraStarts.descriptions()

func expected_scene_count() -> int:
	return 10

func run() -> void:
	root.size = Vector2i(1600,1000)
	source_identity = identity()
	check(ClassDB.class_exists(&"CyberNativeCellWorld") and ClassDB.class_exists(&"CyberDemoBridge"),"source-native extension is required; no fallback acceptance")
	check(expected_native_sha256.length()==64 and expected_native_sha256.is_valid_hex_number(false),"qualification supplies an external native SHA256 pin")
	check(source_identity.get("native_sha256","")==expected_native_sha256,"loaded native file matches the qualification pin")
	var entries: Array = scene_entries()
	check(entries.size()==expected_scene_count(),"expected real ecological starts exposed")
	if failures.is_empty():
		var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
		var policy: PackedInt32Array = bridge.default_liquid_policy()
		if native_endpoint_smoke(bridge,policy):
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
			if check(editor!=null,"ordinary PAINT editor mounted") and await until(ready,"initial native Workbench",180000):
				native_backend = int(worker.paint_state().generation)>0
				if await megaflora_authoring(): await megaflora_gallery(entries)
	var landscapes: Array = witnesses.filter(func(row: Dictionary) -> bool: return row.has("scene"))
	check(native_backend and landscapes.size()==entries.size(),"all selected landscapes exercised through actual native Workbench")
	if DisplayServer.get_name()!="headless":
		check(not evidence.is_empty() and frames.size()==entries.size() and comparison_frames.size()==entries.size(),"real before/after graphical frames retained for each selected landscape")
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	check(identity()==source_identity,"source scripts and pinned native runtime remain unchanged")
	var result := {"ok":failures.is_empty(),"checks":checks,"failures":failures,"native_backend":native_backend,
		"display":DisplayServer.get_name(),"godot":Engine.get_version_info().string,"source_identity":source_identity,
		"direct_native_smoke":direct_native_smoke,"authored_transitions":authored_transitions,
		"landscapes":landscapes,"frames":frames,"comparison_frames":comparison_frames,
		"workbench_frame_observations":measurements,"physical_owner_acceptance":false,"disposition":"Draft/HOLD"}
	if not evidence.is_empty():
		var file := FileAccess.open(evidence.path_join("megaflora-app-readback.json"),FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(result,"\t")+"\n")
	print("MEGAFLORA_APP_RESULT ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
