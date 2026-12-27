extends "res://tests/test_workbench_stockworks.gd"

const BAY := Rect2i(166,172,128,80)
const SPAN := Rect2i(43,420,244,32)

func report_rows() -> void:
	for id: int in 3:
		var a := BAY
		a.position.x += 316*id
		var cells := await sample(a)
		var line := SPAN
		line.position.x += 316*id
		var boards := await sample(line)
		var pine := 0
		for y: int in range(435,447):
			for x: int in range(180,201):
				if at(boards,line,x+316*id,y)==243: pine += 1
		var shield := await sample(Rect2i(49+316*id,185,114,64))
		var row := {"shield":shield.count(131),"tick":native_tick(),"bay":id+1,"oil":cells.count(16),"water":cells.count(3),
			"fire":cells.count(6),"pine":cells.count(243),"char":boards.count(201),"far_pine":pine,
			"fuel":boards.count(16),"boards":boards.count(242)+boards.count(243),"timber_char":boards.count(90)}
		print("KILN ",JSON.stringify(row))
		receipts.append(row)


func place_assemblies() -> bool:
	if not ui.workspace_layout.apply_preset("Studio"): return false
	var editor: Control = ui.paint_editor
	editor.select_tool("Select")
	var panel: Control = editor.review
	ui._set_view(Vector2(56,94),Vector2i(336,196))
	for i: int in 3:
		editor.selection = Rect2i(78+98*i,163,84,58)
		panel.stock.item_selected.emit(4+i)
		if not await until(still,"Sample bay footprint"): return false
		if not check(panel.has_candidate(),"Assembly preview · "+panel.status.text): return false
		if not check(panel.adopt(),"Adopt independent parts"): return false
		if not await until(still,"Assembly painted"): return false
	if not check(ui.applied.art_receipts.size()==3,"Three editable parts receipts"): return false
	for i: int in 8: await process_frame
	await capture("00-assemblies")
	if not check(editor.undo(),"Undo last bay"): return false
	if not await until(still,"Last bay removed"): return false
	if not check(ui.applied.art_receipts.size()==2,"Undo leaves other bays"): return false
	return true


func exercise() -> bool:
	if not await place_assemblies(): return false
	if not check(Maps._install(ui,"kiln",""),"Open the kiln"): return false
	if not await until(func() -> bool: return still() and ui._name.text=="kiln","Kiln Annex installed"): return false
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	await frame_view("01","overview")
	await report_rows()
	if not check(ui.toggle_pause(),"Start firing"): return false
	var frames: Array = [30,105,210,270,330,390,480,640,840]
	if OS.get_environment("CYBERSAND_KILN_MOTION") == "1": frames = range(10,841,10)
	for tick: int in frames:
		if not await until(func() -> bool: return native_tick()>=tick,"Firing"): return false
		await capture("run-%03d"%tick)
	if not check(ui.toggle_pause(),"Pause furnaces"): return false
	if not await until(still,"Inspect"): return false
	await report_rows()
	var hot: Dictionary = receipts[3]
	var gap: Dictionary = receipts[4]
	var wet: Dictionary = receipts[5]
	if not check(hot.shield>0 and hot.oil==0 and gap.oil==receipts[1].oil,"Fired lining and working vs broken feed"): return false
	if not check(hot.fuel==0 and gap.char>0 and wet.fuel==receipts[2].fuel and wet.water>0,"Spread, carbonised face and wet arrest"): return false
	var old: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore"): return false
	if not await until(func() -> bool: return still() and old!=host.last_uploaded_world_generation,"New start"): return false
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([479,220,303,479,221,303]),"Repair kiln shelf"),"Patch with stock"): return false
	if not await until(still,"Apply two-cell repair"): return false
	if not check(ui.toggle_pause(),"Re-fire"): return false
	if not await until(func() -> bool: return native_tick()>=550,"Heat crosses repair"): return false
	if not check(ui.toggle_pause(),"Inspect repair"): return false
	if not await until(still,"Repaired line"): return false
	await frame_view("repaired","overview")
	await report_rows()
	return check(receipts[7].oil==0 and receipts[8].water>0,"Repaired feed fires while the wet control holds")

