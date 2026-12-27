extends RefCounted
## Shares the existing batch window and PAINT proposal path. Closing only
## detaches the reader. Neither polling nor reading jobs ever edits Play.
const Queue = preload("res://scripts/workbench_art_queue.gd")
const Plan = preload("res://scripts/workbench_art_queue_plan.gd")
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
var sheet: Window
var row: HBoxContainer
var batch := LineEdit.new()
var edge := OptionButton.new()
var count := SpinBox.new()
var status: Button
var review := ConfirmationDialog.new()
var raw := TextEdit.new()
var queue := Queue.new()
var proposal: RefCounted
var report := {}
var stamp: Array
var watching := false
var next := 0
var fetch: Button
var custom: HBoxContainer
var role_name := LineEdit.new()
var part_names := LineEdit.new()
var recent := MenuButton.new()
var ready_to_send := false


func mount(window: Window, column: Control) -> void:
	sheet = window
	custom = sheet._line(column)
	custom.hide()
	sheet._label(custom,"Role")
	role_name.placeholder_text = "Hanging sign"
	role_name.custom_minimum_size.x = 154
	custom.add_child(role_name)
	sheet._label(custom,"Parts · back to front")
	part_names.placeholder_text = "bracket, casing, face, lights"
	part_names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom.add_child(part_names)
	for field: LineEdit in [role_name,part_names]:
		field.text_changed.connect(func(_value: String) -> void: sheet._edited())
	sheet.role.item_selected.connect(func(_index: int) -> void: layout_changed())
	row = sheet._line(column)
	row.hide()
	sheet._label(row,"Mount")
	for option: String in Plan.EDGES: edge.add_item(option)
	row.add_child(edge)
	edge.item_selected.connect(func(_i: int) -> void: sheet._edited())
	edge.tooltip_text = "New design sockets. Repairs keep the original attachment."
	sheet._label(row,"Takes")
	count.min_value = 1
	count.max_value = 3
	count.value = 3
	count.value_changed.connect(func(_v: float) -> void: sheet._edited())
	row.add_child(count)
	batch.placeholder_text = "Batch ID"
	batch.tooltip_text = "New ID for each submission. Enter a previous ID and Read to resume."
	batch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batch.custom_minimum_size.x = 116
	batch.text_changed.connect(func(_s: String) -> void: sheet._edited())
	row.add_child(batch)
	recent.text = "Recent"
	recent.tooltip_text = "Recall a local batch ID. Read checks the original context."
	recent.about_to_popup.connect(_history)
	recent.get_popup().index_pressed.connect(_recall)
	row.add_child(recent)
	sheet._button(row,"New","Choose an unused batch name and keep the brief.",fresh)
	fetch = sheet._button(row,"Read","Check receipts and load finished takes from this batch. No submission.",read_batch)
	status = sheet._button(row,"Jobs","Inspect the full request, job receipts and replies.",details)
	status.clip_text = true
	status.custom_minimum_size.x = 132
	status.disabled = true
	window.add_child(review)
	review.exclusive = true
	review.get_ok_button().text = "Enqueue"
	review.confirmed.connect(submit)
	review.canceled.connect(func() -> void: ready_to_send = false)
	review.add_child(raw)
	raw.custom_minimum_size = Vector2(420,235)
	raw.editable = false
	raw.add_theme_color_override("font_readonly_color",Color("e2eff6"))
	raw.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	raw.add_theme_font_size_override("font_size",14)


func mode(active: bool) -> void:
	row.visible = active
	var standard := Foundry.ROLES.size()
	if active and sheet.role.item_count==standard:
		sheet.role.add_item("Custom…")
	elif not active and sheet.role.item_count>standard:
		if sheet.role.selected==standard: sheet.role.select(0)
		sheet.role.remove_item(standard)
	if active and (sheet.area.size.x<40 or sheet.area.size.y<28): sheet.role.select(standard)
	layout_changed()


func layout_changed() -> void:
	custom.visible = row.visible and sheet.role.selected==Foundry.ROLES.size()
	var h: int = sheet.area.size.y
	sheet.clear_rows.max_value = maxi(0,h-(1 if custom.visible else 28))
	if custom.visible and sheet.visible: sheet.size.y = maxi(510,sheet.size.y)


