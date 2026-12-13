extends "res://tests/material_renaissance_002_test.gd"

# An observation driver over the actual launcher, Main, Workbench, Materials
# Lab and ordinary PAINT owner. It does not own or simulate another World.
const GameplayScenes = preload("res://scripts/material_gameplay_lab_scenes.gd")
var observations: Array = []
var _gallery: Control
var _preview_only := false
var _started := 0
var _startup_extent: Array = []
var _frame_custody: Dictionary = {"verified":false}

func _initialize() -> void:
	workers = clampi(int(OS.get_environment("MIG001_WORKERS")),1,16)
	ProjectSettings.set_setting("cybersand/native_worker_threads",workers)
	evidence = OS.get_environment("MIG001_OUTPUT")
	_preview_only = OS.get_environment("MIG001_PREVIEW_ONLY") == "1"
	if not evidence.is_empty(): DirAccess.make_dir_recursive_absolute(evidence)
	_started = Time.get_ticks_msec()
	run.call_deferred()

func identity() -> Dictionary:
	var result: Dictionary = super.identity()
	result.application_source = OS.get_environment("MIG001_SOURCE")
	result.local_delta = OS.get_environment("MIG001_LOCAL_DELTA")
	for filename: String in ["material_gameplay_lab_scenes.gd","material_gameplay_lab_controller.gd",
		"material_gameplay_lab_panel.gd","material_gameplay_physical_scenes.gd",
		"material_gameplay_reactive_scenes.gd","material_gameplay_living_scenes.gd",
		"material_audition_controller.gd","material_lab_panel.gd","workbench_material_audition_scenes.gd",
		"workbench_paint_editor_controller.gd"]:
		result[filename] = FileAccess.get_sha256("res://scripts/"+filename)
	result.observation_driver = FileAccess.get_sha256("res://tests/material_gameplay_application_observation.gd")
	result.guard_driver = FileAccess.get_sha256("res://tests/material_gameplay_gallery_guards.gd")
	return result

func _save_record() -> void:
	if evidence.is_empty(): return
	var record := {"schema":"cybersand-material-gameplay-application-v1",
		"source_identity":source_identity,"godot":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_video_adapter_name(),
		"viewport":[root.size.x,root.size.y],"workers_requested":workers,
		"initial_blank_extent":_startup_extent,
		"renderer_threads_environment":OS.get_environment("LP_NUM_THREADS"),
		"scope":"actual integrated application; scripted ordinary controls and native PAINT interventions",
		"preview_only":_preview_only,"elapsed_seconds":float(Time.get_ticks_msec()-_started)/1000.0,
		"checks":checks,"failures":failures,"frames":frames,"comparison_frames":comparison_frames,
		"authored_transitions":authored_transitions,"observations":observations,"performance":measurements,
		"frame_custody":_frame_custody,
		"owner_physical_acceptance":false}
	var file := FileAccess.open(evidence.path_join("application-readback.json"),FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(record,"\t")+"\n")

func _verify_retained_frames() -> void:
	var names: Dictionary = {}
	var duplicates: Array[String] = []
	var mismatches: Array[String] = []
	for frame: Dictionary in frames+comparison_frames:
		var filename := str(frame.get("file",""))
		if names.has(filename): duplicates.append(filename)
		names[filename] = true
		if filename.is_empty() or FileAccess.get_sha256(evidence.path_join(filename)) != str(frame.get("sha256","")):
			mismatches.append(filename)
	_frame_custody = {"verified":duplicates.is_empty() and mismatches.is_empty(),
		"records":frames.size()+comparison_frames.size(),"unique_files":names.size(),
		"duplicate_files":duplicates,"hash_mismatches":mismatches}
	check(duplicates.is_empty(),"every application capture keeps a distinct filename")
	check(mismatches.is_empty(),"all retained application frame hashes still match")

