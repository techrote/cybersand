extends Window

# A view of the applied start. No separate event runner or save format.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const ACTIONS := Setup.ROUTE_ACTIONS
const LIMIT := Setup.MAX_ROUTE_EVENTS

var wb: Control
var events := ItemList.new()
var label_field := LineEdit.new()
var actor := OptionButton.new()
var action := OptionButton.new()
var target := OptionButton.new()
var status := Label.new()
var feedback := Label.new()
var _area := Label.new()
var _target_label := Label.new()
var _preview := Label.new()
var _confirmation := ConfirmationDialog.new()
var _buttons := {}
var _rows: Array = []
var _roster: Array = []
var _region: Array = []
var _index := -1
var _world := -1
var _epoch := -1
var _elapsed := 0.0


func mount(workbench: Control) -> void:
	wb = workbench
	hide()
	title = "CyberSand / Route events"
	theme = wb.theme
	transient = true
	exclusive = false
	handle_input_locally = true
	WindowPolicy.configure(self,wb.get_window(),Vector2i(716,490),Vector2i(470,326))
	if get_parent() == null: wb.add_child(self)
	close_requested.connect(_close)
	window_input.connect(_key)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,10)
	add_child(margin)
	var body := VBoxContainer.new()
	margin.add_child(body)
	var header: Control = wb._row(body)
	_text(header,status)
	status.custom_minimum_size.x = 260
	wb._button(header,"Reset progress",reset_progress)
	wb._button(header,"Close",_close)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",6)
	scroll.add_child(content)
	var help := Label.new()
	_text(content,help)
	help.text = "Cross the next region from outside while piloting the matching actor. Draw regions with PAINT → Select. Save start keeps the event order."
	events.custom_minimum_size.y = 104
	events.size_flags_vertical = Control.SIZE_EXPAND_FILL
	events.allow_reselect = true
	events.item_selected.connect(select_event)
	content.add_child(events)
	var row: Control = wb._row(content)
	_buttons.up = wb._button(row,"Up",move_event.bind(-1))
	_buttons.down = wb._button(row,"Down",move_event.bind(1))
	_buttons.delete = wb._button(row,"Delete",delete_event)
	_buttons.clear_all = wb._button(row,"Clear…",_confirm_clear)
	wb._button(row,"Reload",reload)
	_confirmation.title = "Clear route?"
	_confirmation.ok_button_text = "Clear events"
	_confirmation.confirmed.connect(clear_events,CONNECT_DEFERRED)
	add_child(_confirmation)
	row = wb._row(content)
	wb._label(row,"Label")
	label_field.max_length = 40
	label_field.placeholder_text = "1–40 characters"
	label_field.custom_minimum_size.x = 195
	label_field.select_all_on_focus = true
	row.add_child(label_field)
	wb._label(row,"Entered by")
	_picker(row,actor,274)
	row = wb._row(content)
	wb._label(row,"Action")
	_picker(row,action,156)
	for text: String in ["Mark progress","Pause","Pilot another","Release pilot","Arrive together · pause"]:
		action.add_item(text)
	action.item_selected.connect(func(_i: int) -> void: _refresh())
	_target_label.text = "Take over"
	row.add_child(_target_label)
	_picker(row,target,274)
	_text(content,_area)
	row = wb._row(content)
	_buttons.add = wb._button(row,"Add",add_event)
	_buttons.add.tooltip_text = "Append a checkpoint using the current PAINT selection."
	_buttons.use = wb._button(row,"Use selection",use_selection)
	_buttons.use.tooltip_text = "Stage the current PAINT rectangle for the selected event. Press Update to apply."
	_buttons.update = wb._button(row,"Update",update_event)
	_buttons.update.tooltip_text = "Replace the selected event at the displayed region."
	_text(content,_preview)
	_text(body,feedback)
	feedback.custom_minimum_size.y = 38


func _text(parent: Control, field: Label) -> void:
	field.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)


func _picker(parent: Control, field: OptionButton, width: int) -> void:
	field.fit_to_longest_item = false
	field.clip_text = true
	field.custom_minimum_size.x = width
	field.get_popup().max_size = Vector2i(460,300)
	WindowPolicy.configure_popup_font(field.get_popup())
	parent.add_child(field)


