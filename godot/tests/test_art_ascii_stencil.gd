extends "res://tests/test_art_batch_native.gd"
const ASCII = preload("res://scripts/art_ascii_stencil.gd")
const Decode = preload("res://scripts/art_response_preparation.gd")
func run() -> void:
	var area := Rect2i(0,0,160,80)
	var guard := Rect2i(4,0,1,1)
	var literal := "  X #\r\n "+ " ".repeat(158)+"!"
	var parsed := ASCII.parse(literal,28,area,guard)
	check(parsed.error.is_empty() and parsed.asset.parts.Stencil == [[2,0,1,1,28],[159,1,1,1,28]],"literal spaces, CRLF, selected material and protection")
	check(ASCII.parse(" "+ "X"+" ".repeat(200),28,area,Rect2i()).error.is_empty(),"harmless trailing spaces")
	check(not ASCII.parse(" ".repeat(160)+"X",28,area,Rect2i()).error.is_empty(),"reject overwide ink")
	check(not ASCII.parse("\n".repeat(80)+"X",28,area,Rect2i()).error.is_empty(),"reject overheight ink")
	check(ASCII.parse("\n".repeat(79)+" ".repeat(159)+"X",28,area,Rect2i()).asset.parts.Stencil == [[159,79,1,1,28]],"bottom right cell retained")
	var dense := ASCII.parse(("X ".repeat(80)+"\n").repeat(80),28,area,Rect2i())
	check(dense.error.is_empty() and dense.asset.parts.Stencil.size()==6400,"accept full checkerboard without primitive budget expansion")
	check(not ASCII.parse("X\tX",28,area,Rect2i()).error.is_empty(),"reject tab")
	check(not ASCII.parse("X"+String.chr(27)+"[31m",28,area,Rect2i()).error.is_empty(),"reject ANSI terminal escape")
	check(not ASCII.parse("X"+String.chr(9733),28,area,Rect2i()).error.is_empty(),"reject non-ASCII")
	check(not ASCII.parse("X",0,area,Rect2i()).error.is_empty(),"reject erasure")
	check(ASCII.parse("```ascii\n  X\n```\n",28,area,Rect2i()).asset.parts.Stencil == [[2,0,1,1,28]],"outer fence preserves indentation")
	check(not ASCII.parse("```ascii\nX",28,area,Rect2i()).error.is_empty(),"reject incomplete fence")
	check(Decode.decode("LM Studio",{"choices":[{"message":{"content":literal}}]}).text == literal,"provider decoder preserves exact whitespace")
	check(ASCII.instructions().contains("Return ONLY a literal printable ASCII") and ASCII.instructions().contains("No JSON"),"provider output contract")
	var legacy: Dictionary = parsed.asset.duplicate(true)
	legacy.run = "direct-json/legacy"
	check(not ASCII.Record.asset_ok(legacy),"legacy asset bound remains 128")
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if not await until(installed,"native Workbench ready"): quit(1); return
	var panel = wb._ensure_art_batches()
	art = panel.executor
	wb.open_art_batches()
	panel.input_mode.select(3)
	panel.input_mode.item_selected.emit(3)
	panel.paint_material.select(panel.paint_material.get_item_index(28))
	for i: int in 4: panel.fields[i].value = [0,0,160,80][i]
	panel.protect.button_pressed = true
	for i: int in 4: panel.protected_fields[i].value = [4,0,1,1][i]
	panel.input.text = literal
	# seed an existing native material in a transparent cell and guard
	if not submit([{"shape":"pixels","points":[[1,0],[4,0]],"material":58}]): quit(1); return
	await finish()
	await until(func(): return cell(1,0)==58 and cell(4,0)==58,"native witness presentation catches up")
	var before := [cell(1,0),cell(2,0),cell(4,0),cell(159,1)]
	check(before[0] == 58 and before[2] == 58,"native seeded witnesses")
	panel.draw.pressed.emit()
	var review = wb.paint_editor.review
	if not is_instance_valid(review):
		check(false,"review initialized: "+panel.input_error)
		quit(1); return
	if not await until(func(): return review.has_candidate(),"ASCII native review staged: "+panel.input_error): quit(1); return
	check([cell(1,0),cell(2,0),cell(4,0),cell(159,1)] == before,"preview has no native mutation")
	review.compare.button_pressed = true
	check(review.adopt(),"explicit native Adopt")
	await until(func(): return not wb.paint_editor.busy() and cell(2,0)==28 and cell(159,1)==28,"both actual native ink cells including last column")
	check(cell(1,0)==58 and cell(4,0)==58,"transparent source and guarded source preserved")
	check(wb.paint_editor.undo(),"ordinary native Undo")
	await until(func(): return not wb.paint_editor.busy() and [cell(1,0),cell(2,0),cell(4,0),cell(159,1)] == before,"exact Undo restores native witnesses")
	# Exercise the same response handler used by provider.finished, without external dispatch.
	panel.show()
	panel.input_mode.select(4)
	panel.input_mode.item_selected.emit(4)
	for i: int in 4: panel.fields[i].value = [0,0,160,80][i]
	panel.run_mode = 4
	panel.request_epoch = main.simulation_worker.art_state().epoch
	panel.request_area = area
	panel.request_material = 28
	panel.request_guards = [guard]
	panel.remaining_turns = 1
	panel.provider_finished(panel.provider.serial,literal,{},"")
	print("ASCII_HANDOFF mode=",panel.input_mode.selected," raw_equal=",panel.ascii_text==literal," ui=",JSON.stringify(panel.input.text)," err=",panel.input_error)
	check(panel.input_mode.selected==3 and panel.input.text==literal.replace("\r\n","\n") and panel.ascii_text==literal and panel.remaining_turns==0,"response handoff preserves whitespace and stages nothing automatically")
	check([cell(1,0),cell(2,0),cell(4,0),cell(159,1)] == before,"provider handoff has no native mutation")
	panel.input_mode.select(4)
	panel.input_mode.item_selected.emit(4)
	panel.request_epoch = main.simulation_worker.art_state().epoch
	panel.fields[0].value = 1
	panel.provider_finished(panel.provider.serial,literal,{},"")
	check(panel.input_mode.selected==4 and panel.input_error.contains("settings changed"),"changed request focus rejects response")
	check(ASCII.Record.asset_ok(JSON.parse_string(JSON.stringify(parsed.asset))),"serialized ASCII asset validates")
	check(wb.paint_editor.redo(),"ordinary native Redo")
	await until(func(): return not wb.paint_editor.busy() and cell(2,0)==28 and cell(159,1)==28,"Redo restores native stencil")
	# Persist an actual accepted authored setup, not a proposed image.
	panel.hide()
	wb._name.text = "ASCII-Native-"+str(OS.get_process_id())
	check(wb.save_setup(),"save accepted ASCII native setup")
	var generation: int = wb.paint_editor._current().generation
	check(wb.load_setup(),"reopen accepted ASCII native setup: "+wb.message)
	await until(func(): return installed() and wb.paint_editor._current().generation!=generation,"native reopen completes")
	await until(func(): return cell(2,0)==28 and cell(159,1)==28 and cell(1,0)==58 and cell(4,0)==58,"reopened exact stencil, transparent and guard witnesses")
	print("ASCII_RESULT ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
