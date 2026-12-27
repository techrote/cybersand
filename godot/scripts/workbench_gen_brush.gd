extends VBoxContainer

## One optional PAINT tool. Drag records an irregular mask. Readback borrows
## the editor's mailbox. Only Accept can submit an ordinary acknowledged edit.
const Patch = preload("res://scripts/workbench_gen_patch.gd")
const Mask = preload("res://scripts/workbench_gen_mask.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const HINTS := {
	"Deck":"Join two fixed floors in one drag.",
	"Bond":"Brush brickwork into gaps.",
	"Pipe":"Draw copper with banded joints.",
	"Glass":"Float glass in an aluminium grid.",
	"Bank":"Moss over earth and rock.",
	"Liner":"Hollow glazed shell. Check seams in Play."
}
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
var add_mode := Button.new()
var protect_mode := Button.new()
var only_mode := Button.new()
var replace_mode := Button.new()
var _only := []
var back := Button.new()
var _steps := []
var _job := {}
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
	region.tooltip_text = "Revise a recipe on this layer, or draw a new one."
	add_child(region)
	region.item_selected.connect(choose)
	var row := _line()
	recipe.add_item(Patch.DECK)
	for preset: String in Setup.GEN_SURFACES: recipe.add_item(preset)
	for i: int in recipe.item_count: recipe.set_item_tooltip(i,HINTS[recipe.get_item_text(i)])
	recipe.select(1)
	recipe.size_flags_horizontal = SIZE_EXPAND_FILL
	recipe.tooltip_text = "Compare another surface in the same footprint. Deck has its own pinned stroke."
	recipe.item_selected.connect(_change_preset)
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
	_button(row,"Add","Add an independent stroke. Each stroke uses the current radius.",_set_mode.bind(false),add_mode)
	_button(row,"Protect","Draw freehand holes. Right-drag a box in either mode.",_set_mode.bind(true),protect_mode)
	_button(row,"Only","Brush over the parts to keep. Add more picks or use Back. Outside stays as authored.",_set_mode.bind(false,true),only_mode)
	only_mode.toggle_mode = true
	add_mode.toggle_mode = true
	protect_mode.toggle_mode = true
	add_mode.set_pressed_no_signal(true)
	row = _line()
	_button(row,"Fill gaps","Toggle Replace to match the exact material and finish under the first stroke. Existing locks win.",_replace,replace_mode)
	replace_mode.toggle_mode = true
	_button(row,"Back","Remove the last draft stroke, protection or pick. Undo reverses an accepted edit.",_back,back)
	row = _line()
	_button(row,"Next seed","Compare a variant within this stroke and its locks",func() -> void:
		seed_number.value = posmod(int(seed_number.value)+1,1000001),reroll)
	_button(row,"Proposed","Switch between current cells and the proposal",_compare,compare)
	compare.toggle_mode = true
	compare.set_pressed_no_signal(true)
	row = _line()
	_button(row,"Keep result","Commit editable cells only. Detach this recipe if revising.",accept.bind(false),apply_once)
	_button(row,"Keep recipe","Keep this layer’s mask, seed, protected areas and approved subset. Other cells stay independent.",accept.bind(true),retain)
	row = _line()
	_button(row,"Cancel","Keep the current version · Escape",cancel)
	_button(row,"Brush","Discard the proposal and return to ordinary paint",editor.select_tool.bind("Brush"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.mouse_filter = MOUSE_FILTER_PASS
	add_child(status)
	_refresh()
	_hint()


func _records() -> Dictionary:
	if _plane == "play": return editor.bench.applied
	if not is_instance_valid(editor.bench.strata): return {}
	return Document.plane(editor.bench.strata._document,_plane)


func _refresh() -> void:
	var current: Array = _records().get("gen_regions",[])
	_seen = current
	region.clear()
	region.add_item("New · "+_plane.capitalize())
	for i: int in current.size():
		var r: Dictionary = current[i]
		region.add_item("%s · %s %d · %d" % [_plane.capitalize(),r.recipe,i+1,r.seed])
		var pos: Array = r.path[0]
		region.set_item_tooltip(i+1,"%s · %d, %d · %d strokes · %d locks" % [_plane.capitalize(),pos[0],pos[1],1+r.get("passes",[]).size(),r.locks.size()])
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
	add_mode.disabled = blocked
	protect_mode.disabled = blocked
	only_mode.disabled = blocked or spec.is_empty() or recipe.selected == 0
	replace_mode.disabled = blocked or _index >= 0 or recipe.selected == 0
	back.disabled = blocked or _steps.is_empty()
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
	recipe.set_item_disabled(0,target != "play")
	if target != "play" and recipe.selected == 0: recipe.select(2)
	cancel()
	_refresh()


func _say(message: String, fault: bool = false) -> bool:
	status.text = message
	status.tooltip_text = message
	status.modulate = Color("ffb687") if fault else Color("90dccc")
	editor._say(message)
	return not fault


func _hint() -> void:
	status.text = HINTS[recipe.get_item_text(recipe.selected)]
	if _plane != "play": status.text = _plane.capitalize()+" · visual. "+status.text
	if protect_mode.button_pressed: status.text = "Drag to protect a shape. Add resumes painting."
	elif only_mode.button_pressed: status.text = "Brush over the parts to keep. Back drops a pick."
	elif replace_mode.button_pressed: status.text = "Start on the material to replace. Matches its finish too."
	else: status.text += " Right-drag to protect."
	status.tooltip_text = status.text
	status.modulate = Color("9ab3c3")


func _set_mode(protect: bool, only := false) -> void:
	add_mode.set_pressed_no_signal(not protect and not only)
	protect_mode.set_pressed_no_signal(protect)
	only_mode.set_pressed_no_signal(only)
	_hint()


func _replace() -> void:
	replace_mode.text = "Replace" if replace_mode.button_pressed else "Fill gaps"
	if spec.is_empty(): _hint()
	else: preview()


func _change_preset(slot: int) -> void:
	var next := recipe.get_item_text(slot)
	if spec.is_empty():
		if next == Patch.DECK:
			replace_mode.set_pressed_no_signal(false)
			_replace()
		_hint()
		return
	if spec.recipe == next: return
	if next == Patch.DECK or spec.recipe == Patch.DECK:
		recipe.select(0 if spec.recipe == Patch.DECK else Setup.GEN_SURFACES.find(spec.recipe)+1)
		_say("Deck needs its own pins. Cancel this draft before switching.",true)
		return
	spec.recipe = next
	preview()


func _back() -> void:
	if _steps.is_empty() or editor.busy() or _pending: return
	var step: Dictionary = _steps.pop_back()
	if step.has("only"): _only.resize(step.only)
	elif step.has("locks"): _locks.resize(step.locks)
	elif step.has("first"): spec = {}
	else:
		spec.passes.pop_back()
		if spec.passes.is_empty(): spec.erase("passes")
	if not spec.is_empty():
		preview()
		return
	_proof.clear()
	candidate = {}
	_source = {}
	if only_mode.button_pressed: _set_mode(false)
	_hint()
	_update_controls()


func _compare() -> void:
	compare.text = "Proposed" if compare.button_pressed else "Current"
	if not _proof.expected.is_empty() and not _proof.display(compare.button_pressed):
		candidate = {}
		_say(_proof.error,true)
	elif has_candidate():
		if compare.button_pressed: _summary()
		else: _say("Current · compare the proposed edits before keeping.")
	_update_controls()


func cancel() -> void:
	_proof.clear()
	_ticket += 1
	_job = {}
	_steps.clear()
	_pending = false
	spec = {}
	candidate = {}
	_source = {}
	_locks = []
	_only = []
	replace_mode.set_pressed_no_signal(false)
	replace_mode.text = "Fill gaps"
	_index = -1
	if region.item_count: region.select(0)
	_set_mode(false)


func choose(slot: int) -> void:
	cancel()
	if not _regions_current(): _refresh()
	if slot <= 0 or slot > _seen.size(): return
	region.select(slot)
	_index = slot-1
	spec = _seen[_index].duplicate(true)
	recipe.select(0 if spec.recipe == Patch.DECK else Setup.GEN_SURFACES.find(spec.recipe)+1)
	seed_number.set_value_no_signal(int(spec.seed))
	_locks = spec.locks.duplicate(true)
	_say("%s · seed %d. Try Next seed." % [_plane.capitalize(),spec.seed])


func gesture(job: Dictionary, lock: bool) -> void:
	_sync_target()
	if _pending or editor.busy() or _comparing_materials(): return
	var samples: Array = job.stroke.duplicate()
	if samples.is_empty() or samples.back() != job.cursor: samples.append(job.cursor)
	var pass_data := Patch.draft(recipe.get_item_text(recipe.selected),samples,int(job.radius),int(seed_number.value))
	if lock or protect_mode.button_pressed or only_mode.button_pressed:
		var boxes := []
		if lock:
			var a: Vector2i = job.anchor
			var b: Vector2i = job.cursor
			var low := a.min(b)
			var size := a.max(b)-low+Vector2i.ONE
			boxes.append([low.x,low.y,size.x,size.y])
		else:
			var guard := Mask.protect(pass_data,editor.extent())
			if not guard.ok:
				_say(guard.error,true)
				return
			boxes = guard.boxes
		if not lock and only_mode.button_pressed:
			if spec.is_empty() or spec.recipe == Patch.DECK: return
			_steps.append({"only":_only.size()})
			_only.append_array(boxes)
			preview()
			return
		_steps.append({"locks":_locks.size()})
		_locks.append_array(boxes)
		if spec.is_empty(): _say("Protected. Choose Add to paint around it." if protect_mode.button_pressed else "Protected. Drag to paint.")
		else: preview()
		return
	if not spec.is_empty() and spec.recipe == Patch.DECK and _index >= 0:
		_say("Choose New to draw another pinned span.",true)
		return
	if spec.is_empty() or spec.recipe == Patch.DECK:
		if spec.is_empty(): _steps.append({"first":true})
		spec = pass_data
		spec.plane = _plane
	else:
		if Mask.count_points(spec)+pass_data.path.size() > Setup.GEN_PATH_POINTS:
			_say("Not added. Keep this patch first or go Back one stroke.",true)
			return
		if not spec.has("passes"): spec.passes = []
		spec.passes.append({"path":pass_data.path,"radius":pass_data.radius})
		_steps.append({"pass":true})
	preview()


func _regions_current() -> bool:
	var row := _records()
	if not row.has("gen_regions"): return _seen.is_empty()
	return is_same(_seen,row.gen_regions)


func _finish(job: Dictionary) -> Dictionary:
	var setup: Dictionary = editor.bench.applied
	if _plane != "play":
		# Rear Parts are recorded with the layer's own Undo history. Include
		# them alongside any older setup-level art without modifying Play.
		var placed: Array = _records().get("art_receipts",[])
		if not placed.is_empty():
			setup = setup.duplicate()
			setup.art_receipts = setup.get("art_receipts",[]) + placed
	var guards := Patch.protections(setup,_plane)
	# Keep other regions' edits independent. Replace can match a material
	# across several props, so it also respects approved art and GEN output.
	for other: Dictionary in _seen:
		if _plane != "play": guards.append_array(other.locks)
		if replace_mode.button_pressed: guards.append_array(other.owned)
	if replace_mode.button_pressed:
		for row: Dictionary in setup.get("art_receipts",[]):
			if row.plane != _plane: continue
			var parts: Array = [row.placed] if row.has("placed") else []
			if not row.has("placed"):
				for key: String in row.parts: parts.append(row.asset.parts[key])
			for rects: Array in parts:
				for box: Array in rects:
					guards.append([row.target[0]+box[0],row.target[1]+box[1],box[2],box[3]])
	return Patch.finish(job,guards,_only,replace_mode.button_pressed)


func _comparing_materials() -> bool:
	return is_instance_valid(editor.shelf) and editor.shelf.compare.button_pressed


func _current() -> bool:
	return editor.host.paused and editor.tool_name() == "GEN brush" and editor.paint_mode_active() \
		and editor._source(editor._current()) == _source and editor.bench.strata_play_edit_reason().is_empty()


func preview() -> bool:
	if spec.is_empty() or editor.busy() or not editor.host.paused: return false
	_ticket += 1
	candidate = {}
	_proof.clear()
	spec.seed = int(seed_number.value)
	spec.locks = _locks.duplicate(true)
	var extent: Vector2i = editor.extent()
	if _plane != "play": return _preview_rear(extent)
	if not editor._ready_to_author(): return false
	_source = editor._source(editor._current())
	_job = Patch.prepare(spec,extent)
	if not _job.ok: return _say(_job.error,true)
	return _read_next()


func _read_next() -> bool:
	var area: Rect2i = _job.parts[_job.next].area
	if not editor._queue_capture("gen_context",area,Vector2i.ZERO,_source):
		_job = {}
		_pending = false
		return _say(editor._message,true)
	editor._operation.completion = _captured.bind(_ticket,area)
	_pending = true
	return _say("Reading Play %d/%d · no writes" % [_job.next+1,_job.parts.size()])


func _captured(receipt: Dictionary, ticket: int, area: Rect2i) -> void:
	if ticket != _ticket: return
	_pending = false
	if receipt.get("status","") != "completed" or not _current() or _source != receipt.source \
			or not _regions_current() or area != receipt.region or not Patch.read(_job,area,receipt.materials):
		_job = {}
		_say("Source changed. Preview again.",true)
		return
	if _job.next < _job.parts.size():
		_read_next()
		return
	candidate = _finish(_job)
	_job = {}
	if not candidate.ok:
		_say(candidate.error,true)
		return
	compare.set_pressed_no_signal(true)
	_compare()


func _summary() -> void:
	var label := "%s · %d changes" % [_plane.capitalize(),candidate.before.size()]
	var count: int = 1+spec.get("passes",[]).size()
	if not _only.is_empty(): label += " · picked only"
	if candidate.get("target",0):
		var target := int(candidate.target)
		label += " · "+editor.host.material_name(CyberMaterialFinish.material_of(target))
		if CyberMaterialFinish.finish_of(target): label += " / "+CyberMaterialFinish.label(CyberMaterialFinish.finish_of(target))
	if count > 1: label += " · %d strokes" % count
	var protected: int = candidate.get("masked",0)
	if protected: label += " · %d protected" % protected
	if candidate.overrides: label += " · kept edits %d" % candidate.overrides
	if _plane != "play": label += " · visual only"
	_say(label)
	status.tooltip_text += "\n%d occupied cells skipped. " % candidate.get("occupied",0) + HINTS[spec.recipe]


func _preview_rear(extent: Vector2i) -> bool:
	var layers: Node = editor.bench.strata
	if not layers._edit_ready(_plane): return _say(editor.bench.message,true)
	var job := Patch.prepare(spec,extent,layers.MAX_EDIT_CELLS)
	if not job.ok: return _say(job.error,true)
	for part: Dictionary in job.parts:
		var snapshot: Dictionary = layers.layer_owner.capture_region(_plane,part.area)
		if not snapshot.get("ok",false): return _say(snapshot.get("error","Capture refused."),true)
		if not Patch.read(job,part.area,snapshot.materials): return _say("Layer read incomplete.",true)
	var plan := _finish(job)
	if not plan.ok: return _say(plan.error,true)
	if not _proof.inspect(layers,plan,false): return _say(_proof.error,true)
	candidate = plan
	compare.set_pressed_no_signal(true)
	compare.text = "Proposed"
	_summary()
	return true


func has_candidate() -> bool:
	return candidate.get("ok",false)


func accept(keep: bool) -> bool:
	if not compare.button_pressed: return _say("Switch to Proposed before accepting.",true)
	if not is_visible_in_tree() or _comparing_materials(): return _say("Return to the GEN preview before accepting.",true)
	if not candidate.get("ok",false) or _pending or editor.busy() or not _regions_current() \
			or (_plane == "play" and not _current()):
		return _say("Preview the current source before accepting.",true)
	if keep and not Setup._gen_regions_valid([candidate.spec],editor.extent(),_plane):
		return _say("This mask cannot be retained. Keep the result or revise it.",true)
	var after := _seen.duplicate(true)
	if _index >= 0:
		if keep: after[_index] = candidate.spec
		else: after.remove_at(_index)
	elif keep: after.append(candidate.spec)
	if _plane != "play":
		if _proof.expected.is_empty(): return false
		_proof.expected.gen_regions = after
		if not _proof.apply(editor.bench.strata):
			candidate = {}
			return _say(_proof.error,true)
		cancel()
		_refresh()
		return _say(_plane.capitalize()+(" · recipe retained" if keep else " · result only")+" · layer Undo.")
	if not editor.commit_proposal(candidate.cells,candidate.before,"gen_regions",after,"GEN "+str(spec.recipe)): return false
	cancel()
	_awaiting = true
	status.text = "Awaiting PAINT receipt…"
	return true


func clip() -> Dictionary:
	if _plane != "play" or not compare.button_pressed or not candidate.get("ok",false): return {}
	return candidate.clip


func _tint() -> Color:
	if protect_mode.button_pressed: return Color("f5ac3877")
	if only_mode.button_pressed: return Color("6dff9966")
	return Color("41c9f04d")


func draw_guide(overlay: Control, lit: bool) -> void:
	for lock: Array in _locks:
		overlay._draw_region(Rect2i(lock[0],lock[1],lock[2],lock[3]),Color("f5ac3826"),Color("f5ac38"))
	var points := PackedVector2Array()
	var tint := _tint()
	if editor.dragging and editor.drag_erase:
		overlay._draw_region(editor.drag_region(),Color("f5ac3826"),Color("f5ac38"))
	elif editor.dragging:
		for p: Vector2i in editor.stroke: points.append(overlay._point(Vector2(p)+Vector2(0.5,0.5)))
		if points.size() > 1: overlay.draw_polyline(points,tint,(2*editor.radius()+1)*overlay._scale.x)
		elif points.size() == 1: overlay.draw_circle(points[0],(editor.radius()+0.5)*overlay._scale.x,tint)
	elif not spec.is_empty():
		if not candidate.get("ok",false):
			for stroke: Dictionary in [spec]+spec.get("passes",[]):
				points.clear()
				for p: Array in stroke.path: points.append(overlay._point(Vector2(p[0],p[1])+Vector2(0.5,0.5)))
				if points.size() > 1: overlay.draw_polyline(points,Color("53cfd990"),2)
				else: overlay.draw_circle(points[0],(stroke.radius+0.5)*overlay._scale.x,Color("53cfd990"),false,2)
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
		var tint := _tint()
		overlay.draw_polyline(points,tint,(2*drawing.radius+1)*scale.x)
