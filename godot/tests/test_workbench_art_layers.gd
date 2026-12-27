extends "res://tests/test_workbench_gen_authoring.gd"
## Exercise the shared Parts drawer, native layer proof, scoped repair and
## layered save. Local designs only, on a disposable ordinary blank document.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const BAY := Rect2i(110,128,96,64)
const AREA := Rect2i(104,124,128,128)
const COATED := 260 | (82 << 16)
var panel: Control
var strata: Node


func idle() -> bool:
	return installed() and not editor.busy() and not editor._current().busy


func settle() -> void:
	for i: int in 6: await process_frame


func select_box(rect: Rect2i) -> bool:
	stroke([rect.position,rect.end-Vector2i.ONE],1)
	return check(panel.area() == rect,"Select on %s · %s" % [panel.target_plane(),panel.area()])


func exercise() -> bool:
	editor = ui.paint_editor
	if not ui.workspace_layout.apply_preset("Studio"): return false
	var studio: Control = ui.workspace_layout.studio
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(false)
	var generation: int = editor._current().generation
	if not check(ui.apply(Setup.fresh(ui.session_policy(),Vector2i(512,512))),"Blank setup"): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Installed"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(45,78),Vector2i(208,154))
	strata = ui.ensure_strata()
	if not check(strata.set_presentation({"enabled":true,"active":"scripted","parallax_strength":0.0}),"Select rear architecture"): return false
	panel = editor.review
	if not panel.visible: panel.open()
	await settle()
	if not check(panel.visible and panel.target_plane()=="scripted","Review rear layer"): return false
	var rim := {}
	if not panel.read_area(AREA.grow(1),panel.capture_key(),func(r: Dictionary) -> void: rim.merge(r)): return false
	await settle()
	if not check(rim.materials.size()==130*130,"Full 128 square plus rim"): return false
	var opening := Rect2i(BAY.position+Vector2i(12,12),Vector2i(8,16))
	if not select_box(opening): return false
	panel.protect()
	if not select_box(BAY) or not panel.open_batch(): return false
	if not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Read rear context"): return false
	var sheet: Window = panel.batch
	sheet.use_variant(0)
	sheet.picks.mechanism.select(2)
	sheet.picks.signal.select(0)
	sheet._update()
	if not check(sheet.stage(),"Stage mixed local part · "+sheet.info.text): return false
	await settle()
	if not check(panel.has_candidate() and panel.candidate.counts.added>0 and panel.candidate.counts.protected>0 \
			and panel.candidate.counts.replaced==0 and panel.candidate.counts.erased==0,"Rear projection · "+panel.status.text): return false
	var at := Vector2i(panel.candidate.cells[0],panel.candidate.cells[1])
	if not check(strata.presenter.relief_planes().scripted.cells.has_meta(&"workbench_art_preview") and panel.clip().is_empty(),"Rear relief uses the temporary texture only"): return false
	await capture("01-rear-proposed")
	panel.compare.button_pressed = false
	await settle()
	if not check(not panel.adopt() and not strata.presenter.relief_planes().scripted.cells.has_meta(&"workbench_art_preview") \
			and strata.layer_owner.paint_at("scripted",at)==0,"Current has no edit and no previous lamps"): return false
	panel.compare.button_pressed = true
	if not check(panel.adopt(),"Adopt rear · "+panel.status.text): return false
	var first: Dictionary = panel.receipts().back()
	if not check(first.plane=="scripted" and first.sources.size()==3 and "signal" not in first.parts and not ui.applied.has("art_receipts"),"Rear source only"): return false
	if not check(strata.undo_layer() and panel.receipts().is_empty() and strata.layer_owner.paint_at("scripted",at)==0,"Undo cells and source"): return false
	if not check(strata.redo_layer() and panel.receipts()==[first],"Redo cells and source"): return false
	var wheel := Foundry.raster(first.asset.parts.mechanism,BAY.size)
	var placed := Foundry.raster(first.placed,BAY.size)
	var slot := -1
	for i: int in wheel.size():
		if wheel[i] != 0 and wheel[i] == placed[i]:
			slot = i
			break
	if not check(slot>=0,"Find visible mechanism"): return false
	var spot := BAY.position+Vector2i(slot%BAY.size.x,slot/BAY.size.x)
	if not check(strata.edit_cells("scripted",PackedInt32Array([spot.x,spot.y,COATED])),"Coated hand edit"): return false
	if not select_box(Rect2i(spot,Vector2i.ONE)) or not panel.find_part(): return false
	if not check(panel.area()==BAY and panel._parts()==["mechanism"],"Recover placed mechanism"): return false
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Repair drawer"): return false
	sheet.palette.select(1)
	sheet.repair()
	if not check(sheet.stage(),"Review bounded repair · "+sheet.info.text): return false
	await settle()
	if not check(panel.has_candidate() and panel.candidate.repair and panel.candidate.counts.replaced>0 and panel.candidate.counts.changed==1,"Owned replacements and hand edit · "+panel.status.text): return false
	await capture("02-rear-repair")
	if not check(panel.adopt(),"Apply rear repair · "+panel.status.text): return false
	var history: Array = panel.receipts().duplicate(true)
	if not check(history.size()==2 and history[1].parts==first.parts and history[1].asset.parent==first.asset.id,"Retain owner and geometry"): return false
	if not check(strata.undo_layer() and panel.receipts()==[first] and strata.redo_layer() and panel.receipts()==history,"Undo and redo a partial repair"): return false
	var wrong: Dictionary = strata._document.duplicate(true)
	Document.plane(wrong,"scripted").art_receipts[0].plane = "effects"
	if not check(not Document.validate(wrong).is_empty(),"Refuse a receipt on the wrong layer"): return false
	panel.close()
	ui._name.text = "ArtLayers-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	saved = Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(saved) and ui.save_setup(),"Save layered sources · "+ui.message): return false
	generation = editor._current().generation
	if not check(ui.load_setup(),"Reopen · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Reopened"): return false
	await settle()
	if not check(panel.receipts()==history and strata.layer_owner.paint_at("scripted",spot)==COATED \
			and strata.layer_owner.paint_at("scripted",opening.get_center())==0,"Reopened geometry, opening and hand edit"): return false
	await capture("03-rear-reopened")
	if not await gen_guards(opening,at): return false
	for plane: String in ["effects","background"]:
		if not await trim(plane,at): return false
	if not check(Document.plane(strata._document,"scripted").art_receipts == history,"Adjacent layers preserve the original repair"): return false
	if not check(strata.select_layer("play"),"Return to Play"): return false
	return check(await read_cell(at)==0 and await read_cell(spot)==0 and not ui.applied.has("art_receipts"),"Rear edits never reached Play")


