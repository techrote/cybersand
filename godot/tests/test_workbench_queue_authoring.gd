extends "res://tests/test_workbench_gen_authoring.gd"
## Recorded Terra receipts only. No submission or write to the installed queue.
var receipt_root: String

func materialize() -> void:
	receipt_root = "user://recorded-"+str(OS.get_process_id())
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/parts-queue.json"))
	for batch: String in data:
		var record: Dictionary = data[batch]
		var folder := receipt_root.path_join(batch).path_join("terra")
		for receipt: Dictionary in record.done:
			var base := folder.path_join("jobs").path_join(receipt.id)
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
			var file := FileAccess.open(base.path_join("api.json"),FileAccess.WRITE)
			file.store_string(JSON.stringify(receipt))
			file.close()
			file = FileAccess.open(base.path_join("reply.txt"),FileAccess.WRITE)
			file.store_string(record.replies[receipt.id])
			file.close()
		for name: String in ["plan","status","done"]:
			var file := FileAccess.open(folder.path_join(name+".json"),FileAccess.WRITE)
			file.store_string(JSON.stringify(record[name]))
			file.close()

var BAY := Rect2i(96,140,96,64)
var ACCESS := Rect2i(96,140,14,16)

var sheet: Window
var panel: Control
var studio: Control

func idle() -> bool:
	return installed() and not editor.busy() and not editor._current().busy

func settle() -> void:
	for i: int in 8: await process_frame

func select_area(region: Rect2i) -> bool:
	editor.select_tool("Select")
	stroke([region.position,region.end-Vector2i.ONE],1)
	return check(editor.selection==region,"Drag the intended footprint")

