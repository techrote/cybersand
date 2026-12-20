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
	var path: String = trial._root
	if visible:
		if not await until(func() -> bool: return not trial.running() or not trial._receipt().is_empty(),
				"Windowed guest acknowledges simulation"): return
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
	check(result.get("actors",0) == ui.applied.actors.size() and result.get("layered",false) \
		and result.get("edits",0) == ui.applied.edits.size(), "Authored layout, actors and layers installed")
	check(result.get("overview",false) and result.get("collapsed",false) and result.get("can_return",false),
		"Test opens in Play with the full World visible and Return to editor available")
	check(result.get("cleaned",false) and not DirAccess.dir_exists_absolute(path) and project == OS.get_user_data_dir(),
		"Private profile cleaned without redirecting the editor")
	check(_editor() == source, "Editor retained native state, both histories, selections, tool settings and camera")
	check(layers.undo_layer() and layers.redo_layer(), "Decorative undo and redo survive return")
	if not check(layers.select_layer("play") and edit.undo(),"Play undo still owns the approved source"): return
	if not await until(func() -> bool: return edit.history_available("redo"), "Retained edit was undone"): return
	if not check(edit.redo(), "Play redo still available"): return
	if not await until(func() -> bool: return edit.history_available("undo"), "Play redo completed"): return
	# Stop the next copy during startup, before it can acknowledge a single tick.
	source = _editor()
	if not check(trial.request(), "Second isolated launch"): return
	trial._stop_guest()
	if not await until(func() -> bool: return not trial.running(),"Interrupted test retires"): return
	check(not trial.last_result.ok and trial.last_result.cleaned and _editor() == source, "Interrupted test preserved editor")
	check(not Play._valid(PackedStringArray(["../name","abc","ordinary","verify"])), "Invalid child identity refused")
	check(not Play._valid(PackedStringArray(["-"+"a".repeat(31),"b".repeat(64),"ordinary","verify"])), "Signed token refused")
	if not visible:
		# Closing the editor removes its frame polling. Exercise the bounded
		# exit join with a real helper, without simulating a process exit.
		if not check(trial.request(), "Close editor during startup"): return
		var pending_path: String = trial._root
		host.queue_free()
		host = null
		await process_frame
		await process_frame
		check(not DirAccess.dir_exists_absolute(pending_path), "Editor exit retired the private helper and its scratch")
	completed = true