func gen_guards(opening: Rect2i, owned: Vector2i) -> bool:
	if not check(ui.actions.invoke("paint.gen_brush"),"GEN over reopened art"): return false
	brush = editor.gen_brush
	ui._set_view(Vector2(45,78),Vector2i(208,154))
	await settle()
	preset("Glass")
	var edge := Vector2i(BAY.position.x-6,opening.get_center().y)
	stroke([edge,opening.get_center()],4)
	if not check(brush.has_candidate() and brush.candidate.masked>=8,"GEN reads the protected opening · "+brush.status.text): return false
	var cells: PackedInt32Array = brush.candidate.cells
	for i: int in range(0,cells.size(),3):
		if opening.has_point(Vector2i(cells[i],cells[i+1])): return check(false,"GEN entered protected art")
	brush.cancel()
	# A control of identical stock beside the approved part should still change.
	var control := Vector2i(owned.x,BAY.position.y-3)
	var word: int = strata.layer_owner.paint_at("scripted",owned)
	if not check(strata.edit_cells("scripted",PackedInt32Array([control.x,control.y,word])),"Place matching unowned stock"): return false
	brush.replace_mode.button_pressed = true
	brush.replace_mode.pressed.emit()
	stroke([control,owned],3)
	if not check(brush.has_candidate() and brush.candidate.target==word,"Replace neighbouring stock · "+brush.status.text): return false
	cells = brush.candidate.cells
	if not check(cells.size()==3 and Vector2i(cells[0],cells[1])==control and cells[2]!=word,"Replace skips the adopted part"): return false
	brush.cancel()
	if not check(strata.undo_layer(),"Remove control"): return false
	editor.select_tool("Select")
	return true


func trim(plane: String, at: Vector2i) -> bool:
	if not check(strata.select_layer(plane),"Target "+plane): return false
	await settle()
	if not panel.visible: panel.open()
	var part := {"id":"Trim","model":"Hand fixture","parent":"","settings":"{}","run":"trim/"+plane,
		"brief":{"role":"Trim","size":[8,4],"plane":plane,"orientation":"east","sockets":[],
			"protect":[],"clearance":"None","vary":"Finish"},"parts":{"trim":[[0,0,8,4,COATED]]},"order":["trim"]}
	if not panel.focus_area(Rect2i(at,Vector2i(8,4))) or not panel.try_mix(part,[part],["trim"]): return false
	await settle()
	if not check(panel.has_candidate() and panel.candidate.counts.added==32,"Ready on "+plane): return false
	if plane == "effects":
		if not strata.presenter.show_material_proof(plane,PackedInt32Array([at.x,at.y,62])): return false
		if not check(not panel.adopt(),"A replaced preview has no write authority"): return false
		panel.invalidate()
		if not check(strata.presenter._proof_plane==plane,"Closing Art preserves the newer comparison"): return false
		strata.presenter.clear_material_proof()
		if not panel.preview(): return false
		await settle()
	if not check(strata.set_layer_option(plane,"locked",true) and not panel.adopt() and panel.receipts().is_empty(),"A late lock blocks adoption on "+plane): return false
	if not strata.set_layer_option(plane,"locked",false) or not panel.preview(): return false
	await settle()
	if not check(panel.adopt() and strata.layer_owner.paint_at(plane,at)==COATED and panel.receipts().size()==1,"Exact coating on "+plane): return false
	return check(strata.undo_layer() and panel.receipts().is_empty() and strata.redo_layer() and panel.receipts().size()==1,"Independent Undo "+plane)
