extends VBoxContainer

## One optional PAINT tool. Drag records an irregular mask. Readback borrows
## the editor's mailbox. Only Accept can submit an ordinary acknowledged edit.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Proof = preload("res://scripts/depth/workbench_pattern_proof.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
var _proof := Proof.new()
var _plane := "play"
var _awaiting := false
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
	recipe.add_item(Patch.PIPE)
	recipe.size_flags_horizontal = SIZE_EXPAND_FILL
	recipe.tooltip_text = "Deck joins two fixed floors. Bond patches gaps. Pipe lays copper runs with banded couplings."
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
	_button(row,"Use result","Commit editable cells only. Detach this recipe if revising.",accept.bind(false),apply_once)
	_button(row,"Keep recipe","Commit cells and keep the mask, seed, protected areas and before-image.",accept.bind(true),retain)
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
	_sync_target()
	if not _proof.expected.is_empty():
		var layers: Node = editor.bench.strata
		if _proof.frame != layers.presenter or not layers.presenter.effective_visible(_plane) \
				or layers.layer_owner.generation() != _proof.expected.generation \
				or Document.plane(layers._document,_plane).revision != _proof.expected.revision \
				or Document.plane(layers._document,_plane).locked or not editor.host.paused:
			cancel()
			_say("Layer changed. Preview again.",true)
	if not _regions_current():
		cancel()
		_refresh()
	if not _source.is_empty() and not _current():
		cancel()
		_say("Source changed. Preview again.",true)
	if _awaiting and not editor.busy():
		_awaiting = false
		status.text = editor._message
	_update_controls()


func _update_controls() -> void:
	var blocked: bool = editor.busy() or not editor.host.paused or _pending or _comparing_materials()
	region.disabled = blocked
	recipe.disabled = blocked
	seed_number.editable = not blocked
	reroll.disabled = blocked or spec.is_empty()
	compare.disabled = blocked or not candidate.get("ok",false)
	apply_once.disabled = compare.disabled or not compare.button_pressed
	retain.disabled = apply_once.disabled


func _sync_target() -> void:
	var layers: Node = editor.bench.strata
	var target: String = layers.active_layer() if is_instance_valid(layers) else "play"
	if target == _plane: return
	_plane = target
	region.visible = target == "play"
	retain.visible = target == "play"
	recipe.set_item_disabled(0,target != "play")
	if target != "play" and recipe.selected == 0: recipe.select(2)
	cancel()


func _say(message: String, fault: bool = false) -> bool:
	status.text = message
	status.modulate = Color("ffb687") if fault else Color("90dccc")
	editor._say(message)
	return not fault


func _hint() -> void:
	status.text = ["Drag between steel or masonry floor edges.","Drag to fit brickwork.","Drag to fit a copper line."][recipe.selected]
	if _plane != "play": status.text = _plane.capitalize()+" · visual. "+status.text
	status.text += " Right-drag to protect."
	status.modulate = Color("9ab3c3")


func _compare() -> void:
	compare.text = "Proposed" if compare.button_pressed else "Current"
	if not _proof.expected.is_empty() and not _proof.display(compare.button_pressed):
		candidate = {}
		_say(_proof.error,true)
	_update_controls()


func cancel() -> void:
	_proof.clear()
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
	recipe.select([Patch.DECK,Patch.REPAIR,Patch.PIPE].find(spec.recipe))
	seed_number.set_value_no_signal(int(spec.seed))
	_locks = spec.locks.duplicate(true)
	_say("Play · seed %d. Try Next seed." % spec.seed)


func gesture(job: Dictionary, lock: bool) -> void:
	_sync_target()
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
	spec = Patch.draft(recipe.get_item_text(recipe.selected),samples,int(job.radius),int(seed_number.value),_locks)
	spec.plane = _plane
	preview()


func _regions_current() -> bool:
	if not editor.bench.applied.has("gen_regions"): return _seen.is_empty()
	return is_same(_seen,editor.bench.applied.gen_regions)


func _comparing_materials() -> bool:
	return is_instance_valid(editor.shelf) and editor.shelf.compare.button_pressed


func _current() -> bool:
	return editor.host.paused and editor.tool_name() == "GEN brush" and editor.paint_mode_active() \
		and editor._source(editor._current()) == _source and editor.bench.strata_play_edit_reason().is_empty()


func preview() -> bool:
	if spec.is_empty() or editor.busy() or not editor.host.paused: return false
	_ticket += 1
	candidate = {}
	spec.seed = int(seed_number.value)
	spec.locks = _locks.duplicate(true)
	var extent: Vector2i = editor.extent()
	var area := Patch.bounds(spec,extent)
	if _plane != "play": return _preview_rear(area,extent)
	if not editor._ready_to_author(): return false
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
	candidate = Patch.plan(spec,extent,receipt.materials,_protected())
	if not candidate.ok:
		_say(candidate.error,true)
		return
	compare.set_pressed_no_signal(true)
	_compare()
	_say("Play · %d changes · preserved edits %d" % [candidate.before.size(),candidate.overrides])