func _history() -> void:
	var menu := recent.get_popup()
	menu.clear()
	if not DirAccess.dir_exists_absolute("user://art_queue"):
		menu.add_item("No local submissions")
		menu.set_item_disabled(0,true)
		return
	var options := []
	for folder: String in DirAccess.get_directories_at("user://art_queue"):
		if not Queue.safe_name(folder): continue
		var path := Queue._path(folder,tier())
		if FileAccess.file_exists(path): options.append([FileAccess.get_modified_time(path),folder])
	options.sort_custom(func(a: Array,b: Array) -> bool: return a[0]>b[0])
	for entry: Array in options: menu.add_item(entry[1])
	if options.is_empty():
		menu.add_item("No saved "+tier()+" plans")
		menu.set_item_disabled(0,true)


func _recall(index: int) -> void:
	batch.text = recent.get_popup().get_item_text(index)
	sheet._edited()
	sheet.info.text = "Read checks this ID and the selected cells. No submission."


# Count geometric contact in the visible mix, including occupied pixels at
# the edge. This is a 4-neighbour picture check, never a support verdict.
static func contacts(plane: PackedInt32Array, size: Vector2i, rim: PackedInt32Array,
		cut: Rect2i, at: Vector2i, sockets: Array) -> String:
	if sockets.is_empty(): return ""
	var visited := PackedByteArray()
	visited.resize(plane.size())
	var stack: Array[int] = []
	var hit := 0
	var coverage := 0
	var total := 0
	for word: int in plane:
		if word: total += 1
	for point: Array in sockets:
		var x := int(point[0])
		var y := int(point[1])
		var index := y*size.x+x
		if plane[index]==0: continue
		coverage += 1
		for side: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var neighbour := Vector2i(x,y)+side
			if Rect2i(Vector2i.ZERO,size).has_point(neighbour): continue
			var world := at+neighbour
			if not cut.has_point(world): continue
			if rim[(world.y-cut.position.y)*cut.size.x+world.x-cut.position.x]:
				hit += 1
				if not visited[index]:
					stack.append(index)
					visited[index] = 1
				break
	var caption := "%d/%d sockets · %d rim contacts"%[coverage,sockets.size(),hit]
	if not hit: return caption
	var reached := 0
	while not stack.is_empty():
		var i: int = stack.pop_back()
		reached += 1
		for j: int in [i-1,i+1,i-size.x,i+size.x]:
			if j<0 or j>=plane.size() or not plane[j] or visited[j]: continue
			if absi(j/size.x-i/size.x)+absi(j%size.x-i%size.x)!=1: continue
			visited[j] = 1
			stack.append(j)
	if total>reached: caption += " · %d cells separate"%(total-reached)
	return caption


func tier() -> String:
	return "astra" if sheet.engine_choice.selected==3 else "terra"


func fresh() -> void:
	batch.text = "wb-"+Crypto.new().generate_random_bytes(6).hex_encode()
	sheet._edited()


func detach() -> void:
	watching = false
	ready_to_send = false
	proposal = null
	report = {}
	status.text = "Jobs"
	status.disabled = true
	status.tooltip_text = "Inspect the full request, job receipts and replies."


func _ticket() -> Array:
	return [sheet._source_revision,sheet._stamp,batch.text,tier()]


func _popup(label: String, content: String, ask: bool) -> void:
	review.title = label
	review.get_ok_button().visible = ask
	review.get_ok_button().text = "Enqueue "+tier().capitalize()
	review.get_cancel_button().text = "Cancel" if ask else "Close"
	raw.text = content
	raw.scroll_vertical = 0
	review.popup_centered_clamped(Vector2i(724,422),0.94)


func prepare(scope: Array) -> void:
	if not sheet._check(): return
	if not Queue.safe_name(batch.text):
		sheet.info.text = "Use a unique batch ID with letters, digits, - or _."
		return
	var draft := Plan.new()
	if not draft.build(sheet,batch.text,tier(),scope,edge.selected,int(count.value)):
		sheet.info.text = draft.note
		return
	detach()
	proposal = draft
	stamp = _ticket()
	var data := draft.recipe
	var cost := "Astra may incur charges." if tier()=="astra" else "Terra Free."
	var label := "New design" if scope.is_empty() else "Repair "+", ".join(scope)
	var body := "%s  ·  %s  ·  %s\nPlay %s at %s   /   %s   /   sockets %s\nLocks %s   /   %s\n\n%s\n\n" % [
		label,draft.plan.model,batch.text,data.selection_size,data.at,data.brief.orientation,data.brief.sockets,data.locked,data.brief.clearance,data.direction]
	body += "Enqueue starts %d real job(s) on Main. %s Closing this window after submission does not cancel work.\n" % [draft.plan.jobs.size(),cost]
	body += "\nShared guide\n"+Plan.GUIDE
	for job: Dictionary in draft.plan.jobs: body += "\n\n"+job.id+"\n"+job.prompt
	ready_to_send = true
	_popup("Review request · "+cost,body,true)


