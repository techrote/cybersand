extends "res://tools/qualify_workbench_strata.gd"

## Exact-source graphical gallery witness. Separate OS processes share only
## one isolated authored save. Neither process invents prior native state.
const Gallery = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const NativeDistricts = preload("res://scripts/depth/strata_native_districts.gd")

func _import_trial() -> bool:
	var origin := Vector2i(160,200)
	var image := Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	image.fill(Color(1,0,0,1))
	image.set_pixel(0,0,Color(0,0,0,0))
	var path := "user://strata-worldgen-import.png"
	if not check(image.save_png(path) == OK,"write exact local import fixture"): return false
	var previous: int = strata.layer_owner.material_at("scripted",origin)
	var identity := play_identity()
	var before := await play_bytes()
	strata.preview_import(path,{"plane":"scripted","crop":[0,0,8,8],"origin":[origin.x,origin.y],
		"scale":1,"transform":"identity","alpha_mode":"overlay","alpha_threshold":128,
		"palette":[{"rgb":[255,0,0],"material":58,"role":"structure"}],
		"color_distance":0,"unmapped":"refuse"})
	if not await until(func() -> bool: return not strata.authoring_state().get("busy",false),"reviewed native import preview"): return false
	var preview: Dictionary = strata.authoring_state()
	if not check(preview.get("can_approve",false),"import requires explicit review: "+str(preview.get("error",""))): return false
	check(strata.layer_owner.material_at("scripted",origin+Vector2i(1,1)) != -1,"preview target native readback")
	if not check(strata.approve_plan(str(preview.get("token",""))).get("ok",false),"reviewed import accepted"): return false
	if not await until(func() -> bool: return not strata.authoring_state().get("busy",false),"actual import ACK and publication"): return false
	var complete: Dictionary = strata.authoring_state()
	check(complete.get("status") == "completed","import native construction completed: "+str(complete.get("error","")))
	check(strata.layer_owner.material_at("scripted",origin) == previous,"transparent import pixel preserves prior native material")
	check(strata.layer_owner.material_at("scripted",origin+Vector2i(1,1)) == 58,"opaque import pixel writes native material")
	check(await play_bytes() == before,"rear import changes no Play materials")
	stable_identity(identity,play_identity(),"rear import")
	record.import_state = {"status":complete.get("status"),"origin":[origin.x,origin.y],"stages":complete.get("stages",[])}
	return true

func _history_trial() -> bool:
	var point := Vector2i(120,240)
	var original: int = strata.layer_owner.material_at("scripted",point)
	var mark := 131 if original != 131 else 58
	var identity := play_identity()
	var before := await play_bytes()
	await gesture("scripted","Brush",point,point,mark,0)
	if not check(strata.layer_owner.material_at("scripted",point) == mark,"graphical Workbench brush marks actual rear native cell"): return false
	if not check(strata.undo_layer(),"native rear Undo"): return false
	if not await until(idle,"Undo settles"): return false
	check(strata.layer_owner.material_at("scripted",point) == original,"Undo restores original native material")
	if not check(strata.redo_layer(),"native rear Redo"): return false
	if not await until(idle,"Redo settles"): return false
	check(strata.layer_owner.material_at("scripted",point) == mark,"Redo restores new native material")
	check(await play_bytes() == before,"rear history changes no Play materials")
	stable_identity(identity,play_identity(),"rear history")
	record.history = {"point":[point.x,point.y],"before":original,"after":mark}
	return true

