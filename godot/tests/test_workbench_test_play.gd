extends "res://tests/test_workbench_studio.gd"

# A real second process receives the authored start and advances its own
# native World. The editor keeps both its histories and open actor owner.
const Play = preload("res://scripts/workbench_test_play.gd")


func _editor() -> Dictionary:
	var edit: Control = ui.paint_editor
	var layers: Node = ui.strata
	var state: Dictionary = host.simulation_worker.paint_state()
	return {"start":ui.applied.duplicate(true), "name":ui._name.text, "view":ui.camera_navigation.current_view(),
		"paused":host.paused, "native":native_tick(), "physical":physical_tick(),
		"generation":host.last_uploaded_world_generation,"revision":state.revision,
		"owner":host.physical_actor_session.get_instance_id(),"pilot":ui.pilot_id(),
		"tool":edit.tool_name(), "material":edit.material_id,"radius":edit.radius(),
		"selection":edit.selection, "clipboard":edit.clipboard.duplicate(true),
		"undo":edit._undo_stack.duplicate(true),"redo":edit._redo_stack.duplicate(true),
		"fence":edit._history_fence.duplicate(true),
		"layer_state":layers.document(),"active":layers.active_layer(),
		"layer_ownership":layers.layer_owner.generation(),"layer_selection":layers.selection,
		"layer_clipboard":layers.clipboard.duplicate(true),
		"layout":ui.workspace_layout.preferences()}


func _course_return(trial: Node, visible: bool, partial: bool) -> bool:
	# Drop a Scout through two real gates above the inlet. Its second gate
	# gives the helm to the boat. The optional third gate is out of reach.
	var scout := int(ui.applied.next_id)-1
	var rows := [
		{"label":"Clear the crest","actor":scout,"region":[355,122,100,4],"action":"mark","target":0},
		{"label":"Take the helm","actor":scout,"region":[355,126,100,20],"action":"pilot","target":1}]
	if partial: rows.append({"label":"Enter cove","actor":1,"region":[0,0,1,1],"action":"mark","target":0})
	if not check(ui.route.replace(rows) and ui.select_instance(1),"Author gates with the boat selected / "+ui.message): return false
	await settle()
	var source := _editor()
	var serial: int = trial.result_serial
	if not check(ui.actions.invoke("play.test"),"Launch course / "+ui.message): return false
	if not await until(func() -> bool: return not trial.running() or FileAccess.file_exists(trial._root.path_join(Play.START)),
			"Course staged before comparing its digest"): return false
	var digest := FileAccess.get_sha256(trial._root.path_join(Play.START))
	if visible:
		if not await until(func() -> bool: return not trial.running() or not trial._receipt().is_empty(),
				"Course guest starts"): return false
		await create_timer(3.0,true,false,true).timeout
		trial._stop_guest()
	if not await until(func() -> bool: return not trial.running(),"Course returned"): return false
	await settle()
	var result: Dictionary = trial.last_result
	print("WORKBENCH_TEST_COURSE ",JSON.stringify(result))
	var course: Dictionary = result.get("course",{})
	if not check(result.get("ok",false) and result.cleaned and trial.result_serial == serial+1 \
			and result.setup_sha256 == digest and result.start_pilot == scout and result.pilot == 1 \
			and result.ticks > 0 and result.seconds > 0.0 and course.get("progress",0) == 2 \
			and course.total == rows.size() and course.complete != partial and course.splits.size() == 2,
			"Verified fresh course, named first driver and actual helm transfer"): return false
	var first: Dictionary = course.splits[0]
	var second: Dictionary = course.splits[1]
	if not check(first.label == rows[0].label and first.actor == scout and first.steps > 0 \
			and second.action == "pilot" and second.target == 1 and second.steps == second.tick - first.tick \
			and result.ticks >= second.tick and is_equal_approx(second.seconds,second.steps*result.seconds/result.ticks),
			"Two ordered splits timed on accepted physical steps"): return false
	if partial:
		check("Enter cove" in course.reason and course.steps >= first.steps+second.steps,"Partial run names the remaining gate")
	else:
		check(course.reason.is_empty() and course.steps == first.steps+second.steps \
			and is_equal_approx(course.seconds,first.seconds+second.seconds),"Course clock stops at the last gate")
	return check(_editor() == source and ui.route.progress == 0 and ui.route.receipts.is_empty(),
		"Returning a result leaves the source and its course progress untouched")