func exercise() -> bool:
	materialize()
	editor = ui.paint_editor
	brush = editor.gen_brush
	if not ui.workspace_layout.apply_preset("Studio"): return false
	studio = ui.workspace_layout.studio
	studio.show_tools(true)
	studio.set_scene_mode(false)
	studio.show_palette(false)
	var start := Setup.fresh(ui.session_policy(),Vector2i(512,512))
	start.edits = [[62,204,170,6,62],[62,210,158,2,65],[78,212,8,90,31],[176,212,8,90,31],[32,302,440,18,58],[232,204,48,6,62],[257,116,10,88,50],[257,85,24,31,62],[261,100,3,97,119],[255,161,2,5,119],[255,188,2,5,119]]
	var generation: int = editor._current().generation
	if not check(ui.apply(start),"Install steel winding plinth"): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"New plinth"): return false
	ui.set_camera(0)
	ui._set_view(Vector2(88,110),Vector2i(200,128))
	await settle()
	panel = editor.review
	if not panel.visible: panel.open()
	await settle()
	if not select_area(ACCESS): return false
	panel.protect()
	if not select_area(BAY): return false
	if not check(panel.open_batch(),"Open parts"): return false
	if not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Read actual rim"): return false
	sheet = panel.batch
	if not await astra_fixture(): return false
	sheet.engine_choice.select(2)
	sheet.engine_choice.item_selected.emit(2)
	if not await fetch("wb-acac-first",3): return false
	sheet.call_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible,"Review the actual footprint and guide"): return false
	await capture("01-brief",sheet.inbox.review)
	sheet.inbox.review.hide()
	if not await fetch("wb-acac-first",3): return false
	sheet.picks.housing.select(2)
	sheet.picks.lines.select(0)
	sheet.picks.mechanism.select(3)
	sheet.picks.signal.select(1)
	sheet._update()
	await settle()
	await capture("02-sources",sheet)
	if not check(sheet.stage(),"Try in Play · "+sheet.info.text) or not await until(idle,"Review mixed parts"): return false
	for slot: int in 4:
		if not check(panel.preview_variant(slot),"In-scene A/B/C/Mix "+str(slot)) or not await until(idle,"Review in scene"): return false
		await settle()
		await capture("03-"+["a","b","c","mix"][slot])
	if not check(await read_cell(BAY.position+Vector2i(39,34))==0,"No automatic geometry write"): return false
	if not check(panel.adopt(),"Adopt selected parts · "+panel.status.text) or not await until(idle,"Native adoption"): return false
	var first: Dictionary = ui.applied.art_receipts[0].duplicate(true)
	if not check(first.sources.size()==3 and "lines" not in first.parts,"Three editable sources, skip lines"): return false
	var spot := BAY.position+Vector2i(38,34)
	for key: String in panel._flags: panel._flags[key].button_pressed = key=="mechanism"
	if not check(editor.begin_deferred_brush(spot,57,1,325),"Mark the adopted hub by hand") or not await until(idle,"Manual correction"): return false
	await settle()
	await capture("04-before")
	var before := await bay_pixels()
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Reopen for repair"): return false
	sheet.direction.text = "Refit only the drum. Reuse the exact mechanism bounds, including overlaps. Silver aluminium outer casing, worn bronze hub, glowing cyan narrow stripes. Keep every rectangle in place, substitute materials only."
	sheet.direction.text_changed.emit(sheet.direction.text)
	sheet.inbox.batch.text = "wb-winder-drum"
	sheet.inbox.count.value = 2
	sheet.fix_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible and sheet.inbox.proposal.request.keys==["mechanism"],"Only the checked part · "+sheet.info.text): return false
	await capture("05-scope",sheet.inbox.review)
	write("refit-plan.json",JSON.stringify(sheet.inbox.proposal.plan,"  "))
	print("REPORT ",sheet.inbox.proposal.request.keys)
	sheet.inbox.review.hide()
	var temporary := [39,34,1,1]
	var previous: Dictionary = sheet.inbox.proposal.recipe.duplicate(true)
	previous.locked.append(temporary)
	sheet.inbox._remember_layout(previous)
	sheet.fix_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible and temporary in sheet.inbox.proposal.recipe.locked,"A revision keeps temporary locks on the same repair source"): return false
	sheet.inbox.review.hide()
	if not await fetch("wb-winder-drum",2): return false
	if not check("2/2 covered" in sheet.join_note.text,"Repair keeps the placed pins in the mix"): return false
	var bad: Dictionary = sheet.inbox.report.duplicate(true)
	bad.jobs[0].reply = JSON.stringify({"variants":[{"mechanism":[[0,0,96,64,119]]}]})
	bad.jobs[0].reply_sha256 = bad.jobs[0].reply.sha256_text()
	var validator: RefCounted = sheet.inbox.proposal
	var admitted: Array = validator.decode(bad)
	if not check(admitted.size()==1 and validator.states[0].state=="rejected" and validator.states[1].state=="editable","Invalid extent refused independently"): return false
	print("REPORT invalid synthetic repair ",validator.states)
	write("refusal.json",JSON.stringify(validator.states))
	if not check(await bay_pixels()==before,"An invalid result cannot touch the canvas"): return false
	if not check(sheet.stage(),"Stage bounded repair") or not await until(idle,"Preview repaired mix"): return false
	if not check(panel.candidate.repair,"Repair targets placed source"): return false
	if not check(panel.candidate.fit.contacts==2,"Both locked pins remain seated in Play"): return false
	await settle()
	await capture("06-refit-a")
	if not panel.preview_variant(1) or not await until(idle,"Second repair"): return false
	await settle()
	await capture("06-refit-b")
	if not panel.preview_variant(0) or not await until(idle,"Return to defined edge"): return false
	if not check(panel.adopt(),"Adopt repair · "+panel.status.text) or not await until(idle,"Repair acknowledgement"): return false
	var after := await bay_pixels()
	if not check(bounded(before,after,spot,first,"mechanism"),"Entire footprint and rim checked"): return false
	if not check(await read_cell(spot)==57,"My hand mark remains"): return false
	if not await round_trip("Winder",before,after): return false
	await capture("07-reopened")
	if FileAccess.file_exists(saved): DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	BAY = Rect2i(193,150,64,54)
	ACCESS = Rect2i(242,169,15,16)
	if not select_area(ACCESS): return false
	panel.protect()
	if not select_area(BAY): return false
	if not panel.open_batch() or not await until(func() -> bool: return is_instance_valid(panel.batch) and panel.batch.visible,"Second mount"): return false
	sheet = panel.batch
	sheet.engine_choice.select(2)
	sheet.engine_choice.item_selected.emit(2)
	sheet.role.select(1)
	sheet.inbox.edge.select(3)
	sheet.inbox.count.value = 2
	sheet.inbox.batch.text = "wb-wall-radiator"
	sheet.direction.text = "Side-on, compact wall-hung heat exchanger, attached on the RIGHT. A heavy iron C-shaped bracket with two arms from x=29 to touch the two brass bosses x=62 at y=13 and 40. Do not block the protected air gap x>=49 y=19..34. Mechanism: a stack of six worn copper cooling vanes on the left from x=9..35 attached to the bracket, strong staggered silhouette, dark gaps. Lines: loop a pair of thin oil pipes around the left edge. Signal: tiny amber thermostat bolted to bracket. Sparse detail, no text, no outside frame, use no more than 3 glowing pixels total."
	sheet.direction.text_changed.emit(sheet.direction.text)
	sheet.call_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible,"Right mount"): return false
	await capture("08-brief",sheet.inbox.review)
	write("radiator-plan.json",JSON.stringify(sheet.inbox.proposal.plan,"  "))
	sheet.inbox.review.hide()
	if not await fetch("wb-wall-radiator",2): return false
	sheet.use_variant(1)
	sheet.picks.lines.select(1)
	sheet._update()
	await settle()
	await capture("09-wall-mix",sheet)
	if not check(sheet.stage(),"Compare radiator") or not await until(idle,"Preview wall sockets"): return false
	for pick: int in [0,1,3]:
		if not panel.preview_variant(pick) or not await until(idle,"Compare sockets"): return false
		await settle()
		await capture("10-wall-"+str(pick))
	if not check(panel.adopt(),"Adopt radiator") or not await until(idle,"Adopt wall"): return false
	var wall: Dictionary = ui.applied.art_receipts.back().duplicate(true)
	var bracket := BAY.position+Vector2i(50,13)
	for key: String in panel._flags: panel._flags[key].button_pressed = key=="housing"
	if not editor.begin_deferred_brush(bracket,57,1,325) or not await until(idle,"Mark the bracket"): return false
	var base := await bay_pixels()
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Reopen the wall source"): return false
	sheet.inbox.batch.text = "wb-bracket"
	sheet.inbox.count.value = 2
	sheet.direction.text = "Repair only the wall bracket. Preserve every rectangle and overlap of the housing. Convert the long iron arms to brass, panel trim in aluminium, keep the dark glass and the brass wall connections. No neon. Do not alter the vent or oil pipes."
	sheet.direction.text_changed.emit(sheet.direction.text)
	sheet.fix_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible and sheet.inbox.proposal.request.keys==["housing"],"Bound to housing"): return false
	await capture("11-repair",sheet.inbox.review)
	print("REPORT repair ",wall.asset.id," ",base.size())
	sheet.inbox.review.hide()
	if not await fetch("wb-bracket",2): return false
	if not check(sheet.stage(),"Repair only the wall bracket") or not await until(idle,"Preview the changed housing"): return false
	if not check(panel.candidate.repair,"Bracket repair bound"): return false
	await settle()
	await capture("12-brass-a")
	if not panel.preview_variant(1) or not await until(idle,"Try alternate trim"): return false
	await settle()
	await capture("12-brass-b")
	if not check(panel.adopt(),"Adopt brass") or not await until(idle,"Adopt repaired bracket"): return false
	var revised := await bay_pixels()
	if not check(bounded(base,revised,bracket,wall,"housing") and await read_cell(bracket)==57,"Only housing changed, mark kept"): return false
	if not await round_trip("MachineBay",base,revised): return false
	await settle()
	await capture("13-machine-bay")
	for y: int in ACCESS.size.y:
		for x: int in ACCESS.size.x:
			if revised[(1+y+19)*66+50+x]!=0: return check(false,"Protected vent obstructed")
	BAY = Rect2i(96,140,96,64)
	if not check(await bay_pixels()==after,"Other adopted assembly and its entire rim untouched"): return false
	BAY = Rect2i(222,120,35,22)
	if not select_area(BAY): return false
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Small part batch"): return false
	if not check(sheet.inbox.custom.visible,"Small footprint exposes custom parts"): return false
	sheet.inbox.role_name.text = "Bracket beacon"
	sheet.inbox.part_names.text = "iron arm, hood, lens"
	sheet.inbox.batch.text = "wb-small-beacon"
	sheet.inbox.edge.select(3)
	sheet.inbox.count.value = 2
	sheet.direction.text = "A projecting hazard beacon on the right steel wall. Iron arm reaches right edge sockets at y=5 and y=16. Hood: heavy overhanging brass cage at left. Lens: dark glass visor with a single glowing amber core only one cell wide, little reflected brass glints. Side-on. One asymmetric angular silhouette. Do not fill the void. Sparse, at most 15 rectangles."
	sheet.direction.text_changed.emit(sheet.direction.text)
	sheet.call_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible and sheet.inbox.proposal.request.keys==["iron arm","hood","lens"],"Custom back-to-front brief · "+sheet.info.text): return false
	await capture("14-beacon-brief",sheet.inbox.review)
	sheet.inbox.review.hide()
	var custom: Dictionary = sheet.inbox.proposal.recipe.duplicate(true)
	custom.brief.orientation = "north"
	custom.brief.clearance = "Keep the top recess open."
	custom.brief.protect = [[17,0,3,2]]
	sheet.inbox._remember_layout(custom)
	sheet.call_button.pressed.emit()
	await settle()
	if not check(sheet.inbox.review.visible and sheet.inbox.proposal.recipe.brief==custom.brief,"Custom orientation, clearance and protected recess survive revision"): return false
	sheet.inbox.review.hide()
	if not await fetch("wb-small-beacon",2): return false
	var prior_size: Vector2i = sheet.size
	sheet.size = Vector2i(765,465)
	await settle()
	if not check(Rect2(Vector2.ZERO,Vector2(sheet.size)).encloses(sheet.send.get_global_rect()) \
			and sheet.inbox.custom.visible and sheet.edges.button.get_global_rect().end.x<=sheet.size.x,"Custom job actions fit at minimum size"): return false
	sheet.size = prior_size
	print("REPORT beacon A ",sheet.join_note.tooltip_text)
	if not check("split" in sheet.join_note.text,"Separated lens and arm called out"): return false
	await settle()
	var shelf: RefCounted = sheet.inbox.shelf
	var split: Dictionary = shelf._summary(shelf.active[0])
	var joined: Dictionary = shelf._summary(shelf.active[1])
	shelf._populate(0)
	var menu: PopupMenu = shelf.controls[0].menu.get_popup()
	if not check(split.warning and not joined.warning and split.label in menu.get_item_text(0) and not menu.is_item_disabled(0),"Take menu reports split without veto"): return false
	await capture("15-split",sheet)
	var only_a := [BAY.position.x+8,BAY.position.y+3,1,1]
	shelf.guards[shelf.active[0]] = {"changed":[],"locks":[only_a]}
	shelf.display(false)
	if not check(only_a in sheet._source_mask([0,1]).locks and only_a not in sheet._source_mask([1]).locks,"Bind only participating sources"): return false
	sheet.use_variant(1)
	print("REPORT beacon B ",sheet.join_note.tooltip_text)
	if not check("split" not in sheet.join_note.text and "2 rim" in sheet.join_note.tooltip_text,"Both mounting contacts and continuous geometry"): return false
	await settle()
	await capture("16-contact",sheet)
	if not sheet.stage() or not await until(idle,"Try beacon"): return false
	if not check(only_a not in panel.candidate.locks,"Inactive comparison cannot add a permanent lock"): return false
	if not panel.preview_variant(0) or not await until(idle,"Compare the guarded take"): return false
	if not check(only_a in panel.candidate.locks,"Switching back restores its own guard"): return false
	if not panel.preview_variant(1) or not await until(idle,"Choose B alone"): return false
	if not panel.adopt() or not await until(idle,"Place connected bracket beacon"): return false
	if not check(only_a not in ui.applied.art_receipts.back().locks,"Remember B without A's lock"): return false
	var all_sources: Array = ui.applied.art_receipts.duplicate(true)
	if FileAccess.file_exists(saved): DirAccess.remove_absolute(ProjectSettings.globalize_path(saved))
	ui._name.text = "Fittings-"+str(OS.get_process_id())
	saved = Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save named parts"): return false
	write("Fittings.json",FileAccess.get_file_as_string(saved))
	var gen: int = editor._current().generation
	if not ui.load_setup() or not await until(func() -> bool: return idle() and editor._current().generation!=gen,"Reopen beacon"): return false
	await settle()
	await capture("17-fittings")
	if not check(all_sources.size()==5 and ui.applied.art_receipts==all_sources,"Custom named layers and full lineage reopened"): return false
	if not panel.visible: panel.open()
	if not select_area(Rect2i(122,165,3,3)): return false
	panel.find_button.pressed.emit()
	if not check(panel._parts()==["mechanism"] and panel._asset().id=="wb-winder-drum-a","Find earlier placed drum from three-cell selection · "+panel.status.text): return false
	if not check(editor.selection==Rect2i(96,140,96,64),"Recover the original footprint"): return false
	await settle()
	await capture("18-find")
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Read stale context"): return false
	sheet.inbox.batch.text = "wb-acac-first"
	sheet.inbox.batch.text_changed.emit(sheet.inbox.batch.text)
	sheet.inbox.read_batch(receipt_root)
	print("REPORT stale ",sheet.info.text)
	if not check(sheet.send.disabled and "changed" in sheet.info.text and all_sources==ui.applied.art_receipts,"Old context cannot be applied"): return false
	sheet.hide()
	if not panel.open_batch() or not await until(func() -> bool: return sheet.visible,"Retry old request"): return false
	sheet.compare_sources()
	if not check(sheet.last_mode=="refit" and sheet._enabled()==["mechanism"] and sheet.variants.size()>1,"Offer saved takes on this placement"): return false
	BAY = editor.selection
	ACCESS = Rect2i(96,140,14,16)
	var placed_pixels := await bay_pixels()
	if not sheet.stage() or not await until(idle,"Review current placed colours"): return false
	if not check(panel.candidate.repair and panel.accept.disabled and panel.candidate.before.is_empty(),"Current take is a no-op, not an expired request"): return false
	if not panel.preview_variant(1) or not await until(idle,"Review linked alternate"): return false
	await settle()
	await capture("19-refit")
	if not check(panel.candidate.repair and panel.adopt(),"Refit alternative") or not await until(idle,"Apply saved colours"): return false
	if not check(bounded(placed_pixels,await bay_pixels(),spot,all_sources[1],"mechanism"),"Material overlap only"): return false
	if not check(await read_cell(spot)==57 and ui.applied.art_receipts.back().asset.parent==all_sources[1].asset.id,"Retain mark and exact current parent"): return false
	if not editor.undo() or not await until(idle,"Undo refit"): return false
	if not check(ui.applied.art_receipts==all_sources and await bay_pixels()==placed_pixels,"Restore pre-refit sources and pixels"): return false
	return true

