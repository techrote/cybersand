extends "res://tests/test_pixelboats_workbench.gd"
## New blank canvas. Compare three offline designs, adopt parts, paint over
## one cell, safely repair the remainder, undo and reopen the exact sources.
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const AREA := Rect2i(155,185,102,74)
var editor: Control
var panel: Control
var sheet: Window

func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var complete := false
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Ready"): complete = await workshop()
	check(complete,"Material batch complete")
	var record := {"checks":checks,"failures":failures,"native":_native_sha256,
		"godot":Engine.get_version_info().hash,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"screenshots":screenshots}
	if not output.is_empty():
		var log_file := FileAccess.open(output.path_join("lifetime.json"),FileAccess.WRITE)
		if log_file: log_file.store_string(JSON.stringify(record,"\t"))
	print("LOCAL_BATCH ",JSON.stringify(record))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func idle() -> bool:
	return installed() and not editor.busy() and host.paused


func observe() -> PackedInt32Array:
	var receipt := {}
	if not check(editor.art_context_capture(AREA,func(r: Dictionary) -> void: receipt.merge(r)).ok,"Inspect material cells"): return PackedInt32Array()
	if not await until(func() -> bool: return not receipt.is_empty(),"Material reply"): return PackedInt32Array()
	return receipt.materials


