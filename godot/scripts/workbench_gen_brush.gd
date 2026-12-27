extends VBoxContainer

## One optional PAINT tool. Drag records an irregular mask. Readback borrows
## the editor's mailbox. Only Accept can submit an ordinary acknowledged edit.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
var editor: Control
var region := OptionButton.new()
var recipe := OptionButton.new()
var seed_number := SpinBox.new()
var status := Label.new()
var reroll := Button.new()
var compare := Button.new()
var apply_once := Button.new()
var retain := Button.new()
var spec := {}
var candidate := {}
var _seen: Array = []
var _ticket := 0
var _source := {}
var _pending := false
var _locks := []
var _index := -1


func _button(row: Control, caption: String, hint: String, action: Callable, item := Button.new()) -> Button:
	item.text = caption
	item.tooltip_text = hint
	item.focus_mode = FOCUS_NONE
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.clip_text = true
	item.pressed.connect(action)
	row.add_child(item)
	return item


func _line() -> HBoxContainer:
	var row := HBoxContainer.new()
	add_child(row)
	return row


func mount(owner_editor: Control) -> void:
	editor = owner_editor
	visible = false
	region.fit_to_longest_item = false
	region.clip_text = true
	region.tooltip_text = "Select a retained Play region to compare a revision, or draw a new one."
	add_child(region)
	region.item_selected.connect(choose)
	var row := _line()
	recipe.add_item(Patch.DECK)
	recipe.add_item(Patch.REPAIR)
	recipe.size_flags_horizontal = SIZE_EXPAND_FILL
	recipe.tooltip_text = "Deck joins two fixed floors. Bond fits staggered brickwork around existing paint."
	recipe.item_selected.connect(func(_index: int) -> void:
		cancel()
		region.select(0)
		_hint())
	row.add_child(recipe)
	seed_number.min_value = 0
	seed_number.max_value = 1000000
	seed_number.value = 17
	seed_number.custom_minimum_size.x = 84
	seed_number.tooltip_text = "Local seed · changing it only previews a new result"
	seed_number.value_changed.connect(func(_value: float) -> void:
		if not spec.is_empty(): preview()
	)
	row.add_child(seed_number)
	row = _line()
	_button(row,"Next seed","Compare a variant within this stroke and its locks",func() -> void:
		seed_number.value = posmod(int(seed_number.value)+1,1000001),reroll)
	_button(row,"Proposed","Switch between current cells and the proposal",_compare,compare)
	compare.toggle_mode = true
	compare.set_pressed_no_signal(true)
	row = _line()
	_button(row,"Result","Commit editable cells only. Detach this recipe if revising.",accept.bind(false),apply_once)
	_button(row,"Recipe","Commit cells and keep the mask, seed, protected areas and before-image.",accept.bind(true),retain)
	row = _line()
	_button(row,"Cancel","Keep the current version · Escape",cancel)
	_button(row,"Brush","Discard the proposal and return to ordinary paint",editor.select_tool.bind("Brush"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(status)
	_refresh()
	_hint()


func _refresh() -> void:
	var current: Array = editor.bench.applied.get("gen_regions",[])
	_seen = current
	region.clear()
	region.add_item("New · Play")
	for i: int in current.size():
		var r: Dictionary = current[i]
		region.add_item("%s %d · %d" % [r.recipe,i+1,r.seed])
		var pos: Array = r.path[0]
		region.set_item_tooltip(i+1,"Play · %d, %d · radius %d · %d locks" % [pos[0],pos[1],r.radius,r.locks.size()])
	region.select(0)


func _process(_delta: float) -> void:
	var active: bool = editor.paint_mode_active() and editor.tool_name() == "GEN brush"
	if not active and visible: cancel()
	visible = active
	if not active: return
	if status.text == "Awaiting PAINT receipt…" and not editor.busy(): status.text = editor._message
	if not is_same(_seen,editor.bench.applied.get("gen_regions",_seen)) or (not _seen.is_empty() and not editor.bench.applied.has("gen_regions")):
		cancel()
		_refresh()
	if not _source.is_empty() and not _current():
		cancel()
		_say("Source changed. Preview again.",true)
	var blocked: bool = editor.busy() or not editor.host.paused or _pending
	region.disabled = blocked
	recipe.disabled = blocked
	seed_number.editable = not blocked
	reroll.disabled = blocked or spec.is_empty()
	compare.disabled = blocked or not candidate.get("ok",false)
	apply_once.disabled = compare.disabled
	retain.disabled = compare.disabled


func _say(message: String, fault: bool = false) -> bool:
	status.text = message
	status.modulate = Color("ffb687") if fault else Color("90dccc")
	editor._say(message)
	return not fault


func _hint() -> void:
	status.text = "Drag between floor edges." if recipe.selected == 0 else "Drag through gaps to fit brickwork."
	status.text += " Right-drag to protect."
	status.modulate = Color("9ab3c3")


func _compare() -> void:
	compare.text = "Proposed" if compare.button_pressed else "Current"


func cancel() -> void:
	_ticket += 1
	_pending = false
	spec = {}
	candidate = {}
	_source = {}
	_locks = []
	_index = -1
	if region.item_count: region.select(0)
	_hint()


func choose(slot: int) -> void:
	cancel()
	if slot <= 0 or slot > _seen.size(): return
	region.select(slot)
	_index = slot-1
	spec = _seen[_index].duplicate(true)
	recipe.select(0 if spec.recipe == Patch.DECK else 1)
	seed_number.set_value_no_signal(int(spec.seed))
	_locks = spec.locks.duplicate(true)
	_say("Play · seed %d. Try Next seed." % spec.seed)


func gesture(job: Dictionary, lock: bool) -> void:
	if lock:
		var a: Vector2i = job.anchor
		var b: Vector2i = job.cursor
		var low := a.min(b)
		var size := a.max(b)-low+Vector2i.ONE
		_locks.append([low.x,low.y,size.x,size.y])
		if spec.is_empty(): _say("Protected %d × %d. Drag a mask." % [size.x,size.y])
		else: preview()
		return
	if _index >= 0:
		_say("Choose New to draw another region.",true)
		return
	var samples: Array = job.stroke.duplicate()
	if samples.is_empty() or samples.back() != job.cursor: samples.append(job.cursor)
	spec = Patch.draft(Patch.DECK if recipe.selected == 0 else Patch.REPAIR,
		samples,int(job.radius),int(seed_number.value),_locks)
	preview()


func _current() -> bool:
	return editor.host.paused and editor.tool_name() == "GEN brush" and editor.paint_mode_active() \
		and editor._source(editor._current()) == _source and editor.bench.strata_play_edit_reason().is_empty()


func preview() -> bool:
	if spec.is_empty() or editor.busy() or not editor._ready_to_author(): return false
	_ticket += 1
	candidate = {}
	spec.seed = int(seed_number.value)
	spec.locks = _locks.duplicate(true)
	var extent: Vector2i = editor.extent()
	var area := Patch.bounds(spec,extent)
	_source = editor._source(editor._current())
	if not editor._queue_capture("gen_context",area):
		return _say(editor._message,true)
	editor._operation.completion = _captured.bind(_ticket,extent)
	_pending = true
	return _say("Reading Play · no writes")


func _captured(receipt: Dictionary, ticket: int, extent: Vector2i) -> void:
	if ticket != _ticket: return
	_pending = false
	if receipt.get("status","") != "completed" or not _current() or _source != receipt.source:
		_say(str(receipt.get("reason","Source changed. Preview again.")),true)
		return
	candidate = Patch.plan(spec,extent,receipt.materials)
	if not candidate.ok:
		_say(candidate.error,true)
		return
	compare.set_pressed_no_signal(true)
	_compare()
	_say("Play · %d changed · %d overrides kept. Choose Result or Recipe." % [candidate.before.size(),candidate.overrides])


func accept(keep: bool) -> bool:
	if not candidate.get("ok",false) or _pending or editor.busy() or not _current() or not is_same(editor.bench.applied.get("gen_regions",_seen),_seen):
		return _say("Preview the current source before accepting.",true)
	var after := _seen.duplicate(true)
	if _index >= 0:
		if keep: after[_index] = candidate.spec
		else: after.remove_at(_index)
	elif keep: after.append(candidate.spec)
	if not editor.commit_proposal(candidate.cells,candidate.before,"gen_regions",after,"GEN "+str(spec.recipe)): return false
	cancel()
	status.text = "Awaiting PAINT receipt…"
	return true


func clip() -> Dictionary:
	if not compare.button_pressed or not candidate.get("ok",false): return {}
	return candidate.clip


func draw_guide(overlay: Control, lit: bool) -> void:
	for lock: Array in _locks:
		overlay._draw_region(Rect2i(lock[0],lock[1],lock[2],lock[3]),Color("f5ac3826"),Color("f5ac38"))
	var points := PackedVector2Array()
	if editor.dragging and editor.drag_erase:
		overlay._draw_region(editor.drag_region(),Color("f5ac3826"),Color("f5ac38"))
	elif editor.dragging:
		for p: Vector2i in editor.stroke: points.append(overlay._point(Vector2(p)+Vector2(0.5,0.5)))
		if points.size() > 1: overlay.draw_polyline(points,Color("41c9f04d"),(2*editor.radius()+1)*overlay._scale.x)
	elif not spec.is_empty():
		for p: Array in spec.path: points.append(overlay._point(Vector2(p[0],p[1])+Vector2(0.5,0.5)))
		if points.size() > 1 and not candidate.get("ok",false): overlay.draw_polyline(points,Color("53cfd990"),2)
		for p: Vector2i in candidate.get("pins",[]):
			overlay.draw_circle(overlay._point(Vector2(p)+Vector2(0.5,0.5)),5,Color("48f5ef"),false,2)
		var conflict: Vector2i = candidate.get("conflict",Vector2i(-1,-1))
		if conflict.x >= 0: overlay.draw_circle(overlay._point(Vector2(conflict)),8,Color("ff6247"),false,3)
		if not lit and not clip().is_empty():
			for row: Array in candidate.spec.owned:
				overlay._draw_region(Rect2i(row[0],row[1],row[2],row[3]),overlay._material_tint(row[4]))