func write(name: String, content: String) -> void:
	if output.is_empty(): return
	var file := FileAccess.open(output.path_join(name),FileAccess.WRITE)
	file.store_string(content)
	file.close()

func fetch(id: String, count: int) -> bool:
	sheet.inbox.batch.text = id
	sheet.inbox.batch.text_changed.emit(id)
	sheet.inbox.read_batch(receipt_root)
	await settle()
	print("REPORT ",sheet.info.text," ",sheet.inbox.status.tooltip_text)
	return check(sheet.variants.size()==count and sheet.inbox.status.text.begins_with(str(count)+" /"),"Read "+id+" · "+sheet.info.text)

func bay_pixels() -> PackedInt32Array:
	var out := {}
	if not editor._queue_capture("gen_context",BAY.grow(1)): return PackedInt32Array()
	editor._operation.completion = func(row: Dictionary) -> void: out.merge(row)
	if not await until(func() -> bool: return not out.is_empty(),"Capture selection with rim"): return PackedInt32Array()
	return out.materials if out.status=="completed" else PackedInt32Array()

func bounded(before: PackedInt32Array, after: PackedInt32Array, spot: Vector2i, first: Dictionary, key: String) -> bool:
	var region := BAY.grow(1)
	if before.size()!=region.get_area() or after.size()!=before.size(): return false
	var delta := 0
	for i: int in before.size():
		if before[i]==after[i]: continue
		var p := region.position+Vector2i(i%region.size.x,i/region.size.x)
		if ACCESS.has_point(p) or p.distance_squared_to(spot)<=1 or not before[i]: return false
		var owner := ""
		for part: String in first.asset.order:
			if part not in first.parts: continue
			for r: Array in first.asset.parts[part]:
				if Rect2i(r[0],r[1],r[2],r[3]).has_point(p-BAY.position): owner = part
		if owner!=key: return false
		delta += 1
	print("REPORT delta ",delta," of ",before.size()," · ",key," · ",first.asset.id)
	return delta>0


