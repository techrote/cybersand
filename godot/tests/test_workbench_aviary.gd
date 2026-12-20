extends "res://tests/test_workbench_session_lifetime.gd"

# A real native Play plane, static native layers and ordinary Workbench inputs.
# Start in a clean profile, then add -- --reopen in a second process with it.
const Aviary = preload("res://scripts/depth/workbench_aviary.gd")
const LABEL := "aviary-qualification"
const WITNESS := "user://brass-heron-witness.json"
const TILE := Vector2i(416,512)
var reopening := false
var doc: Dictionary
var fingerprint := ""
var play_digest := ""

func run() -> void:
	reopening = "--reopen" in OS.get_cmdline_user_args()
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	if not reopening: set_meta("cybersand_aviary",true)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	var done := false
	if await until(func() -> bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"initial map installed"): done = await _aviary()
	release_keys()
	check(done,"complete Aviary route / "+str(ui.message if ui!=null else "no host"))
	var result := {"checks":checks,"failures":failures,"passed":failures.is_empty(),"reopen":reopening,
		"pid":OS.get_process_id(),"native":_native_sha256,"godot":Engine.get_version_info().hash,"platform":OS.get_name(),
		"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"headless":DisplayServer.get_name()=="headless",
		"saved_sha256":fingerprint,"play_sha256":play_digest,"routes":evidence,"screenshots":screenshots}
	print("WB_AVIARY ",JSON.stringify(result))
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("aviary-reopen.json" if reopening else "aviary.json"),FileAccess.WRITE)
		if check(file!=null,"open evidence"):
			file.store_string(JSON.stringify(result,"  "))
			file.close()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)

func _aviary() -> bool:
	saved_path = Setup._path(LABEL)
	if reopening:
		if not check(FileAccess.file_exists(saved_path) and FileAccess.file_exists(WITNESS),"prior save and witness"): return false
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(WITNESS))
		if not check(saved is Dictionary and saved.native==_native_sha256 and int(saved.pid)!=OS.get_process_id()
				and saved.revision==OS.get_environment("CYBERSAND_SOURCE_REVISION")
				and saved.sha256==FileAccess.get_sha256(saved_path),"fresh process and unchanged start"): return false
		fingerprint = saved.sha256
		var generation: int = host.last_uploaded_world_generation
		ui._name.text = LABEL
		if not check(ui.load_setup(),"Load start / "+str(ui.message)): return false
		if not await _installed_again(generation): return false
	if not await until(paused_publication,"paused native start"): return false
	var recipe := Aviary.make(PackedInt32Array(ui.applied.liquid_policy))
	if not check(is_instance_valid(ui.strata) and ui.strata.has_document() and ui.strata.enabled(),"native STRATA ready"): return false
	doc = ui.strata.document()
	if not check(doc==recipe.document and ui.applied.edits==recipe.setup.edits and ui.pilot_id()==1
			and ui.actor(ui.applied,1).model=="acrobat" and ui.applied.get(Setup.FINISH_REGION)==Aviary.GOAL,
			"all three authored decorative planes, Play, Acrobat and landing"): return false
	if not await _verify_play(): return false
	ui.workspace_layout.set_collapsed(true)
	ui.set_camera(2)
	for i: int in 12: await process_frame
	var before := identity()
	var view := Rect2(host.camera_origin,Vector2(host.current_view_size))
	var prefix := "reopened-" if reopening else ""
	await capture(prefix+"aviary-stack")
	if not check(ui.strata.set_play_preview(true),"isolate Play"): return false
	for i: int in 3: await process_frame
	for id: String in ["background","scripted","effects"]:
		check(not ui.strata.presenter.effective_visible(id),id+" suppressed")
	await capture(prefix+"aviary-play")
	if not check(ui.strata.set_play_preview(false),"restore stack"): return false
	for i: int in 3: await process_frame
	for id: String in ["background","scripted","effects"]:
		check(ui.strata.presenter.effective_visible(id),id+" restored")
	check(ui.strata.document()==doc and identity()==before and native_tick()==0 and physical_tick()==0
		and Rect2(host.camera_origin,Vector2(host.current_view_size))==view,"comparison preserves view, layers, owner and clocks")
	if not reopening:
		if not await _route(false): return false
		if not await _restore(): return false
	if not await _route(true): return false
	if not await _restore(): return false
	# File receipts include machine-local paths. Keep every capture above them.
	if not reopening:
		if not check(not FileAccess.file_exists(saved_path) and not FileAccess.file_exists(WITNESS),"new isolated profile"): return false
		ui._name.text = LABEL
		if not check(ui.save_setup(),"Save start / "+str(ui.message)): return false
		fingerprint = FileAccess.get_sha256(saved_path)
		var file := FileAccess.open(WITNESS,FileAccess.WRITE)
		if not check(file!=null and fingerprint.length()==64,"named start digest"): return false
		file.store_string(JSON.stringify({"pid":OS.get_process_id(),"sha256":fingerprint,"native":_native_sha256,
			"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION")}))
		file.close()
		if not await _replacement(): return false
	return check(fingerprint==FileAccess.get_sha256(saved_path),"named file unchanged")

