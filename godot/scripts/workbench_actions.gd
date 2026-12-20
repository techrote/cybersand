extends Node

# One presentation/action catalogue. Existing authoring buttons keep their
# callbacks, transaction guards and native ownership; discovery never invents a
# second implementation of Save, Apply, Stop, or a Lab's approval lifecycle.
var wb: Control
var entries: Dictionary = {}
var palette: Window
var search: LineEdit
var results: ItemList
var detail: Label
var _visible_ids: Array[String] = []
var _opened_identity: Dictionary = {}
var _last_query := ""


func mount(workbench: Control) -> void:
	wb = workbench
	name = "WorkbenchActions"
	set_process(false)
	_build_palette()
	_register_core()
	if wb.workspace_layout.has_method("register_workspace_actions"):
		wb.workspace_layout.register_workspace_actions(self)


func register_action(id: String, label: String, description: String, callback: Callable,
		availability: Callable = Callable(), shortcut: String = "") -> void:
	entries[id] = {"id":id,"label":label,"description":description,"callback":callback,
		"availability":availability,"shortcut":shortcut}


func _register_button(id: String, caption: String, description: String, shortcut: String = "") -> void:
	var button: Button = wb.workspace_layout._buttons.get(caption)
	if not is_instance_valid(button): return
	register_action(id, caption, description, button.pressed.emit,
		func() -> String: return "This control is currently unavailable." if not is_instance_valid(button) or button.disabled else "", shortcut)


func _register_core() -> void:
	var camera: Node = wb.camera_navigation
	register_action("camera.fit_world","Fit World","Show the complete World. Presentation only.",camera.fit_world,camera.unavailable.bind(palette),"Home")
	register_action("camera.fit_selection","Fit Selection","Frame the complete selection with a small margin.",camera.fit_selection,camera.selection_reason.bind(palette),"Shift+Home")
	register_action("camera.previous","Previous camera view","Return to the previous session-local view. Follow stops.",camera.previous_view,camera.previous_reason.bind(palette),"Alt+Left")
	register_action("camera.focus","Focus inspected actor","Use the accepted actor presentation to centre the selected actor.",camera.focus_inspected,
		func() -> String: return "Select an actor first." if wb.selected_id() <= 0 else camera.unavailable(palette))
	register_action("camera.free","Free camera","Stop actor following and preserve the current view.",func() -> void: wb.set_camera(0),camera.unavailable.bind(palette))
	register_action("camera.follow","Follow selected actor","Follow the selected actor through the existing presentation owner.",func() -> void: wb.set_camera(1),
		func() -> String: return "Select an actor first." if wb.selected_id() <= 0 else camera.unavailable(palette))
	register_action("camera.zoom_discrete","Navigation: discrete zoom","Use the familiar 240 / 480 / 960-cell steps and World overview. Shift+wheel always permits a finer step.",
		func() -> void: camera.configure({"fine_zoom":false}))
	register_action("camera.zoom_fine","Navigation: fine zoom","Use 1.25× cursor-anchored wheel steps; native-cell picking remains exact.",
		func() -> void: camera.configure({"fine_zoom":true}))
	for sensitivity: float in [0.5,1.0,1.5,2.0]:
		register_action("camera.pan_" + str(sensitivity),"Navigation: pan sensitivity %.1f×" % sensitivity,"Session preference. Explicit Save workspace preferences stores it for later sessions.",
			func() -> void: camera.configure({"pan_sensitivity":sensitivity}))
	for slot: int in range(1, camera.BOOKMARK_COUNT + 1):
		register_action("camera.save_%d" % slot,"Store camera bookmark %d" % slot,"Session-local bookmark; cleared when the World is replaced.",
			camera.save_bookmark.bind(slot),camera.bookmark_reason.bind(slot,false,palette),"Ctrl+Alt+%d" % slot)
		register_action("camera.recall_%d" % slot,"Recall camera bookmark %d" % slot,"Restore this World view and stop following.",
			camera.recall_bookmark.bind(slot),camera.bookmark_reason.bind(slot,true,palette),"Alt+%d" % slot)
	_register_button("simulation.pause","Play / Pause [P]","Toggle progression through the existing Workbench owner.","P")
	_register_button("simulation.step","Step [.]","Request one semantic step through the existing paused owner.",".")
	_register_button("world.save","Save start [Ctrl+S]","Save the authored starting map. Evolved simulation is not saved.","Ctrl+S")
	_register_button("world.load","Load start","Load the current authored name and replace the World. Save unsaved edits first; the existing loader owns admission.")
	for item: Array in [["art","Art batches"],["architecture","Architecture…"],["materials","Materials Lab…"],
			["boats","Boating…"],["mechanics","Structures / Mechanics…"],["assembly","Reciprocal assembly…"],
			["creative","Creative…"],["strata","Strata Theatre…"],["water","Water Lab…"],["engine","Engine Lab…"],
			["batch","Batch Lab…"],["actors","Configuration…"],["generator","New from generator…"],
			["destruction","Destruction Workshop (Experimental)…"]]:
		_register_button("tools." + item[0],item[1],"Open the existing tool. Its native transaction and approval protections still apply.")
	register_action("workspace.controls","Hide / restore control shelf","Keep quick actions and canvas accessible.",wb.workspace_layout.toggle_collapsed,Callable(),"Ctrl+F1")
	register_action("tools.stop","Stop / Cancel","Cancel gestures and ask active tool owners to Stop; admitted native work finishes safely.",wb.workspace_layout.stop_current_tools)
	for tool: String in wb.paint_editor.TOOLS:
		register_action("paint." + tool.to_lower().replace(" ","_"),"Paint tool: " + tool,"Choose the existing paint tool. Its pause and native-edit guards are unchanged.",
			wb.paint_editor.select_tool.bind(tool),func() -> String: return "Finish or cancel the current gesture first." if wb._camera_gesture_active() else "")


