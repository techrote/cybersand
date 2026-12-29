extends "res://tests/test_workbench_dispatch.gd"

# Run the writer and --reopen reader in separate desktop processes sharing
# one empty evaluator profile. Material readbacks occur only while paused.
const NAME := "Evening-mail"
const ORDER := "Deliver at dusk · W"
const COLUMN := Rect2i(470,156,72,244)
const STAMP := Vector2i(510,199)
const MARKER := "user://mail-witness.json"


func column(label: String) -> Dictionary:
	if not await until(func() -> bool: return paused_publication() and not ui.paint_editor.art_context_state().busy,"Material fence"): return {}
	var receipt := {}
	var request: Dictionary = ui.paint_editor.art_context_capture(COLUMN,func(row: Dictionary) -> void: receipt.merge(row))
	if not check(request.ok,"Request material receipt · "+label+" / "+str(request.get("error",""))): return {}
	if not await until(func() -> bool: return not receipt.is_empty(),label): return {}
	var cells: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	if not check(receipt.status=="completed" and receipt.source.tick==native_tick() and cells.size()==COLUMN.get_area(),
			"Bounded paused column · "+label): return {}
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(cells.to_byte_array())
	var result := {"label":label,"tick":native_tick(),"digest":hash.finish().hex_encode(),
		"water":cells.count(Setup.WATER),"sand":cells.count(2),"low":cells.slice(130*COLUMN.size.x).count(2)}
	evidence.append(result)
	print("MAIL ",result)
	return result


func open_map(id: String) -> bool:
	if not ui.playbook.visible and not ui.open_playbook(): return false
	var old := identity()
	if not check(ui.playbook.select_map(id) and ui.playbook.launch() and ui.yard._prompt.visible,"Offer "+id): return false
	ui.yard._prompt.hide()
	ui.yard._prompt.confirmed.emit()
	return await until(func() -> bool: return paused_publication() and identity().generation!=old.generation,"Installed "+id)


func drive() -> bool:
	var owner := identity()
	ui.workspace_layout.open_scene(true)
	ui.set_camera(0)
	ui._set_view(Vector2(Port.EAST.position),Port.EAST.size)
	if not check(ui.pilot_id()==4 and ui.applied.route_events[1].label==ORDER and ui.toggle_pause(),"Drive from Wisp"): return false
	if not await wait_stage(1,220): return false
	var board: Dictionary = ui.route.receipts[0]
	if not check(board.evidence.bearing_steps==10 and board.evidence.slide<=1 and ui.pilot_id()==3,"Boarded and transferred"): return false
	if not await advance("Helm",6): return false
	key(KEY_W,true)
	var delivered := await wait_stage(2,320)
	key(KEY_W,false)
	if not delivered or not await until(paused_publication,"Arrival"): return false
	var carry: Dictionary = ui.route.receipts[1]
	await capture("delivery")
	return check(identity()==owner and carry.label==ORDER and carry.evidence.coverage>=0.85 and carry.evidence.travel>=8.0 \
		and carry.evidence.bearing_steps>=24 and ui.pilot_id()==3,"Both roots travelled with physical bearing")


func trial() -> bool:
	var command := preload("res://scripts/workbench_test_play.gd")._process_args("play.log")
	if not check(command.has("--path")==OS.has_feature("editor") and command[-1]=="play.log","Project arguments match the executable"): return false
	var before: Dictionary = ui.applied.duplicate(true)
	var owner := identity()
	var guest: Node = ui.test_play
	if not check(guest.request(),"Start isolated Test Play · "+ui.message): return false
	if not await until(func() -> bool: return not guest.running() or not guest._receipt().is_empty(),"Guest admitted"): return false
	if guest.running():
		await create_timer(2.8,true,false,true).timeout
		guest._stop_guest()
	if not await until(func() -> bool: return not guest.running(),"Guest returned"): return false
	var result: Dictionary = guest.last_result
	evidence.append({"test_play":result})
	print("MAIL_TRIAL ",result)
	return check(result.get("ok",false) and result.cleaned and result.start_pilot==4 and result.ticks>0 \
		and result.pid!=OS.get_process_id() and ui.applied==before and identity()==owner and ui.pilot_id()==4 \
		and ui.route.progress==0 and ui.route.receipts.is_empty() and native_tick()==0 and physical_tick()==0,"Test returned to untouched editor")