func workshop() -> bool:
	var initial: int = host.last_uploaded_world_generation
	var start := Setup.fresh(ui.session_policy(),Vector2i(512,512))
	start.edits = [[146,209,9,3,69],[257,227,15,3,69],[202,214,3,5,53]]
	if not ui.apply(start): return false
	if not await until(func() -> bool: return installed() and host.last_uploaded_world_generation!=initial,"Three hand marks"): return false
	if not ui.workspace_layout.apply_preset("Studio"): return false
	editor = ui.paint_editor
	editor.select_tool("Select")
	editor.selection = AREA
	panel = editor.review
	ui._set_view(Vector2(105,156),Vector2i(203,132))
	for i: int in 6: await process_frame
	var before := await observe()
	ui.open_art_batches()
	var tools: Window = ui.art_batches
	tools.focus_selection(AREA)
	tools.protect.button_pressed = true
	for i: int in 4: tools.protected_fields[i].value = [190,208,6,18][i]
	for i: int in 3: await process_frame
	await capture("01-brief",tools)
	if not check(tools.workshop.visible and not tools.workshop.disabled,"Local generation visible from Art"): return false
	tools.workshop.pressed.emit()
	if not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Contact sheet · "+tools.input_error): return false
	sheet = panel.batch
	for kind: int in [1,2]:
		sheet.role.select(kind)
		sheet.palette.select(kind)
		sheet.generate()
		if not check(sheet.variants.size()==3 and sheet.variants[0].parts != sheet.variants[1].parts,"Alternate role"): return false
		await capture("01-"+Foundry.ROLES[kind],sheet)
	sheet.role.select(0)
	sheet.clear_rows.value = 8
	sheet.palette.select(0)
	sheet.seed_picker.value = 875
	sheet.generate()
	if not check(sheet.variants.size()==3 and not sheet.send.disabled,"Three variants · "+sheet.info.text): return false
	var originals: Array = sheet.variants.duplicate(true)
	if not check(originals[0].brief.sockets == [[0,26],[101,42]],"Connected to hand-drawn lines "+str(originals[0].brief.sockets)): return false
	if not check(originals[0].parts != originals[1].parts and originals[1].parts != originals[2].parts,"Distinct editable planes"): return false
	sheet.generate()
	if not check(sheet.variants==originals,"Deterministic output"): return false
	sheet.use_variant(1)
	sheet.picks.mechanism.select(3)
	sheet.picks.signal.select(0)
	sheet.picks.lines.select(1)
	sheet.picks.lines.item_selected.emit(1)
	await capture("02-mix",sheet)
	if not check(sheet.stage(),"Guarded preview · "+sheet.info.text): return false
	if not await until(idle,"Read destination"): return false
	if not check(panel.has_candidate() and panel.candidate.before.size()>300,"Projected cells · "+panel.status.text): return false
	if not check(before==await observe(),"No writes at Stage"): return false
	for i: int in 6: await process_frame
	await capture("03-proposed")
	if not panel.adopt() or not await until(idle,"Accepted"): return false
	if not check(ui.applied.has("art_receipts"),"Material and provenance · "+editor._message): return false
	var record: Dictionary = ui.applied.art_receipts.back()
	if not check(record.sources==originals and "signal" not in record.parts,"Sources retained with selected components"): return false
	var placed := await observe()
	for x: int in range(35,41):
		for y: int in range(23,41):
			if placed[y*102+x]!=0: return check(false,"Protected opening changed")
	if not check(placed[29*102+47]==53 and placed.slice(66*102).count(0)==8*102,"Preserve hand mark and route"): return false
	var body := Foundry.raster(record.asset.parts.mechanism,AREA.size)
	var index := -1
	for i: int in body.size():
		if body[i] and placed[i]==body[i]:
			index = i
			break
	if not check(index>=0,"Find visible mechanism cell"): return false
	var at := AREA.position+Vector2i(index%102,index/102)
	if not editor.begin_deferred_brush(at,57,1,93) or not await until(idle,"Hand repair"): return false
	var manual := await observe()
	for key: String in panel._flags: panel._flags[key].button_pressed = key=="mechanism"
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Repair sheet"): return false
	sheet.palette.select(1)
	sheet.repair()
	if not check(sheet.variants.size()==3 and sheet.variants[0].parts.housing==record.asset.parts.housing,"Repair scope"): return false
	sheet.reject_variant(1)
	if not check(sheet.cards[1].use.disabled and sheet.picks.mechanism.is_item_disabled(2),"Reject held"): return false
	sheet.use_variant(0)
	await capture("04-repair",sheet)
	if not sheet.stage() or not await until(idle,"Compare repair"): return false
	if not check(panel.has_candidate() and panel.candidate.repair and panel.candidate.before.size()>10,"Own matching cells only · "+panel.status.text): return false
	if not panel.adopt() or not await until(idle,"Repair applied"): return false
	var updated := await observe()
	if not check(updated[index]==57 and updated!=manual,"Hand mark kept"): return false
	await capture("04-applied")
	var saved: Array = ui.applied.art_receipts.duplicate(true)
	if not check(saved.size()==2 and saved[1].asset.parent==saved[0].asset.id,"Repair parent retained"): return false
	if not editor.undo() or not await until(idle,"Undo"): return false
	if not check(manual==await observe() and ui.applied.art_receipts==[record],"Undo repair and provenance"): return false
	if not editor.redo() or not await until(idle,"Redo"): return false
	ui._name.text = "workshop-%s" % OS.get_process_id()
	var path := Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	initial = host.last_uploaded_world_generation
	if not ui.load_setup() or not await until(func() -> bool: return idle() and host.last_uploaded_world_generation!=initial,"Reopen"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(saved == ui.applied.art_receipts and updated == await observe(),"Exact cross-file receipt"): return false
	ui._set_view(Vector2(105,156),Vector2i(203,132))
	for i: int in 5: await process_frame
	await capture("05-reopened")
	panel.open()
	editor.selection = AREA
	var supplied := originals.duplicate(true)
	var suffix: String = str(OS.get_process_id())
	for i: int in supplied.size():
		supplied[i].id = "independent-%d" % i
		supplied[i].model = "Fixture · supplied source"
		supplied[i].run = "separate-run-"+suffix
		supplied[i].brief.role = "Field fan"
	panel.import_text(JSON.stringify(supplied))
	if not check(panel._asset().id == "independent-0","Independent source array"): return false
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Imported sheet"): return false
	sheet.compare_sources()
	if not check(sheet.variants==supplied,"Compare all imported source planes in draw order"): return false
	sheet.picks.signal.select(2)
	sheet.picks.signal.item_selected.emit(2)
	if not check(sheet.mix.parts.signal==supplied[1].parts.signal and sheet.mix.parts.mechanism==supplied[0].parts.mechanism,"Rescue individual parts"): return false
	editor.selection = Rect2i(160,185,102,74)
	if not check(not sheet.stage(),"Refuse a moved target"): return false
	sheet.hide()
	return check(updated == await observe(),"Refusal and close preserve cells")