func round_trip(label: String, before: PackedInt32Array, after: PackedInt32Array) -> bool:
	var history: Array = ui.applied.art_receipts.duplicate(true)
	if not check(history[-1].asset.parent==history[-2].asset.id,"Repair parent"): return false
	if not editor.undo() or not await until(idle,"Undo repair"): return false
	if not check(await bay_pixels()==before and ui.applied.art_receipts==history.slice(0,-1),"Exact pre-repair pixels and lineage"): return false
	if not editor.redo() or not await until(idle,"Redo repair"): return false
	if not check(await bay_pixels()==after and ui.applied.art_receipts==history,"Exact revised pixels and lineage"): return false
	ui._name.text = label+"-parts-"+str(OS.get_process_id())
	saved = Setup._path(ui._name.text)
	if not check(ui.save_setup(),"Save · "+ui.message): return false
	write(label+".json",FileAccess.get_file_as_string(saved))
	var generation: int = editor._current().generation
	editor.select_tool("Brush")
	editor.selection = Rect2i()
	if not check(ui.load_setup(),"Load · "+ui.message): return false
	if not await until(func() -> bool: return idle() and editor._current().generation!=generation,"Reinstall"): return false
	await settle()
	if not check(await bay_pixels()==after and ui.applied.art_receipts==history,"Lineage and all cells after reopen"): return false
	if not panel.visible: panel.open()
	await settle()
	return check(editor.selection==BAY and panel._asset()==history.back().asset,"Selection and parent after reopen")

