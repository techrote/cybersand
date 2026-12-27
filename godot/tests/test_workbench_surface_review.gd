extends "res://tests/test_workbench_service_district.gd"

## Scripted Studio input, live PAINT receipts and optional rendered captures.
func exercise() -> bool:
	root.size = Vector2i(1440,900)
	if not await until(paused_publication,"Start"): return false
	if is_instance_valid(ui.playbook): ui.playbook.hide()
	var old: int = identity().generation
	if not check(Exemplar._install(ui,"district",""),"Open Saltline"): return false
	if not await until(func() -> bool: return paused_publication() and identity().generation != old and ui._name.text == "district","Saltline"): return false
	if not ui.actions.invoke("paint.gen_brush"): return false
	editor = ui.paint_editor
	gen = editor.gen_brush
	var studio: Control = ui.workspace_layout.studio
	editor.select_tool("Brush")
	ui._set_view(Vector2(436,165),Vector2i(400,225))
	for frame: int in 6: await process_frame
	studio.search.text = "Satin"
	studio.search.text_changed.emit("Satin")
	if not check(studio.palette.item_count == 1,"Match finish by name"): return false
	studio.palette.item_selected.emit(0)
	if not check(editor.material_id == 114 and editor.finish_id == 32,"Satin aluminium selected"): return false
	editor.shelf.compare.button_pressed = true
	for frame: int in 5: await process_frame
	if RenderingServer.get_current_rendering_driver_name()=="vulkan" and not check(editor._overlay._true_wanted,"Live shelf on the device picture"): return false
	await capture("01-shelf")
	editor.shelf.compare.button_pressed = false
	ui._brush.value = 3
	stroke([Vector2i(616,337),Vector2i(710,337)])
	if not await until(ready,"Sheet stroke"): return false
	var surface := Rect2i(604,332,120,12)
	if not check((await readback(surface)).count(114) > 90,"Painted sheet on Play"): return false
	studio.search.clear()
	studio.search.text_changed.emit("")
	var panel: Control = editor.review
	panel.open()
	panel.choices.item_selected.emit(0)
	if not check(panel.is_visible_in_tree(),"Review available"): return false
	stroke([Vector2i(642,284),Vector2i(649,294)])
	panel.protect()
	stroke([Vector2i(621,269),Vector2i(730,334)])
	if not check(panel.preview(),"Original preview · "+panel.status.text+" · "+str(editor.selection)): return false
	if not await until(ready,"Original preview"): return false
	var brass: PackedInt32Array = panel.candidate.clip.materials.duplicate()
	for frame: int in 5: await process_frame
	await capture("02-brass")
	panel.choices.item_selected.emit(1)
	if not check(panel.preview(),"Initial preview · "+panel.status.text): return false
	if not await until(ready,"Preview"): return false
	if not check(not panel.candidate.is_empty(),"Received · "+panel.status.text): return false
	if not check(brass != panel.candidate.clip.materials and not ui._save_block_reason().is_empty(),"Distinct proposal awaiting review"): return false
	panel.compare.button_pressed = false
	if not check(panel.accept.disabled,"No adoption while viewing Current"): return false
	await process_frame
	await capture("02-current")
	panel.compare.button_pressed = true
	for frame: int in 5: await process_frame
	if RenderingServer.get_current_rendering_driver_name()=="vulkan" and not check(editor._overlay._true_wanted,"Lit proposal"): return false
	await capture("03-proposed")
	var original: PackedInt32Array = panel.candidate.clip.materials.duplicate()
	panel._flags.gauge.button_pressed = false
	if not check(panel.candidate.is_empty() and not panel.adopt(),"Changing parts invalidates old preview"): return false
	if not panel.preview() or not await until(ready,"Selective preview"): return false
	var area := Rect2i(panel.candidate.clip.at,panel.candidate.clip.size)
	if not check(panel.candidate.clip.materials != original and panel.candidate.clip.materials[21*88+63] != original[21*88+63] and panel.candidate.before.size() > 500,"Only chosen parts"): return false
	for i: int in range(0,panel.candidate.cells.size(),3):
		if Rect2i(642,284,8,11).has_point(Vector2i(panel.candidate.cells[i],panel.candidate.cells[i+1])):
			return check(false,"Protected selection breached")
	var before := await readback(area)
	var count: int = ui.applied.get("art_receipts",[]).size()
	if not check(panel.adopt(),"Accepted · "+panel.status.text) or not await until(ready,"Native result"): return false
	var after := await readback(area)
	if not check(before != after and ui.applied.get("art_receipts",[]).size() == count+1,"Cell and receipt published · "+editor._message): return false
	var record: Dictionary = ui.applied.art_receipts.back()
	if not check("gauge" not in record.parts and record.asset.id=="saltline-02" and record.asset.parent=="saltline-01","Review lineage"): return false
	await capture("04-adopted")
	if not check(editor.undo(),"Undo") or not await until(ready,"Undo receipt"): return false
	if not check(before == await readback(area) and ui.applied.get("art_receipts",[]).size() == count,"No stale provenance after undo"): return false
	if not check(editor.redo(),"Redo") or not await until(ready,"Redo receipt"): return false
	ui._name.text = "Pump-%s" % OS.get_process_id()
	var path: String = Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	old = identity().generation
	if not ui.load_setup() or not await until(func() -> bool: return ready() and identity().generation != old,"Reopen"): return false
	if not check(after == await readback(area) and ui.applied.art_receipts.back()==record,"Exact cells and review reopen"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await capture("05-reopened")
	panel.open()
	panel._choose(1)
	panel._flags.housing.button_pressed = false
	panel._flags.rotor.button_pressed = false
	var request: Dictionary = panel.repair_request()
	if not check(request.repair == ["gauge"],"Issued scope includes only the gauge"): return false
	panel._flags.housing.button_pressed = true
	var repair: Dictionary = request.parent.duplicate(true)
	repair.parent = repair.id
	repair.id = "saltline-03-test"
	repair.parts.housing[0][4] = 1
	panel.import_text(JSON.stringify(repair))
	if not check(panel._asset().id == "saltline-02" and panel.status.text.contains("protected"),"Out-of-scope repair rejected"): return false
	repair.parts.housing = panel._asset().parts.housing
	repair.parts.gauge = [[0,0,88,56,62]]
	panel.import_text(JSON.stringify(repair))
	if not check(panel._asset().id == "saltline-02" and panel.status.text.contains("footprint"),"Repair cannot cover protected sibling"): return false
	repair.parts.gauge = panel._asset().parts.gauge.duplicate(true)
	repair.parts.gauge[0][4] = 62
	panel.import_text(JSON.stringify(repair))
	if not check(panel._asset().id == repair.id and panel._asset().parent == "saltline-02","Independent gauge repair"): return false
	panel.reject()
	if not check(panel._decision()=="rejected","Profile remembers rejection"): return false
	editor.selection = Rect2i(500,225,76,45)
	for kind: int in [1,2,3]:
		panel.stock.item_selected.emit(kind)
		if not await until(ready,"Structure capture"): return false
		if not check(panel.has_candidate() and not panel.candidate.cells.is_empty(),"Sized structure " +panel.status.text): return false
		if kind == 1:
			if not check(panel._flags.has("lining"),"Independent lining"): return false
			var vessel: Dictionary = JSON.parse_string(JSON.stringify(panel._asset()))
			if not check(panel._register(vessel) >= 0,"Same vessel identity after JSON sorting"): return false
			if not check(vessel.order == ["shell","lining","rim"] and panel._raster()[0] == 119,"Brass rim remains above shell after key sorting"): return false
			if not check(panel.adopt(),"Adopt vessel") or not await until(ready,"Receipt"): return false
			if not check(editor.undo(),"Undo vessel") or not await until(ready,"Undo vessel"): return false
		panel.invalidate()
	panel.close()
	return await direct_review()


func direct_review() -> bool:
	var region := Rect2i(510,267,68,40)
	ui.set_camera(0)
	ui._set_view(Vector2(420,205),Vector2i(256,144))
	var saved := await readback(region)
	editor.review.open()
	editor.selection = Rect2i(region.position+Vector2i(10,1),Vector2i(4,2))
	editor.review.protect()
	ui.open_art_batches()
	var batch: Window = ui.art_batches
	batch.input_mode.select(0)
	batch.input_mode.item_selected.emit(0)
	batch.focus_selection(region)
	batch.protect.button_pressed = true
	for i: int in 4: batch.protected_fields[i].value = [513,268,2,3][i]
	batch.input.text = JSON.stringify([
		{"shape":"rectangle","x0":510,"y0":267,"x1":575,"y1":272,"sockets":[[525,270]]},
		{"shape":"disc","x":516,"y":271,"radius":1,"material":0},
		{"shape":"polyline","points":[[516,288],[570,288],[558,278],[570,288],[558,298]],"width":4}])
	for i: int in 5: await process_frame
	if not check(batch.stage.visible and not batch.stage.disabled,"Stage offered in Direct JSON"): return false
	await capture("stage-direct",batch)
	batch.erase.button_pressed = false
	batch.stage.pressed.emit()
	if not check(batch._stage == null and not batch.input_error.is_empty(),"Disabled erase refused"): return false
	batch.erase.button_pressed = true
	batch.stage.pressed.emit()
	batch.fields[0].value += 1
	await process_frame
	await process_frame
	if not check(batch._stage == null and not batch.input_error.is_empty() and batch.visible,"Stale Focus refused"): return false
	batch.focus_selection(region)
	batch.stage.pressed.emit()
	if not await until(func() -> bool: return batch._stage == null and ready(),"Direct Stage preview"): return false
	var panel: Control = editor.review
	if not check(not batch.visible and panel.is_visible_in_tree() and not panel.candidate.is_empty(),"Direct handoff · "+batch.input_error+" / "+panel.status.text): return false
	var asset: Dictionary = panel._asset()
	if not check(asset.run.begins_with("direct-json/") and asset.model == "direct JSON","Local program identity"): return false
	if not check(asset.parts.keys()==["01 rectangle","03 polyline"] and asset.brief.sockets==[[15,3]] and asset.brief.protect==[[3,1,2,3]],"Local parts and mask"): return false
	var plane: PackedInt32Array = panel._raster()
	if not check(plane[0]==58 and plane[4*68+6]==0 and plane[68+3]==0,"Erasures and masks are transparent"): return false
	if not check(panel.candidate.clip.materials[68+10] == -1,"Stage respects the earlier protected selection"): return false
	if not check(saved == await readback(region),"No canvas writes from Stage"): return false
	for i: int in 6: await process_frame
	await capture("stage-review")
	panel.close()
	return true
