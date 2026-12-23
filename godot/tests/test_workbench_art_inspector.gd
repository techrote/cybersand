extends "res://tests/test_art_collaboration_session.gd"

# No provider, clipboard or external files. Use ordinary captures, proposals,
# guarded stage execution, native row receipts and PAINT history.
var inspector: Control


func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	current_scene.launch("shared_workbench")
	await scene_changed
	main = current_scene
	wb = main.shared_workbench
	if await until(func() -> bool: return not wb.applied.is_empty() and not wb.busy() and main.pending_microscenario_apply.is_empty(),"ordinary owner ready"):
		panel = wb._ensure_art_batches()
		session = panel.collaboration
		panel.provider.request_started.connect(func(_id: int, _offset: int) -> void: http_requests += 1)
		panel.executor.native_receipt.connect(native_receipt)
		wb.open_art_batches()
		panel.show_collaboration(true)
		panel.focus_selection(Rect2i(0,0,256,192))
		inspector = panel.collaboration_workspace.operation_inspector
		check(await exercise(),"operation inspection finished")
		# Stop invalidates the provider serial even while idle. Count actual
		# requests and the pre-dispatch journal entry instead.
		var audit := FileAccess.get_file_as_string(panel.provider.log_path)
		check(not audit.is_empty() and not audit.contains('"kind":"request"') and http_requests==0 \
			and session.model_request_count==0 and panel.provider.peak_request_preparation_jobs==0,"no provider dispatch")
	print("WB_ART_INSPECTOR ",JSON.stringify({"checks":checks,"failures":failures,"http_requests":http_requests,"receipts":outcomes}))
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _picture(label: String) -> void:
	var directory := OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if directory.is_empty() or DisplayServer.get_name()=="headless": return
	panel.collaboration_workspace.tabs.current_tab = 2
	for frame: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(panel.get_texture().get_image().save_png(directory.path_join(label+".png"))==OK,"rendered review "+label)


func _prepare(operations: Array) -> bool:
	if not await inspect(): return false
	if not check(session.admit_proposal(packet(operations)).ok,"admitted local proposal"): return false
	return await wait_preview()