func _sample(phase: String) -> Dictionary:
	var snapshot: Variant = host.latest_snapshot
	var state: Dictionary = worker.paint_state()
	var actors: Array = []
	for definition: Dictionary in bench.applied.get("actors",[]):
		var actual: Dictionary = bench.body_state(int(definition.id))
		if actual.is_empty(): continue
		for field: String in ["position","linear_velocity"]:
			if actual.get(field) is Vector2:
				actual[field] = [actual[field].x,actual[field].y]
		actors.append(actual)
	return {"phase":phase,"tick":int(state.tick),"snapshot_tick":int(snapshot.tick_index),
		"generation":int(state.generation),"revision":int(state.revision),
		"native_ms_last_published_tick":float(snapshot.simulation_time_ms),
		"visited_cells_last_published_tick":int(snapshot.scanned_last_tick),
		"scheduled_jobs_last_published_tick":int(snapshot.scheduler_jobs_last_tick),
		"moves_last_published_tick":int(snapshot.moves_last_tick),
		"actor_state":actors,
		"material_primitives":worker.get_material_primitives_configuration().duplicate(true),
		"rendering_policy":host._palette_domain_policy,
		"rendering_domain":host._palette_domain_certificate.status(),
		"applied_water_options":host.workbench_water_options.duplicate(true),
		"applied_liquid_policy":Array(bench.applied.liquid_policy),
		"native_water_context":host.tower_context.get("wave_flow",{}).duplicate(true)}

func _gallery_screenshot() -> void:
	# Materials Lab is a genuine child Window with its own framebuffer; the
	# main root viewport alone does not include an unembedded native window.
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels: Image = bench._materials_lab_window.get_texture().get_image()
	if not check(pixels != null and pixels.get_width() >= 400 and pixels.get_height() >= 300,"actual Materials Lab window framebuffer"): return
	var path := evidence.path_join("gameplay-lab-menu.png")
	if not check(pixels.save_png(path)==OK,"retain actual Materials Lab window"): return
	frames.append({"name":"gameplay-lab-menu","file":path.get_file(),
		"width":pixels.get_width(),"height":pixels.get_height(),
		"sha256":FileAccess.get_sha256(path),"viewport":"Materials Lab native child Window"})

func _closeups(id: String) -> bool:
	var views := {
		"mig001_flooded_quarry":[["spoil-and-sump",[346,256],[512,256]]],
		"mig001_sorting_works":[["hopper-and-chute",[60,192],[512,288]],["rigid-cargo",[600,240],[400,272]]],
		"mig001_cinderwater_foundry":[["furnace-and-spillway",[180,200],[512,312]],["gas-and-filter",[680,168],[344,344]]],
		"mig001_saltworks_reservoir":[["salt-route",[220,156],[512,320]],["acid-drain",[688,160],[336,352]]],
		"mig001_living_ruin":[["pruned-conservatory",[64,80],[512,432]]],
		"mig001_fungal_hollow":[["disturbed-catwalk",[192,160],[512,352]]]
	}
	for view: Array in views.get(id,[]):
		var camera := {"mode":0,"zoom":1,"origin":view[1],"size":view[2]}
		bench.persistent_restore_camera(camera)
		if not await laboratory_screenshot(id+"-detail-"+str(view[0]),false): return false
		comparison_frames.back()["camera"] = camera
	bench.set_camera(2)
	return true

