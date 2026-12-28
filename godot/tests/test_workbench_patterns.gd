extends "res://tests/test_workbench_session_lifetime.gd"

const Plan = preload("res://scripts/depth/workbench_pattern_plan.gd")
const Batch = preload("res://scripts/depth/workbench_pattern_batch.gd")
const Collection = preload("res://scripts/depth/workbench_pattern_collection.gd")
const LABEL := "Copperlight-print"
const RECIPE := '{"title":"Overhead tram","layer":"scripted","operations":[{"id":"cable","style":"ribbon","a":[54,190],"b":[249,196]},{"id":"beacon","style":"stamp","a":[81,191]},{"id":"beacon","style":"stamp","a":[139,194]}]}'
const ORIGIN := Vector2i(196,145)

func wait_draw() -> void:
	for i: int in 6: await process_frame

func read_tile(point: Vector2i,dims: Vector2i) -> PackedInt32Array:
	var receipt: Dictionary = ui.strata.layer_owner.capture_region("scripted",Rect2i(point,dims))
	return receipt.get("materials",PackedInt32Array())

func cut_tile(at: Vector2i) -> void:
	var p: Vector2 = ui.strata.presenter.layer_to_screen(Vector2(at)+Vector2(0.5,0.5),"scripted")
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ui._world_input(e)