func open() -> bool:
	if wb.applied.is_empty(): return wb.refuse("Open a Workbench map first.")
	wb._cancel()
	reload()
	if visible:
		grab_focus()
		return true
	if not WindowPolicy.open(self): return wb.refuse("Enlarge the Workbench to show Route events.")
	return true


func _key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE \
			and not _confirmation.visible and not actor.get_popup().visible \
			and not action.get_popup().visible and not target.get_popup().visible:
		set_input_as_handled()
		_close()


func _close() -> void:
	wb._cancel()
	hide()


func _process(delta: float) -> void:
	if not visible or wb == null: return
	_elapsed += delta
	if _elapsed >= 0.2:
		_elapsed = 0.0
		_refresh()


func _current() -> bool:
	if wb.applied.is_empty() or _world != wb.host.last_uploaded_world_generation \
			or _epoch != wb.host._physical_epoch or _rows != wb.applied.get(Setup.ROUTE_EVENTS,[]) \
			or _roster.size() != wb.applied.actors.size(): return false
	for i: int in _roster.size():
		var installed: Dictionary = wb.applied.actors[i]
		if _roster[i].id != installed.id or _roster[i].model != installed.model: return false
	return true


func _selection() -> Array:
	if not is_instance_valid(wb.paint_editor) or wb.paint_editor.dragging: return []
	if is_instance_valid(wb.strata) and wb.strata.enabled() and wb.strata.active_layer() != "play": return []
	var box: Rect2i = wb.paint_editor.selection
	if not box.has_area() or wb.applied.is_empty(): return []
	var bounds := [box.position.x,box.position.y,box.size.x,box.size.y]
	return bounds if Setup.valid_finish_region(bounds,Setup.extent_of(wb.applied)) else []


static func _describe(area: Array) -> String:
	if area.is_empty(): return "none"
	return "(%d, %d)  %d × %d" % area


func _refresh() -> void:
	var selection := _selection()
	var current := _current()
	status.text = wb.route.status()
	var transfer := action.selected in [ACTIONS.find("pilot"),ACTIONS.find("together")]
	_target_label.text = "With" if action.selected==ACTIONS.find("together") else "Take over"
	target.visible = transfer
	_target_label.visible = transfer
	var selected := _index >= 0 and _index < _rows.size()
	_area.text = "PAINT selection   %s" % _describe(selection)
	if selected: _area.text += "     Update #%d   %s" % [_index+1,_describe(_region)]
	_buttons.up.disabled = not current or not selected or _index==0
	_buttons.down.disabled = not current or not selected or _index==_rows.size()-1
	_buttons.delete.disabled = not current or not selected
	_buttons.clear_all.disabled = not current or _rows.is_empty()
	_buttons.use.disabled = not current or not selected or selection.is_empty()
	_buttons.update.disabled = not current or not selected
	_buttons.add.disabled = not current or _rows.size()>=LIMIT or selection.is_empty()
	var hint := "Add uses PAINT. Update keeps the saved rectangle unless you choose Use selection."
	if not current: hint = "The map, actors or route changed. Reload before editing."
	elif not wb.host.paused: hint = "Pause before changing the route."
	elif transfer and target.item_count==0: hint = "Place a human-controllable actor to enable pilot handoff."
	elif _rows.size()>=LIMIT: hint = "Route full. Update an existing event or delete one before adding."
	elif selection.is_empty(): hint = "Select a region on the Play layer to add an event."
	_preview.text = "%d / %d events   ·   %s" % [_rows.size(),LIMIT,hint]


func reload() -> void:
	_world = wb.host.last_uploaded_world_generation
	_epoch = wb.host._physical_epoch
	_roster.clear()
	_rows = wb.applied.get(Setup.ROUTE_EVENTS,[]).duplicate(true)
	actor.clear()
	target.clear()
	actor.add_item("Current pilot",0)
	for a: Dictionary in wb.applied.get("actors",[]):
		_roster.append({"id":int(a.id),"model":str(a.model)})
		if not Catalog.supports(a.model,"human"): continue
		var caption := "#%d  %s" % [a.id,Catalog.entry(a.model).name]
		actor.add_item(caption,int(a.id))
		target.add_item(caption,int(a.id))
	feedback.text = ""
	_list(0 if _rows.size() >= LIMIT else -1)