func _play_to(id: String,target: int) -> bool:
	var first := int(worker.paint_state().tick)
	if target <= first: return true
	var began := Time.get_ticks_usec()
	var previous := began
	var intervals: Array[float] = []
	var native_times: Array[float] = []
	var last_tick := -1
	var deadline := began+maxi(180,ceili(float(target-first)/15.0))*1000000
	if not check(bench.toggle_pause() and not host.paused,"ordinary Play "+id): return false
	var rejected: Dictionary = bench.material_audition.request_material_gameplay_intervention(id,0)
	if not check(not rejected.get("ok",false),"intervention refuses while the World is playing"): return false
	while int(worker.paint_state().tick) < target and Time.get_ticks_usec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		intervals.append(float(now-previous)/1000.0)
		previous = now
		if int(host.latest_snapshot.tick_index) != last_tick:
			last_tick = int(host.latest_snapshot.tick_index)
			native_times.append(float(host.latest_snapshot.simulation_time_ms))
		if worker.has_failed(): break
	var last_play_tick := int(worker.paint_state().tick)
	var elapsed := float(Time.get_ticks_usec()-began)/1000000.0
	if not await pause_ack(): return false
	var completed := int(worker.paint_state().tick)
	intervals.sort()
	native_times.sort()
	var row := {"scene":id,"first_tick":first,"requested_target":target,"last_tick":completed,
		"last_play_tick":last_play_tick,"pause_acknowledgement_extra_ticks":completed-last_play_tick,
		"elapsed_seconds":elapsed,"native_ticks_per_second":float(last_play_tick-first)/maxf(elapsed,0.000001),
		"process_frames":intervals.size(),"process_frames_per_second":float(intervals.size())/maxf(elapsed,0.000001),
		"native_time_sampling":"latest published native tick once per process frame; not every native tick",
		"host":OS.get_name()+" / "+RenderingServer.get_current_rendering_driver_name()+" / "+RenderingServer.get_video_adapter_name(),
		"timing_scope":"Observed Play interval; pause acknowledgement excluded from elapsed time and tick delta. Shared execution host; not owner hardware acceptance."}
	if not intervals.is_empty():
		row.frame_ms_p50 = intervals[mini(intervals.size()-1,ceili(intervals.size()*0.50)-1)]
		row.frame_ms_p95 = intervals[mini(intervals.size()-1,ceili(intervals.size()*0.95)-1)]
		row.frame_ms_max = intervals.back()
	if not native_times.is_empty():
		row.published_native_ms_p50 = native_times[mini(native_times.size()-1,ceili(native_times.size()*0.50)-1)]
		row.published_native_ms_p95 = native_times[mini(native_times.size()-1,ceili(native_times.size()*0.95)-1)]
	measurements.append(row)
	_save_record()
	return check(completed >= target and not worker.has_failed(),"completed native observation target "+str(target))

func _observe(id: String) -> bool:
	var previous := int(worker.paint_state().generation)
	check(_gallery.select_scene(id),"select gallery environment "+id)
	var accepted: Dictionary = _gallery.load_selected()
	if not check(accepted.get("ok",false),"load through mounted Gameplay lab "+id): return false
	var serial := int(host.pending_microscenario_apply.get("serial",0))
	if not await laboratory_installed(id,previous,serial): return false
	var active: Dictionary = bench.material_audition.material_gameplay_state()
	if not check(active.scene_id == id,"gallery binds acknowledged native generation "+id): return false
	var before_rejections: Dictionary = worker.paint_state().duplicate(true)
	var wrong_scene: Dictionary = bench.material_audition.request_material_gameplay_intervention("unloaded-environment",0)
	var invalid_action: Dictionary = bench.material_audition.request_material_gameplay_intervention(id,-1)
	var after_rejections: Dictionary = worker.paint_state()
	if not check(not wrong_scene.get("ok",false) and not invalid_action.get("ok",false)
		and int(before_rejections.generation)==int(after_rejections.generation)
		and int(before_rejections.revision)==int(after_rejections.revision),"wrong environment and invalid intervention refuse without changing the World"): return false
	bench._materials_lab_window.hide()
	bench.workspace_layout.set_collapsed(true)
	bench.set_camera(2)
	var row := {"scene_id":id,"metadata":GameplayScenes.metadata(id),
		"rectangles":bench.applied.edits.size(),"extent":bench.applied.extent,
		"actors":bench.applied.actors.duplicate(true),"samples":[],"interventions":[]}
	observations.append(row)
	row.samples.append(_sample("initial"))
	if not await laboratory_screenshot(id+"-initial",false): return false
	_save_record()
	if _preview_only: return true
	var actions := GameplayScenes.interventions(id)
	var targets: Array = row.metadata.get("capture_ticks",row.metadata.get("observation_ticks",[0,240,600,1200])).duplicate()
	for action: Dictionary in actions:
		if int(action.at_tick) not in targets: targets.append(int(action.at_tick))
	targets.sort()
	for target_value: Variant in targets:
		var target := int(target_value)
		if target <= 0: continue
		if not await _play_to(id,target): return false
		row.samples.append(_sample("observed-"+str(target)))
		# Different requested frontiers can share one acknowledged native tick
		# after a worker overshoot. Keep the requested frontier in the filename
		# so the post-intervention observation cannot overwrite its pre-cut image.
		if not await laboratory_screenshot(id+"-target-"+str(target)+"-tick-"+str(int(worker.paint_state().tick)),false): return false
		for index: int in range(actions.size()):
			if int(actions[index].at_tick) != target: continue
			var result: Dictionary = bench.material_audition.request_material_gameplay_intervention(id,index)
			if not check(result.get("ok",false),"ordinary PAINT intervention "+str(actions[index].id)+" / "+str(result.get("error",""))): return false
			if not await until(settled,"intervention native acknowledgement",90000): return false
			var state: Dictionary = bench.material_audition.material_gameplay_state()
			var event: Dictionary = state.last_intervention.duplicate(true)
			row.interventions.append(event)
			if not check(event.get("receipt",{}).get("status","") == "completed" and event.get("same_generation",false),"actual intervention receipt "+str(actions[index].id)): return false
			row.samples.append(_sample("after-"+str(actions[index].id)))
			if not await laboratory_screenshot(id+"-intervention-"+str(actions[index].id),false): return false
		_save_record()
	if not await _closeups(id): return false
	_save_record()
	return true

