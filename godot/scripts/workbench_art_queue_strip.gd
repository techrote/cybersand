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


func mount(window: Window, column: Control) -> void:
	sheet = window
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
	sheet._button(row,"New","Choose an unused batch name and keep the brief.",fresh)
	fetch = sheet._button(row,"Read","Check receipts and load finished takes from this batch. No submission.",read_batch)
	status = sheet._button(row,"Jobs","Inspect the full request, job receipts and replies.",details)
	status.clip_text = true
	status.custom_minimum_size.x = 150
	status.disabled = true
	window.add_child(review)
	review.exclusive = true
	review.get_ok_button().text = "Enqueue"
	review.confirmed.connect(submit)
	review.add_child(raw)
	raw.custom_minimum_size = Vector2(420,235)
	raw.editable = false
	raw.add_theme_color_override("font_readonly_color",Color("e2eff6"))
	raw.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	raw.add_theme_font_size_override("font_size",14)


func tier() -> String:
	return "astra" if sheet.engine_choice.selected==3 else "terra"


func fresh() -> void:
	batch.text = "wb-"+Crypto.new().generate_random_bytes(6).hex_encode()
	sheet._edited()


func detach() -> void:
	watching = false
	proposal = null
	report = {}
	status.text = "Jobs"
	status.disabled = true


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
	_popup("Review request · "+cost,body,true)


func submit() -> void:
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
	var counts := "%s queued · %s live"%[report.status.get("queued","?"),report.status.get("in_flight","?")]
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
	sheet.info.tooltip_text = status.tooltip_text