func exercise() -> bool:
	var reopen := "--reopen" in OS.get_cmdline_user_args()
	evidence.append({"operation":"reopen" if reopen else "author","pid":OS.get_process_id()})

	if reopen:
		ui._name.text = LABEL
		evidence.append({"phase":"saved","sha256":FileAccess.get_sha256(Setup._path(LABEL))})

		if not check(ui.load_setup(),"Read layered start · "+str(ui.message)): return false
	else:
		if not check(ui.yard.create("dispatch"),"Load dock"): return false
	if not await until(paused_publication,"Paused at dock"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(34,82),Vector2i(384,264))
	ui.navigator.set_compact(true)
	if not check(ui.open_patterns(),"Open Patterns · "+str(ui.message)): return false
	var panel: Control = ui.patterns
	await wait_draw()
	if not check(panel.active() and ui.strata.active_layer()=="scripted","Live rail"): return false
	var shelf := preload("res://scripts/depth/workbench_pattern_shelf.gd").new()
	var source := '{"format":"cybersand-patterns-v1","patterns":[{"title":"Stock","size":[3,1],"ids":[255,256,317]}]}'
	var wide := shelf._decode(source,false)
	if not check(wide.ok and wide.book.values()[0].ids == PackedInt32Array([255,256,317]),
			"Pattern pack preserves both material bytes"): return false
	if not check(not shelf._decode(source.replace("317","318"),false).ok,
			"A material beyond the catalogue refuses the pack"): return false
	var tile := Collection.get_asset("loft")
	if reopen:
		if not check(panel.assets.size()==11 and panel.assets.back().ids==tile.ids,"Personal shelf reload"): return false
		if not check(read_tile(ORIGIN,tile.size)==tile.ids,"Native readback of exact tile"): return false
		await capture("reopened")
		return check(ui.applied.route_events.size()==4 and ui.applied.actors.size()==6,"Course and actors retained")
	var base := identity()
	var initial: Dictionary = ui.strata.document()
	var pre := read_tile(ORIGIN,tile.size)
	if not check(pre.size()==tile.ids.size(),"Initial native area"): return false
	await capture("before")
	panel.reload_assets("loft")
	cut_tile(ORIGIN)
	await wait_draw()
	if not check(panel.proof.shown and panel.proof.spec.bounds.position==ORIGIN,"Canvas click stages on material plane · "+str(ui.message)): return false
	await capture("preview")
	check(read_tile(ORIGIN,tile.size)==pre and ui.strata.document()==initial,"Review leaves exact native state intact")
	panel.toggle_before()
	check(not panel.proof.shown and not panel.commit(),"Original shows no unreviewed commit")
	panel.toggle_before()
	if not check(panel.commit() and ui.strata.last_edit_receipt.published,"Apply once · "+str(ui.message)): return false
	await wait_draw()
	check(read_tile(ORIGIN,tile.size)==tile.ids,"Every material matches")
	await capture("placed")
	panel.history(false)
	check(read_tile(ORIGIN,tile.size)==pre,"Undo restores native cells")
	panel.history(true)
	check(read_tile(ORIGIN,tile.size)==tile.ids,"Redo")
	panel._tint.button_pressed = true
	panel._show_ink()
	panel.recolour(0)
	if not check(panel.asset().ids!=tile.ids and panel.assets[1].ids==tile.ids,"Remap works on a detached grid"): return false
	if not check(panel.review(Vector2i(228,145),Vector2i(228,145)),"Remapped live preview"): return false
	await wait_draw()
	await capture("remap")
	panel.reset_ink()
	panel._tint.button_pressed = false
	panel._show_ink()
	panel.cancel()

	panel.mode("sample")
	if not panel.review(ORIGIN,ORIGIN+Vector2i(tile.size)-Vector2i.ONE): return false
	panel._name.text = "Lantern works"
	panel.keep()
	if not check(panel.assets.size()==11 and panel.asset().ids==tile.ids,"Native selection into shelf · "+str(ui.message)): return false
	var exported: Dictionary = panel.book.encode(panel.selected)
	check(exported.ok and not panel.book.ingest(exported.text).ok,"Duplicate pack does not overwrite")
	panel.mode("tile")
	var a := Vector2i(250,144)
	var b := Vector2i(298,167)
	var whole := Plan.plan(tile,"tile",a,b,Vector2i(1024,512))
	var l := Plan.plan(tile,"tile",a,Vector2i(298,151),Vector2i(1024,512))
	var r := Plan.plan(tile,"tile",Vector2i(250,152),b,Vector2i(1024,512))
	check(l.ok and r.ok and whole.ok and l.cells+r.cells==whole.cells,"Adjoining fills share the same phase")
	panel.mode("protect")
	if not panel.review(Vector2i(115,180),Vector2i(125,211)): return false
	var patch := read_tile(Vector2i(115,180),Vector2i(11,32))
	if not check(panel.review_text(RECIPE),"Inspect proposals · "+str(ui.message)): return false
	check(panel.proof.spec.masked>0 and panel.proof.spec.operations.size()==3,"Protected inside a three-operation batch")
	evidence.append({"proposed":panel.proof.cells.size()/3,"masked":panel.proof.spec.masked,"overwritten":panel.proof.spec.overwritten})
	await wait_draw()
	await capture("batch")
	var touched := read_tile(Vector2i(54,184),Vector2i(196,40))
	if not check(panel.commit(),"One approved operation · "+str(ui.message)): return false
	check(read_tile(Vector2i(115,180),Vector2i(11,32))==patch,"Protected stays untouched")
	check(read_tile(Vector2i(54,184),Vector2i(196,40))!=touched,"Batch visibly changes the plane")
	panel.history(false)
	check(read_tile(Vector2i(54,184),Vector2i(196,40))==touched,"One Undo restores all three")
	panel.history(true)
	check(not panel.review_text(RECIPE.replace("scripted","play")),"No access to Play through recipe")
	check(not panel.review_text(RECIPE.replace('"title":','"title":"X","title":')),"Duplicate keys refused")
	panel.mode("stamp")
	check(not panel.review(Vector2i(1020,511),Vector2i(1020,511)),"No clipping")
	var p := Vector2i(263,129)
	if not panel.review(p,p): return false
	var point := PackedInt32Array([p.x,p.y,60])
	if not check(ui.strata.edit_cells("scripted",point),"An ordinary manual edit wins"): return false
	check(not panel.commit() and ui.strata.layer_owner.material_at("scripted",p)==60,"Stale review cannot supersede manual paint")
	if not check(panel.exchange.open(panel,"recipe"),"Exchange"): return false
	await wait_draw()
	panel.exchange._example.pressed.emit()
	await wait_draw()
	await capture("exchange",panel.exchange.dialog)
	panel.exchange.action.pressed.emit()
	await wait_draw()
	check(panel.proof.shown and not ui._save_block_reason().is_empty(),"Reviewed draft cannot impersonate saved paint")
	ui.workspace_layout.stop_current_tools()
	check(panel.proof.plane.is_empty(),"Stop clears draft")
	await wait_draw()
	check(identity()==base and physical_tick()==0 and native_tick()==0,"Review and history preserve Play and actor owners")
	panel.close()
	ui._name.text = LABEL
	if not check(ui.save_setup(),"Save all layers · "+str(ui.message)): return false
	if not await until(func() -> bool: return not ui.busy(),"Save complete"): return false
	evidence.append({"phase":"saved","sha256":FileAccess.get_sha256(Setup._path(LABEL))})
	return true