func studio_case() -> void:
	var trial: Node = ui.test_play
	var visible := "--visible-return-test" in OS.get_cmdline_user_args()
	if not check(visible == (DisplayServer.get_name() != "headless"),
			"Run headless or opt into a windowed exercise with -- --visible-return-test"): return
	if not check(is_instance_valid(trial) and not trial.child, "Parent owns Test play"): return
	if not check(ui.actions.invoke("workspace.studio"), "Open Studio"): return
	ui._camera.select(2)
	ui.set_camera(2)
	await settle()
	var edit: Control = ui.paint_editor
	edit.select_material(Setup.WALL)
	edit.select_tool("Brush")
	var count: int = ui.applied.edits.size()
	if not await _click_canvas(Vector2i(460,218)): return
	if not await until(func() -> bool: return ui.applied.edits.size() > count and edit.history_available("undo"),"Paint a real native history item"): return
	edit.select_tool("Select")
	if not await _click_canvas(Vector2i(460,218)): return
	if not check(edit.selection.has_area() and edit.copy_selection(),"Play selection and copy"): return
	if not await until(func() -> bool: return not ui.busy() and not edit.clipboard.is_empty(),"Completed copy"): return
	var layers: Node = ui.ensure_strata()
	if not check(layers.set_presentation({"enabled":true,"active":"background"}), "Enable layers / "+str(ui.message)): return
	await settle()
	if not check(layers.edit_cells("background",PackedInt32Array([460,218,Setup.BASALT])), "Decorative native edit"): return
	if not await _click_canvas(Vector2i(460,218)): return
	if not check(layers.selection.has_area() and layers.copy_selection(), "Independent layer clipboard"): return
	await settle()
	var source := _editor()
	var project := OS.get_user_data_dir()
	if visible: await capture("test-play-editor")
	if not check(ui.actions.invoke("play.test"), "Open a test copy / "+str(ui.message)): return
	check(trial.running() and not trial.request(), "Duplicate launch refused")
	check(trial._hold.visible and trial._hold.ok_button_text == "Cancel" and not trial._hold.get_ok_button().disabled,
		"Cancel available during copy")
	var path: String = trial._root
	if visible:
		if not await until(func() -> bool: return not trial.running() or not trial._receipt().is_empty(),
				"Windowed guest acknowledges simulation"): return
		if not await until(func() -> bool: return trial._usable, "Test controls presented"): return
		var live: Dictionary = trial._receipt()
		if check(trial.running() and live.get("accepted",false) and live.get("drawn",false) and live.get("display","headless") != "headless" \
				and live.get("frames",0) > 0, "Actual rendered guest admitted and advancing"):
			print("WORKBENCH_TEST_PLAY_WINDOW ",JSON.stringify(live))
			await create_timer(3.0,true,false,true).timeout
			check(trial.running() and trial._hold.visible and _editor() == source,
				"Editor stayed modal and paused while guest was open")
		trial._stop_guest()
	if not await until(func() -> bool: return not trial.running(),"Fresh child exits"): return
	await settle()
	if visible: await capture("test-play-returned")
	var result: Dictionary = trial.last_result
	print("WORKBENCH_TEST_PLAY ",JSON.stringify(result))
	check(result.get("ok",false) and result.get("isolated",false) and result.get("tick",0) >= 3 \
		and result.get("pid",OS.get_process_id()) != OS.get_process_id(), "Accepted ticks in an independent user profile")
	check(trial.result_serial == 1 and result.has("course") and result.course.is_empty() \
		and result.start_pilot == result.pilot and result.setup_sha256.length() == 64,
		"Ordinary test returns without course scoring or a pilot change")
	check(result.get("actors",0) == ui.applied.actors.size() and result.get("layered",false) \
		and result.get("edits",0) == ui.applied.edits.size(), "Authored layout, actors and layers installed")
	check(result.get("overview",false) and result.get("collapsed",false) and result.get("can_return",false),
		"Test opens in Play with the full World visible and Return to editor available")
	check(result.get("cleaned",false) and not DirAccess.dir_exists_absolute(path) and project == OS.get_user_data_dir(),
		"Private profile cleaned without redirecting the editor")
	check(result.get("lit") == bool(ui.lighting.values.on) and (not visible or result.get("renderer") == RenderingServer.get_current_rendering_driver_name()),
		"The copy has the editor's light and, in a window, its renderer")
	check(_editor() == source, "Editor retained native state, both histories, selections, tool settings and camera")
	check(layers.undo_layer() and layers.redo_layer(), "Decorative undo and redo survive return")
	if not check(layers.select_layer("play") and edit.undo(),"Play undo still owns the approved source"): return
	if not await until(func() -> bool: return edit.history_available("redo"), "Retained edit was undone"): return
	if not check(edit.redo(), "Play redo still available"): return
	if not await until(func() -> bool: return edit.history_available("undo"), "Play redo completed"): return
	if not check(ui.place("pixeltank_scout_virtual",Vector2(405,120)),"Add Scout / "+ui.message) \
			or not await until(installed,"Mixed inlet installed"): return
	if not await _course_return(trial,visible,false) or not await _course_return(trial,visible,true): return
	# Stop the next copy during startup, before it can acknowledge a single tick.
	source = _editor()
	if not check(trial.request(), "Second isolated launch"): return
	trial._stop_guest()
	if not await until(func() -> bool: return not trial.running(),"Interrupted test retires"): return
	check(trial.result_serial == 4 and not trial.last_result.ok and not trial.last_result.has("course") \
		and trial.last_result.cleaned and _editor() == source, "Interrupted test preserved editor without recycling a result")
	_look_case()
	check(Play.MAX_START == Play.Layers.FILE_LIMIT and Play.MAX_SURVEYS == Setup.MAX_SURVEYS,
		"Lightweight boot limits match authored formats")
	check(not Play._valid(PackedStringArray(["../name","abc","ordinary","verify"])), "Invalid child identity refused")
	check(not Play._valid(PackedStringArray(["-"+"a".repeat(31),"b".repeat(64),"ordinary","verify"])), "Signed token refused")
	if not visible:
		# Closing the editor removes its frame polling. Exercise the bounded
		# exit join with a real helper, without simulating a process exit.
		if not check(trial.request(), "Close editor during startup"): return
		if not await until(func() -> bool: return trial._pid > 0, "Private helper started before editor exit"): return
		var pending_path: String = trial._root
		host.queue_free()
		host = null
		await process_frame
		await process_frame
		check(not DirAccess.dir_exists_absolute(pending_path), "Editor exit retired the private helper and its scratch")
	completed = true


