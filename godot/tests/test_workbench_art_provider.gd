extends "res://tests/test_workbench_gen_authoring.gd"
## Run only the empty harness and mouse-stroke helper inherited above.
## A loopback server supplies authored parts, never model inference.
const AREA := Rect2i(205,180,96,64)
const MARK := Vector2i(244,205)
const COAT := 260 | (82 << 16)
var studio: Control
var panel: Control
var sheet: Window
var server := TCPServer.new()
var requests := []


func capture(label: String, surface: Viewport = null) -> void:
	await super.capture(label,surface)
	if surface != null and not screenshots.is_empty():
		screenshots[-1].surface = "Art workbench" if surface == ui.art_batches else "Editable proposals"


func idle() -> bool:
	return installed() and not editor.busy() and not editor._current().busy


func settle() -> void:
	for i: int in 6: await process_frame


func choose(query: String) -> bool:
	studio.search.text = query
	studio.search.text_changed.emit(query)
	if not check(studio.palette.item_count>0,"Find "+query): return false
	studio.palette.item_selected.emit(0)
	return true


func pick_area() -> bool:
	editor.select_tool("Select")
	stroke([AREA.position,AREA.end-Vector2i.ONE],1)
	return check(editor.selection==AREA,"Select the 96 × 64 bay with PAINT")


func deliver(variants: Array) -> void:
	var deadline := Time.get_ticks_msec()+10000
	while not server.is_connection_available() and Time.get_ticks_msec()<deadline:
		if sheet.pending==null: return
		await process_frame
	if not server.is_connection_available(): return
	var peer := server.take_connection()
	var data := PackedByteArray()
	while Time.get_ticks_msec()<deadline:
		peer.poll()
		var count := peer.get_available_bytes()
		if count>0:
			var chunk := peer.get_data(count)
			if chunk[0]==OK: data.append_array(chunk[1])
		var request := data.get_string_from_utf8()
		var at := request.find("\r\n\r\n")
		if at>=0:
			var head := request.left(at)
			var length := 0
			for line: String in head.split("\r\n"):
				if line.to_lower().begins_with("content-length:"): length = line.substr(15).strip_edges().to_int()
			if data.size()>=head.to_utf8_buffer().size()+4+length:
				check(head.begins_with("POST /v1/chat/completions "),"Production LM Studio transport reached loopback")
				var payload: Dictionary = JSON.parse_string(request.substr(at+4))
				requests.append(JSON.parse_string(payload.messages[-1].content))
				break
		await process_frame
	var body := JSON.stringify({"model":"loopback / authored fixture","choices":[{"finish_reason":"stop",
		"message":{"content":JSON.stringify({"variants":variants})}}],"usage":{"prompt_tokens":100,"completion_tokens":81}})
	var header := "HTTP/1.1 200 Fixture\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.to_utf8_buffer().size()
	check(peer.put_data((header+body).to_utf8_buffer())==OK,"Return a local fixture")
	for i: int in 4: await process_frame
	peer.disconnect_from_host()


func submit(repair: bool, options: Array) -> bool:
	var count := requests.size()
	if repair: sheet.fix_button.pressed.emit()
	else: sheet.call_button.pressed.emit()
	if not check(sheet.pending!=null,"Send owned parts request · "+sheet.info.text): return false
	await deliver(options)
	if not await until(func() -> bool: return sheet.pending==null,"Review model response"): return false
	print("ART REVIEW ",sheet.info.text)
	return check(requests.size()==count+1,"Exactly one request for this batch")


func bay_pixels() -> PackedInt32Array:
	var out := {}
	if not editor._queue_capture("gen_context",AREA.grow(1)): return PackedInt32Array()
	editor._operation.completion = func(row: Dictionary) -> void: out.merge(row)
	if not await until(func() -> bool: return not out.is_empty(),"Capture bay and border"): return PackedInt32Array()
	return out.materials if out.status=="completed" else PackedInt32Array()


