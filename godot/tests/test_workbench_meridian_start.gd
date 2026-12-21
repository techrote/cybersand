extends "res://tests/test_workbench_paced_meridian.gd"

# An authored gate cut belongs to the editor. Opening the original named
# file must recover the uncut gate, the panorama, and the survey controls.
const LABEL := "Prism-before-cut"


func exercise() -> bool:
	var book: Window = ui.playbook
	if not await until(func() -> bool: return paused_publication() and is_instance_valid(book) and book.visible,"Playbook"): return false
	if not check(not FileAccess.file_exists(Setup._path(LABEL)) and book.select_map("meridian") and book.launch(),"Create from Playbook"): return false
	ui.wideworld.confirm.hide()
	ui.wideworld.confirm.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and ui.fieldwork.visible and ui.simulation_scope.basin,"Fieldwork"): return false
	if not check(ui.wideworld.set_basin(false) and ui.set_simulation_scope("whole",Vector2i.ZERO) and ui.wideworld.visit(PRISM),"Whole and Prism"): return false
	owners = identity()
	var original := await _column("intact")
	var layers: Dictionary = ui.strata.document().duplicate(true)
	ui._name.text = LABEL
	if not check(original.below==0 and ui.strata.has_document() and ui.save_setup(),"Save panorama / "+ui.message): return false
	var digest := FileAccess.get_sha256(Setup._path(LABEL))
	if not check(not digest.is_empty(),"Named setup on disk") or not await _survey(PRISM,"release",true,48): return false
	var opened := await _column("flowing")
	if not check(opened.below>0 and opened.digest!=original.digest and ui.open_playbook(),"Prism spill, then Playbook / "+ui.message): return false
	book.saved.button_pressed = true
	if not check(book.selected==LABEL and book.launch(),"Select saved panorama"): return false
	book._confirm.hide()
	book._confirm.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and identity().generation!=owners.generation,"Reopened panorama"): return false
	owners = identity()
	if not check(ui.strata.has_document() and ui.strata.document()==layers and ui.fieldwork.rows.size()==8 and ui.fieldwork.visible \
			and ui.wideworld.row.visible and ui.applied.actors.size()==3 and ui._name.text==LABEL and native_tick()==0 \
			and ui.fieldwork.results.is_empty() and ui.wideworld.visit(PRISM),"Recovered layers, crew and tour at tick zero"): return false
	var reopened := await _column("reopened")
	if not check(reopened.digest==original.digest and FileAccess.get_sha256(Setup._path(LABEL))==digest,"Uncut gate and file unchanged"): return false
	return await _survey(PRISM,"replay",true,48)
