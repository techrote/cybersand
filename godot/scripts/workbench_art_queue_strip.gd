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
var inspect_job := OptionButton.new()
var controls := HBoxContainer.new()
var recovered := []
var update_history_at := 0
var background := false
var review := ConfirmationDialog.new()
var raw := TextEdit.new()
const Inbox = preload("res://scripts/workbench_art_inbox.gd")
var queue := Inbox.new()
var shelf := preload("res://scripts/workbench_art_take_shelf.gd").new()
var briefs := preload("res://scripts/workbench_art_briefs.gd").new()
var mount_point := preload("res://scripts/workbench_art_mount.gd").new()
var incoming_ticket := []
var history := []
var jump := ""
var revision := 1
var series := ""
var take := ""
var retry_of := ""
var quick: MenuButton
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
	mount_point.mount(sheet,row)
	for option: String in Plan.EDGES: edge.add_item(option)
	row.add_child(edge)
	edge.item_selected.connect(func(_i: int) -> void:
		mount_point.reset()
		sheet._edited())
	edge.tooltip_text = "New design sockets. Repairs keep the original attachment."
	sheet._label(row,"Takes")
	count.min_value = 1
	count.allow_greater = true
	count.max_value = 24
	count.value = 3
	count.value_changed.connect(func(_v: float) -> void: sheet._edited())
	row.add_child(count)
	batch.placeholder_text = "Batch ID"
	batch.tooltip_text = "New ID for each submission. Enter a previous ID and Read to resume."
	batch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	batch.custom_minimum_size.x = 92
	batch.text_changed.connect(func(_s: String) -> void: sheet._edited())
	row.add_child(batch)
	recent.text = "Jobs"
	recent.tooltip_text = "Recall a local batch ID. Read checks the original context."
	recent.about_to_popup.connect(_history)
	recent.get_popup().index_pressed.connect(_recall)
	sheet.scope.get_parent().add_child(recent)
	sheet._button(row,"New","Choose an unused batch name and keep the brief.",fresh)
	fetch = sheet._button(row,"Read","Check receipts and load finished takes from this batch. No submission.",_read_recalled)
	status = sheet._button(row,"Jobs","Inspect the full request, job receipts and replies.",details)
	status.clip_text = true
	status.custom_minimum_size.x = 115
	status.disabled = true
	quick = MenuButton.new()
	quick.text = "Enqueue"
	quick.tooltip_text = "Submit directly to the selected live queue. Review brief or Review repair shows the complete payload first."
	quick.get_popup().add_item("New design")
	quick.get_popup().add_item("Repair checked parts")
	quick.get_popup().index_pressed.connect(func(i: int) -> void:
		if i==0: prepare([],true)
		else: sheet.repair(true))
	sheet.model_row.add_child(quick)
	briefs.install(sheet,sheet.model_row)
	window.add_child(review)
	review.exclusive = true
	review.get_ok_button().text = "Enqueue"
	review.confirmed.connect(submit)
	review.canceled.connect(func() -> void: ready_to_send = false)
	var box := VBoxContainer.new()
	review.add_child(box)
	box.add_child(controls)
	inspect_job.fit_to_longest_item = false
	inspect_job.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(inspect_job)
	inspect_job.item_selected.connect(_job)
	sheet._button(controls,"Revise one","Bring just this request back to the sheet without submitting.",_revise_job)
	sheet._button(controls,"Copy","Copy the selected job bundle.",func() -> void: DisplayServer.clipboard_set(raw.text))
	box.add_child(raw)
	raw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raw.custom_minimum_size = Vector2(420,235)
	raw.editable = false
	raw.add_theme_color_override("font_readonly_color",Color("e2eff6"))
	raw.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	raw.add_theme_font_size_override("font_size",14)


func mode(active: bool) -> void:
	row.visible = active
	quick.visible = active
	briefs.menu.visible = active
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


func current_history() -> void:
	history = Inbox.recent()
	var n := 0
	recovered.clear()
	for item: Dictionary in history:
		if item.pending:
			n+=1
			if not watching or item.batch!=batch.text: recovered.append(item)
	recent.text = "Jobs" if not n else "Jobs (%d)"%n
	update_history_at = Time.get_ticks_msec()+4000 if n else 0