func astra_fixture() -> bool:
	# This synthetic receipt never enters the installed queue or a saved map.
	sheet.size = Vector2i(765,465)
	sheet.engine_choice.select(3)
	sheet.engine_choice.item_selected.emit(3)
	sheet.inbox.batch.text = "fixture-only"
	sheet.inbox.count.value = 1
	sheet.direction.text = "Fixture for an offline request"
	sheet.direction.text_changed.emit(sheet.direction.text)
	sheet.call_button.pressed.emit()
	if not check(sheet.inbox.review.visible,"Astra brief without dispatch"): return false
	var plan: Dictionary = sheet.inbox.proposal.plan.duplicate(true)
	sheet.inbox.review.get_cancel_button().pressed.emit()
	var folder := receipt_root.path_join("fixture-only/astra")
	var id: String = plan.jobs.front().id
	var base := folder.path_join("jobs").path_join(id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
	var api := {"provider_id":"fixture","requested_model":"gpt-6-astra","model":"gpt-6-astra","id":id,"state":"completed"}
	var data := {"housing":[[16,58,64,6,50]],"lines":[[21,36,2,24,50]],
		"mechanism":[[19,32,9,5,119]],"signal":[[22,30,1,2,77]]}
	var files := {"plan.json":plan,"done.json":[api],
		"status.json":{"batch":"fixture-only","tier":"astra","state":"complete","total":1}}
	files["jobs/"+id+"/api.json"] = api
	files["jobs/"+id+"/reply.txt"] = {"variants":[data]}
	for file: String in files:
		var handle := FileAccess.open(folder.path_join(file),FileAccess.WRITE)
		handle.store_string(JSON.stringify(files[file]))
		handle.close()
	sheet.inbox.read_batch(receipt_root)
	if not check(sheet.variants.size()==1 and sheet.variants[0].model=="gpt-6-astra" and sheet.inbox.queue.poll().state=="idle","Astra fixture surfaced · "+sheet.info.text): return false
	await settle()
	await capture("00-astra-fixture",sheet)
	if not check(sheet.send.get_global_rect().end.y<=sheet.size.y,"Try in Play fits the compact sheet"): return false
	sheet.size = Vector2i(842,505)
	return true