# Scoped locks from other GEN and art transactions are read without copying
# those records into this recipe. Local protected ports move with the asset.
func _protected() -> Array:
	var boxes := []
	for row: Dictionary in editor.bench.applied.get("gen_regions",[]):
		if row.plane == _plane: boxes.append_array(row.locks)
	for row: Dictionary in editor.bench.applied.get("art_receipts",[]):
		if row.plane != _plane: continue
		boxes.append_array(row.locks)
		for box: Array in row.asset.brief.protect:
			boxes.append([box[0]+row.target[0],box[1]+row.target[1],box[2],box[3]])
		for socket: Array in row.asset.brief.sockets:
			boxes.append([socket[0]+row.target[0],socket[1]+row.target[1],1,1])
	return boxes


func _preview_rear(area: Rect2i, extent: Vector2i) -> bool:
	_proof.clear()
	var layers: Node = editor.bench.strata
	if not layers._edit_ready(_plane): return _say(editor.bench.message,true)
	var snapshot: Dictionary = layers.layer_owner.capture_region(_plane,area)
	if not snapshot.get("ok",false): return _say(snapshot.get("error","Capture refused."),true)
	var plan := Patch.plan(spec,extent,snapshot.materials,_protected())
	if not plan.ok: return _say(plan.error,true)
	plan.masked = 0
	if not _proof.inspect(layers,plan,true): return _say(_proof.error,true)
	candidate = plan
	compare.set_pressed_no_signal(true)
	compare.text = "Proposed"
	return _say("%s · %d new cells. Play stays unchanged." % [_plane.capitalize(),_proof.cells.size()/3])


func has_candidate() -> bool:
	return candidate.get("ok",false)


func accept(keep: bool) -> bool:
	if not compare.button_pressed: return _say("Switch to Proposed before accepting.",true)
	if not is_visible_in_tree() or _comparing_materials(): return _say("Return to the GEN preview before accepting.",true)
	if _plane != "play":
		if keep or not candidate.get("ok",false) or _proof.expected.is_empty(): return false
		if not _proof.apply(editor.bench.strata):
			candidate = {}
			return _say(_proof.error,true)
		cancel()
		return _say("Applied to "+_plane.capitalize()+" · layer Undo.")
	if not candidate.get("ok",false) or _pending or editor.busy() or not _current() or not _regions_current():
		return _say("Preview the current source before accepting.",true)
	var after := _seen.duplicate(true)
	if _index >= 0:
		if keep: after[_index] = candidate.spec
		else: after.remove_at(_index)
	elif keep: after.append(candidate.spec)
	if not editor.commit_proposal(candidate.cells,candidate.before,"gen_regions",after,"GEN "+str(spec.recipe)): return false
	cancel()
	_awaiting = true
	status.text = "Awaiting PAINT receipt…"
	return true


func clip() -> Dictionary:
	if _plane != "play" or not compare.button_pressed or not candidate.get("ok",false): return {}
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
		var pins: Array = candidate.get("pins",spec.get("pins",[]))
		for pin: Variant in pins:
			var cell := Vector2(pin[0],pin[1])
			overlay.draw_circle(overlay._point(cell+Vector2(0.5,0.5)),5,Color("48f5ef"),false,2)
		var conflict: Vector2i = candidate.get("conflict",Vector2i(-1,-1))
		if conflict.x >= 0: overlay.draw_circle(overlay._point(Vector2(conflict)),8,Color("ff6247"),false,3)
		if not lit and not clip().is_empty():
			for row: Array in candidate.spec.owned:
				overlay._draw_region(Rect2i(row[0],row[1],row[2],row[3]),overlay._material_tint(row[4]))


func draw_rear_guide(overlay: Control, drawing: Dictionary) -> void:
	for box: Array in _locks:
		overlay._region(Rect2i(box[0],box[1],box[2],box[3]),Color("f5ac38"))
	if drawing.get("tool") != "GEN brush": return
	var a: Vector2i = drawing.anchor
	var b: Vector2i = drawing.cursor
	if drawing.protect:
		overlay._region(Rect2i(a.min(b),a.max(b)-a.min(b)+Vector2i.ONE),Color("f5ac38"))
	elif drawing.points.size() > 1:
		var frame: Control = editor.bench.strata.presenter
		var start: Vector2 = frame.layer_to_screen(Vector2(a)+Vector2(0.5,0.5),_plane)
		var scale: Vector2 = frame._content.size/frame._view_size
		var points := PackedVector2Array()
		for p: Vector2i in drawing.points: points.append(start+Vector2(p-a)*scale)
		overlay.draw_polyline(points,Color("41c9f04d"),(2*drawing.radius+1)*scale.x)