func writer() -> bool:
	if not check(not FileAccess.file_exists(saved_path),"Fresh profile") or not await open_map("airmail"): return false
	if not check(ui.paint(STAMP,2),"Paint Sand") or not await until(paused_publication,"Paint settled"): return false
	var initial := await column("initial")
	if not check(initial.get("sand",0)>0 and initial.water>0 and initial.low==0,"Sand above live water"): return false
	if not ui.route.design(): return false
	await process_frame
	await process_frame
	var designer: Control = ui.scene_composer.designer
	designer.select_event(1)
	var original: Array = ui.applied.route_events[1].region.duplicate()
	designer.label_field.text = ORDER
	designer._nudge(Vector2i.RIGHT)
	if not check(designer.submit() and ui.applied.route_events[1].region[0]>original[0],"Apply changed Carry label and zone"): return false
	await capture("author")
	ui._name.text = NAME
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	var doc: Dictionary = ui.applied.duplicate(true)
	var hash := FileAccess.get_sha256(saved_path)
	if not await trial(): return false
	if not check((await column("after-trial")).digest==initial.digest,"Editor pixels untouched"): return false
	if not await drive(): return false
	var moved := await column("arrival")
	if not check(moved.water>0 and moved.low>0 and moved.sand==initial.sand and moved.digest!=initial.digest,
			"Painted sand fell into the basin during actual carriage"): return false
	var old := identity()
	if not check(ui.restore_start(),"Restore") or not await until(func() -> bool:
			return paused_publication() and identity().generation!=old.generation,"New owner"): return false
	if not check(ui.applied==doc and ui.route.progress==0 and ui.route.receipts.is_empty() and ui._name.text==NAME \
			and ui.pilot_id()==4 and native_tick()==0 and physical_tick()==0 and FileAccess.get_sha256(saved_path)==hash,
			"Original editor, named start, first pilot and pristine clocks"): return false
	if not check((await column("restored")).digest==initial.digest,"Original sand and water returned"): return false
	await capture("restored")
	var f := FileAccess.open(MARKER,FileAccess.WRITE)
	f.store_string(JSON.stringify({"pid":OS.get_process_id(),"hash":hash,"column":initial.digest,"zone":doc.route_events[1].region}))
	f.close()
	return true


func reader() -> bool:
	var proof: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MARKER))
	if not check(proof.pid!=OS.get_process_id() and FileAccess.get_sha256(saved_path)==proof.hash,"Unchanged file in fresh process"): return false
	var book: Window = ui.playbook
	book.saved.button_pressed = true
	book.search.text = "evening"
	book.search.text_changed.emit(book.search.text)
	if not check(book.results.item_count==1 and book.selected==NAME,"Search named starts"): return false
	await capture("starts",book)
	var old := identity()
	if not check(book.launch() and book._confirm.visible,"Confirm before replacing"): return false
	book._confirm.hide()
	book._confirm.canceled.emit()
	if not await until(func() -> bool: return book.visible,"Return to list"): return false
	if not check(identity()==old and book.launch(),"Cancel preserves the current map"): return false
	book._confirm.hide()
	book._confirm.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and identity().generation!=old.generation,"Open saved start"): return false
	var saved: Dictionary = Setup.read_named(NAME)
	if not check(saved.get("setup",{})==ui.applied and PackedFloat64Array(ui.applied.route_events[1].region)==PackedFloat64Array(proof.zone) and ui._name.text==NAME \
			and ui.route.progress==0 and ui.pilot_id()==4 and physical_tick()==0 and native_tick()==0,"Reopened edited start"): return false
	if not check((await column("reopened")).digest==proof.column,"Exact material column") or not await drive(): return false
	if not await open_map("relay"): return false
	if not check(ui.pilot_id()==2 and ui.toggle_pause(),"Existing Harbour Relay opens"): return false
	if not await advance("Relay live",36): return false
	if not ui.toggle_pause() or not await until(paused_publication,"Paused Relay"): return false
	return check(native_tick()>0 and FileAccess.get_sha256(saved_path)==proof.hash,"New map plays, existing file intact")


func exercise() -> bool:
	saved_path = Setup._path(NAME)
	if not await until(func() -> bool: return paused_publication() and is_instance_valid(ui.playbook) and ui.playbook.visible,"Playbook ready"): return false
	if "--reopen" in OS.get_cmdline_user_args(): return await reader()
	return await writer()