func submit() -> void:
	if not ready_to_send: return
	ready_to_send = false
	if proposal==null or stamp!=_ticket() or not sheet._check() or not row.visible:
		sheet.info.text = "Request expired. Review the brief again."
		return
	var result := queue.submit(batch.text,tier(),proposal.plan)
	if not result.ok:
		sheet.info.text = result.error
		return
	sheet._clear()
	watching = true
	next = 0
	status.text = "Submitting…"
	sheet.info.text = "Waiting for Queue.cmd. Closing detaches. Read by batch ID to resume."


func tick() -> void:
	if not watching or Time.get_ticks_msec()<next: return
	next = Time.get_ticks_msec()+1400
	if not sheet.visible or not sheet._check() or _ticket()!=stamp:
		watching = false
		return
	var sent := queue.poll()
	if sent.state=="submitting": return
	if sent.state=="failed" and sent.batch==batch.text:
		watching = false
		status.text = "Check batch"
		sheet.info.text = sent.error
		return
	_load(false)


func details() -> void:
	if report.is_empty(): return
	var text := status.tooltip_text+"\n\n"
	for item: Dictionary in report.jobs:
		text += item.id+"\n"+JSON.stringify(item.api,"  ")+"\n"+item.job.guide+"\n"+item.job.prompt+"\n"+item.reply+"\n\n"
	_popup("Job details · "+batch.text,text,false)


func read_batch(root: String = "") -> void:
	if not sheet._check(): return
	var original := Queue.read_plan(batch.text,tier(),root)
	if original.is_empty():
		sheet.info.text = "No readable plan yet for this ID and tier. Read again once dispatched."
		return
	var restored := Plan.new()
	if not restored.restore(sheet,batch.text,tier(),original):
		sheet.info.text = restored.note
		return
	sheet._refreshing = true
	count.value = original.jobs.size()
	edge.select(restored.attachment)
	sheet._refreshing = false
	proposal = restored
	stamp = _ticket()
	watching = false
	_load(true,root)


func _count(key: String) -> String:
	return str(int(report.status[key])) if report.status.has(key) else "?"


func _load(manual: bool, root: String = "") -> void:
	var current := Queue.inspect(batch.text,tier(),proposal.plan,root)
	if not current.ok:
		watching = false
		status.text = "Check batch"
		sheet.info.text = current.error
		return
	report = current
	var results: Array = proposal.decode(report)
	var pending := false
	var notes := PackedStringArray()
	var summary := PackedStringArray()
	for item: Dictionary in proposal.states:
		pending = pending or item.state in ["queued","running","waiting"]
		var tokens: Variant = item.get("tokens",{}).get("usage")
		var detail := "" if tokens==null else " · %d tokens"%tokens
		notes.append(item.id+"   "+item.state+detail+"   "+item.error)
		summary.append(item.id.right(1).to_upper()+" "+String(item.state))
	var running: bool = pending or report.jobs.is_empty()
	var counts := "%s queued · %s live"%[_count("queued"),_count("in_flight")]
	status.text = counts if running else "%d / %d editable"%[results.size(),proposal.plan.jobs.size()]
	status.tooltip_text = report.state+" · "+counts+"\n"+"\n".join(notes)
	status.disabled = false
	if running and not manual:
		sheet.info.text = " · ".join(summary)+"   Read to compare available takes now."
		return
	watching = running and results.is_empty() and root.is_empty()
	sheet._clear()
	if not results.is_empty():
		sheet.variants = results
		sheet._repair_keys = proposal.request.keys.duplicate()
		sheet._show("repair" if not proposal.request.parent.is_empty() else "design")
	sheet.info.text = " · ".join(summary)+("  ·  Read for updates" if running else "  ·  Click job count for receipts")
	if not results.is_empty(): sheet.info.text += "\n"+sheet.join_note.tooltip_text.get_slice("\n",0)
	sheet.info.tooltip_text = status.tooltip_text
