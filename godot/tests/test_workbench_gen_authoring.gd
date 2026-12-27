extends "res://tests/test_pixelboats_workbench.gd"

## Empty Workbench fixture. Borrow only the existing scene harness and
## operation watchdog. No example map, route, aircraft or running simulation.
var editor: Control
var brush: Control
var saved := ""


func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var ok := false
	if await until(func() -> bool: return is_instance_valid(host.shared_workbench),"Open Workbench"):
		ui = host.shared_workbench
		if await until(installed,"Blank start"): ok = await exercise()
	if not saved.is_empty() and FileAccess.file_exists(saved):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	var record := {"checks":checks,"failures":failures,"native":_native_sha256,
		"godot":Engine.get_version_info().hash,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"screenshots":screenshots}
	record.ok = ok
	if not output.is_empty():
		var log_file := FileAccess.open(output.path_join("lifetime.json"),FileAccess.WRITE)
		if log_file: log_file.store_string(JSON.stringify(record,"\t"))
	print("GEN_AUTHORING ",JSON.stringify(record))
	host.queue_free()
	await process_frame
	quit(0 if ok and failures.is_empty() else 1)


func idle() -> bool:
	return installed() and not editor.busy() and not brush._pending and not editor._current().busy


func stroke(points: Array, radius: int) -> void:
	ui._brush.value = radius
	var area: Rect2 = host.view_content_rect()
	var origin := Vector2(host.presentation_camera_origin())
	for i: int in points.size():
		var e: InputEventMouse
		if i == 0 or i == points.size()-1:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
		else:
			e = InputEventMouseMotion.new()
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = area.position+(Vector2(points[i])+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
		ui._world_input(e)


func read_cell(point: Vector2i) -> int:
	var out := {}
	if not editor._queue_capture("gen_context",Rect2i(point,Vector2i.ONE)): return -1
	editor._operation.completion = func(row: Dictionary) -> void: out.merge(row)
	if not await until(func() -> bool: return not out.is_empty(),"Read one PAINT value"): return -1
	return out.materials[0] if out.status == "completed" else -1


func preset(name: String) -> void:
	var index := Setup.GEN_SURFACES.find(name)+1
	brush.recipe.select(index)
	brush.recipe.item_selected.emit(index)


func exercise() -> bool:
	if not check(ui.actions.invoke("paint.gen_brush"),"Choose GEN in Paint"): return false
	editor = ui.paint_editor
	brush = editor.gen_brush
	ui.set_camera(0)
	ui._set_view(Vector2.ZERO,Vector2i(1024,768))
	for frame: int in 5: await process_frame
	if not check(brush.is_visible_in_tree() and host.paused,"GEN on a paused blank canvas"): return false
	if not check(editor.commit_cells(PackedInt32Array([130,118,58]),"Concrete stud"),"Place the stud") or not await until(idle,"Stud placed"): return false
	brush.protect_mode.pressed.emit()
	stroke([Vector2i(150,105),Vector2i(147,117),Vector2i(158,121)],3)
	brush.add_mode.pressed.emit()
	stroke([Vector2i(90,120),Vector2i(165,111),Vector2i(221,147)],12)
	if not await until(idle,"First pass"): return false
	if not check(brush.has_candidate() and brush.candidate.masked>0 and brush.candidate.occupied>0,"Protect a hole and keep the stud · "+brush.status.text): return false
	var small: PackedInt32Array = brush.candidate.cells.duplicate()
	stroke([Vector2i(830,620),Vector2i(879,634)],6)
	if not await until(idle,"Sparse preview"): return false
	if not check(brush.clip().has("cells") and brush.spec.passes.size()==1,"Disjoint stroke without rectangular expansion · "+brush.status.text): return false
	brush.back.pressed.emit()
	if not await until(idle,"Remove the second stroke"): return false
	if not check(brush.candidate.cells==small and not brush.spec.has("passes"),"Back preserves the exact first pass and lock"): return false
	stroke([Vector2i(830,620),Vector2i(879,634)],6)
	if not await until(idle,"Repeat sparse preview"): return false
	preset("Glass")
	if not await until(idle,"Glass in place"): return false
	if not check(brush.has_candidate() and brush.spec.passes[0].radius==6 and brush.spec.radius==12,"Preset keeps both paths and radii"): return false
	var pristine: Dictionary = ui.applied.duplicate(true)
	var old: int = editor._undo_stack.size()
	brush.compare.button_pressed = false
	brush.compare.pressed.emit()
	if not check(brush.clip().is_empty() and not brush.accept(true) and pristine==ui.applied,"Current cannot adopt"): return false
	brush.compare.button_pressed = true
	brush.compare.pressed.emit()
	if not check(brush.accept(true),"Keep recipe") or not await until(idle,"Accepted"): return false
	if not check(editor._undo_stack.size()==old+1 and ui.applied.has("gen_regions"),"All tiles share a single PAINT edit · "+editor._message): return false
	var row: Dictionary = ui.applied.gen_regions[0].duplicate(true)
	var far := Vector2i(865,631)
	var near := Vector2i(119,116)
	if not check(await read_cell(far)>0 and await read_cell(near)>0 and await read_cell(Vector2i(475,347))==0,"Both islands with no bridge of paint"): return false
	if not check(await read_cell(Vector2i(147,117))==0 and await read_cell(Vector2i(130,118))==58,"Protected hole and human cell intact"): return false
	if not check(editor.undo(),"Undo") or not await until(idle,"Undo receipt"): return false
	if not check(ui.applied==pristine and await read_cell(far)==0 and await read_cell(near)==0,"One Undo restores both islands and metadata"): return false
	if not check(editor.redo(),"Redo") or not await until(idle,"Redo receipt"): return false
	ui._name.text = "Brush-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save recipe · "+ui.message): return false
	saved = path
	var generation: int = editor._current().generation
	if not check(ui.load_setup(),"Reopen · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Reopened"): return false
	if not check(ui.applied.gen_regions[0]==row and await read_cell(far)>0,"Exact shape, guards and material after reopen"): return false
	if not check(editor.commit_cells(PackedInt32Array([119,116,0]),"Manual opening"),"Manual override") or not await until(idle,"Erasure"): return false
	brush.choose(1)
	preset("Bank")
	if not await until(idle,"Proposal over reopened material"): return false
	if not check(brush.has_candidate() and brush.candidate.overrides==1,"Preserve the manual erasure · "+brush.status.text): return false
	if not check(brush.accept(false),"Keep result") or not await until(idle,"Baked result"): return false
	if not check(not ui.applied.has("gen_regions") and await read_cell(near)==0,"Keep only the editable result with the erasure"): return false
	if not check(editor.undo(),"Undo detach") or not await until(idle,"Undo detached result"): return false
	if not check(ui.applied.gen_regions[0]==row,"Undo restores the retained version"): return false
	brush.choose(1)
	brush.reroll.pressed.emit()
	brush.cancel()
	if not await until(idle,"Retire pending read"): return false
	if not check(not brush.has_candidate() and ui.applied.gen_regions[0]==row and await read_cell(near)==0,"Cancel during capture cannot publish stale material"): return false
	return await guards()

