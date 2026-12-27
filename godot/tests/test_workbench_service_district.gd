extends "res://tests/test_workbench_session_lifetime.gd"

## Ordinary Workbench, PAINT and Rapier. Input is scripted and positions are
## observed on the active body. A finish marker does not prove the return.
const Exemplar = preload("res://scripts/workbench_exemplar_maps.gd")
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Deck := Rect2i(424,344,409,56)
var editor: Control
var gen: Control


func readback(area: Rect2i) -> PackedInt32Array:
	var receipt := {}
	if not check(editor.art_context_capture(area,func(row: Dictionary) -> void: receipt.merge(row)).ok,"Capture Play"): return PackedInt32Array()
	if not await until(func() -> bool: return not receipt.is_empty(),"Play readback"): return PackedInt32Array()
	if not check(receipt.status == "completed","Complete Play readback"): return PackedInt32Array()
	return receipt.materials


func ready() -> bool:
	return paused_publication() and not editor.busy() and not gen._pending


func stroke(points: Array, button := MOUSE_BUTTON_LEFT) -> void:
	var mapping: Transform2D = host.workbench_presentation_frame.camera_mapping
	var local: Transform2D = host._world_view_screen_transform().affine_inverse()*mapping
	for i: int in points.size():
		var event: InputEventMouse
		if i == 0 or i == points.size()-1:
			event = InputEventMouseButton.new()
			event.button_index = button
			event.pressed = i==0
		else:
			event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = local*(Vector2(points[i])+Vector2(0.5,0.5))
		ui._world_input(event)


func brush_input() -> bool:
	gen.recipe.select(1)
	gen.recipe.item_selected.emit(1)
	ui._brush.value = 9
	var before: Dictionary = ui.applied.duplicate(true)
	stroke([Vector2i(524,303),Vector2i(531,313)],MOUSE_BUTTON_RIGHT)
	stroke([Vector2i(471,278),Vector2i(527,309),Vector2i(571,277)])
	if not await until(ready,"Irregular mask readback"): return false
	if not check(gen.candidate.get("ok",false),"Brush preview · "+gen.status.text): return false
	print("SALTLINE stroke ",gen.candidate.spec.path," locks ",gen.candidate.spec.locks," delta ",ui.applied.keys().filter(func(key: String) -> bool: return ui.applied[key] != before[key]))
	if not check(gen.candidate.spec.locks.size()==1 and gen.candidate.spec.path.size()==3 and ui.applied == before,"Stroke and right-drag lock"): return false
	await process_frame
	await process_frame
	await capture("saltline-bond")
	if not check(gen.accept(false),"Paint ordinary result") or not await until(ready,"Bond accepted"): return false
	var values := await readback(Rect2i(527,308,13,2))
	if not check(values[0]==0 and values[10]!=0 and ui.applied.gen_regions == before.gen_regions,"Protected hole inside an editable repair"): return false
	if not check(editor.undo(),"Undo applied repair") or not await until(ready,"Undo complete"): return false
	return check(ui.applied == before,"No recipe retained for Paint result")


func revise() -> bool:
	var pristine: Dictionary = ui.applied.duplicate(true)
	var original := await readback(Deck)
	gen.choose(1)
	gen.reroll.pressed.emit()
	if not await until(ready,"Preview readback"): return false
	if not check(gen.candidate.get("ok",false) and pristine == ui.applied,"Proposal only · "+gen.status.text): return false
	if not check(gen.candidate.pins == [Vector2i(434,385),Vector2i(820,369)],"Two fixed doors"): return false
	var planned: PackedInt32Array = gen.candidate.cells.duplicate()
	print("SALTLINE proposal ",gen.status.text," pins ",gen.candidate.pins)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		if not check(editor._overlay.true_preview.active(),"World shaders show the proposed changes"): return false
	await capture("saltline-proposal")
	gen.compare.button_pressed = false
	await process_frame
	await capture("saltline-current")
	gen.cancel()
	if not check(await readback(Deck) == original and ui.applied == pristine,"Cancel preserves Play"): return false
	gen.choose(1)
	gen.reroll.pressed.emit()
	if not await until(ready,"Repeated preview"): return false
	if not check(gen.candidate.cells == planned,"Same seed, same proposal"): return false
	if not check(gen.accept(true),"Retain recipe"): return false
	if not await until(ready,"Await acceptance"): return false
	if not check(ui.applied.gen_regions[0].seed == 18 and ui.applied.gen_regions[1] == pristine.gen_regions[1],"Only revised seed advances · "+ui.message): return false
	var changed := await readback(Deck)
	if not check(original != changed and changed[Patch._index(Vector2i(623,372),Deck)] == 77,"Changed deck keeps protected cyan plate"): return false
	if not check(editor.undo(),"Undo proposal") or not await until(ready,"Undo receipt"): return false
	if not check(ui.applied == pristine and await readback(Deck) == original,"Undo restores seed and exact Play"): return false
	if not check(editor.redo(),"Redo proposal") or not await until(ready,"Redo receipt"): return false
	if not check(ui.applied.gen_regions[0].seed == 18 and await readback(Deck) == changed,"Redo restores accepted content and seed"): return false
	gen.choose(1)
	gen.reroll.pressed.emit()
	if not await until(ready,"Stale preview"): return false
	if not check(editor.commit_cells(PackedInt32Array([517,357,57]),"Blocking beam"),"Manual edit"): return false
	if not await until(ready,"Manual receipt"): return false
	if not check(not gen.accept(true),"Stale proposal cannot overwrite the manual edit"): return false
	var blocked: Dictionary = ui.applied.duplicate(true)
	gen.choose(1)
	gen.reroll.pressed.emit()
	if not await until(ready,"Check obstruction"): return false
	print("SALTLINE bad seam ",gen.status.text)
	if not check(gen.candidate.get("conflict") == Vector2i(517,357) and blocked == ui.applied,"Refuse obstructed doorway"): return false
	gen.cancel()
	if not check(editor.undo(),"Remove beam") or not await until(ready,"Beam removed"): return false
	return true