func _identity() -> Dictionary:
	return {"host":wb.host.get_instance_id(),"world":wb.host.last_uploaded_world_generation,
		"request":wb.host._microscenario_request_serial}


func reason(id: String, ignore_palette: bool = false) -> String:
	if not entries.has(id): return "Unknown command."
	if wb.modal_input_blocked(palette if ignore_palette else null): return "Close the protected dialog first."
	var callback: Callable = entries[id].availability
	if callback.is_valid():
		return str(callback.call())
	return ""


func invoke(id: String, expected_identity: Dictionary = {}) -> bool:
	if not expected_identity.is_empty() and expected_identity != _identity():
		return wb.refuse("The World changed while Commands was open. Reopen Commands and choose again.")
	var blocked := reason(id)
	if not blocked.is_empty(): return wb.refuse(blocked)
	var callback: Callable = entries[id].callback
	if not callback.is_valid(): return wb.refuse("This command is no longer available.")
	wb._commit_field()
	var result: Variant = callback.call()
	return result if result is bool else true


func _build_palette() -> void:
	palette = Window.new()
	palette.name = "WorkbenchCommandPalette"
	palette.title = "Workbench commands"
	palette.hide()
	palette.exclusive = true
	palette.transient = true
	palette.min_size = Vector2i(380,230)
	add_child(palette)
	palette.close_requested.connect(palette.hide)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_" + edge,10)
	palette.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	margin.add_child(column)
	search = LineEdit.new()
	search.placeholder_text = "Search camera, tools, paint, workspace…"
	search.clear_button_enabled = true
	column.add_child(search)
	search.text_changed.connect(func(_query: String) -> void: _refresh_results())
	search.text_submitted.connect(func(_query: String) -> void: _activate_selected())
	search.gui_input.connect(_search_input)
	results = ItemList.new()
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results.item_selected.connect(_show_detail)
	results.item_activated.connect(func(_index: int) -> void: _activate_selected())
	results.gui_input.connect(_results_input)
	column.add_child(results)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.y = 46
	column.add_child(detail)
	palette.window_input.connect(func(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			palette.hide()
			palette.set_input_as_handled())


func open_palette() -> bool:
	if wb.modal_input_blocked(): return false
	if wb._camera_gesture_active() or wb._pan: return wb.refuse("Finish or cancel the current gesture before opening Commands.")
	wb._commit_field()
	_opened_identity = _identity()
	search.text = ""
	_refresh_results()
	palette.popup_centered_clamped(Vector2i(680,440),0.85)
	search.grab_focus()
	return true


func _refresh_results() -> void:
	_last_query = search.text
	results.clear()
	_visible_ids.clear()
	var terms := search.text.strip_edges().to_lower().split(" ",false)
	for id: String in entries:
		var entry: Dictionary = entries[id]
		var haystack := (str(entry.label) + " " + str(entry.description) + " " + id).to_lower()
		var matched := true
		for term: String in terms:
			if not haystack.contains(term): matched = false; break
		if not matched: continue
		var blocked := reason(id,true)
		var caption: String = entry.label + ("   ·   " + entry.shortcut if not entry.shortcut.is_empty() else "")
		if not blocked.is_empty(): caption += "   ·   unavailable"
		var index := results.add_item(caption)
		results.set_item_tooltip(index,entry.description + ("\n" + blocked if not blocked.is_empty() else ""))
		_visible_ids.append(id)
	if results.item_count > 0:
		results.select(0)
		_show_detail(0)
	else: detail.text = "No matching commands. Clear the search or try a shorter word."


func _show_detail(index: int) -> void:
	if index < 0 or index >= _visible_ids.size(): return
	var id := _visible_ids[index]
	var blocked := reason(id,true)
	detail.text = entries[id].description + ("\nUnavailable: " + blocked if not blocked.is_empty() else "\nEnter to run · ↑/↓ to select · Esc to close")


func _search_input(event: InputEvent) -> void:
	if _dismiss_key(event):
		search.accept_event()
		return
	if not event is InputEventKey or not event.pressed or event.keycode not in [KEY_UP,KEY_DOWN]: return
	if _visible_ids.is_empty(): return
	var selected := results.get_selected_items()
	var index := selected[0] if not selected.is_empty() else 0
	index = clampi(index + (-1 if event.keycode == KEY_UP else 1),0,_visible_ids.size()-1)
	results.select(index)
	results.ensure_current_is_visible()
	_show_detail(index)
	search.accept_event()


func _dismiss_key(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		palette.hide()
		return true
	return false


func _results_input(event: InputEvent) -> void:
	if _dismiss_key(event): results.accept_event()


func _activate_selected() -> void:
	# Godot coalesces LineEdit.text_changed until idle. A fast Enter in the
	# same frame as the final character must execute the current query's result.
	if _last_query != search.text: _refresh_results()
	var selected := results.get_selected_items()
	if selected.is_empty(): return
	var id := _visible_ids[selected[0]]
	var blocked := reason(id,true)
	if not blocked.is_empty(): detail.text = "Unavailable: " + blocked; return
	var expected := _opened_identity.duplicate()
	palette.hide()
	# The Window relinquishes its exclusive route before the original callback
	# is invoked. Recheck source, modality, availability and owner guards then.
	invoke.call_deferred(id,expected)


func key_input(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if wb.modal_input_blocked(): return false
	var focused: Control = wb.get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit: return false
	if event.keycode == KEY_K and event.ctrl_pressed and not event.shift_pressed and not event.alt_pressed and not event.meta_pressed:
		open_palette()
		return true
	if event.keycode == KEY_HOME and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		invoke("camera.fit_selection" if event.shift_pressed else "camera.fit_world")
		return true
	if event.keycode == KEY_LEFT and event.alt_pressed and not event.ctrl_pressed and not event.shift_pressed and not event.meta_pressed:
		invoke("camera.previous")
		return true
	if event.keycode >= KEY_1 and event.keycode <= KEY_5 and event.alt_pressed and not event.shift_pressed and not event.meta_pressed:
		var slot: int = event.keycode - KEY_1 + 1
		invoke(("camera.save_%d" if event.ctrl_pressed else "camera.recall_%d") % slot)
		return true
	return false