# Add two splash guards to the metal hopper in the authored district.
# A sight slot follows the chevrons. The screen and load cells stay put.
func guards() -> bool:
	if not check(preload("res://scripts/workbench_exemplar_maps.gd")._install(ui,"stockworks",""),"Open Stockworks"): return false
	if not await until(func() -> bool: return idle() and ui._name.text=="stockworks","Recovery plant installed"): return false
	if not check(ui.actions.invoke("paint.gen_brush"),"Return to GEN"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(510,227),Vector2i(252,176))
	for frame: int in 6: await process_frame
	brush.choose(0)
	preset("Glass")
	brush.protect_mode.pressed.emit()
	stroke([Vector2i(636,263),Vector2i(638,300),Vector2i(633,333)],10)
	brush.add_mode.pressed.emit()
	stroke([Vector2i(556,256),Vector2i(571,302),Vector2i(632,329)],12)
	if not await until(idle,"Left shield"): return false
	stroke([Vector2i(714,256),Vector2i(702,300),Vector2i(644,329)],10)
	if not await until(idle,"Right shield"): return false
	if not check(brush.has_candidate() and brush.candidate.masked>0 and brush.candidate.occupied>0,"Masked screens · "+brush.status.text): return false
	for frame: int in 4: await process_frame
	await capture("guards-proposed")
	brush.compare.button_pressed = false
	brush.compare.pressed.emit()
	for frame: int in 4: await process_frame
	await capture("guards-current")
	brush.compare.button_pressed = true
	brush.compare.pressed.emit()
	if not check(brush.accept(true),"Retain both guards") or not await until(idle,"Guards installed"): return false
	var plate := CyberMaterialFinish.value(274,85)
	if not check(await read_cell(Vector2i(556,256)) == plate and await read_cell(Vector2i(636,329)) == 0,"Original yellow screen and sight slot"): return false
	if not check(await read_cell(Vector2i(571,302))!=0 and await read_cell(Vector2i(702,300))!=0,"Glass on both sides"): return false
	await capture("guards-kept")
	if not check(editor.undo(),"Remove both additions") or not await until(idle,"Guards undone"): return false
	return check(await read_cell(Vector2i(571,302))==0 and await read_cell(Vector2i(556,256))==plate,"Original recovery plant")
