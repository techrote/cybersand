extends Window

# Stage a survey locally. PAINT owns both selection gestures and Fieldwork
# owns the single guarded replacement of the authored list.
const Setup = preload("res://scripts/workbench_setup.gd")
const Surveys = preload("res://scripts/workbench_surveys.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const MINT := Color("85e6d6")
const DIM := Color("a3bbcc")
const AMBER := Color("ffbd80")

var wb: Control
var fieldwork: Control
var picker := OptionButton.new()
var label_field := LineEdit.new()
var hint_field := LineEdit.new()
var material := OptionButton.new()
var ink := OptionButton.new()
var change := SpinBox.new()
var confirmation := ConfirmationDialog.new()
var _area := Label.new()
var _gate_area := Label.new()
var _feedback := Label.new()
var _save: Button
var _delete: Button
var _clear: Button
var _frame: Button
var _rows: Array = []
var _index := -1
var _region: Array = []
var _gate: Array = []
var _world := -1
var _epoch := -1
var _picking := ""
var _resume := false
var _pending := -1


func mount(workbench: Control, controller: Control) -> void:
	wb = workbench
	fieldwork = controller
	hide()
	title = "Fieldwork  ·  Edit surveys"
	theme = wb.theme
	transient = true
	exclusive = false
	handle_input_locally = true
	WindowPolicy.configure(self,wb.get_window(),Vector2i(556,368),Vector2i(402,286))
	wb.add_child(self)
	close_requested.connect(_close)
	window_input.connect(_key)
	wb.paint_editor.selection_changed.connect(_selected,CONNECT_DEFERRED)
	var paper := ColorRect.new()
	paper.color = Color("0d1823")
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,10)
	add_child(margin)
	var body := VBoxContainer.new()
	margin.add_child(body)
	var row := _line(body)
	_picker(row,picker)
	picker.item_selected.connect(select_survey)
	wb._button(row,"New",new_survey)
	_delete = wb._button(row,"Delete…",delete_survey)
	_delete.add_theme_color_override("font_color",AMBER)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation",6)
	scroll.add_child(form)
	for field: LineEdit in [label_field,hint_field]:
		row = _line(form)
		wb._label(row,"Name" if field == label_field else "Hint")
		field.placeholder_text = "Survey name" if field == label_field else "Optional clue for the player"
		field.max_length = 48 if field == label_field else 160
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(field)
	row = _line(form)
	wb._label(row,"Count")
	_picker(row,material)
	wb._label(row,"Change ±")
	change.min_value = -Setup.MAX_SURVEY_CELLS
	change.max_value = Setup.MAX_SURVEY_CELLS
	change.step = 1
	change.custom_minimum_size.x = 106
	change.tooltip_text = "Required gain (+) or loss (−) in cells between paused samples."
	row.add_child(change)
	for gate: bool in [false,true]:
		row = _line(form)
		var area := _gate_area if gate else _area
		area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		area.clip_text = true
		area.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		area.add_theme_color_override("font_color",AMBER if gate else MINT)
		row.add_child(area)
		wb._button(row,"Use selection",use_selection.bind(gate)).tooltip_text = "Take the current PAINT rectangle on Play."
		wb._button(row,"Draw…",draw_selection.bind(gate)).tooltip_text = "Drag a new rectangle on Play and return to this draft."
	row = _line(form)
	wb._label(row,"Gate ink")
	_picker(row,ink)
	wb._button(row,"PAINT ink",_paint_ink).tooltip_text = "Use the material currently selected in PAINT."
	_clear = wb._button(row,"No gate",clear_gate)
	for id: int in wb.host.simulation_worker.paint_materials():
		var caption: String = wb.host.material_name(id)
		material.add_item("Empty" if id == 0 else caption,id)
		ink.add_item("Erase" if id == 0 else caption,id)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.max_lines_visible = 2
	_feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_feedback.custom_minimum_size.y = 38
	body.add_child(_feedback)
	row = _line(body)
	_save = wb._button(row,"Add survey",save_survey)
	_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save.add_theme_color_override("font_color",MINT)
	_frame = wb._button(row,"Frame",frame)
	wb._button(row,"Close",_close)
	confirmation.title = "Delete survey?"
	confirmation.ok_button_text = "Delete"
	confirmation.dialog_autowrap = true
	confirmation.canceled.connect(func() -> void: _pending = -1)
	confirmation.confirmed.connect(_confirmed,CONNECT_DEFERRED)
	add_child(confirmation)
	change.value_changed.connect(func(_value: float) -> void: _refresh())
	material.item_selected.connect(func(_i: int) -> void: _refresh())
	ink.item_selected.connect(func(_i: int) -> void: _refresh())
	label_field.text_changed.connect(func(_text: String) -> void: _refresh())