func exercise() -> bool:
	var owner: Dictionary = session.brief.duplicate(true)
	owner.palette = [58,28]
	owner.allow_destructive = true
	if not check(session.apply_brief(owner),"palette and destructive authority explicit"): return false
	var base := Rect2i(12,12,18,6)
	if not await _prepare([block(12,12,18,6)]): return false
	if not await approve(): return false
	var initial := await observe(base)
	check(initial.materials.count(58)==108,"record actual hard wall landing")
	owner = owner.duplicate(true)
	owner.preserve = [[12,12,18,6]]
	if not check(session.apply_brief(owner),"protected landing"): return false
	if not await inspect(): return false
	var before := source()
	check(session.admit_proposal(packet([block(12,12,18,6,0)])).ok,"protected attempt is inspectable")
	await until(func() -> bool: return not session.preview.active,"protected preview")
	inspector.toggle.button_pressed = true
	var blocked: RefCounted = session.preview.ledger
	check(session.preview_result.conflict_count==108 and blocked.operations[0].blocked==108,
		"host drawer retains every blocked request beyond bounded 32 conflict summary")
	inspector.ordinal.value = 108
	check("protected" in inspector.detail.text and blocked.cell(0,107).point==Vector2i(29,17) \
		and not blocked.cell(0,107).confirmed,"last protected cell maps to native coordinates and gets zero credit")
	session.approve_next()
	check(source()==before and session.running_batch<0,"no write from protected proposal")
	await _picture("01-protected")

	# The first two operations share one material chunk. The third erases
	# part of the first, the fourth reuses one coordinate, and the fifth is
	# unchanged. No final-plane diff alone can account for those events.
	var proposal := [block(41,11,6,4),block(49,11,6,4),block(42,12,2,1,0),block(42,12,1,1),block(42,12,1,1)]
	if not await _prepare(proposal): return false
	var ledger: RefCounted = session.preview.ledger
	if not check(ledger.operations.size()==5 and ledger.operations[1].count==24,"same-material chunk boundaries retained"): return false
	inspector.select(2)
	var cell: Dictionary = ledger.cell(2,0)
	check(cell.original==0 and cell.before==58 and cell.desired==0 and not cell.confirmed \
		and ledger.operations[2].overwritten==2,"distinguish captured original, predicted intermediate and requested overwrite")
	inspector.jump_operation.pressed.emit()
	inspector.jump_cell.pressed.emit()
	check(session.overlay.marker==cell.point and Rect2(main.camera_origin,Vector2(main.current_view_size)).has_point(Vector2(cell.point)) \
		and source()==before,"jump frames real coordinates with no authoring change")
	await _picture("02-preview")
	if not await approve(): return false
	check(ledger.error.is_empty() and ledger.cell(2,0).confirmed and ledger.cell(4,0).confirmed \
		and ledger.operations[4].changed==0 and ledger.operations[4].acknowledged==1,"ordered rows verified including no-op")
	check("Accepted" in inspector.detail.text and "verified" in inspector.summary.text,"historical per-write outcome and stage verification")
	var final_plane := await observe(Rect2i(42,12,2,1))
	check(final_plane.materials==PackedInt32Array([58,0]) and session.receipts.back().changed==51,
		"later overwrite and exact confirmed change count agree")
	check(initial.materials==(await observe(base)).materials,"disjoint edits preserve base")
	await _picture("03-accepted")
	outcomes.append({"ordered_changes":session.receipts.back().changed,"native_rows":ledger.operations[4].acknowledged,
		"last_operation":inspector.summary.text,"base_cells":base.get_area()})

	# A proposal cannot retarget a decorative plane or leak through to Play.
	if not await _prepare([block(76,16,3,2)]): return false
	var strata: Node = wb.ensure_strata()
	check(strata.set_enabled(true) and strata.select_layer("background"),"switch to decorative Background")
	before = source()
	session.approve_next()
	check(session.stale and session.running_batch<0 and before==source() and not panel.executor.active,"Play transaction retired at decorative target")
	check(strata.select_layer("play") and strata.set_enabled(false),"return to Play")
	session.approve_next()
	check(session.running_batch<0 and before==source(),"return to Play does not reinstate old approval")

	if not await _prepare([block(20,50,200,100)]): return false
	stop_after_receipt = true
	session.approve_next()
	if not await until(settled,"stopped prefix settled"): return false
	var partial: RefCounted = session.preview.ledger
	var count: int = partial.operations[0].acknowledged
	if not check(count>0 and count<20000 and count==session.receipts.back().changed,"only actual stopped prefix is credited"): return false
	check(partial.cell(0,count-1).confirmed and not partial.cell(0,count).confirmed,"exact first unaccepted request")
	inspector.ordinal.value = count+1
	check(inspector.jump_cell.disabled and "no write credited" in inspector.detail.text and session.stale,"stale suffix cannot jump or acquire credit")
	before = source()
	session.approve_next()
	check(source()==before and session.running_batch<0,"no implicit retry from retained rows")
	outcomes.append({"requested":20000,"acknowledged":count,"next":str(partial.cell(0,count).point)})
	await _picture("04-stopped")
	var area := Rect2i(20,50,200,100)
	check((await observe(area)).materials.count(58)==count,"native readback proves prefix")
	check(wb.paint_editor.undo(),"ordinary shared Undo admitted")
	await until(settled,"Undo completes")
	check((await observe(area)).materials.count(0)==20000 and partial.cell(0,0).confirmed,
		"Undo restores area and leaves historical evidence distinct")
	check(wb.paint_editor.redo(),"ordinary shared Redo admitted")
	await until(settled,"Redo completes")
	check((await observe(area)).materials.count(58)==count and (await observe(base)).materials==initial.materials,
		"Redo restores only acknowledged prefix and preserved base")
	return true
