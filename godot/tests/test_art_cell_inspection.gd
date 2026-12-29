extends "res://tests/test_art_collaboration_session.gd"
## The ordinary Workbench and native context, with local proposal input only.
## No HTTP fixture, approval, PAINT command or active solver is needed.

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(),"ordinary Workbench ready"): finish(); return
	panel = wb._ensure_art_batches()
	session = panel.collaboration
	wb.open_art_batches()
	panel.show_collaboration(true)
	panel.focus_selection(Rect2i(0,0,256,192))
	var view: Control = panel.collaboration_workspace
	var brief: Dictionary = session.brief.duplicate(true)
	brief.palette = [58,28]
	brief.allow_destructive = true
	brief.preserve = [[0,170,256,22]]
	check(session.apply_brief(brief),"protect a passage")
	var original := source()
	if not await inspect(): finish(); return
	var plan := packet([block(8,12,4,2)])
	plan.stages.append({"id":"detail","title":"Window","depends_on":["structure"],"operations":[block(10,12,1,1,0),block(90,90,3,2)]})
	if not check(session.admit_proposal(plan,"local map author").ok,"two local stages admitted"): finish(); return
	if not await wait_preview(): finish(); return
	view.tabs.current_tab = 2
	check(view.inspect_cells.visible and not view.cell_row.visible,"changes discoverable with controls folded")
	view.inspect_cells.button_pressed = true
	check(view.cell_row.visible and view.cell_number.max_value == 13 and session.overlay.marker == Vector2i(8,12),"whole plan starts at first changed cell")
	check("Predicted" in view.cell_details.text and "(0)" in view.cell_details.text and "(58)" in view.cell_details.text,"reports stored and predicted materials separately")
	view.cell_next.pressed.emit()
	check(session.overlay.marker == Vector2i(9,12) and view.cell_number.value == 2,"next change")
	view.cell_previous.pressed.emit()
	check(session.overlay.marker == Vector2i(8,12) and view.cell_previous.disabled,"previous change")
	view.cell_number.value = 13
	check(session.overlay.marker == Vector2i(92,91) and view.cell_next.disabled,"direct ordinal crosses untouched space")
	var generation: int = session.proposal_generation
	view.stage_toggle.button_pressed = true
	view.stages.select(1)
	view.stages.item_selected.emit(1)
	check(session.overlay.marker == Vector2i(92,91),"stage selection alone keeps active whole plan")
	view.stage_preview_button.pressed.emit()
	check("stage 2" in view.inspect_cells.text and view.cell_number.max_value == 7 and session.overlay.marker == Vector2i(10,12),"stage comparison resets cursor and identifies preview scope")
	check(view.cell_details.text.find("(58)") < view.cell_details.text.find("(0)") and "(58)" in view.cell_details.text,"stage comparison uses predecessor material before removal")
	check(session.preview.projected_cell(2,0).is_empty() and session.preview.projected_cell(-1,49152).is_empty(),"invalid stage and offset cannot read a cell")
	view.cell_next.pressed.emit()
	wb._set_view(Vector2.ZERO,Vector2i(80,64))
	wb._pan = true
	view.cell_jump.pressed.emit()
	check(wb.host.camera_origin == Vector2.ZERO and "gesture" in view.cell_details.text,"gesture blocks camera jump")
	wb._pan = false
	view.cell_jump.pressed.emit()
	check(Rect2(wb.host.camera_origin,Vector2(wb.host.current_view_size)).has_point(Vector2(90,90)),"jump includes selected cell")
	check(wb.camera_navigation.previous_view() and wb.host.camera_origin == Vector2.ZERO,"previous view undoes jump")
	check(session.stage_index == 0 and session.receipts.is_empty() and not view.approve_button.disabled,"inspection never approves or replaces execution target")
	view.inspect_cells.button_pressed = false
	check(session.overlay.marker.x < 0 and session.overlay.enabled,"closing inspector keeps original overlay")
	session.refresh_preview()
	check(not view.inspect_cells.visible and not session.overlay.enabled,"refresh retires the old overlay and cursor")
	if not await wait_preview(): finish(); return
	check(view.cell_number.value == 1 and view.cell_number.max_value == 13,"refreshed projection starts at the first net change")
	var conflict := packet([block(10,175,10,4)],"Protected passage")
	if not check(session.admit_proposal(conflict,"local conflicting revision").ok,"blocked proposal remains inspectable"): finish(); return
	if not await until(func() -> bool: return not session.preview.active,"blocked preview completes"): finish(); return
	view.inspect_cells.button_pressed = true
	check("32 of 40" in view.inspect_cells.text and view.cell_number.max_value == 32,"bounded samples and full count")
	check(not session.overlay.enabled and session.overlay.marker == Vector2i(10,175) and "Owner-protected region" in view.cell_details.text,"blocked sample gives reason and coordinate without a prediction mask")
	view.inspection_requested.emit(7,generation,true)
	check(session.overlay.marker == Vector2i(10,175) and wb.host.camera_origin == Vector2.ZERO,"stale generation cannot navigate")
	view.cell_number.value = 32
	check(session.overlay.marker == Vector2i(11,178) and view.approve_button.disabled,"last recorded conflict remains blocked")
	if check(view.revision_history.item_count > 1,"history retained"):
		view.revision_history.select(1)
		view.revision_history.item_selected.emit(1)
		check(not view.cell_row.visible and session.overlay.marker.x < 0,"historical revision clears current cursor")
	view.revision_history.select(0)
	view.revision_history.item_selected.emit(0)
	session.refresh_preview()
	if not await until(func() -> bool: return not session.preview.active,"review refreshed"): finish(); return
	panel.focus_selection(Rect2i(10,0,256,192))
	view.cell_jump.pressed.emit()
	check(not view.cell_row.visible and session.overlay.marker.x < 0 and wb.host.camera_origin == Vector2.ZERO,"changed owner region refuses jump and retires samples")
	check(source() == original and panel.provider.serial == 0 and session.receipts.is_empty(),"no native writes, requests or receipts")
	finish()

func finish() -> void:
	print("ART_CELL_INSPECTION_RESULT ", JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name()}))
	if main != null: main.queue_free(); await process_frame
	quit(0 if failures.is_empty() else 1)