func _history() -> void:
	current_history()
	var menu := recent.get_popup()
	menu.clear()
	for record: Dictionary in history:
		var saved: Variant = record.get("brief_revision",record.tags.get("revision",1))
		var r: int = int(saved) if Queue._natural(saved) else 1
		var state: String = ("%d returned"%record.completed) if record.state=="complete" else record.state
		if record.failed or record.incomplete or record.rejected:
			state = "%d complete · %d failed · %d incomplete · %d refused"%[record.completed,record.failed,record.incomplete,record.rejected]
		if record.pending: state = "%d/%d returned"%[record.completed,record.total]
		if record.uncertain: state += " · %d uncertain"%record.uncertain
		var origin: String = str(Vector2i(record.at[0],record.at[1])) if record.at.size()==2 else ""
		menu.add_item("%s · %s · %s  %s  r%d"%[record.batch,record.tier,state,origin,r])
		menu.set_item_tooltip(menu.item_count-1,"Return to the original footprint on this layer and load replies. Nothing is sent.")
	if history.is_empty():
		menu.add_item("No saved jobs")
		menu.set_item_disabled(0,true)


func _recall(index: int) -> void:
	var record: Dictionary = history[index]
	var plan := Inbox.read_plan(record.batch,record.tier)
	if plan.is_empty(): return
	var data: Variant = JSON.parse_string(plan.jobs[0].prompt)
	var area := Plan.Context.rect(data)
	if not area.has_area() or not data.get("brief") is Dictionary: return
	if data.brief.get("plane")!=sheet.panel.target_plane():
		sheet.info.text = "Select the "+str(data.brief.get("plane"))+" layer and recall this batch there."
		return
	var engine := 2 if record.tier=="terra" else 3
	sheet.engine_choice.select(engine)
	sheet._engine(engine)
	batch.text = record.batch
	if area==sheet.area:
		_read_recalled()
		return
	if not sheet.panel.focus_area(area): return
	jump = record.batch
	sheet.hide()
	if not sheet.open(): jump = ""


func captured() -> void:
	shelf.reset()
	mount_point.reset()
	mount_point.vary = ""
	take = ""
	retry_of = ""
	series = ""
	revision = 1
	current_history()
	if not jump.is_empty():
		batch.text = jump
		jump = ""
		_read_recalled()


func _read_recalled() -> void:
	if not sheet._check(): return
	detach()
	sheet.send.disabled = true
	sheet._fresh = false
	read_batch()
	if report.get("batch")==batch.text and report.get("tier")==tier() and sheet._check():
		var navigation: Node = sheet.panel.editor.bench.camera_navigation
		if navigation!=null: navigation.reveal_selection(sheet)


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
			# A pin may meet an existing shoulder inside the footprint.
			var perimeter := x==0 or y==0 or x==size.x-1 or y==size.y-1
			if perimeter and Rect2i(Vector2i.ZERO,size).has_point(neighbour): continue
			var world := at+neighbour
			if not cut.has_point(world): continue
			if rim[(world.y-cut.position.y)*cut.size.x+world.x-cut.position.x]:
				hit += 1
				if not visited[index]:
					stack.append(index)
					visited[index] = 1
				break
	var interior: bool = sockets.any(func(p: Array) -> bool: return p[0]>0 and p[0]<size.x-1 and p[1]>0 and p[1]<size.y-1)
	var caption := "%d/%d sockets · %d %s contacts"%[coverage,sockets.size(),hit,"anchor" if interior else "rim"]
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
	controls.visible = not ask
	review.get_ok_button().visible = ask
	review.get_ok_button().text = "Enqueue "+tier().capitalize()
	review.get_cancel_button().text = "Cancel" if ask else "Close"
	raw.text = content
	raw.scroll_vertical = 0
	review.popup_centered_clamped(Vector2i(724,422),0.94)