func run() -> void:
	scene_id = OS.get_environment("STRATA_SCENE")
	phase = OS.get_environment("STRATA_PHASE")
	output = OS.get_environment("STRATA_EVIDENCE")
	save_name = "strata4-"+scene_id
	record = {"schema":"strata-worldgen-graphical-v1","scene":scene_id,"phase":phase,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"completed":false,
		"display_server":DisplayServer.get_name(),"rendering_method":RenderingServer.get_current_rendering_method(),
		"rendering_adapter":RenderingServer.get_video_adapter_name(),"process_id":OS.get_process_id()}
	if not check(DisplayServer.get_name() != "headless","graphical display required") or not check((scene_id in Gallery.ids() or scene_id in NativeDistricts.ids()) and phase in ["install","reopen"] and not output.is_empty(),"explicit scene and phase"):
		finish(); return
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1600,1000)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	wb = host.shared_workbench
	for control: SpinBox in wb._extent: control.value = 512
	if not await until(idle,"ordinary bootstrap",180000): finish(); return
	strata = wb.ensure_strata()
	var meta := NativeDistricts.metadata(scene_id) if scene_id in NativeDistricts.ids() else Gallery.metadata(scene_id)
	record.seed = meta.seed
	record.memory_before_bytes = Performance.get_monitor(Performance.MEMORY_STATIC)
	var began := Time.get_ticks_usec()
	var reviewed_scene: Dictionary = {}
	if phase == "install":
		if not check(not FileAccess.file_exists(Setup._path(save_name)),"pristine isolated authored save"): finish(); return
		if scene_id in NativeDistricts.ids():
			var before := await play_bytes()
			var identity := play_identity()
			var prior: Dictionary = wb.applied.duplicate(true)
			var options := NativeDistricts.defaults(scene_id)
			options.native_sampler = OS.get_environment("STRATA_NATIVE_HIERARCHY")=="1"
			var review: Dictionary = strata.preview_native_worldgen(scene_id,options)
			if not check(not review.has("error"),"bounded native composition preview: "+str(review.get("error",""))): finish(); return
			check(review.image is Image and not review.image.is_empty(),"material schematic is available")
			check(wb.applied==prior and await play_bytes()==before,"preview writes no Play state")
			stable_identity(identity,play_identity(),"preview retains actual owner")
			check(not strata.commit_native_worldgen("stale-token"),"unreviewed token refused")
			check(wb.applied==prior,"invalid token changes no authored state")
			record.composition = review.manifest
			record.generation_metrics = review.timing
			reviewed_scene = strata._district_preview.scene.duplicate(true)
			if not check(strata.commit_native_worldgen(str(review.token)),"reviewed native composition submitted: "+str(wb.message)): finish(); return
		else:
			if not check(strata.load_demo(scene_id,int(record.seed)),"ordinary gallery request: "+str(wb.message)): finish(); return
	else:
		wb._name.text = save_name
		if not check(wb.load_setup(),"fresh process requests ordinary saved start"): finish(); return
	record.synchronous_request_us = Time.get_ticks_usec() - began
	if not await until(func() -> bool: return idle() and strata.has_document() and host.physical_actor_session != null,"complete four-plane native admission",180000):
		finish(); return
	record.request_to_admission_us = Time.get_ticks_usec() - began
	record.admission_breakdown = strata.scene_admission_metrics()
	await RenderingServer.frame_post_draw
	record.request_to_first_observed_post_admission_frame_us = Time.get_ticks_usec() - began
	record.memory_after_bytes = Performance.get_monitor(Performance.MEMORY_STATIC)
	var owners: Dictionary = strata.layer_owner.stats()
	check(owners.native_world_count == 3 and not owners.owns_play_world,"exactly three static decorative Worlds plus borrowed Play")
	check(host.paused,"authored start is paused")
	if not host.paused: finish(); return
	check(strata.optics_state().configuration.profile == "classic","Classic remains default")
	check(Array(strata.document().extent) == meta.extent,"large authored extent matches selected recipe")
	if phase == "install":
		if not reviewed_scene.is_empty():
			var reviewed_extent := Vector2i(int(reviewed_scene.setup.extent[0]),int(reviewed_scene.setup.extent[1]))
			record.preview_committed_hashes = {}
			var reviewed_play := reference_bytes(reviewed_scene.setup.edits,reviewed_extent)
			check(await play_bytes()==reviewed_play,"committed native Play exactly equals reviewed preview geometry")
			record.preview_committed_hashes.play = digest(reviewed_play)
			for plane: String in ["scripted","effects","background"]:
				var reviewed_cells := reference_bytes(Document.plane(reviewed_scene.document,plane).rectangles,reviewed_extent)
				check(decorative_bytes(plane)==reviewed_cells,"committed native "+plane+" exactly equals reviewed preview geometry")
				record.preview_committed_hashes[plane] = digest(reviewed_cells)
		await capture("gallery-classic")
		var history_started := Time.get_ticks_usec()
		if not await _history_trial(): finish(); return
		record.history_us = Time.get_ticks_usec()-history_started
		var import_started := Time.get_ticks_usec()
		if not await _import_trial(): finish(); return
		record.import_us = Time.get_ticks_usec()-import_started
		check(strata.select_optics_profile("diorama") and strata.set_plane_optics("scripted",{"depth":1.3}),"owner Diorama Rear 1.3 remains reproducible")
		await capture("gallery-diorama-rear-1-3")
		check(strata.select_optics_profile("classic"),"return to Classic")
		check(strata.set_atmosphere_settings({"paused":true}),"freeze atmosphere during matched cost windows")
		record.cost_samples = []
		for mode: String in ["disabled","flat","stack"]:
			record.cost_samples.append(await cost(mode))
		check(strata.set_presentation({"enabled":true,"mode":"stack","active":"play","solo":""}),"save ordinary layered composition")
		record.plane_native_hashes = await all_native_hashes()
		wb._name.text = save_name
		var save_start := Time.get_ticks_usec()
		if not check(wb.save_setup(),"ordinary authored save succeeds"): finish(); return
		record.save_us = Time.get_ticks_usec()-save_start
	else:
		record.plane_native_hashes = await all_native_hashes()
		record.fresh_process_reopen = true
		await capture("gallery-fresh-reopen")
	record.save = {"path":ProjectSettings.globalize_path(Setup._path(save_name)),
		"sha256":FileAccess.get_sha256(Setup._path(save_name))}
	check(str(record.save.sha256).length() == 64,"authored save checksum present")
	record.final_diagnostics = strata.diagnostics()
	finish()
