extends "res://tests/test_workbench_stockworks.gd"
## Stamp four assemblies through Parts + Art. Leave one seal and one backup
## layer out of the lower row. Both controls use the same camera and clock.
const Kit = preload("res://scripts/workbench_stock_parts.gd")
const Source = preload("res://scripts/workbench_art_record.gd")
const KINDS := ["Lab vat","Brine lock","Heat dump","Strip relay"]
const ROWS := ["Lab vat","Brine lock","Heat dump","Lab vat","Strip relay","Heat dump"]


func bay(i: int) -> Rect2i:
	return Rect2i(70+(i%3)*94,96+floori(i/3.0)*66,84,54)


func look(name_: String) -> void:
	ui._set_view(Vector2(57,73),Vector2i(304,174))
	for i: int in 8: await process_frame
	await capture(name_)


func observe() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i: int in ROWS.size():
		var area := bay(i)
		var stock := await sample(area)
		if stock.is_empty(): return []
		var by_id := {}
		for paint: int in stock:
			var id := CyberMaterialFinish.material_of(paint)
			by_id[id] = by_id.get(id,0)+1
		# The deck is two cells tall. Count occupied cells in the basin
		# for presentation, while the actual mass stays with the solver.
		var below := stock.slice(area.size.x*((area.size.y>>1)+2))
		var row := {"part":ROWS[i],"slot":i,"tick":native_tick(),"stock":by_id,
			"brine":below.count(24),"water":below.count(3),"lava":below.count(8),
			"shell":stock.count(CyberMaterialFinish.value(311,92)),
			"film":stock.count(CyberMaterialFinish.value(310,90))}
		result.append(row)
		receipts.append(row)
	return result


func dab(id: int, dx: int, dy: int, reason: String) -> bool:
	var relay := bay(4).get_center()
	if not check(ui.paint_editor.commit_cells(PackedInt32Array([relay.x+dx,relay.y+dy,id]),reason),reason): return false
	return await until(still,"Paint acknowledged")


func inspect_at(frame: int) -> Array[Dictionary]:
	if not check(ui.toggle_pause(),"Play"): return []
	if not await until(func() -> bool: return native_tick()>=frame,"Reach %d"%frame): return []
	if not check(ui.toggle_pause(),"Pause") or not await until(still,"Paused"): return []
	await look("02-%03d"%frame)
	return await observe()


func exercise() -> bool:
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" \
		and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	for size: Vector2i in [Vector2i(36,24),Vector2i(49,29),Vector2i(128,128)]:
		for kind: String in KINDS:
			if not check(Source.asset_ok(Kit.make(kind,size)),kind+" valid bounds"): return false
	if not ui.workspace_layout.apply_preset("Studio"): return false
	var editor: Control = ui.paint_editor
	editor.select_tool("Select")
	var panel: Control = editor.review
	ui._set_view(Vector2(57,73),Vector2i(304,174))
	for i: int in ROWS.size():
		editor.selection = bay(i)
		var option := -1
		for n: int in panel.stock.item_count:
			if panel.stock.get_item_text(n)==ROWS[i]: option = n
		if not check(option>=0,"Build menu includes "+ROWS[i]): return false
		panel.stock.item_selected.emit(option)
		if not await until(still,"Preview footprint"): return false
		if not check(panel.has_candidate(),"Kit proposal "+panel.status.text): return false
		if i==3 or i==5:
			panel._flags["seal" if i==3 else "spare"].button_pressed = false
			if not check(panel.preview(),"Omit component"): return false
			if not await until(still,"Preview fault"): return false
		if i==3: await look("00-part")
		if not check(panel.adopt(),"Adopt assembly "+panel.status.text): return false
		if not await until(still,"Wait for assembly"): return false
	panel.close()
	if not check(editor.undo(),"Undo assembly") or not await until(still,"Remove spill control"): return false
	if not check(ui.applied.art_receipts.size()==5,"Retain siblings"): return false
	if not check(editor.redo(),"Redo assembly") or not await until(still,"Restore spill control"): return false
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	if not check(ui.applied.art_receipts.size()==6,"Retain assembly components"): return false
	await look("01-ready")
	var cold := await observe()
	if cold.is_empty(): return false
	if not check(cold[0].shell>0 and cold[0].film>0 \
		and cold[0].shell==cold[3].shell and cold[0].film==cold[3].film,"Coated blast windows and concrete"): return false
	if not check(cold[4].stock.get(314,0)==6 and cold[4].stock.get(317,0)==17,"Separate jacket and bared ends"): return false
	if not check(cold[2].stock.get(312,0)==2*cold[5].stock.get(312,-1),"Independent lining"): return false
	var warm := await inspect_at(65)
	if warm.is_empty(): return false
	if not check(warm[4].stock.get(314,0)==0 \
		and warm[4].stock.get(317,0)==cold[4].stock[317]+cold[4].stock[314],"Heat exposes bare core"): return false
	if not await dab(34,-13,0,"Spark the red terminal"): return false
	var live := await inspect_at(116)
	if live.is_empty(): return false
	if not await dab(3,-8,1,"Splash one live lead"): return false
	var open := await inspect_at(176)
	if open.is_empty(): return false
	if not check(open[4].stock.get(317,0)<live[4].stock.get(317,0) and open[4].stock.get(235,0)>0,"Water burns out a live core"): return false
	if not check(open[1].stock.get(106,0)>0 and open[1].water>open[1].brine*2,"Brine forms a salt plug while fresh water passes"): return false
	if not check(open[2].lava==0 and open[5].lava>0,"Single lining spills into bath first"): return false
	var late := await inspect_at(340)
	if late.is_empty(): return false
	if not check(late[2].lava>0,"Second lining gives way"): return false
	var acid: int = cold[0].stock.get(12,0)
	if not check(acid>0 and acid==cold[3].stock.get(12,0),"Equal initial acid charges"): return false
	if not check(late[0].stock.get(12,0)==acid and late[0].shell==cold[0].shell,"Continuous Chemical Glass holds"): return false
	return check(late[3].shell<cold[3].shell and late[3].stock.get(12,0)<acid,"Leaking control eats through the floor")
