extends Node

# One presentation/action catalogue. Existing authoring buttons keep their
# callbacks, transaction guards and native ownership; discovery never invents a
# second implementation of Save, Apply, Stop, or a Lab's approval lifecycle.
const MINT := Color("70e5cf")
const GOLD := Color("ffcb80")
const DIM := Color("adc1d2")
var library := preload("res://scripts/workbench_action_library.gd").new()
var wb: Control
var entries: Dictionary = {}
var palette: Window
var search: LineEdit
var results: ItemList
var detail: Label
var control_tabs: TabBar
var control_index := preload("res://scripts/workbench_control_index.gd").new()
var _detail_scroll: ScrollContainer
var _visible_ids: Array[String] = []
var _opened_identity: Dictionary = {}
var _last_query := ""
var area := OptionButton.new()
var favorite := Button.new()
var favorites := Button.new()
var recent := Button.new()
var perform := Button.new()
var _body := BoxContainer.new()
var _kind := Label.new()
var _hint := Label.new()
var _count := Label.new()
var _shelf := ""
var _control_groups := {}
var _readback := Timer.new()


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
	# Creative belongs to the paint editor, outside the legacy shelf registry.
	if not entries.has("tools.creative"):
		for child: Node in wb.paint_editor.get_children():
			if child is Button and child.text == "Creative…":
				register_action("tools.creative",child.text,child.tooltip_text,child.pressed.emit)
				break
	register_action("workspace.controls","Hide / restore control shelf","Keep quick actions and canvas accessible.",wb.workspace_layout.toggle_collapsed,Callable(),"Ctrl+F1")
	register_action("tools.stop","Stop / Cancel","Cancel gestures and ask active tool owners to Stop; admitted native work finishes safely.",wb.workspace_layout.stop_current_tools)
	register_action("tools.boat_physics","Boating · Physics Lab","Inspect the selected vessel and experimental hydrodynamics.",wb.pixelboats.open_lab,Callable(),"F9")
	register_action("workspace.find","Find controls and parameters","Search real fields, limits and context. Enter reveals the control without applying it.",open_controls)
	register_action("studio.compose","Compose scene","Browse the fleet, place actors, inspect a cast and test play.",wb.workspace_layout.open_scene)
	register_action("studio.drive","Drive and carry","Inspect bearing loads, use deck gear and change pilots.",wb.workspace_layout.open_scene.bind(true))


	for tool: String in wb.paint_editor.TOOLS:
		register_action("paint." + tool.to_lower().replace(" ","_"),"Paint tool: " + tool,"Choose the existing paint tool. Its pause and native-edit guards are unchanged.",
			_paint_tool.bind(tool),func() -> String: return "Finish or cancel the current gesture first." if wb._camera_gesture_active() else "")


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


func _paint_tool(tool: String) -> void:
	if wb.scene_composer != null and wb.scene_composer.active:
		wb.scene_composer.studio.set_scene_mode(false)
	wb.paint_editor.select_tool(tool)


func invoke(id: String, expected_identity: Dictionary = {}) -> bool:
	if not expected_identity.is_empty() and expected_identity != _identity():
		return wb.refuse("The World changed while Commands was open. Reopen Commands and choose again.")
	var blocked := reason(id)
	if not blocked.is_empty(): return wb.refuse(blocked)
	var callback: Callable = entries[id].callback
	if not callback.is_valid(): return wb.refuse("This command is no longer available.")
	wb._commit_field()
	var result: Variant = callback.call()
	var dispatched: bool = result if result is bool else true
	if dispatched: library.remember(id)
	return dispatched