func reopen() -> bool:
	var before: Dictionary = ui.applied.duplicate(true)
	var deck := await readback(Deck)
	var art: Dictionary = ui.strata.layer_owner.capture_region("scripted",Rect2i(228,188,88,56))
	if not check(art.get("ok",false) and art.materials.count(77)>0,"Scripted turbine retained"): return false
	var name := "Saltline-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	var path := Setup._path(name)
	ui._name.text = name
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save start · "+ui.message): return false
	var old: int = identity().generation
	if not check(ui.load_setup(),"Reopen · "+ui.message): return false
	if not await until(func() -> bool: return ready() and identity().generation != old,"Read accepted start"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(before.gen_regions == ui.applied.gen_regions and before.edits == ui.applied.edits and deck == await readback(Deck),"No reseed or replay on open"): return false
	var after: Dictionary = ui.strata.layer_owner.capture_region("scripted",Rect2i(228,188,88,56))
	if not check(art.materials == after.materials,"Agent panel unchanged across save and reopen"): return false
	print("SALTLINE restored ",before.gen_regions[0].seed,"  turbine pixels ",art.materials.size()-art.materials.count(0))
	return true


func cross(direction: Key, target: int) -> bool:
	var start := physical_tick()
	var last := start
	key(direction,true)
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while physical_tick()-start < 1700 and Time.get_ticks_msec()<deadline:
		if ui.route.progress == target or host.paused or not host._workbench_frame_error.is_empty(): break
		if physical_tick()-last >= 180:
			print("SALTLINE moving ",physical_tick()," ",ui.body_state(1).get("position"))
			last = physical_tick()
		await process_frame
	key(direction,false)
	var p: Vector2 = ui.body_state(1).position
	print("SALTLINE stop ",target," ",physical_tick()," ",p," ",ui.route.progress," ",host._workbench_frame_error)
	await capture("saltline-east" if target == 1 else "saltline-west")
	return check(ui.route.progress == target and (p.x >= 1100 if target==1 else p.x <= 190) and p.y > 300 and p.y < 390,"Ground crossing "+str(target))


func exercise() -> bool:
	root.size = Vector2i(1440,900)
	if not await until(paused_publication,"Start"): return false
	if is_instance_valid(ui.playbook): ui.playbook.hide()
	var old: int = identity().generation
	if not check(Exemplar._install(ui,"district",""),"Open Saltline · "+ui.message): return false
	if not await until(func() -> bool: return paused_publication() and identity().generation != old and ui._name.text == "district","Map ready"): return false
	editor = ui.paint_editor
	if not check(ui.actions.invoke("paint.gen_brush"),"Enter GEN from Commands"): return false
	gen = editor.gen_brush
	await process_frame
	await process_frame
	if not check(is_instance_valid(gen) and gen.is_visible_in_tree() and gen.region.item_count == 3,"Two retained strokes in Studio"): return false
	ui._set_view(Vector2(382,233),Vector2i(488,274))
	for frame: int in 4: await process_frame
	if not await brush_input() or not await revise() or not await reopen(): return false
	ui.set_camera(2)
	for frame: int in 4: await process_frame
	await capture("saltline-overview")
	editor.select_tool("Brush")
	ui._set_view(Vector2(0,140),Vector2i(512,288))
	ui.set_camera(1)
	if not check(ui.pilot_id() == 1 and ui.toggle_pause(),"Drive across"): return false
	if not await advance("Ground",12): return false
	if not await cross(KEY_D,1): return false
	if host.paused and not ui.toggle_pause(): return false
	if not await advance("Turn",6): return false
	return await cross(KEY_A,2)