func _list(index: int) -> void:
	events.clear()
	for i: int in _rows.size():
		var r: Dictionary = _rows[i]
		var who := "Current pilot" if int(r.actor)==0 else "#%d" % r.actor
		var effect := "Take over #%d" % r.target if r.action=="pilot" else ("Arrive with #%d" % r.target if r.action=="together" else str(r.action).capitalize())
		var text := "%02d   %s   %s → %s   %s" % [i+1,r.label,who,effect,_describe(r.region)]
		events.add_item(text)
		events.set_item_tooltip(i,text)
	if index>=0 and index<_rows.size():
		select_event(index)
		return
	_index = -1
	_region = []
	label_field.text = "Gate %d" % (_rows.size()+1)
	actor.select(0)
	action.select(0)
	if target.item_count>0: target.select(0)
	_refresh()


func select_event(index: int) -> void:
	if index<0 or index>=_rows.size(): return
	_index = index
	events.select(index)
	events.ensure_current_is_visible()
	var row: Dictionary = _rows[index]
	_region = row.region.duplicate()
	label_field.text = row.label
	actor.select(actor.get_item_index(int(row.actor)))
	action.select(ACTIONS.find(row.action))
	if target.item_count>0:
		target.select(maxi(0,target.get_item_index(int(row.target))))
	_refresh()


func _reject(reason: String) -> bool:
	feedback.text = reason
	return false


func _editable() -> bool:
	if not _current(): return _reject("Map or route changed. Reload before editing.")
	if wb.busy(): return _reject("Wait for the current Workbench operation.")
	return true


func _save(rows: Array, next: int) -> bool:
	if not _editable(): return false
	if not wb.route.replace(rows): return _reject(wb.message)
	_rows = wb.applied.get(Setup.ROUTE_EVENTS,[]).duplicate(true)
	_list(next)
	feedback.text = "Updated the authored route. Save start to keep it."
	return true


func _submit(add: bool) -> bool:
	if not _editable(): return false
	if add and _rows.size()>=LIMIT: return _reject("Route full.")
	if not add and _index<0: return _reject("Choose an event to update.")
	var bounds := _selection() if add else _region
	if bounds.is_empty(): return _reject("Use PAINT → Select on the Play layer.")
	if not Setup.valid_route_label(label_field.text):
		return _reject("Use 1–40 printable characters without padding or line breaks.")
	if action.selected<0 or actor.selected<0: return _reject("Choose an actor and action.")
	var effect: String = ACTIONS[action.selected]
	if effect in ["pilot","together"] and target.selected<0: return _reject("Select a human-controllable target.")
	var row := {"label":label_field.text,"actor":actor.get_selected_id(),
		"region":bounds.duplicate(),"action":effect,"target":target.get_selected_id() if effect in ["pilot","together"] else 0}
	var proposed := _rows.duplicate(true)
	if add: proposed.append(row)
	else: proposed[_index] = row
	return _save(proposed,proposed.size()-1 if add else _index)


func add_event() -> bool:
	return _submit(true)


func update_event() -> bool:
	return _submit(false)


func use_selection() -> bool:
	if not _editable() or _index<0: return false
	var bounds := _selection()
	if bounds.is_empty(): return _reject("Select a region on the Play layer first.")
	_region = bounds
	feedback.text = "Region staged. Update to apply."
	_refresh()
	return true


func move_event(direction: int) -> bool:
	var next := _index+direction
	if _index<0 or absi(direction)!=1 or next<0 or next>=_rows.size(): return false
	var proposed := _rows.duplicate(true)
	var row: Dictionary = proposed.pop_at(_index)
	proposed.insert(next,row)
	return _save(proposed,next)


func delete_event() -> bool:
	if _index<0: return false
	var proposed := _rows.duplicate(true)
	proposed.remove_at(_index)
	return _save(proposed,mini(_index,proposed.size()-1))


func _confirm_clear() -> void:
	if not _editable() or _rows.is_empty(): return
	_confirmation.dialog_text = "Remove all %d events from this authored start?" % _rows.size()
	_confirmation.popup_centered()


func clear_events() -> bool:
	return _save([],-1)


func reset_progress() -> bool:
	if not _editable(): return false
	if not wb.route.reset(): return _reject(wb.message)
	feedback.text = "Progress reset. Enter the first region from outside."
	_refresh()
	return true