func prepare(scope: Array, direct := false) -> void:
	if not sheet._check(): return
	if not Queue.safe_name(batch.text):
		sheet.info.text = "Use a unique batch ID with letters, digits, - or _."
		return
	if not Inbox.read_plan(batch.text,tier()).is_empty(): fresh()
	var options := {"revision":revision,"series":batch.text if series.is_empty() else series,
		"take":take,"retry_of":retry_of,"sockets":mount_point.sockets,"vary":mount_point.vary,"lanes":mini(8,int(count.value))}
	var draft := Plan.new()
	if not draft.build(sheet,batch.text,tier(),scope,edge.selected,int(count.value),options):
		sheet.info.text = draft.note
		return
	detach()
	proposal = draft
	stamp = _ticket()
	var data := draft.recipe
	var label := "New design" if scope.is_empty() else "Repair "+", ".join(scope)
	var body := "%s  ·  %s  ·  %s  ·  r%d\n%s %s at %s   /   %s   /   sockets %s\nLocks %s   /   %s\n\n%s\n\n%s\n" % [
		label,draft.plan.model,batch.text,revision,data.brief.plane.capitalize(),data.selection_size,data.at,
		data.brief.orientation,data.brief.sockets,data.locked,data.brief.clearance,data.direction,data.brief.vary]
	body += "\nEnqueue starts %d live job(s). Closing detaches. Jobs continue on Main.\n\nGuide\n"%[draft.plan.jobs.size()]+draft.plan.jobs[0].guide
	for job: Dictionary in draft.plan.jobs: body += "\n\n"+job.id+"\n"+job.prompt
	ready_to_send = true
	if direct: submit()
	else: _popup("Brief · "+tier().capitalize(),body,true)


func submit() -> void:
	if not ready_to_send: return
	ready_to_send = false
	if proposal==null or stamp!=_ticket() or not sheet._check() or not row.visible:
		sheet.info.text = "Request expired. Review the brief again."
		return
	var result := queue.submit(batch.text,tier(),proposal.plan,{"revision":revision,"series":proposal.recipe.series,"retry_of":retry_of})
	if not result.ok:
		sheet.info.text = result.error
		return
	series = proposal.recipe.series
	revision += 1
	current_history()
	if retry_of.is_empty(): sheet._clear()
	watching = true
	next = 0
	status.text = "Submitting…"
	sheet.info.text = "Waiting for Queue.cmd. Keep editing elsewhere. Jobs reopens this request."


func tick() -> void:
	if queue.busy():
		var item := queue.take()
		if item.is_empty(): return
		if background:
			background = false
			if recovered.is_empty() and sheet.visible and not watching: update_history_at = Time.get_ticks_msec()+4000
			return
		if watching and incoming_ticket==_ticket() and stamp==_ticket() and sheet.visible and sheet._check():
			_loaded(item,false)
		return
	if not watching:
		if sheet.visible and recovered.is_empty() and update_history_at and Time.get_ticks_msec()>=update_history_at:
			current_history()
		if sheet.visible and not recovered.is_empty():
			var job: Dictionary = recovered.pop_front()
			background = queue.refresh(job.batch,job.tier)
		return
	if Time.get_ticks_msec()<next: return
	next = Time.get_ticks_msec()+1800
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
	incoming_ticket = _ticket()
	queue.refresh(batch.text,tier(),proposal.plan)


func details() -> void:
	if report.is_empty() or report.jobs.is_empty(): return
	ready_to_send = false
	inspect_job.clear()
	for i: int in report.jobs.size():
		var state: Dictionary = proposal.states[i]
		var use: Variant = report.jobs[i].api.get("usage")
		var tokens := "usage unknown" if use==null else "%d tok"%use
		inspect_job.add_item("%s · %s · %s"%[state.id,state.state,tokens])
	_job(0)
	_popup("Jobs · "+batch.text,raw.text,false)


func _job(index: int) -> void:
	if index>=report.jobs.size(): return
	var item: Dictionary = report.jobs[index]
	var state: Dictionary = proposal.states[index]
	raw.text = "%s  ·  %s   ·   %s\n%s\n\nReceipt\n%s\n\nResponse\n%s\n\nPrompt\n%s\n\nGuide\n%s"%[
		item.id,report.plan.model,state.state,state.error,JSON.stringify(item.api,"  "),
		item.reply,item.job.prompt,item.job.guide]
	raw.scroll_vertical = 0


func _revise_job() -> void:
	var index := inspect_job.selected
	if index<0 or index>=report.jobs.size(): return
	var id: String = report.jobs[index].id
	review.hide()
	shelf.retry_slot = -1
	for i: int in shelf.active.size():
		if shelf.choices[shelf.active[i]].id==id: shelf.retry_slot = i
	revise(report.batch,report.tier,id)


