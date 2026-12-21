extends "res://tests/test_workbench_patterns.gd"

const MAP_NAME := "Eastern-Lantern"
const EAST := Vector2i(7618,119)

func exercise() -> bool:
	var guest := "--reopen" in OS.get_cmdline_user_args()
	evidence.append({"operation":"reopen" if guest else "author","pid":OS.get_process_id()})

	if guest:
		ui._name.text = MAP_NAME
		evidence.append({"phase":"saved","sha256":FileAccess.get_sha256(Setup._path(MAP_NAME))})

		if not check(ui.load_setup(),"Open authored field work / "+ui.message): return false
	else:
		if not check(ui.wideworld.create(false,false,true),"Create sky / "+ui.message): return false
	if not await until(func()->bool: return paused_publication() and ui.fieldwork.rows.size()>=8,"Survey World"): return false
	var field: Control = ui.fieldwork
	if not field.visible: field.show_strip(false)
	var tile := Collection.get_asset("loft")
	if guest:
		if not check(field.rows.size()==9 and field.rows[8].label=="Catch the stars" and ui.applied.actors.size()==3,"Reader restores region, objectives and cast"): return false
		if not check(read_tile(EAST,tile.size)==tile.ids,"Eastern palette reopens after 7,618"): return false
		if not check(field.choose(8) and field.begin(true),"Start custom measurement"): return false
		if not await until(func()->bool: return field._phase.is_empty(),"Finish custom goal"): return false
		evidence.append(field.results.get(8,{}))
		await wait_draw()
		await capture("stars")
		return check(field.results.get(8,{}).get("passed",false),"Observe native Dust · "+field.status.text)
	if not check(field.choose(5),"Open Cinder"): return false
	await wait_draw()
	if not check(field.try_copy(),"Trial / "+ui.message): return false
	if not await until(func()->bool: return not ui.test_play.running(),"Return from fresh copy"): return false
	evidence.append(ui.test_play.last_result)
	print("FIELD_TRIAL ",ui.test_play.last_result)
	if not check(field.trials.get(5,{}).get("passed",false) and native_tick()==0,"The child burns the fuse, editor stays at tick 0 / "+field.status.text): return false
	await wait_draw()
	await capture("trial")
	# Draw a real divider on the original. Only the test copy burns.
	var barrier := PackedInt32Array()
	for y: int in range(231,263):
		for x: int in range(5568,5579):
			barrier.append(x)
			barrier.append(y)
			barrier.append(Setup.WALL)
	if not check(ui.paint_editor.commit_cells(barrier,"Firebreak"),"Draw firebreak"): return false
	if not await until(paused_publication,"Firebreak accepted"): return false
	if not check(field.try_copy(),"Second copy / "+ui.message): return false
	if not await until(func()->bool: return not ui.test_play.running(),"Return from shielded copy"): return false
	evidence.append(ui.test_play.last_result)
	var run: Dictionary = field.trials.get(5,{})
	print("FIELD_BARRIER ",run)
	if not check(run.has("previous") and run.after>0 and run.delta>run.previous and run.delta<0 and native_tick()==0,"Firebreak saves the eastern charge / "+field.status.text): return false
	await wait_draw()
	await capture("divide")

	ui.wideworld.visit(7)
	ui.set_camera(0)
	ui._set_view(Vector2(7450,36),Vector2i(488,292))
	if not check(ui.open_patterns(),"Open Patterns / "+ui.message): return false
	var panel: Control = ui.patterns
	await wait_draw()
	panel.reload_assets("loft")
	cut_tile(EAST)
	await wait_draw()
	if not check(panel.proof.shown and panel.commit() and read_tile(EAST,tile.size)==tile.ids,"Pattern far beyond 2048 / "+str(ui.message)): return false
	panel.close()
	if not check(ui.strata.select_layer("play"),"Restore Play for measurement"): return false
	if not check(field.choose(7) and field.design(),"Survey designer / "+ui.message): return false
	var desk: Window = field.editor
	desk.new_survey()
	desk.label_field.text = "Catch the stars"
	desk.hint_field.text = "Follow the dust down through the inner rings."
	desk.change.value = 100
	desk.material.select(desk.material.get_item_index(Setup.DUST))
	desk.ink.select(desk.ink.get_item_index(0))
	for gate: bool in [false,true]:
		if not check(desk.draw_selection(gate),"Draw survey boxes / "+desk._feedback.text): return false
		await wait_draw()
		var content: Rect2 = host.view_content_rect()
		for down: bool in [true,false]:
			var point := (Vector2(7668,278) if down else Vector2(7691,287)) if gate else (Vector2(7570,288) if down else Vector2(7789,439))
			var event := InputEventMouseButton.new()
			event.position = content.position+(point+Vector2(0.5,0.5)-host.presentation_camera_origin())*content.size/Vector2(host.current_view_size)
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			ui._world_input(event)
		await wait_draw()
		if not check(desk.visible,"Selection returns to draft / "+ui.message): return false
	await capture("designer",desk)
	if not check(desk.save_survey() and field.rows.size()==9,"Author and adopt / "+desk._feedback.text): return false
	desk._close()
	ui._name.text = MAP_NAME
	if not check(ui.save_setup(),"Save eastern start · "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.busy(),"Save complete"): return false
	evidence.append({"phase":"saved","sha256":FileAccess.get_sha256(Setup._path(MAP_NAME)),"row":field.rows[8]})
	return true
