extends Node

# Explicit user layouts only. The existing workspace and navigator own
# presentation, focus and reflow. No mode, map or pilot is restored on boot.
signal changed
const Preferences = preload("res://scripts/workbench_workspace_preferences.gd")
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const MINT := Color("85e6d6")
const DIM := Color("a3bbcc")
const AMBER := Color("ffbd80")

var wb: Control
var dialog: Window
var picker: Tree
var name_field: LineEdit
var save_as: Button
var load_button: Button
var update_button: Button
var delete_button: Button
var confirmation: ConfirmationDialog
var _current: Label
var _status: Label
var _slots := {}
var _problem := ""
var _pending := {}


func mount(bench: Control) -> void:
	wb = bench
	name = "WorkspaceLayouts"
	wb.add_child(self)
	_read()


func _read() -> void:
	var data := Preferences.read_layouts()
	_slots = data.get("slots",{})
	_problem = data.message


func names() -> Array[String]:
	var result: Array[String] = []
	result.assign(_slots.keys())
	result.sort_custom(func(a: String,b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return result


func capture() -> Dictionary:
	var layout: Node = wb.workspace_layout
	var studio: Control = layout.studio
	var active: bool = layout.preset == "Studio" and is_instance_valid(studio)
	var mode := "paint"
	if active and studio.scene_mode:
		var composer: RefCounted = studio.composer
		mode = "course" if composer.designing else "drive" if composer.driving else "kits" if composer.packing else "scene"
	return {"preferences":layout.preferences(), "mode":mode,
		"studio_visible":active and (layout._studio_before_focus if layout.canvas_only else studio.visible),
		"palette_first":active and studio._palette_first, "instruments":active and layout.studio_instruments,
		"rulers":not active or studio.ruler_button.button_pressed, "canvas_only":layout.canvas_only,
		"compact":wb.navigator.compact, "context":wb.navigator.context}


func load_slot(slot: String) -> bool:
	if wb.modal_input_blocked(dialog): return false
	if wb._pan or wb._camera_gesture_active() or wb.navigator.composition_gesture():
		return _error("Finish the current gesture before switching layouts.")
	_read()
	if not _problem.is_empty(): return _error(_problem)
	if not _slots.has(slot): return _error("Select an existing layout.")
	var row: Dictionary = _slots[slot]
	if row.mode == "course" and not wb.host.paused:
		return _error("Pause before switching to a Course layout.")
	# Release our own input guard before calling normal workspace commands.
	if is_instance_valid(dialog): dialog.hide()
	var layout: Node = wb.workspace_layout
	var studio_mode: bool = row.preferences.preset == "Studio"
	if studio_mode and not wb.navigator.goto(row.mode): return false
	if not layout.apply_preferences(row.preferences): return false
	wb.navigator.set_compact(row.compact)
	wb.navigator.set_context(row.context)
	if studio_mode:
		var studio: Control = layout.studio
		layout.studio_instruments = row.instruments
		studio.meters.set_pressed_no_signal(row.instruments)
		studio.set_rulers(row.rulers)
		studio.show_tools(row.studio_visible)
		studio.show_palette(row.palette_first)
	if row.canvas_only: layout.toggle_canvas()
	wb._last_status_ms = -1000
	wb.message = "Layout loaded · "+slot
	return true


func save_slot(slot: String) -> bool:
	if wb.modal_input_blocked(dialog): return false
	if not Preferences.valid_layout_name(slot): return _error("Enter a short name without leading or trailing spaces.")
	_read()
	if not _problem.is_empty(): return _error(_problem)
	for existing: String in _slots:
		if existing.to_lower() == slot.to_lower(): return _error("Name in use. Select that layout and choose Update.")
	var next := _slots.duplicate()
	next[slot] = capture()
	return _commit(next,slot,"Saved · "+slot)


func request_delete(slot: String) -> bool:
	if not is_instance_valid(dialog) or not dialog.visible:
		if not open(): return false
	return _confirm(slot,true)


func _confirm(slot: String, erase: bool) -> bool:
	if wb.modal_input_blocked(dialog) or not _slots.has(slot): return false
	_pending = {"name":slot, "before":_slots[slot], "after":{} if erase else capture()}
	confirmation.title = "Delete layout?" if erase else "Update layout?"
	confirmation.dialog_text = "Delete “%s” from saved layouts?" % slot if erase \
		else "Replace “%s” with the current layout?" % slot
	confirmation.ok_button_text = "Delete" if erase else "Replace"
	confirmation.popup_centered(Vector2i(372,116))
	return true


func _confirmed() -> void:
	var edit := _pending
	_pending = {}
	if edit.is_empty() or not dialog.visible or wb.modal_input_blocked(dialog): return
	_read()
	if not _problem.is_empty() or _slots.get(edit.name) != edit.before:
		_fill("")
		_error("Layout changed. Review the current list first." if _problem.is_empty() else _problem)
		return
	var next := _slots.duplicate()
	if edit.after.is_empty():
		next.erase(edit.name)
		_commit(next,"","Deleted · "+edit.name)
	else:
		next[edit.name] = edit.after
		_commit(next,edit.name,"Updated · "+edit.name)


func _commit(next: Dictionary, selected: String, message: String) -> bool:
	var result := Preferences.save_layouts(next)
	if not result.ok: return _error(result.message)
	_slots = next
	if is_instance_valid(dialog) and dialog.visible:
		name_field.clear()
		_fill(selected)
		_note(message,MINT)
	wb.message = message
	changed.emit()
	return true


func _error(message: String) -> bool:
	if is_instance_valid(dialog) and dialog.visible:
		_note(message,AMBER)
		return false
	return wb.refuse(message)


func _note(message: String, ink: Color = DIM) -> void:
	_status.text = message
	_status.tooltip_text = message
	_status.add_theme_color_override("font_color",ink)


func open() -> bool:
	if wb.modal_input_blocked(dialog): return false
	if not is_instance_valid(dialog): _build()
	_read()
	dialog.theme = wb.theme
	name_field.clear()
	var row := capture()
	_current.text = "Current   ·   %s   /   %s   /   %d%% text" % [_surface(row),
		str(row.preferences.density).capitalize(),row.preferences.text_scale]
	_fill("")
	if not dialog.visible and not WindowPolicy.open(dialog):
		return wb.refuse("Enlarge the Workbench to open Layouts.")
	if _slots.is_empty(): name_field.grab_focus()
	else: picker.grab_focus()
	return true


static func _surface(row: Dictionary) -> String:
	if row.canvas_only: return "Canvas"
	if row.preferences.preset != "Studio": return row.preferences.preset
	return str(row.mode).capitalize() + ("" if row.studio_visible else " · hidden")


func _selected() -> String:
	var item := picker.get_selected()
	return item.get_text(0) if item != null else ""


func _selection_changed() -> void:
	_buttons()
	var row: Dictionary = _slots.get(_selected(),{})
	if row.is_empty(): return
	var details := PackedStringArray()
	details.append(("Desk + context" if row.context else "Desk") if row.compact else "Full toolbar")
	if row.preferences.preset == "Studio":
		if row.mode == "paint": details.append("Palette" if row.palette_first else "Tools")
		else: details.append("Cast" if row.palette_first else "Left rail")
		if row.instruments: details.append("Instruments")
		if row.rulers: details.append("Rulers")
	if row.preferences.has("hidden"): details.append("%d groups hidden" % row.preferences.hidden.size())
	_note("  ·  ".join(details))


func _buttons() -> void:
	var empty := _selected().is_empty()
	load_button.disabled = empty
	update_button.disabled = empty
	delete_button.disabled = empty
	save_as.disabled = not _problem.is_empty() or name_field.text.strip_edges().is_empty()


func _fill(selected: String) -> void:
	picker.clear()
	var root := picker.create_item()
	for slot: String in names():
		var row: Dictionary = _slots[slot]
		var item := picker.create_item(root)
		item.set_text(0,slot)
		item.set_text(1,_surface(row))
		item.set_text(2,"%d%%" % row.preferences.text_scale)
		item.set_custom_color(1,MINT)
		item.set_custom_color(2,DIM)
		item.set_tooltip_text(0,slot)
		if slot == selected: item.select(0)
	if picker.get_selected() == null and root.get_first_child() != null: root.get_first_child().select(0)
	if picker.get_selected() != null: picker.scroll_to_item(picker.get_selected())
	_buttons()
	if not _problem.is_empty(): _note(_problem,AMBER)
	elif _slots.is_empty(): _note("Name this layout to save your first shortcut. Startup preferences stay separate.")
	else: _note("Double-click a layout to load it. Startup preferences stay separate.")


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _build() -> void:
	dialog = Window.new()
	dialog.title = "Workspace layouts"
	dialog.hide()
	dialog.transient = true
	dialog.exclusive = true
	dialog.handle_input_locally = true
	WindowPolicy.configure(dialog,wb.get_window(),Vector2i(562,364),Vector2i(404,298))
	add_child(dialog)
	dialog.close_requested.connect(dialog.hide)
	dialog.window_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not confirmation.visible:
			dialog.set_input_as_handled()
			dialog.hide())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,12)
	dialog.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	margin.add_child(body)
	_current = Label.new()
	_current.clip_text = true
	_current.add_theme_color_override("font_color",MINT)
	body.add_child(_current)
	var row := HBoxContainer.new()
	body.add_child(row)
	name_field = LineEdit.new()
	name_field.placeholder_text = "New layout name"
	name_field.max_length = Preferences.MAX_LAYOUT_NAME
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_field)
	save_as = _button(row,"Save as",func() -> void: save_slot(name_field.text.strip_edges()))
	name_field.text_changed.connect(func(_text: String) -> void: _buttons())
	name_field.text_submitted.connect(func(text: String) -> void: save_slot(text.strip_edges()))
	picker = Tree.new()
	picker.columns = 3
	picker.column_titles_visible = true
	picker.hide_root = true
	picker.select_mode = Tree.SELECT_ROW
	picker.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for column: int in 3:
		picker.set_column_title(column,["Layout","Workspace","Text"][column])
		picker.set_column_custom_minimum_width(column,[106,136,66][column])
	picker.set_column_expand(2,false)
	picker.item_selected.connect(_selection_changed)
	picker.item_activated.connect(func() -> void: load_slot(_selected()))
	body.add_child(picker)
	row = HBoxContainer.new()
	body.add_child(row)
	load_button = _button(row,"Load",func() -> void: load_slot(_selected()))
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_button.add_theme_color_override("font_color",MINT)
	update_button = _button(row,"Update…",func() -> void: _confirm(_selected(),false))
	delete_button = _button(row,"Delete…",func() -> void: request_delete(_selected()))
	delete_button.add_theme_color_override("font_color",AMBER)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.max_lines_visible = 2
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(_status)
	confirmation = ConfirmationDialog.new()
	confirmation.dialog_autowrap = true
	confirmation.confirmed.connect(_confirmed,CONNECT_DEFERRED)
	confirmation.canceled.connect(func() -> void: _pending = {})
	dialog.add_child(confirmation)