func read_batch(root: String = "") -> void:
	if not sheet._check(): return
	var original := Inbox.read_plan(batch.text,tier(),root)
	if original.is_empty():
		sheet.info.text = "No readable plan for this ID and tier yet."
		return
	var restored := Plan.new()
	if not restored.restore(sheet,batch.text,tier(),original):
		sheet.info.text = restored.note
		sheet.send.disabled = true
		return
	sheet._refreshing = true
	count.value = original.jobs.size()
	edge.select(restored.attachment)
	sheet._refreshing = false
	mount_point.reset(restored.recipe.brief.sockets)
	mount_point.vary = restored.recipe.brief.vary
	series = restored.recipe.get("series",batch.text)
	revision = int(restored.recipe.get("revision",1))+1
	retry_of = ""
	take = ""
	proposal = restored
	stamp = _ticket()
	watching = false
	_loaded(Inbox.inspect(batch.text,tier(),proposal.plan,root),true)


func _count(key: String) -> String:
	return str(int(report.status[key])) if report.status.has(key) else "?"


func _loaded(current: Dictionary, manual: bool) -> void:
	if not current.ok:
		watching = false
		status.disabled = true
		report = {}
		status.text = "Check batch"
		sheet.info.text = current.error
		return
	if proposal.recipe.has("revision") and not proposal.recipe.has("take"):
		var saved := Plan.new()
		if not saved.restore(sheet,current.batch,current.tier,current.plan):
			watching = false
			sheet.info.text = saved.note
			return
		proposal = saved
	report = current
	var results: Array = proposal.decode(report)
	var notes := PackedStringArray()
	var summary := PackedStringArray()
	var counts := {}
	var open := "%s queued · %s live"%[_count("queued"),_count("in_flight")]
	for item: Dictionary in proposal.states:
		var tokens: Variant = item.get("tokens",{}).get("usage")
		var detail := "" if tokens==null else " · %d tokens"%tokens
		notes.append(item.id+"   "+item.state+detail+"   "+item.error)
		counts[item.state] = counts.get(item.state,0)+1
	for key: String in counts:
		summary.append("%d %s"%[counts[key],key])
	watching = current.pending
	status.text = "%d / %d editable"%[results.size(),proposal.plan.jobs.size()]
	status.tooltip_text = report.state+" · "+open+"\n"+"\n".join(notes)
	status.disabled = false
	if not results.is_empty(): shelf.add(results,proposal,manual)
	elif manual: sheet._clear()
	if manual or not watching: current_history()
	var info := " · ".join(summary)
	if watching: info += " · "+open
	if report.cached: info += " · saved"
	if proposal.changed_count:
		info += " · %d changed since submission · held out"%proposal.changed_count
	if not results.is_empty():
		info += "\n"+sheet.join_note.tooltip_text.get_slice("\n",0)+"   ·   A/B/C ▾ for %d takes"%shelf.choices.size()
	sheet.info.text = info
	sheet.info.tooltip_text = status.tooltip_text


func revise(id: String, lane: String, job_id: String) -> void:
	var stored := Inbox.read_plan(id,lane)
	if stored.is_empty():
		sheet.info.text = "The original plan is unavailable."
		return
	var next_request := Plan.new()
	if not next_request.restore(sheet,id,lane,stored):
		sheet.info.text = next_request.note
		return
	for job: Dictionary in stored.jobs:
		if job.id!=job_id: continue
		var data: Dictionary = JSON.parse_string(job.prompt)
		sheet._refreshing = true
		mount_point.reset(data.brief.sockets)
		mount_point.vary = data.brief.vary
		edge.select(next_request.attachment)
		count.value = 1
		sheet._refreshing = false
		series = data.get("series",id)
		revision = int(data.get("revision",1))+1
		retry_of = job.id
		take = data.get("take","")
		if not next_request.request.parent.is_empty(): sheet._repair_keys = data.keys
		fresh()
		sheet.direction.grab_focus()
		sheet.info.text = "Revise "+job_id+" · r%d · %s · edit direction then enqueue. Other takes stay on the shelf."%[revision,tier().capitalize()]
		return