static func _line(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	parent.add_child(row)
	return row


static func _picker(parent: Control, item: OptionButton) -> void:
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.fit_to_longest_item = false
	item.clip_text = true
	item.get_popup().max_size = Vector2i(415,310)
	WindowPolicy.configure_popup_font(item.get_popup())
	parent.add_child(item)


func open() -> bool:
	if wb.applied.is_empty(): return wb.refuse("Open a Workbench map first.")
	if wb.modal_input_blocked(): return false
	wb._cancel()
	_end_pick()
	theme = wb.theme
	if not (visible or _resume) or not _current(): _reload(fieldwork.current)
	_resume = false
	if visible: grab_focus()
	elif not WindowPolicy.open(self): return wb.refuse("Enlarge the Workbench to edit surveys.")
	return true


func _close() -> void:
	_resume = false
	wb._cancel()
	hide()


func _key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE \
			and not confirmation.visible and not picker.get_popup().visible \
			and not ink.get_popup().visible and not material.get_popup().visible:
		set_input_as_handled()
		_close()


func _current() -> bool:
	return not wb.applied.is_empty() and _world == wb.host.last_uploaded_world_generation \
		and _epoch == wb.host._physical_epoch and _rows == wb.applied.get(Setup.SURVEYS,[])


func _ready_for_edit() -> bool:
	if not visible or wb.modal_input_blocked(): return false
	if not _current(): return _reject("The map or its surveys changed. Close and reopen the editor.")
	if not wb.host.paused: return _reject("Pause before editing surveys.")
	if wb.busy() or wb._camera_gesture_active(): return _reject("Finish the current edit or step first.")
	return true


func _reload(index: int) -> void:
	_world = wb.host.last_uploaded_world_generation
	_epoch = wb.host._physical_epoch
	_rows = wb.applied.get(Setup.SURVEYS,[]).duplicate(true)
	picker.clear()
	for i: int in _rows.size():
		picker.add_item("%02d   %s" % [i+1,_rows[i].label])
	picker.disabled = _rows.is_empty()
	if _rows.is_empty(): new_survey()
	else: select_survey(clampi(index,0,_rows.size()-1))


func new_survey() -> void:
	if _rows.size() >= Setup.MAX_SURVEYS:
		_reject("All 16 surveys are in use. Update or delete one first.")
		return
	_index = -1
	picker.select(-1)
	picker.text = "New survey  ·  %d / %d" % [_rows.size()+1,Setup.MAX_SURVEYS]
	_region = _selection()
	_gate = []
	label_field.text = "Survey %d" % (_rows.size()+1)
	hint_field.clear()
	material.select(material.get_item_index(wb.paint_editor.material_id))
	ink.select(ink.get_item_index(0))
	change.value = 1
	_refresh()
	if visible:
		label_field.grab_focus()
		label_field.select_all()


func select_survey(index: int) -> void:
	if index < 0 or index >= _rows.size(): return
	_index = index
	picker.select(index)
	var row: Dictionary = _rows[index]
	_region = row.region.duplicate()
	_gate = row.gate.duplicate()
	label_field.text = row.label
	hint_field.text = row.hint
	material.select(material.get_item_index(row.material))
	ink.select(ink.get_item_index(row.ink))
	change.value = row.change
	_refresh()


func _selection() -> Array:
	if wb.paint_editor.dragging or not wb.strata_play_edit_reason().is_empty(): return []
	return Surveys.fields(wb.paint_editor.selection)


func use_selection(gate: bool = false) -> bool:
	if not _ready_for_edit(): return false
	var bounds := _selection()
	if bounds.is_empty(): return _reject("Use Draw to select a rectangle on the Play layer.")
	if gate: _gate = bounds
	else: _region = bounds
	_refresh()
	return true


func clear_gate() -> void:
	_gate = []
	_refresh()


func _paint_ink() -> void:
	ink.select(ink.get_item_index(wb.paint_editor.material_id))
	_refresh()


func draw_selection(gate: bool = false) -> bool:
	if not _ready_for_edit(): return false
	if is_instance_valid(wb.strata) and wb.strata.active_layer() != "play" and not wb.strata.select_layer("play"):
		return _reject(wb.message)
	var reason: String = wb.strata_play_edit_reason()
	if not reason.is_empty(): return _reject(reason)
	if (is_instance_valid(wb.scene_composer) and wb.scene_composer.active) \
			or (is_instance_valid(wb.patterns) and wb.patterns.opened):
		if not wb.navigator.goto("paint"): return _reject(wb.message)
	wb.paint_editor.select_tool("Select")
	_picking = "gate" if gate else "region"
	_resume = true
	hide()
	wb.get_window().window_input.connect(_pick_input)
	wb.message = "Drag the survey %s on Play. Esc returns to the draft." % _picking
	return true


func _end_pick() -> void:
	_picking = ""
	if wb.get_window().window_input.is_connected(_pick_input):
		wb.get_window().window_input.disconnect(_pick_input)


func _pick_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton): return
	if not wb.host.paused or wb.paint_editor.tool_name() != "Select" or not _current() or wb.modal_input_blocked():
		_end_pick()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_end_pick()
		open.call_deferred()


