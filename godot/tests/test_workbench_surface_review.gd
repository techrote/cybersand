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
	panel.choices.item_selected.emit(1)
	if not check(panel.is_visible_in_tree(),"Review available"): return false
	stroke([Vector2i(642,284),Vector2i(649,294)])
	panel.protect()
	stroke([Vector2i(621,269),Vector2i(730,334)])
	if not check(panel.preview(),"Initial preview · "+panel.status.text): return false
	if not await until(ready,"Preview"): return false
	if not check(not panel.candidate.is_empty(),"Received · "+panel.status.text): return false
	panel.compare.button_pressed = false
	await process_frame
	await capture("02-current")
	panel.compare.button_pressed = true
	for frame: int in 5: await process_frame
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
	return true