func run() -> void:
	root.size = Vector2i(1600,1000)
	var requested_size := OS.get_environment("MIG001_VIEWPORT").split("x")
	if requested_size.size()==2:
		root.size = Vector2i(clampi(int(requested_size[0]),1024,1920),clampi(int(requested_size[1]),768,1080))
	source_identity = identity()
	check(DisplayServer.get_name() != "headless","actual graphical application required for screenshot evidence")
	check(ClassDB.class_exists(&"CyberNativeCellWorld"),"actual native extension loaded")
	if failures.is_empty():
		check(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher")
		await scene_changed
		check(current_scene.launch("shared_workbench"),"ordinary Development workbench launch")
		await scene_changed
		host = current_scene
		bench = host.shared_workbench
		# These are the existing New blank dimension controls. A smaller
		# optional observation start avoids allocating an unnecessary four-
		# megapixel blank before loading a half-megapixel authored scene.
		# No ordinary product default or scenario extent is changed.
		if OS.get_environment("MIG001_SMALL_INITIAL_BLANK")=="1":
			bench._extent[0].value = 1024
			bench._extent[1].value = 512
		worker = host.simulation_worker
		editor = bench.paint_editor
		panel = bench._ensure_art_batches()
		art = panel.executor
		if check(editor != null,"ordinary PAINT mounted") and await until(ready,"initial native Workbench",240000):
			_startup_extent = bench.applied.extent.duplicate()
			bench.open_materials_lab()
			await process_frame
			_gallery = bench._materials_lab_panel.gameplay_panel
			bench._materials_lab_panel._tabs.current_tab = 6
			check(_gallery != null,"discoverable Gameplay lab tab mounted")
			await _gallery_screenshot()
			bench._materials_lab_window.hide()
			var requested := OS.get_environment("MIG001_SCENES")
			for entry: Dictionary in GameplayScenes.descriptions():
				if not requested.is_empty() and str(entry.id) not in requested.split(","): continue
				if not await _observe(str(entry.id)): break
	_verify_retained_frames()
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	check(identity()==source_identity,"source and runtime fingerprints unchanged during application observation")
	_save_record()
	print("MIG001_APPLICATION_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"scenes":observations.size(),"frames":frames.size()+comparison_frames.size(),"evidence":evidence}))
	quit(1 if not failures.is_empty() else 0)