func _selected(box: Rect2i) -> void:
	if _picking.is_empty(): return
	var gate := _picking == "gate"
	_end_pick()
	if _current() and box == wb.paint_editor.selection and open(): use_selection(gate)


func _row() -> Dictionary:
	return {"label":label_field.text.strip_edges(),"hint":hint_field.text.strip_edges(),
		"region":_region.duplicate(),"gate":_gate.duplicate(),"material":material.get_selected_id(),
		"ink":ink.get_selected_id(),"change":int(change.value)}


func _status(message: String, color: Color = DIM) -> void:
	_feedback.text = message
	_feedback.tooltip_text = message
	_feedback.add_theme_color_override("font_color",color)


func _reject(message: String) -> bool:
	_status(message,AMBER)
	return false


func _refresh() -> void:
	_area.text = "Region   " + ("Draw to measure" if _region.is_empty() else "(%d, %d)  %d × %d" % _region)
	_gate_area.text = "Gate   " + ("Optional" if _gate.is_empty() else "(%d, %d)  %d × %d" % _gate)
	_area.tooltip_text = _area.text
	_gate_area.tooltip_text = _gate_area.text
	_clear.disabled = _gate.is_empty()
	_delete.disabled = _index < 0
	_frame.disabled = _region.is_empty()
	_save.text = "Add survey" if _index < 0 else "Update survey"
	if not _current():
		_status("Map changed. Reopen the editor to load its surveys.",AMBER)
		return
	if _region.is_empty():
		_status("Draw a region on Play, or use the current PAINT selection. A gate is optional.")
		return
	var problem := Setup.survey_error(_row(),Setup.extent_of(wb.applied))
	if not problem.is_empty():
		_status(problem,AMBER)
		return
	_status("%s at least %d %s cell%s in the region. %s" % [
		"Gain" if change.value > 0 else "Lose",absi(int(change.value)),material.text,"" if absf(change.value) == 1 else "s",
		"No gate edit." if _gate.is_empty() else "The first sample follows the gate edit."])


func frame() -> bool:
	if not _current() or _region.is_empty(): return _reject("Choose a current survey region first.")
	if not fieldwork.focus_row(_row()): return _reject(wb.message)
	_resume = true
	hide()
	return true


func save_survey() -> bool:
	if not _ready_for_edit(): return false
	var row := _row()
	var problem := Setup.survey_error(row,Setup.extent_of(wb.applied))
	if not problem.is_empty(): return _reject(problem)
	var proposed := _rows.duplicate(true)
	var index := _index
	if index < 0:
		index = proposed.size()
		proposed.append(row)
	else:
		proposed[index] = row
	return _replace(proposed,index)


func delete_survey() -> bool:
	if not _ready_for_edit() or _index < 0: return false
	_pending = _index
	confirmation.dialog_text = "Delete “%s” from this map?" % _rows[_index].label
	confirmation.popup_centered(Vector2i(360,128))
	return true


func _confirmed() -> void:
	var index := _pending
	_pending = -1
	if index < 0 or index != _index or not _ready_for_edit(): return
	var proposed := _rows.duplicate(true)
	proposed.remove_at(index)
	_replace(proposed,mini(index,proposed.size()-1))


func _replace(rows: Array, index: int) -> bool:
	if not fieldwork.replace(rows,index): return _reject(wb.message)
	_reload(index)
	_status("Survey list updated. Save the map to keep it.",MINT)
	return true
