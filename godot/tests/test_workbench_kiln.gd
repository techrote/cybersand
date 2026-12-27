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


func try_repairs(editor: Control, panel: Control) -> bool:
	# Identical welders, then a paired sluice. Omit only Link on the second.
	for i: int in 3:
		editor.selection = Rect2i(78+98*i,100,84,56)
		panel.stock.item_selected.emit(8 if i==2 else 7)
		if not await until(still,"Sample repair footprint"): return false
		if not check(panel.has_candidate(),"Repair preview · "+panel.status.text): return false
		if i==1:
			panel._flags.link.button_pressed = false
			if not check(panel.preview(),"Preview disconnected bank"): return false
			if not await until(still,"Resample without links"): return false
		if not check(panel.adopt(),"Install repair parts"): return false
		if not await until(still,"Use repair station"): return false
	panel.close()
	ui._set_view(Vector2(67,46),Vector2i(308,177))
	for frame: int in 8: await process_frame
	await capture("00-cold")
	if not check(ui.toggle_pause(),"Run repair benches"): return false
	if not await until(func() -> bool: return native_tick()>=330,"Heat the rail"): return false
	if not check(ui.toggle_pause(),"Inspect joints"): return false
	if not await until(still,"Read repairs"): return false
	await capture("00-welded")
	var hot := await sample(Rect2i(78,100,84,56))
	var cold := await sample(Rect2i(176,100,84,56))
	var drain := Rect2i(274,100,84,56)
	var seats := await sample(drain)
	var left := await sample(Rect2i(276,130,39,24))
	var right := await sample(Rect2i(317,130,39,24))
	print("REPAIR ",[hot.count(235),cold.count(235),hot.count(62)-cold.count(62),left.count(3),right.count(3),at(seats,drain,295,128),at(seats,drain,337,127)])
	return check(hot.count(235)==0 and cold.count(235)==24 and hot.count(62)==cold.count(62)+24,"One grain per welded joint, missing links stay cold") \
		and check(left.count(3)==0 and right.count(3)>0 and at(seats,drain,295,128)==31 and at(seats,drain,337,127)==307,"One-cell seat seals, torn sluice leaks")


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
	return await try_repairs(editor,panel)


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
	var nav: Control = ui.navigator
	if not check(nav.restore_button.is_visible_in_tree() and nav._isolate.text == "Show tools","Reset and tool recovery have distinct buttons"): return false
	var origin: Vector2 = host.camera_origin
	var extent: Vector2i = host.current_view_size
	nav.restore_button.pressed.emit()
	if not await until(func() -> bool: return still() and old!=host.last_uploaded_world_generation,"New start"): return false
	if not check(native_tick()==0 and host.paused,"Reset the simulation clock and pause"): return false
	if not check(host.current_view_size==extent and host.camera_origin.is_equal_approx(origin),"Restore keeps comparison framing"): return false
	await capture("reset-overview")
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([479,220,303,479,221,303]),"Repair kiln shelf"),"Patch with stock"): return false
	if not await until(still,"Apply two-cell repair"): return false
	if not check(ui.toggle_pause(),"Re-fire"): return false
	if not await until(func() -> bool: return native_tick()>=550,"Heat crosses repair"): return false
	if not check(ui.toggle_pause(),"Inspect repair"): return false
	if not await until(still,"Repaired line"): return false
	await capture("repaired-overview")
	await report_rows()
	return check(receipts[7].oil==0 and receipts[8].water>0,"Repaired feed fires while the wet control holds")