func _surface(fill: String, edge: String, pad: int = 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(4)
	box.bg_color = Color(fill)
	box.border_color = Color(edge)
	box.set_border_width_all(1)
	box.set_content_margin_all(pad)
	return box


func _tag(parent: Control, label: Label, tint: Color) -> void:
	parent.add_child(label)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter = Control.MOUSE_FILTER_PASS


func _build_palette() -> void:
	palette = Window.new()
	palette.name = "WorkbenchCommandPalette"
	palette.title = "Workbench  /  Commands & controls"
	palette.hide()
	palette.exclusive = true
	palette.transient = true
	palette.min_size = Vector2i(510,344)
	add_child(palette)
	palette.close_requested.connect(palette.hide)
	palette.visibility_changed.connect(_visibility)
	palette.window_input.connect(_window_input)
	palette.add_child(_readback)
	_readback.wait_time = 0.5
	_readback.timeout.connect(_refresh_readback)
	var surface := PanelContainer.new()
	palette.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.add_theme_stylebox_override("panel",_surface("0c1824","324b60",10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	surface.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	control_tabs = TabBar.new()
	control_tabs.add_tab("Commands")
	control_tabs.add_tab("Find controls")
	control_tabs.add_theme_stylebox_override("tab_selected",_surface("133d43","59cdbb",7))
	control_tabs.add_theme_stylebox_override("tab_unselected",_surface("152332","2c4357",7))
	control_tabs.add_theme_color_override("font_selected_color",MINT)
	control_tabs.tooltip_text = "Ctrl+Tab switches between actions and settings."
	control_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(control_tabs)
	header.add_child(favorites)
	favorites.toggle_mode = true
	favorites.tooltip_text = "Ctrl+1  ·  Show favorite commands saved in this profile. Press again for all."
	favorites.pressed.connect(_filter.bind("favorites"))
	header.add_child(recent)
	recent.toggle_mode = true
	recent.tooltip_text = "Ctrl+2  ·  Last 12 commands used in this session. Press again for all."
	recent.pressed.connect(_filter.bind("recent"))
	var bar := HBoxContainer.new()
	column.add_child(bar)
	search = LineEdit.new()
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_stylebox_override("normal",_surface("0a121d","526981",7))
	var focus := _surface("0a121d","70e5cf",7)
	focus.draw_center = false
	search.add_theme_stylebox_override("focus",focus)
	bar.add_child(search)
	search.text_changed.connect(func(_q: String) -> void:
		if palette.visible and _last_query != search.text: _refresh_results())
	search.text_submitted.connect(func(_query: String) -> void: _activate_selected())
	search.gui_input.connect(_search_input)
	bar.add_child(area)
	area.name = "FilterArea"
	area.clip_text = true
	area.fit_to_longest_item = false
	area.tooltip_text = "Browse one area, or select All areas to clear the filter."
	area.item_selected.connect(func(_i: int) -> void:
		_refresh_results()
		search.grab_focus())
	column.add_child(_body)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation",8)
	results = ItemList.new()
	results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	results.size_flags_vertical = Control.SIZE_EXPAND_FILL
	results.size_flags_stretch_ratio = 1.65
	results.add_theme_stylebox_override("panel",_surface("101f2e","2b445a"))
	results.add_theme_stylebox_override("selected",_surface("1e4953","419c94",4))
	results.add_theme_stylebox_override("selected_focus",_surface("1e4953","70e5cf",4))
	results.add_theme_color_override("font_color",Color("dce9f5"))
	results.add_theme_color_override("font_selected_color",Color("d5fffa"))
	results.add_theme_constant_override("v_separation",9)
	results.item_selected.connect(_show_detail)
	results.item_activated.connect(func(_index: int) -> void: _activate_selected())
	results.gui_input.connect(_results_input)
	results.resized.connect(func() -> void:
		results.fixed_column_width = maxi(40,floori(results.size.x)-36))
	_body.add_child(results)
	var inspector := PanelContainer.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector.add_theme_stylebox_override("panel",_surface("112232","304b61",9))
	_body.add_child(inspector)
	var info := VBoxContainer.new()
	inspector.add_child(info)
	_tag(info,_kind,MINT)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_detail_scroll)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_color_override("font_color",Color("e0eaf5"))
	detail.add_theme_constant_override("line_spacing",3)
	_detail_scroll.add_child(detail)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_tag(footer,_count,MINT)
	_count.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_count.clip_text = false
	_tag(footer,_hint,DIM)
	footer.add_child(favorite)
	favorite.toggle_mode = true
	favorite.tooltip_text = "Ctrl+D  ·  Save or remove this command in your profile. Up to 12 favorites."
	favorite.pressed.connect(_toggle_favorite)
	footer.add_child(perform)
	perform.add_theme_color_override("font_color",MINT)
	perform.add_theme_stylebox_override("normal",_surface("14414a","419c94",6))
	perform.pressed.connect(_activate_selected)
	control_tabs.tab_changed.connect(func(_page: int) -> void:
		if palette.visible:
			_change_page()
			_refresh_results()
			search.grab_focus())
	palette.size_changed.connect(_layout)


func _visibility() -> void:
	if palette.visible:
		_layout()
		if control_tabs.current_tab == 1: _readback.start()
		return
	_readback.stop()
	control_index.clear()
	_control_groups.clear()
	_visible_ids.clear()
	results.clear()
	detail.text = ""
	_last_query = ""
	search.text = ""


func _layout() -> void:
	if not palette.visible: return
	var font_size := search.get_theme_font_size("font_size")
	_body.vertical = palette.size.x < maxi(760,font_size*50)
	area.custom_minimum_size.x = minf(palette.size.x*0.36,maxf(180,font_size*14))
	perform.custom_minimum_size.x = font_size*6
	_count.custom_minimum_size.x = font_size*5


func open_palette() -> bool:
	return _open(0,"")


func open_controls(query: String = "") -> bool:
	return _open(1,query)


func _open(page: int, query: String) -> bool:
	if wb.modal_input_blocked(): return false
	if wb._camera_gesture_active() or wb._pan: return wb.refuse("Finish or cancel the current gesture before opening Commands.")
	wb._commit_field()
	_opened_identity = _identity()
	library.load_profile(entries)
	palette.theme = wb.theme
	control_tabs.current_tab = page
	search.text = query
	search.caret_column = query.length()
	_change_page()
	_refresh_results()
	var room := Vector2i(wb.get_viewport().get_visible_rect().size * 0.90)
	palette.popup_centered_clamped(Vector2i(mini(990,room.x),mini(560,room.y)),0.9)
	search.grab_focus()
	return true


func _change_page() -> void:
	var find := control_tabs.current_tab == 1
	if palette.visible and find: _readback.start()
	else: _readback.stop()
	search.placeholder_text = "Search fields, panels and parameters…" if find else "Search commands…    ?  Find controls"
	_shelf = ""
	favorites.visible = not find
	recent.visible = not find
	favorite.visible = not find
	var groups: Array[String] = []
	if find:
		if control_index.rows.is_empty():
			control_index.collect(wb,entries)
			_control_groups.clear()
			for id: String in control_index.rows:
				_control_groups[id] = library.control_group(control_index.rows[id],control_index.EDITORS)
		for group: String in _control_groups.values():
			if group not in groups: groups.append(group)
	else:
		for id: String in entries:
			var group := library.group(id)
			if group not in groups: groups.append(group)
	groups.sort()
	area.clear()
	area.add_item("All areas")
	for group: String in groups: area.add_item(group)
	area.select(0)


func _filter(value: String) -> void:
	if control_tabs.current_tab != 0: return
	_shelf = "" if value == _shelf else value
	_refresh_results()
	search.grab_focus()


func _toggle_favorite() -> void:
	if control_tabs.current_tab != 0: return
	if _last_query != search.text: _refresh_results()
	var selected := results.get_selected_items()
	if selected.is_empty() or control_tabs.current_tab != 0: return
	var id := _visible_ids[selected[0]]
	var notice := library.toggle(id,entries)
	_refresh_results()
	var index := _visible_ids.find(id)
	if index < 0: index = mini(selected[0],_visible_ids.size()-1)
	if index >= 0: _select(index)
	_hint.text = notice
	_hint.tooltip_text = notice
	search.grab_focus()


func _refresh_results() -> void:
	if search.text.begins_with("?"):
		search.text = search.text.substr(1)
		search.caret_column = search.text.length()
		if control_tabs.current_tab != 1:
			control_tabs.current_tab = 1
			if palette.visible: return
			_change_page()
	_last_query = search.text
	results.clear()
	_visible_ids.clear()
	var terms := search.text.strip_edges().to_lower().split(" ",false)
	var section := area.get_item_text(area.selected) if area.selected > 0 else ""
	var find := control_tabs.current_tab == 1
	favorites.text = "Favorites  %d" % library.favorites.size()
	recent.text = "Recent  %d" % library.recent.size()
	favorites.set_pressed_no_signal(_shelf == "favorites")
	recent.set_pressed_no_signal(_shelf == "recent")
	if find:
		for id: String in control_index.matching(terms):
			if not section.is_empty() and section != _control_groups[id]: continue
			var row: Dictionary = control_index.rows[id]
			var index := results.add_item(row.caption)
			results.set_item_tooltip(index,row.caption)
			_visible_ids.append(id)
	else:
		for id: String in library.matching(entries,terms,section,_shelf):
			var entry: Dictionary = entries[id]
			var blocked := reason(id,true)
			var caption: String = entry.label
			if not entry.shortcut.is_empty() and not caption.contains("["+entry.shortcut+"]"):
				caption += "    ·    " + entry.shortcut
			if not blocked.is_empty(): caption += "    ·    unavailable"
			var index := results.add_item(caption)
			if not blocked.is_empty(): results.set_item_custom_fg_color(index,DIM)
			elif id in library.favorites: results.set_item_custom_fg_color(index,GOLD)
			results.set_item_tooltip(index,entry.description + ("\n" + blocked if not blocked.is_empty() else ""))
			_visible_ids.append(id)
	_hint.text = "↑ ↓   Select     Ctrl+Tab   Switch     Esc   Close"
	_hint.tooltip_text = "PgUp / PgDn   Jump     Ctrl+F   Search     Ctrl+Tab   Switch     Esc   Close"
	if not _visible_ids.is_empty():
		_select(0)
		return
	_count.text = "0 results"
	_kind.text = "No matches"
	favorite.disabled = true
	favorite.text = "Favorite"
	favorite.set_pressed_no_signal(false)
	perform.text = "Reveal" if find else "Run"
	perform.disabled = true
	if _shelf == "favorites" and library.favorites.is_empty():
		detail.text = "Turn off Favorites, select a command and press Ctrl+D to keep it here."
	elif _shelf == "recent" and library.recent.is_empty():
		detail.text = "Commands you use in this session will appear here."
	elif not section.is_empty() or not _shelf.is_empty():
		detail.text = "Try All areas or turn off the active filter."
	elif find: detail.text = "Try a lab name or open its panel to index the available fields."
	else: detail.text = "Try Find controls for settings and parameters."


func _select(index: int) -> void:
	results.select(index)
	results.ensure_current_is_visible()
	_show_detail(index)


func _show_detail(index: int) -> void:
	if index < 0 or index >= _visible_ids.size(): return
	var id := _visible_ids[index]
	_detail_scroll.scroll_vertical = 0
	_count.text = "%d / %d" % [index+1,_visible_ids.size()]
	_kind.add_theme_color_override("font_color",MINT)
	if control_tabs.current_tab == 1:
		var row: Dictionary = control_index.rows[id]
		var category := "Panel"
		if row.has("command"): category = "Preview"
		elif row.has("field") or row.has("endpoint"): category = "Control"
		elif row.has("mode"): category = "Guide" if ".keys." in id else "Workspace"
		_kind.text = category.to_upper()+"    /    "+_control_groups[id]
		_kind.tooltip_text = _kind.text
		perform.text = "Preview" if row.has("command") else "Reveal"
		perform.disabled = false
		detail.text = control_index.describe(row)
		return
	var blocked := reason(id,true)
	favorite.disabled = false
	favorite.text = "Unfavorite" if id in library.favorites else "Favorite"
	favorite.set_pressed_no_signal(id in library.favorites)
	perform.text = "Run"
	perform.disabled = not blocked.is_empty()
	_kind.text = library.group(id).to_upper()+"    /    "+id
	_kind.tooltip_text = _kind.text
	var entry: Dictionary = entries[id]
	detail.text = entry.label+"\n"+entry.description
	if not blocked.is_empty():
		_kind.add_theme_color_override("font_color",GOLD)
		detail.text += "\nUnavailable · " + blocked
	elif not entry.shortcut.is_empty(): detail.text += "\nShortcut · " + entry.shortcut


func _refresh_readback() -> void:
	# Acknowledgments can arrive with Find open. Only interrogate the current
	# weak target; never rebuild the index or disturb the inspector scroll.
	if not palette.visible or control_tabs.current_tab != 1 or _opened_identity != _identity(): return
	var selected := results.get_selected_items()
	if selected.is_empty() or selected[0] >= _visible_ids.size(): return
	var row: Dictionary = control_index.rows.get(_visible_ids[selected[0]],{})
	if row.is_empty(): return
	var text := control_index.describe(row)
	if text != detail.text: detail.text = text


func _window_input(event: InputEvent) -> void:
	if _shortcut(event): palette.set_input_as_handled()


func _shortcut(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if event.keycode == KEY_ESCAPE:
		palette.hide()
	elif event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		match event.keycode:
			KEY_TAB: control_tabs.current_tab = 1-control_tabs.current_tab
			KEY_F:
				search.grab_focus()
				search.select_all()
			KEY_D: _toggle_favorite()
			KEY_1: _filter("favorites")
			KEY_2: _filter("recent")
			_: return false
	else: return false
	return true


func _search_input(event: InputEvent) -> void:
	# push_input and embedded subwindows may route directly to the GUI.
	if _shortcut(event):
		search.accept_event()
		return
	if not event is InputEventKey or not event.pressed or event.keycode not in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]: return
	if _last_query != search.text: _refresh_results()
	if _visible_ids.is_empty(): return
	var selected := results.get_selected_items()
	var index := selected[0] if not selected.is_empty() else 0
	var distance := 1
	if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		distance = maxi(1,floori(results.size.y/(results.get_theme_font_size("font_size")+12))-1)
	if event.keycode in [KEY_UP,KEY_PAGEUP]: distance = -distance
	_select(clampi(index+distance,0,_visible_ids.size()-1))
	search.accept_event()


func _results_input(event: InputEvent) -> void:
	if _shortcut(event): results.accept_event()


func _activate_selected() -> void:
	# Godot coalesces LineEdit.text_changed until idle. A fast Enter in the
	# same frame as the final character must execute the current query's result.
	if _last_query != search.text: _refresh_results()
	var selected := results.get_selected_items()
	if selected.is_empty(): return
	var id := _visible_ids[selected[0]]
	if control_tabs.current_tab == 1:
		# Resolve the weak ID after the exclusive Window is gone. Revealing
		# a setting must never issue a click, submit a field or replace a map.
		var row: Dictionary = control_index.rows[id]
		var source := _opened_identity.duplicate()
		palette.hide()
		_reveal.call_deferred(row,source)
		return
	var blocked := reason(id,true)
	if not blocked.is_empty(): detail.text = "Unavailable: " + blocked; return
	var expected := _opened_identity.duplicate()
	palette.hide()
	# The Window relinquishes its exclusive route before the original callback
	# is invoked. Recheck source, modality, availability and owner guards then.
	invoke.call_deferred(id,expected)


func _reveal(row: Dictionary, expected: Dictionary) -> void:
	if not is_instance_valid(wb) or not wb.is_inside_tree(): return
	if _identity() != expected:
		wb.refuse("The World changed. Reopen Find controls.")
		return
	if wb.modal_input_blocked() or wb._camera_gesture_active() or wb._pan:
		wb.refuse("Finish the active operation before revealing a control.")
		return
	if row.has("command"):
		_open(0,row.command)
		return
	control_index.reveal(self,row,expected)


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
