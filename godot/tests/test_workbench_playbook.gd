extends "res://tests/test_workbench_session_lifetime.gd"

func exercise() -> bool:
	root.size = Vector2i(1280,720)
	if not await until(paused_publication,"starting map"): return false
	var original := identity()
	if not await until(func() -> bool: return is_instance_valid(ui.playbook) and ui.playbook.visible,"Playbook opens on startup"): return false
	var book: Window = ui.playbook
	if not check(book.results.item_count==20+book.Exemplars.MAPS.size(),"Tours, practice and authored maps"): return false
	var ids := {}
	for id: String in book._maps():
		if not check(not ids.has(id),"Unique map ID "+id): return false
		ids[id] = true
	if not check(ids.has_all(["chemworks","kettle","meridian","stress5","lastlift","skyjack"]),"Large editable starts"): return false
	await capture("maps",book)
	for id: String in book._maps():
		if not check(book.select_map(id) and book.selected==id,"Illustration · "+id): return false
		await process_frame
	book.search.text = "Flight Wisp"
	book.search.text_changed.emit(book.search.text)
	if not check(book.results.item_count>0 and book.results.item_count<20,"Search within the guide"): return false
	if not check(book.select_map("airmail"),"Flight route"): return false
	await capture("flight",book)
	if not check(book.launch() and ui.yard._prompt.visible and identity()==original,"Confirmation owns replacement"): return false
	ui.yard._prompt.hide()
	ui.yard._prompt.canceled.emit()
	await process_frame
	if not check(identity()==original and ui.open_playbook(),"Browse again from the untouched map"): return false
	if not check(book.select_map("lockflight") and book.launch(),"Choose Lockflight"): return false
	ui.yard._prompt.hide()
	ui.yard._prompt.confirmed.emit()
	if not await until(func() -> bool: return paused_publication() and ui.applied.actors.size()==3,"Mixed cast installed"): return false
	await capture("harbour")
	return check(not book.visible and ui.pilot_id()==3 and identity()!=original,"Launch once into the ordinary Workbench")
