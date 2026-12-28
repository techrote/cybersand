extends "res://tests/test_workbench_gen_authoring.gd"

## Real PAINT and static owner receipts. No map or running world needed.
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const PAINT := 62 | (7 << 16)
const DARK := 62 | (6 << 16)
const STUD := Vector2i(120,118)
const PICK := Vector2i(141,119)
const OTHER := Vector2i(190,119)


func exercise() -> bool:
	if not check(ui.actions.invoke("paint.gen_brush"),"Open the brush"): return false
	editor = ui.paint_editor
	brush = editor.gen_brush
	ui.set_camera(0)
	ui._set_view(Vector2.ZERO,Vector2i(330,225))
	for frame: int in 5: await process_frame
	var panel := PackedInt32Array()
	for y: int in range(108,135):
		for x: int in range(84,212):
			panel.append_array([x,y,DARK if Vector2i(x,y)==STUD else PAINT])
	if not check(editor.commit_cells(panel,"Two finishes"),"Build curtain wall") or not await until(idle,"Panel"): return false
	preset("Glass")
	brush.replace_mode.button_pressed = true
	brush.replace_mode.pressed.emit()
	stroke([Vector2i(91,110),Vector2i(110,124),Vector2i(150,117),Vector2i(204,123)],15)
	if not await until(idle,"Sample the first material"): return false
	if not check(brush.has_candidate() and brush.candidate.target==PAINT,"Replace exact finish · "+brush.status.text): return false
	var full: Dictionary = brush.candidate
	brush.protect_mode.pressed.emit()
	stroke([Vector2i(108,110),Vector2i(112,130)],2)
	if not await until(idle,"Protect a diagonal"): return false
	brush.only_mode.pressed.emit()
	stroke([Vector2i(95,120),Vector2i(140,119)],7)
	if not await until(idle,"Only a strip"): return false
	if not check(brush.has_candidate() and brush.candidate.before.size()<full.before.size() and brush.candidate.masked>0,"Trim without filling a hole"): return false
	var picked: Dictionary = brush.candidate
	for i: int in range(0,picked.cells.size(),3):
		var p := Vector2i(picked.cells[i],picked.cells[i+1])
		var at: int = (p.y-full.area.position.y)*full.area.size.x + p.x-full.area.position.x
		if picked.before[i/3]!=PAINT or picked.cells[i+2]!=full.clip.materials[at]:
			return check(false,"Selection must preserve existing mullions and obey exact sampling")
	brush.only_mode.pressed.emit()
	stroke([Vector2i(184,118),Vector2i(191,122)],8)
	if not await until(idle,"Second island"): return false
	if not check(brush.candidate.cells.size()>picked.cells.size(),"Disconnected picks accumulate"): return false
	brush.back.pressed.emit()
	if not await until(idle,"Back one pick"): return false
	if not check(brush.candidate.cells==picked.cells,"Back undoes only the last pick"): return false
	for frame: int in 3: await process_frame
	await capture("play-partial")
	if not check(brush.accept(true),"Keep selected recipe") or not await until(idle,"Keep"): return false
	if not check(await read_cell(STUD)==DARK and await read_cell(OTHER)==PAINT and await read_cell(PICK)!=PAINT,"Other finish and unpicked wall unchanged"): return false
	if not check(editor.undo(),"Undo selection") or not await until(idle,"Undo"): return false
	if not check(not ui.applied.has("gen_regions") and await read_cell(PICK)==PAINT,"Undo restores exact paint and removes ownership"): return false
	if not check(editor.undo(),"Lift the Play panel before hanging the rear one") or not await until(idle,"Remove panel"): return false
	if not check(await read_cell(PICK)==0,"Clear behind Play"): return false
	return await rear(panel)


func rear(panel: PackedInt32Array) -> bool:
	var strata: Node = ui.ensure_strata()
	if not check(strata.set_presentation({"enabled":true,"active":"scripted","parallax_strength":0.0}),"Target a rear layer · "+ui.message): return false
	for frame: int in 4: await process_frame
	if not check(strata.edit_cells("scripted",panel),"Original finished rear panel"): return false
	for frame: int in 3: await process_frame
	preset("Glass")
	brush.replace_mode.button_pressed = true
	brush.replace_mode.pressed.emit()
	stroke([Vector2i(90,115),Vector2i(154,124),Vector2i(204,117)],14)
	if not check(brush.has_candidate() and brush.candidate.target==PAINT,"Rear Replace · "+brush.status.text): return false
	brush.only_mode.pressed.emit()
	stroke([Vector2i(114,118),Vector2i(147,118),Vector2i(166,112)],9)
	if not check(brush.has_candidate() and brush.candidate.spec.has("omit"),"Retain an irregular subset"): return false
	var owner: RefCounted = strata.layer_owner
	var spec: Dictionary = brush.candidate.spec
	brush.compare.button_pressed = false
	brush.compare.pressed.emit()
	for frame: int in 3: await process_frame
	await capture("rear-current")
	if not check(owner.paint_at("scripted",PICK)==PAINT and not brush.accept(true),"Current has no writes"): return false
	brush.compare.button_pressed = true
	brush.compare.pressed.emit()
	for frame: int in 3: await process_frame
	await capture("rear-proposed")
	if not check(brush.accept(true),"Keep rear recipe · "+brush.status.text): return false
	var value: int = owner.paint_at("scripted",PICK)
	if not check(value!=PAINT and value>>16!=0 and owner.paint_at("scripted",STUD)==DARK,"Finished panes do not absorb the stud"): return false
	if not check(strata.undo_layer() and owner.paint_at("scripted",PICK)==PAINT and not Layers.plane(strata._document,"scripted").has("gen_regions"),"Layer Undo restores material and recipe state"): return false
	if not check(strata.redo_layer() and Layers.plane(strata._document,"scripted").gen_regions==[spec],"Layer Redo restores subset"): return false
	var opening := PICK+Vector2i(2,0)
	if not check(strata.edit_cells("scripted",PackedInt32Array([PICK.x,PICK.y,PAINT,opening.x,opening.y,0])),"Manual edit and erasure"): return false
	ui._name.text = "RearPick-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	saved = Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(saved) and ui.save_setup(),"Save layered recipe · "+ui.message): return false
	var generation: int = editor._current().generation
	if not check(ui.load_setup(),"Reopen · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Reopened"): return false
	for frame: int in 4: await process_frame
	owner = strata.layer_owner
	if not check(Layers.plane(strata._document,"scripted").gen_regions==[spec] and not ui.applied.has("gen_regions") and not brush.has_candidate(),"No replay or Play metadata on load"): return false
	if not check(brush.region.item_count==2 and brush.retain.visible,"Rear recipe is reachable"): return false
	brush.choose(1)
	preset("Bond")
	if not check(brush.has_candidate() and brush.candidate.overrides==2,"Preserve manual paint and erasure · "+brush.status.text): return false
	if not check(brush.accept(false),"Bake editable wall"): return false
	if not check(not Layers.plane(strata._document,"scripted").has("gen_regions"),"Keep result detaches the recipe"): return false
	if not check(owner.paint_at("scripted",PICK)==PAINT and owner.paint_at("scripted",opening)==0 and owner.paint_at("scripted",OTHER)==PAINT,"Hand edits and excluded cells remain"): return false
	if not check(strata.undo_layer() and Layers.plane(strata._document,"scripted").gen_regions==[spec],"Undo the detached result"): return false
	if not check(strata.set_presentation({"active":"play"}),"Return to Play for inspection"): return false
	return check(await read_cell(PICK)==0,"Decorative workflow never changed Play")
