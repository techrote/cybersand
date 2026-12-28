extends "res://tests/test_workbench_queue_authoring.gd"
## A fresh profile can reopen an authored layered document with no queue,
## derive another proposal, repaint and reopen it without the original jobs.
const START := "res://data/parts/Workshop.cysstrat"
const PIN := Vector2i(254,90)
const COATED := 260 | (82 << 16)


func reload_start() -> bool:
	var previous: int = editor._current().generation
	if not check(ui.load_setup(),"Open Workshop · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=previous,"Reinstall Workshop"): return false
	await settle()
	panel = editor.review
	if not panel.visible: panel.open()
	await settle()
	return true


func exercise() -> bool:
	editor = ui.paint_editor
	if not ui.workspace_layout.apply_preset("Studio"): return false
	studio = ui.workspace_layout.studio
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(false)
	ui._name.text = "Joint-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	saved = Setup._path(ui._name.text)
	if FileAccess.file_exists(saved):
		saved = ""
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Setup.DIRECTORY))
	var copy := FileAccess.open(saved,FileAccess.WRITE)
	if copy==null: return false
	copy.store_buffer(FileAccess.get_file_as_bytes(START))
	copy.close()
	if not await reload_start(): return false
	var history: Array = panel.receipts().duplicate(true)
	if not check(history.size()==8 and editor.selection==Rect2i(184,204,73,57),"Join and placement context"): return false
	var a: Dictionary = JSON.parse_string(history[5].asset.settings)
	var b: Dictionary = JSON.parse_string(history[6].asset.settings)
	var c: Dictionary = JSON.parse_string(history[7].asset.settings)
	if not check(a.origins.frame.id=="wb-hoist-2-astra-02" and a.origins.status.id=="wb-hoist-2-terra-03" and b.origins.bridge.id=="wb-splice-2-astra-07" and b.origins.conduit.id=="wb-splice-2-terra-07","Two mixed assemblies"): return false
	if not check(c.scope==["frame"] and history[7].asset.parent==history[5].asset.id,"Selected repair lineage"): return false
	var receipt: Dictionary = JSON.parse_string(history[7].sources[0].settings)
	if not check(receipt.job=="wb-brake-polish-astra-04" and receipt.api.usage>0 and receipt.prompt.sha256_text()==receipt.prompt_sha256,"Recorded repair and usage"): return false
	await capture("01-workshop")
	var strata: Node = ui.ensure_strata()
	if not strata.set_presentation({"active":"scripted"}): return false
	await settle()
	var rear: Array = panel.receipts().duplicate(true)
	if not check(rear.size()==1 and rear[0].plane=="scripted","Separate rear layer"): return false
	var donor: Dictionary = JSON.parse_string(rear[0].asset.settings)
	if not check(donor.crop==[3.0,0.0,92.0,8.0] and donor.turns==1 and donor.mirror_x and donor.source_layer=="play" and donor.original.origin==[111.0,204.0],"Lifted cross member and crop"): return false
	if not strata.set_presentation({"active":"play"}): return false
	await settle()
	BAY = Rect2i(154,48,103,70)
	ACCESS = Rect2i(154,48,16,18)
	ui.set_camera(0)
	ui._set_view(Vector2(110,24),Vector2i(194,124))
	await settle()
	if not select_area(Rect2i(251,90,1,1)) or not panel.find_part(): return false
	if not check(panel._parts()==["frame"] and panel.area()==BAY,"Resolve repaired frame after reopening"): return false
	if not panel.open_batch() or not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Load saved takes"): return false
	sheet = panel.batch
	# Jobs can return to this part from a different, distant selection.
	var deck := Vector2(115,180)
	ui._set_view(deck,Vector2i(194,124))
	if not check(ui.camera_navigation.reveal_selection(sheet) and Rect2(ui.host.camera_origin,Vector2(ui.host.current_view_size)).encloses(Rect2(BAY)) and ui.host.current_view_size==Vector2i(194,124),"Show the full offscreen part at current zoom"): return false
	var held: Vector2 = ui.host.camera_origin
	if not check(ui.camera_navigation.reveal_selection(sheet) and ui.host.camera_origin==held,"A visible take keeps its framing"): return false
	sheet.compare_sources()
	if not check(sheet.last_mode=="refit" and sheet.variants.size()==3,"Refit retained sources without queue"): return false
	await settle()
	await capture("02-sources",sheet)
	sheet.donor.open()
	await settle()
	var donor_window: Window = sheet.donor.dialog
	if not check(donor_window.visible and donor_window.size.y<=465 and donor_window.size.x<=765,"First donor crop fits · "+str(donor_window.size)): return false
	await capture("02-crop",donor_window)
	donor_window.hide()
	sheet.edges.button.pressed.emit()
	await settle()
	if not check(sheet.edges.dialog.visible and sheet.edges.dialog.size.y<=465,"Inspect mix at compact height"): return false
	await capture("03-fit",sheet.edges.dialog)
	sheet.edges.dialog.hide()
	# Recalling the narrower splice from the brake used to leave Source
	# pointing at the 103-wide brake and Compare threw away every take.
	var brake: Dictionary = sheet.source
	var splice: Dictionary = history[6].asset
	var takes: Array = sheet.variants.duplicate(true)
	var thumbnail: Texture = sheet.result.texture
	sheet.area = Rect2i(184,204,73,57)
	sheet.compare_sources()
	if not check("103 × 70" in sheet.info.text and sheet.result.texture==thumbnail and sheet.variants==takes and not sheet.send.disabled,"Oversized source leaves comparisons intact"): return false
	sheet.recall_source(splice.brief,splice.order,{})
	if not check(sheet.source==splice and sheet.switcher.selected==panel.assets.find(splice),"Recall selects the placed splice"): return false
	sheet.area = BAY
	sheet.recall_source(brake.brief,brake.order,brake)
	if not check(sheet.source==brake,"Repair chooses exact parent"): return false
	sheet.engine_choice.select(2)
	sheet.engine_choice.item_selected.emit(2)
	var briefs: RefCounted = sheet.inbox.briefs
	briefs.menu.about_to_popup.emit()
	briefs.menu.get_popup().index_pressed.emit(1)
	await settle()
	if not check(briefs.editor.visible and briefs.editor.size.y<=465 and briefs.editor.size.x<=765,"First Save as fits · "+str(briefs.editor.size)): return false
	briefs.editor.get_cancel_button().pressed.emit()
	sheet.hide()
	# A subsequent manual edit on the protected inspection mark is authoritative.
	if not check(await read_cell(PIN)==57,"Inspection mark survived both batches"): return false
	if not editor.begin_deferred_brush(PIN,COATED,1,923) or not await until(idle,"Coat pin"): return false
	if not check(await read_cell(PIN)==COATED,"Coated wide material"): return false
	if not editor.undo() or not await until(idle,"Undo hand edit") or not check(await read_cell(PIN)==57,"Original inspection mark"): return false
	if not editor.redo() or not await until(idle,"Redo hand edit"): return false
	var revised := await bay_pixels()
	if not check(ui.save_setup(),"Save the new edit · "+ui.message) or not await reload_start(): return false
	if not check(await bay_pixels()==revised and await read_cell(PIN)==COATED and panel.receipts()==history,"Pixels and both tiers retained"): return false
	await capture("04-reopened")
	if not strata.set_presentation({"active":"scripted"}): return false
	await settle()
	return check(panel.receipts()==rear,"Editable rear source, unchanged")