func bounded(before: PackedInt32Array, after: PackedInt32Array, spot: Vector2i, first: Dictionary) -> bool:
	var region := AREA.grow(1)
	if not check(before.size()==region.get_area() and after.size()==before.size(),"Full native context around the repair"): return false
	var delta := 0
	for i: int in before.size():
		if before[i]==after[i]: continue
		var p := region.position+Vector2i(i%region.size.x,i/region.size.x)
		if not Rect2i(AREA.position+Vector2i(32,14),Vector2i(30,23)).has_point(p) or after[i]!=119: return false
		if p.distance_squared_to(spot)<=1 or before[i]==0: return false
		var owner := ""
		for part: String in first.asset.order:
			if part not in first.parts: continue
			for r: Array in first.asset.parts[part]:
				if Rect2i(r[0],r[1],r[2],r[3]).has_point(p-AREA.position): owner = part
		if owner!="mechanism": return false
		delta += 1
	print("ART_REPAIR ",JSON.stringify({"changed":delta,"checked":before.size(),"hand":spot,"source":first.asset.id}))
	return delta>0


func exercise() -> bool:
	editor = ui.paint_editor
	brush = editor.gen_brush
	if not ui.workspace_layout.apply_preset("Studio"): return false
	studio = ui.workspace_layout.studio
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(true)
	ui.set_camera(0)
	ui._set_view(Vector2(144,137),Vector2i(220,148))
	await settle()
	if not pick_area(): return false
	if not choose("62 scored"): return false
	editor.shelf.compare.button_pressed = true
	await settle()
	editor.shelf.next.pressed.emit()
	editor.shelf.area.button_pressed = true
	await settle()
	if not check(editor.paint_value()==(62 | (6<<16)) and editor.procedural_options.secondary==(62 | (7<<16)),"Pair two steel finishes"): return false
	if not check(editor.shelf.clip().size==AREA.size and editor.shelf.clip().at==AREA.position,"Compare on actual selection"): return false
	await capture("01-compare")
	editor.shelf._use(false)
	if not choose("260 glacier"): return false
	editor.select_tool("Rectangle")
	stroke([MARK-Vector2i.ONE,MARK+Vector2i.ONE],1)
	if not await until(idle,"Paint a hand mark") or not check(await read_cell(MARK)==COAT,"Coated high ID through PAINT"): return false
	if not choose("steel plate"): return false
	studio.dropper.button_pressed = true
	studio._pick()
	stroke([MARK,MARK],1)
	if not await until(idle,"Sample the hand mark") or not check(editor.paint_value()==COAT,"Pick exact 16-bit material and coating"): return false
	if not pick_area(): return false
	panel = editor.review
	ui.open_art_batches()
	var tools: Window = ui.art_batches
	await settle()
	if not check(tools.rectangle(tools.fields)==AREA,"Art inherits the PAINT selection on first open"): return false
	for i: int in 4: tools.fields[i].value = [209,188,42,38][i]
	tools.hide()
	ui.open_art_batches()
	await settle()
	if not check(tools.rectangle(tools.fields)==Rect2i(209,188,42,38),"Revealing Art respects a hand-set request"): return false
	for item: Node in tools.workshop.get_parent().get_children():
		if item is Button and item.text=="Fit": item.pressed.emit()
	if not check(tools.rectangle(tools.fields)==AREA,"Fit explicitly recovers the selection"): return false
	if not check(server.listen(0,"127.0.0.1")==OK,"Offline fixture ready"): return false
	tools.current_provider = "LM Studio"
	tools.endpoint.text = "http://127.0.0.1:%d/v1" % server.get_local_port()
	tools.model.text = "fixture/requested"
	tools.tokens.value = 4096
	tools.seconds.value = 10
	tools.protect.button_pressed = true
	for i: int in 4: tools.protected_fields[i].value = [229,194,5,9][i]
	tools.content_scale_factor = 1.5
	tools.size = Vector2i(780,480)
	await settle()
	await capture("02-compact",tools)
	tools.content_scale_factor = 1.0
	tools.size = Vector2i(640,400)
	await settle()
	await capture("02-focus",tools)
	tools.workshop.pressed.emit()
	if not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Open Parts"): return false
	sheet = panel.batch
	if not check(sheet.variants.size()==3 and tools.provider.serial==0,"Offline designs without a model call"): return false
	sheet.switcher.select(sheet.switcher.item_count-3)
	sheet.switcher.item_selected.emit(sheet.switcher.selected)
	sheet.compare_sources()
	var motors: Array = sheet.variants.duplicate(true)
	if not check(motors.size()==3 and motors[0].id=="Relay Fin" and tools.provider.serial==0,"Reusable offline motor sources"): return false
	await settle()
	await capture("02-motors",sheet)
	sheet.engine_choice.select(1)
	sheet.engine_choice.item_selected.emit(1)
	sheet.direction.text = "A brass induction motor with an inspection grille, finned hub and offset lamps"
	sheet.direction.text_changed.emit(sheet.direction.text)
	var before: Dictionary = ui.applied.duplicate(true)
	if not await submit(false,[motors[0].parts,motors[1].parts,motors[2].parts]): return false
	if not check(sheet.variants.size()==3 and sheet.variants[0].run.begins_with("parts-model-v1/"),"Three material proposals"): return false
	var brief: Dictionary = requests[0]
	if not check(brief.locked.size()==1 and brief.current_xywh_id_finish[0][4]==260 and brief.current_xywh_id_finish[0][5]==82,"Brief includes protected region and actual coating"): return false
	var meta: Dictionary = JSON.parse_string(sheet.variants[0].settings)
	if not check(meta.requested_model=="fixture/requested" and meta.returned_model=="loopback / authored fixture" and meta.tokens==4096 and not meta.has("key"),"Receipt tracks settings and deployed model"): return false
	sheet.picks.lines.select(0)
	sheet.picks.mechanism.select(2)
	sheet.picks.signal.select(3)
	sheet._update()
	await settle()
	await capture("03-proposals",sheet)
	var prepared: Dictionary = sheet.mix.duplicate(true)
	sheet.pin.pressed.emit()
	if not check(sheet.source==prepared and sheet.picks.lines.selected==0 and ui.applied==before,"Keep a mix as the next repair source without writing Play"): return false
	if not check(ui.applied==before and sheet.stage(),"No model write · Try in Play"): return false
	if not await until(idle,"Lit preview"): return false
	await settle()
	await capture("04-review")
	if not check(panel.adopt(),"Adopt checked parts · "+panel.status.text) or not await until(idle,"PAINT receipt"): return false
	var first: Dictionary = ui.applied.art_receipts[0].duplicate(true)
	if not check(first.sources.size()==3 and "lines" not in first.parts and await read_cell(MARK)==COAT and await read_cell(Vector2i(230,195))==0,"All editable sources, protected area and hand work kept"): return false
	for key: String in panel._flags: panel._flags[key].button_pressed = key=="mechanism"
	var spot := AREA.position+Vector2i(44,24)
	if not check(editor.begin_deferred_brush(spot,57,1,325),"Hand revision") or not await until(idle,"Paint over the mechanism"): return false
	var prior := await bay_pixels()
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Reopen selection"): return false
	sheet.direction.text = "Replate the grille. Keep all other parts."
	sheet.direction.text_changed.emit(sheet.direction.text)
	var invalid := {"mechanism":[[0,0,96,64,119]]}
	var fix := {"mechanism":[[32,14,30,23,119]]}
	var other := {"mechanism":[[32,14,30,23,114]]}
	if not await submit(true,[invalid,fix,other]): return false
	if not check(requests[-1].source==JSON.parse_string(JSON.stringify(first.asset.parts)) and requests[-1].order==first.asset.order,"Repair brief contains the adopted mix"): return false
	if not check(requests[-1].keys==["mechanism"] and sheet.variants.size()==2 and sheet.last_mode=="repair","Reject overflow, rescue valid repairs"): return false
	await settle()
	await capture("05-repair",sheet)
	if not check(sheet.stage(),"Stage repair") or not await until(idle,"Repair preview"): return false
	if not check(panel.candidate.repair and panel.adopt(),"Bound to exact placed source") or not await until(idle,"Repair receipt"): return false
	var repaired := await bay_pixels()
	if not check(bounded(prior,repaired,spot,first),"Only the selected mechanism changed in the entire bay and rim"): return false
	await settle()
	await capture("05-repaired")
	if not check(await read_cell(spot)==57 and await read_cell(MARK)==COAT and await read_cell(AREA.position+Vector2i(42,21))==119,"Only untouched owned cells changed"): return false
	if not editor.undo() or not await until(idle,"Undo repair"): return false
	if not check(await bay_pixels()==prior,"Undo returns every cell including the manual revision"): return false
	if not check(ui.applied.art_receipts==[first] and await read_cell(spot)==57,"Undo preserves intervening hand mark"): return false
	if not editor.redo() or not await until(idle,"Redo repair"): return false
	var history: Array = ui.applied.art_receipts.duplicate(true)
	if not check(history[1].asset.parent==first.asset.id,"Repair parent"): return false
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Prepare cancellation"): return false
	sheet.call_button.pressed.emit()
	sheet.stop_button.pressed.emit()
	if not check(sheet.pending==null and not tools.provider.active and ui.applied.art_receipts==history,"Stop retires the model request"): return false
	sheet.hide()
	server.stop()
	panel.close()
	studio.show_palette(true)
	await settle()
	var origin: Vector2 = host.camera_origin
	var view: Vector2i = host.current_view_size
	var word_b: int = editor.procedural_options.secondary
	var query: String = studio.search.text
	ui._name.text = "Parts-test-%s" % OS.get_process_id()
	saved = Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	editor.select_tool("Brush")
	editor.selection = Rect2i()
	studio._load_choice(50,false)
	studio._load_choice(2,true)
	studio.search.text = ""
	ui.set_camera(2)
	ui.open_art_batches()
	await settle()
	for i: int in 4: tools.fields[i].value = [209,188,42,38][i]
	var generation: int = editor._current().generation
	if not check(ui.load_setup(),"Load · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Fresh canvas installed"): return false
	await settle()
	await create_timer(0.3).timeout
	if not check(tools.visible and tools.rectangle(tools.fields)==Rect2i(209,188,42,38),
			"Installing a saved selection is not a new Art gesture"): return false
	tools.hide()
	await settle()
	await capture("06-reopened")
	if not check(editor.paint_value()==COAT and editor.procedural_options.secondary==word_b and editor.radius()==1,"Both finishes and fine radius restored"): return false
	if not check(editor.selection==AREA and editor.tool_name()=="Select" and studio.search.text==query,"Selection, tool and query restored"): return false
	if not check(host.current_view_size==view and host.camera_origin.is_equal_approx(origin),"Exact placement view without manually reframing"): return false
	if not check(await bay_pixels()==repaired,"Exact repaired bay after reopening"): return false
	if not check(ui.applied.art_receipts==history and await read_cell(spot)==57 and await read_cell(MARK)==COAT,"Lineage and hand work survived the file"): return false
	ui.open_art_batches()
	await settle()
	if not pick_area() or not check(tools.rectangle(tools.fields)==AREA,"A fresh Select still follows"): return false
	tools.hide()
	panel.open()
	return check(panel._asset()==history[1].asset and panel._locks==history[1].locks,"Return directly to the placed source and locks")