func _look_case() -> void:
	# The look arrives as a file, so what is not a known renderer must never become an argument.
	var folder := OS.get_user_data_dir().path_join("look-case")
	DirAccess.make_dir_recursive_absolute(folder)
	var good := {"driver":"vulkan","method":"forward_plus","light":{"on":true},"breakable":false}
	var rows := [[good,true],[good.merged({"driver":"--script"},true),false],[good.merged({"method":"gl_compatibility"},true),false],
		[good.merged({"light":1},true),false],[good.merged({"breakable":"yes"},true),false],[[],false]]
	var right := Play._look(folder.path_join("absent")).is_empty()
	for row: Array in rows:
		var file := FileAccess.open(folder.path_join(Play.LOOK),FileAccess.WRITE)
		file.store_string(JSON.stringify(row[0]))
		file.close()
		right = right and Play._look(folder).is_empty() != row[1]
	DirAccess.remove_absolute(folder.path_join(Play.LOOK))
	DirAccess.remove_absolute(folder)
	check(right,"Only a known renderer, a light and a switch are taken from the look file")
	var before: Dictionary = ui.lighting.values.duplicate()
	ui.lighting.take({"relief":1e308,"light":-4.0,"ambient":"dark","on":3,"torch":NAN})
	check(ui.lighting.values.relief == 1.6 and ui.lighting.values.light == 0.0 and ui.lighting.values.ambient == before.ambient and ui.lighting.values.on == before.on,
		"A light from a file stays within what the sliders allow")
	ui.lighting.values = before
	# The result of a copy that breaks counts only for the map that was sent.
	var map: Dictionary = Play._map_of(ui.applied)
	var painted: Dictionary = ui.applied.duplicate(true); painted.edits.append([1,1,1,1,Setup.WALL])
	var moved: Dictionary = ui.applied.duplicate(true); moved.actors[0].spawn[0] += 1
	var resized: Dictionary = ui.applied.duplicate(true); resized.extent = [1024,512]
	check(Play._map_of(painted) == map and Play._map_of(moved) != map and Play._map_of(resized) != map,"Paint keeps a map its own; a moved machine or another size does not")