func _replacement() -> bool:
	# A real authored edit distinguishes the two copies of this map.
	if not check(ui.actions.invoke("goal.clear") and not ui.applied.has(Setup.FINISH_REGION),"clear unsaved finish"): return false
	var before := identity()
	var fence: String = ui.strata.replacement_fence()
	for confirm: bool in [false,true]:
		if not check(ui.actions.invoke("aviary.open"),"open Aviary via Commands"): return false
		await process_frame
		var dialog := ui.get_node_or_null("AviaryConfirmation") as ConfirmationDialog
		if not check(is_instance_valid(dialog) and dialog.visible and ui.modal_input_blocked()
				and identity()==before and not ui.applied.has(Setup.FINISH_REGION),"confirmation precedes replacement"): return false
		if confirm:
			dialog.get_ok_button().pressed.emit()
			if not await _installed_again(before.generation): return false
			return check(ui.strata.document()==doc and ui.applied.get(Setup.FINISH_REGION)==Aviary.GOAL
				and ui.pilot_id()==1 and native_tick()==0,"confirmed replacement opens fresh Aviary")
		dialog.get_cancel_button().pressed.emit()
		for i: int in 2: await process_frame
		if not check(inside_original(before,fence),"cancel preserves live map and unsaved edit"): return false
	return false

func inside_original(before: Dictionary, fence: String) -> bool:
	return paused_publication() and not ui.modal_input_blocked() and identity()==before \
		and ui.strata.replacement_fence()==fence and not ui.applied.has(Setup.FINISH_REGION)

func _verify_play() -> bool:
	# Two immutable readbacks cover every cell beneath the actor and scenery.
	for offset: int in [0,TILE.x]:
		var area := Rect2i(Vector2i(offset,0),TILE)
		var result: Dictionary = await ui.capture_batch_source(area)
		if not check(result.ok,"native readback / "+str(result.get("reason",""))): return false
		var plane: String = result.config.source_provenance.whole_plane_sha256
		if play_digest.is_empty(): play_digest = plane
		var expected := PackedByteArray()
		expected.resize(2*area.get_area())
		for edit: Array in ui.applied.edits:
			var piece := area.intersection(Rect2i(edit[0],edit[1],edit[2],edit[3]))
			for y: int in range(piece.position.y,piece.end.y):
				for x: int in range(piece.position.x,piece.end.x):
					expected.encode_u16(2*(y*TILE.x+x-offset),edit[4])
		if not check(play_digest==plane and expected==result.config.source_cells,"native Play exact at "+str(offset)): return false
	return true

func _installed_again(previous: int) -> bool:
	return await until(func() -> bool: return host.last_uploaded_world_generation>previous and paused_publication(),
		"fresh native generation and paused frame")

func _restore() -> bool:
	var previous: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore start / "+str(ui.message)): return false
	if not await _installed_again(previous): return false
	ui.set_camera(2)
	await process_frame
	return check(ui.pilot_id()==1 and ui.strata.document()==doc and ui.goal.finished_step<0
		and Vector2(ui.body_state(1).position).distance_to(Aviary.SPAWN)<0.01,"restore exact spawn, layers, unscored goal")

func _route(jump: bool) -> bool:
	var label := "jump" if jump else "miss"
	if reopening: label = "reopened-"+label
	if not check(ui.toggle_pause(),"Play "+label): return false
	if not await until(func() -> bool: return physical_tick()>=48 and native_tick()>=46,"settle"): return false
	var start: Vector2 = ui.body_state(1).position
	check(absf(start.x-Aviary.SPAWN.x)<3 and start.y>Aviary.SPAWN.y+4 and start.y<Aviary.DECK
		and ui.goal.armed and ui.goal.finished_step<0,label+" no input falls, settles and arms outside")
	var began := physical_tick()
	var deadline := Time.get_ticks_msec()+22000
	var bottom := start.y
	var top := start.y
	var jump_x := -1.0
	var driving := true
	var middle := false
	var last := -1
	var over_gap := false
	key(KEY_D,true)
	while physical_tick()<began+216 and Time.get_ticks_msec()<deadline and not host.paused:
		await process_frame
		var tick := physical_tick()
		if tick==last: continue
		last = tick
		var pose: Vector2 = ui.body_state(1).position
		top = minf(top,pose.y)
		bottom = maxf(bottom,pose.y)
		if jump and jump_x<0 and pose.x>=Aviary.TAKEOFF-13:
			jump_x = pose.x
			key(KEY_SPACE,true)
		if pose.x>Aviary.TAKEOFF and pose.x<Aviary.LANDING and pose.y<Aviary.BANK-9:
			over_gap = true
			if not middle and pose.x>411:
				middle = true
				await capture(label+"-crossing")
		if driving and pose.x>=504:
			key(KEY_D,false)
			key(KEY_SPACE,false)
			driving = false
	release_keys()
	if not check(not host.paused and ui.toggle_pause(),"pause after "+label): return false
	if not await until(paused_publication,"completed "+label): return false
	var end: Vector2 = ui.body_state(1).position
	evidence.append({"route":label,"settled":start,"jump_x":jump_x,"top":top,"bottom":bottom,"end":end,
		"native":native_tick(),"physical":physical_tick(),"finish":ui.goal.finished_step,"cleared":over_gap})
	print("AVIARY_TRIAL ",evidence.back())
	await capture(label+"-end")
	if not check(physical_tick()>=began+216 and not host.simulation_worker.has_failed()
			and host._workbench_frame_error.is_empty() and str(ui.actor_observation(1).get("fault","")).is_empty(),
			label+" completed healthy motion"): return false
	if jump:
		check(jump_x>0 and jump_x<Aviary.TAKEOFF and over_gap and top<start.y-6
			and ui.goal.finished_step>began and Rect2(ui.goal.region).has_point(end),"jump and rest inside raised goal")
	else:
		check(end.x>Aviary.TAKEOFF and bottom>Aviary.DECK+37 and end.y>Aviary.DECK+30
			and ui.goal.finished_step<0 and not over_gap,"D-only falls below deck without scoring")
	return true
