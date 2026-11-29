extends Node

# Ordinary Workbench chrome only. Existing controls, edit owners and native
# callbacks retain their identity. The shelf can disappear without hiding the
# status, Stop/Cancel, diagnostic toggle or the keyboard-focusable restore.
const Preferences = preload("res://scripts/workbench_workspace_preferences.gd")
const Blueprint = preload("res://scripts/depth/workbench_blueprint_backdrop.gd")
const MENU_BLUEPRINT := 1
const MENU_NETGRAPH_DETAILS := 2
const MENU_LAUNCHER := 3
const MENU_SAVE_PREFERENCES := 4
const MENU_RELOAD_PREFERENCES := 5
const MENU_RESTORE_DEFAULTS := 6
const MENU_GRID_COORDINATES := 7
const MENU_GRID_BOUNDARIES := 8
const MENU_FINE_ZOOM := 9
const MENU_PRESET := 100
const MENU_DENSITY := 110
const MENU_SCALE := 120
const MENU_GRID := 130
const MENU_NETGRAPH := 140
const MENU_PAN := 150
# Parent submenus and separators have explicit identities too. PopupMenu's
# implicit row-number IDs would collide with the retained root action IDs.
const MENU_SUBMENU := 200
const MENU_SEPARATOR := 300
const WINDOW_REFLOW_META := "cybersand_workbench_window_reflow"
var wb: Control
var quick_actions: HFlowContainer
var collapse_button: Button
var stop_button: Button
var netgraph_toggle: CheckButton
var blueprint_toggle: CheckButton
var workspace_menu: MenuButton
var shelf: ScrollContainer
var tabs: TabContainer
var exit_dialog: ConfirmationDialog
var blueprint: Control
var collapsed := false
var _buttons: Dictionary = {}
var _netgraph: Control
var _exit_host_id := 0
var _exit_request_serial := 0
var _confirmed_host_id := 0
var _reflow_window: Window
var _reflow_token: RefCounted
var preset := "Classic"
var density := "classic"
var text_scale := 100
var preferences_message := ""
var _preferences_problem := false
var commands_button: Button
var _paint_row: HFlowContainer
var _paint_page: VBoxContainer
var _shelf_cap := 260.0
var _menus: Dictionary = {}
var _base_theme: Theme
var _preferences_pending: Dictionary = {}


func mount(workbench: Control) -> void:
	wb = workbench
	_base_theme = wb.theme
	_claim_window_reflow(wb.get_window())
	name = "WorkbenchWorkspaceLayout"
	var old_rows: Array[Control] = []
	for child: Node in wb.get_children():
		if child is HFlowContainer and child != wb.paint_editor:
			old_rows.append(child)
			_remember_buttons(child)
	_remember_buttons(wb.paint_editor)
	quick_actions = _flow(wb)
	quick_actions.name = "WorkbenchQuickActions"
	wb.move_child(quick_actions, 0)
	collapse_button = _button(quick_actions, "▾ Controls", toggle_collapsed,
		"Hide or restore the control shelf · Ctrl+F1. Status and Stop/Cancel remain available.")
	_move_button("Play / Pause [P]", quick_actions)
	_move_button("Step [.]", quick_actions)
	_label(quick_actions, "View")
	_move(wb._camera, quick_actions)
	_move_button("−", quick_actions)
	_move_button("+", quick_actions)
	_move_button("Focus", quick_actions)
	stop_button = _button(quick_actions, "Stop / Cancel", stop_current_tools,
		"Cancel the current gesture and request existing tool owners to Stop. An admitted native slice still finishes safely.")
	netgraph_toggle = CheckButton.new()
	netgraph_toggle.text = "Netgraph"
	netgraph_toggle.tooltip_text = "Compact render/native telemetry · F12 toggles · Shift+F12 expands diagnostics."
	netgraph_toggle.focus_mode = Control.FOCUS_ALL
	quick_actions.add_child(netgraph_toggle)
	workspace_menu = MenuButton.new()
	workspace_menu.name = "WorkspaceMenu"
	workspace_menu.text = "Workspace ▾"
	workspace_menu.focus_mode = Control.FOCUS_ALL
	workspace_menu.tooltip_text = "Workspace presets, interface preferences, observation levels and deliberate exit."
	quick_actions.add_child(workspace_menu)
	commands_button = _button(quick_actions, "Commands", func() -> void:
		if is_instance_valid(wb.get("actions")): wb.actions.open_palette(),
		"Search actions and shortcuts · Ctrl+K")
	var popup: PopupMenu = workspace_menu.get_popup()
	_add_preference_menus(popup)
	popup.add_separator("", MENU_SEPARATOR + 1)
	popup.add_check_item("Blueprint backdrop (optional)", MENU_BLUEPRINT)
	popup.add_check_item("Expanded netgraph [Shift+F12]", MENU_NETGRAPH_DETAILS)
	popup.add_separator("", MENU_SEPARATOR + 2)
	popup.add_item("Feature launcher… [F2]", MENU_LAUNCHER)
	popup.id_pressed.connect(_workspace_action)
	shelf = ScrollContainer.new()
	shelf.name = "WorkbenchControlShelf"
	shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wb.add_child(shelf)
	wb.move_child(shelf, 1)
	tabs = TabContainer.new()
	tabs.name = "WorkbenchControlGroups"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.use_hidden_tabs_for_min_size = false
	shelf.add_child(tabs)
	var paint_page := _page("Paint & save")
	_paint_page = paint_page
	var actors_page := _page("Actors & sources")
	var tools_page := _page("Tools & settings")
	var row := _flow(paint_page)
	_paint_row = row
	_label(row, "Cursor")
	_move(wb._tool, row)
	_label(row, "Material")
	_move(wb._material, row)
	_label(row, "Radius")
	_move(wb._brush, row)
	_move(wb.paint_editor, paint_page)
	row = _flow(paint_page)
	_label(row, "Authored start")
	_move(wb._name, row)
	_move_button("Save start [Ctrl+S]", row)
	_move_button("Load start", row)
	_move(wb._flatten_button, row)
	row = _flow(actors_page)
	_label(row, "Pilot")
	_move(wb._roster, row)
	_move_button("Reset selected [R]", row)
	_move(wb._actor_configuration_button, row)
	row = _flow(actors_page)
	_label(row, "Place model")
	_move(wb._model, row)
	_move_button("Place at X/Y", row)
	_label(row, "Instance")
	_move(wb._instances, row)
	_move_button("Replace with model", row)
	_move_button("Remove", row)
	row = _flow(actors_page)
	for index: int in wb._position.size():
		_label(row, "X" if index == 0 else "Y")
		_move(wb._position[index], row)
	for caption: String in ["Move to X/Y", "Save reset spawn", "Use body position", "Source at X/Y", "Burst [B]"]:
		_move_button(caption, row)
	_move(wb._stream, row)
	row = _flow(actors_page)
	_label(row, "Response")
	_move(wb._response, row)
	_move_button("Apply settings", row)
	_move_button("Defaults", row)
	_move(wb._fire, row)
	row = _flow(tools_page)
	_label(row, "Authoring")
	for caption: String in ["Art batches", "Architecture…", "Materials Lab…", "Strata Theatre…", "New from generator…"]:
		_move_button(caption, row)
	row = _flow(tools_page)
	_label(row, "Labs")
	for caption: String in ["Water Lab…", "Engine Lab…", "Batch Lab…", "Reciprocal assembly…"]:
		_move_button(caption, row)
	row = _flow(tools_page)
	_label(row, "Canvas")
	_move_button("Restore start", row)
	_move_button("New blank", row)
	_move_button("Details", row)
	blueprint_toggle = CheckButton.new()
	blueprint_toggle.name = "BlueprintPreference"
	blueprint_toggle.text = "Blueprint backdrop"
	blueprint_toggle.tooltip_text = "Optional visual guides behind Empty cells. No snapping or material edits; authored Strata scenery keeps its backdrop."
	row.add_child(blueprint_toggle)
	blueprint = Blueprint.new()
	blueprint.mount(wb)
	blueprint_toggle.toggled.connect(blueprint.set_enabled)
	blueprint.enabled_changed.connect(_blueprint_changed)
	_move(wb._details_scroll, tools_page)
	# Only labels and the superseded empty containers remain in these rows.
	# All functional controls were moved by object identity above.
	for old_row: Control in old_rows:
		for remaining: Node in old_row.get_children():
			if not remaining is Label:
				remaining.reparent(_flow(tools_page))
		old_row.queue_free()
	# Warning and result text stay outside the collapsible shelf.
	wb.move_child(wb._status, wb.get_child_count() - 1)
	wb._status.custom_minimum_size.x = 0
	_build_exit_dialog()
	wb.resized.connect(_fit_shelf, CONNECT_DEFERRED)
	tabs.minimum_size_changed.connect(_fit_shelf, CONNECT_DEFERRED)
	tabs.tab_changed.connect(func(_index: int) -> void:
		_cancel_active_gesture()
		wb._details_visibility_changed()
		_fit_shelf.call_deferred())
	_fit_shelf.call_deferred()
	var saved := Preferences.read()
	if saved.ok and saved.found: _preferences_pending = saved.value
	elif not saved.ok: _show_preferences_message(saved.message, true)


func _claim_window_reflow(window: Window) -> void:
	# Workbench controls use the available window dimensions. Retaining the
	# project's 1920x1080 canvas stretch shrinks an 11px netgraph to 7px at 1280.
	# Scope only this presentation property; mode, DPI factor and other scenes
	# keep their existing policy. Replacement Workbenches can briefly overlap.
	_reflow_window = window
	var existing: Variant = window.get_meta(WINDOW_REFLOW_META, {})
	var ownership: Dictionary
	if existing is Dictionary and existing.get("token") is RefCounted \
			and window.content_scale_size == Vector2i.ZERO:
		ownership = existing
	else:
		ownership = {"token":RefCounted.new(), "previous_size":window.content_scale_size, "owners":[]}
	_reflow_token = ownership.token
	if get_instance_id() not in ownership.owners: ownership.owners.append(get_instance_id())
	window.set_meta(WINDOW_REFLOW_META, ownership)
	window.content_scale_size = Vector2i.ZERO


func _exit_tree() -> void:
	_release_window_reflow()


func _release_window_reflow() -> void:
	if not is_instance_valid(_reflow_window) or _reflow_token == null: return
	var ownership: Variant = _reflow_window.get_meta(WINDOW_REFLOW_META, {})
	if ownership is Dictionary and ownership.get("token") == _reflow_token:
		ownership.owners.erase(get_instance_id())
		if ownership.owners.is_empty():
			_reflow_window.remove_meta(WINDOW_REFLOW_META)
			# A newer external size wins. Never restore over its presentation
			# policy merely because the old Workbench was finally destroyed.
			if _reflow_window.content_scale_size == Vector2i.ZERO:
				_reflow_window.content_scale_size = ownership.previous_size
	_reflow_token = null
	_reflow_window = null


func _remember_buttons(container: Control) -> void:
	for child: Node in container.get_children():
		if child is Button and not child is OptionButton: _buttons[str(child.text)] = child


func _flow(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 5)
	row.add_theme_constant_override("v_separation", 3)
	parent.add_child(row)
	return row


func _page(caption: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = caption
	page.add_theme_constant_override("separation", 4)
	tabs.add_child(page)
	return page


func _label(parent: Control, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.modulate = Color(0.72, 0.79, 0.85)
	parent.add_child(label)


func _button(parent: Control, caption: String, action: Callable, hint: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.tooltip_text = hint
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _move(node: Control, parent: Control) -> void:
	if node.get_parent() != parent: node.reparent(parent)


func _move_button(caption: String, parent: Control) -> void:
	if _buttons.has(caption): _move(_buttons[caption], parent)


func _fit_shelf() -> void:
	if not is_instance_valid(wb) or not is_instance_valid(tabs): return
	var available: float = wb.get_viewport_rect().size.y
	var maximum: float = minf(_shelf_cap, maxf(72.0, available * 0.32))
	var wanted: float = minf(maximum, maxf(36.0, tabs.get_combined_minimum_size().y))
	if not is_equal_approx(shelf.custom_minimum_size.y, wanted): shelf.custom_minimum_size.y = wanted


func _cancel_active_gesture() -> void:
	var active: bool = wb._pan or wb._drag_button != 0 \
		or (wb.paint_editor != null and wb.paint_editor.dragging) \
		or (wb.actor_interaction != null and wb.actor_interaction.actively_manipulating())
	if active: wb._cancel()


func toggle_collapsed() -> void:
	set_collapsed(not collapsed)


func set_collapsed(value: bool) -> void:
	if value == collapsed: return
	_cancel_active_gesture()
	if value:
		var focus: Control = wb.get_viewport().gui_get_focus_owner()
		if is_instance_valid(focus) and shelf.is_ancestor_of(focus):
			wb._commit_field(wb.get_viewport())
			collapse_button.grab_focus()
	collapsed = value
	shelf.visible = not value
	collapse_button.text = "▸ Controls" if value else "▾ Controls"
	# Details sampling follows actual visibility; no hidden sampling owner is
	# retained merely because an expanded Details page was collapsed.
	wb._details_visibility_changed()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_F1 and event.ctrl_pressed and not event.shift_pressed and not event.alt_pressed and not event.meta_pressed:
		if _preferences_blocked(): return
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit: return
		toggle_collapsed()
		get_viewport().set_input_as_handled()


func mount_netgraph(overlay: Control) -> void:
	_netgraph = overlay
	netgraph_toggle.set_pressed_no_signal(overlay.enabled)
	netgraph_toggle.toggled.connect(overlay.set_enabled)
	overlay.enabled_changed.connect(netgraph_toggle.set_pressed_no_signal)
	overlay.expanded_changed.connect(func(value: bool) -> void:
		workspace_menu.get_popup().set_item_checked(workspace_menu.get_popup().get_item_index(MENU_NETGRAPH_DETAILS), value))
	if overlay.has_signal("presentation_mode_changed"):
		overlay.connect("presentation_mode_changed", func(_mode: String) -> void: _sync_preference_menu())
	if not _preferences_pending.is_empty():
		apply_preferences(_preferences_pending)
		_preferences_pending.clear()
	_sync_preference_menu()


func _workspace_action(id: int) -> void:
	if _preferences_blocked(): return
	if id >= MENU_PRESET and id < MENU_PRESET + Preferences.PRESETS.size():
		apply_preset(Preferences.PRESETS[id - MENU_PRESET]); return
	if id in [MENU_DENSITY, MENU_DENSITY + 1]:
		set_density("classic" if id == MENU_DENSITY else "compact"); return
	if id >= MENU_SCALE and id < MENU_SCALE + Preferences.SCALES.size():
		set_text_scale(Preferences.SCALES[id - MENU_SCALE]); return
	if id >= MENU_GRID and id < MENU_GRID + Preferences.SPACING.size():
		blueprint.configure({"spacing": Preferences.SPACING[id - MENU_GRID]}); _sync_preference_menu(); return
	if id >= MENU_NETGRAPH and id < MENU_NETGRAPH + Preferences.MODES.size():
		_set_netgraph_mode(Preferences.MODES[id - MENU_NETGRAPH]); return
	if id >= MENU_PAN and id < MENU_PAN + 3:
		var navigation: Variant = wb.get("camera_navigation")
		if is_instance_valid(navigation): navigation.configure({"pan_sensitivity": [0.5, 1.0, 2.0][id - MENU_PAN]})
		_sync_preference_menu(); return
	match id:
		MENU_SAVE_PREFERENCES: save_preferences()
		MENU_RELOAD_PREFERENCES: reload_preferences()
		MENU_RESTORE_DEFAULTS: restore_defaults()
		MENU_GRID_COORDINATES:
			blueprint.configure({"coordinates": not blueprint.coordinates}); _sync_preference_menu()
		MENU_GRID_BOUNDARIES:
			blueprint.configure({"boundaries": not blueprint.boundaries}); _sync_preference_menu()
		MENU_FINE_ZOOM:
			var navigation: Variant = wb.get("camera_navigation")
			if is_instance_valid(navigation):
				var current: Dictionary = navigation.preferences()
				navigation.configure({"fine_zoom": not current.fine_zoom})
			_sync_preference_menu()
		MENU_BLUEPRINT: blueprint.set_enabled(not blueprint.enabled)
		MENU_NETGRAPH_DETAILS:
			if is_instance_valid(_netgraph): _netgraph.toggle_expanded()
		MENU_LAUNCHER:
			var navigation: Node = get_tree().root.get_node_or_null("FeatureNavigation")
			if is_instance_valid(navigation): navigation.return_to_launcher()


func _blueprint_changed(value: bool) -> void:
	blueprint_toggle.set_pressed_no_signal(value)
	var popup: PopupMenu = workspace_menu.get_popup()
	popup.set_item_checked(popup.get_item_index(MENU_BLUEPRINT), value)
	_sync_preference_menu()


func stop_current_tools() -> void:
	wb._cancel()
	if wb.paint_editor != null: wb.paint_editor.cancel()
	if wb.is_flatten_pending(): wb.cancel_flatten()
	if is_instance_valid(wb.reciprocal_panel) and wb.reciprocal_panel.busy(): wb.reciprocal_panel.cancel("Human Stop from Workbench")
	if is_instance_valid(wb.art_batches) and wb.art_batches.native_authoring_pending(): wb.art_batches.stop_all("Human Stop from Workbench")
	if is_instance_valid(wb.architecture_lab) and wb.architecture_lab.authoring_busy(): wb.architecture_lab.stop_all()
	if is_instance_valid(wb.strata) and wb.strata.authoring_busy(): wb.strata.stop_authoring()


func _build_exit_dialog() -> void:
	exit_dialog = ConfirmationDialog.new()
	exit_dialog.name = "WorkbenchLauncherConfirmation"
	exit_dialog.title = "Return to feature launcher?"
	exit_dialog.dialog_text = "This closes the current Workbench. Unsaved starts and tool work are not saved automatically.\nLive simulation state is not included in Save start.\nChoose Stay to save or continue working."
	exit_dialog.ok_button_text = "Return without saving"
	exit_dialog.cancel_button_text = "Stay"
	exit_dialog.exclusive = true
	exit_dialog.confirmed.connect(_confirm_launcher_exit)
	add_child(exit_dialog)


func _modal_open() -> bool:
	if wb.has_method("modal_input_blocked"):
		return bool(wb.call("modal_input_blocked", exit_dialog))
	var modal: Window = wb.get_window().get_last_exclusive_window()
	return modal != null and modal != wb.get_window() and modal != exit_dialog and modal.visible


func launcher_block_reason() -> String:
	if not is_instance_valid(wb) or not is_instance_valid(wb.host): return "The Workbench is closing."
	if not wb.host.pending_microscenario_apply.is_empty() or wb.step_pending or wb.is_flatten_pending():
		return "Wait for the current owner transaction before returning to the launcher."
	if wb.paint_editor != null and wb.paint_editor.busy(): return "Stop or finish the paint edit and wait for its completion receipt."
	if is_instance_valid(wb.reciprocal_panel) and wb.reciprocal_panel.busy(): return "Stop or finish reciprocal assembly first."
	if is_instance_valid(wb.strata) and wb.strata.authoring_busy(): return "Stop or finish Strata authoring and wait for its receipt."
	if is_instance_valid(wb.art_batches) and wb.art_batches.native_authoring_pending(): return "Stop or finish Art work and wait for its receipt."
	if is_instance_valid(wb.architecture_lab) and wb.architecture_lab.authoring_busy(): return "Stop or finish Architecture work and wait for its receipt."
	if wb.host.simulation_worker != null:
		var state: Dictionary = wb.host.simulation_worker.paint_state()
		for field: String in ["busy", "art_busy", "legacy_busy", "transition_busy", "flatten_busy"]:
			if bool(state.get(field, false)): return "Wait for native editing and its completion receipt before leaving."
	return ""


func request_launcher_exit() -> bool:
	if _modal_open(): return false
	var reason := launcher_block_reason()
	if not reason.is_empty(): return wb.refuse(reason)
	wb._commit_field(wb.get_viewport())
	wb._cancel()
	_exit_host_id = wb.host.get_instance_id()
	_exit_request_serial = wb.host._microscenario_request_serial
	_confirmed_host_id = 0
	exit_dialog.popup_centered(Vector2i(580, 185))
	exit_dialog.get_cancel_button().grab_focus()
	return true


func _confirm_launcher_exit() -> void:
	var reason := launcher_block_reason()
	if not reason.is_empty(): wb.refuse(reason); return
	if _modal_open() or wb.host.get_instance_id() != _exit_host_id \
			or wb.host._microscenario_request_serial != _exit_request_serial:
		wb.refuse("The Workbench changed while the launcher confirmation was open. Review it and try again.")
		return
	_confirmed_host_id = _exit_host_id
	var navigation: Node = get_tree().root.get_node_or_null("FeatureNavigation")
	if is_instance_valid(navigation): navigation.complete_workbench_exit(wb)


func consume_exit_permission(scene: Node) -> bool:
	var admitted: bool = is_instance_valid(scene) and scene == wb.host \
		and _confirmed_host_id == scene.get_instance_id() \
		and scene._microscenario_request_serial == _exit_request_serial \
		and launcher_block_reason().is_empty() and not _modal_open()
	_confirmed_host_id = 0
	return admitted


func _submenu(parent: PopupMenu, label: String, key: String) -> PopupMenu:
	var submenu := PopupMenu.new()
	submenu.name = key
	parent.add_child(submenu)
	parent.add_submenu_item(label, key, MENU_SUBMENU + _menus.size())
	submenu.id_pressed.connect(_workspace_action)
	_menus[key] = submenu
	return submenu


func _add_preference_menus(popup: PopupMenu) -> void:
	var menu := _submenu(popup, "Workspace preset", "Presets")
	for index: int in Preferences.PRESETS.size(): menu.add_radio_check_item(Preferences.PRESETS[index], MENU_PRESET + index)
	menu = _submenu(popup, "Control density", "Density")
	menu.add_radio_check_item("Classic", MENU_DENSITY)
	menu.add_radio_check_item("Compact", MENU_DENSITY + 1)
	menu = _submenu(popup, "Interface text size", "Scale")
	for index: int in Preferences.SCALES.size(): menu.add_radio_check_item("%d%%" % Preferences.SCALES[index], MENU_SCALE + index)
	menu = _submenu(popup, "Netgraph level", "Telemetry")
	for index: int in Preferences.MODES.size(): menu.add_radio_check_item(Preferences.MODES[index].capitalize(), MENU_NETGRAPH + index)
	menu = _submenu(popup, "Blueprint guides (no snapping)", "Guides")
	for index: int in Preferences.SPACING.size(): menu.add_radio_check_item("Grid · %d cells minimum" % Preferences.SPACING[index], MENU_GRID + index)
	menu.add_separator()
	menu.add_check_item("Native coordinate references", MENU_GRID_COORDINATES)
	menu.add_check_item("World origin and boundary", MENU_GRID_BOUNDARIES)
	menu = _submenu(popup, "Camera preferences", "Navigation")
	menu.add_check_item("Fine zoom increments", MENU_FINE_ZOOM)
	menu.add_separator()
	for index: int in 3: menu.add_radio_check_item("Pan sensitivity · %s×" % [0.5, 1.0, 2.0][index], MENU_PAN + index)
	popup.add_separator("", MENU_SEPARATOR)
	popup.add_item("Save interface preferences", MENU_SAVE_PREFERENCES)
	popup.add_item("Reload saved interface preferences", MENU_RELOAD_PREFERENCES)
	popup.add_item("Restore default interface", MENU_RESTORE_DEFAULTS)


func _checked(menu: PopupMenu, id: int, value: bool) -> void:
	var index: int = menu.get_item_index(id)
	if index >= 0: menu.set_item_checked(index, value)


func _sync_preference_menu() -> void:
	if _menus.is_empty() or not is_instance_valid(blueprint): return
	for index: int in Preferences.PRESETS.size(): _checked(_menus.Presets, MENU_PRESET + index, preset == Preferences.PRESETS[index])
	_checked(_menus.Density, MENU_DENSITY, density == "classic")
	_checked(_menus.Density, MENU_DENSITY + 1, density == "compact")
	for index: int in Preferences.SCALES.size(): _checked(_menus.Scale, MENU_SCALE + index, text_scale == Preferences.SCALES[index])
	for index: int in Preferences.SPACING.size(): _checked(_menus.Guides, MENU_GRID + index, blueprint.grid_spacing == Preferences.SPACING[index])
	_checked(_menus.Guides, MENU_GRID_COORDINATES, blueprint.coordinates)
	_checked(_menus.Guides, MENU_GRID_BOUNDARIES, blueprint.boundaries)
	var mode := _netgraph_mode()
	for index: int in Preferences.MODES.size(): _checked(_menus.Telemetry, MENU_NETGRAPH + index, mode == Preferences.MODES[index])
	var navigation: Variant = wb.get("camera_navigation")
	if is_instance_valid(navigation):
		var values: Dictionary = navigation.preferences()
		_checked(_menus.Navigation, MENU_FINE_ZOOM, values.fine_zoom)
		for index: int in 3: _checked(_menus.Navigation, MENU_PAN + index, is_equal_approx(values.pan_sensitivity, [0.5, 1.0, 2.0][index]))
	workspace_menu.text = ("Workspace" if preset == "Classic" else preset) + (" !" if _preferences_problem else "") + " ▾"


func _netgraph_mode() -> String:
	if not is_instance_valid(_netgraph): return "off"
	if _netgraph.has_method("presentation_mode"): return _netgraph.presentation_mode()
	if not _netgraph.enabled: return "off"
	return "expanded" if _netgraph.expanded else "compact"


func _set_netgraph_mode(mode: String) -> void:
	if not is_instance_valid(_netgraph) or mode not in Preferences.MODES: return
	if _netgraph.has_method("set_presentation_mode"): _netgraph.set_presentation_mode(mode)
	else:
		_netgraph.set_enabled(mode != "off")
		if mode != "off": _netgraph.set_expanded(mode in ["expanded", "laboratory"])
	_sync_preference_menu()


func _preset_row() -> void:
	# Creative keeps the SAME material, brush and tool controls above a folded
	# shelf. Restoring any other preset reparents the original row, no callbacks
	# or native transaction owners are recreated.
	if preset == "Creative":
		if _paint_row.get_parent() != wb: _paint_row.reparent(wb)
		wb.move_child(_paint_row, quick_actions.get_index() + 1)
	else:
		if _paint_row.get_parent() != _paint_page: _paint_row.reparent(_paint_page)
		_paint_page.move_child(_paint_row, 0)


func apply_preset(value: String) -> bool:
	if value not in Preferences.PRESETS or _preferences_blocked(): return false
	_cancel_active_gesture()
	preset = value
	_preset_row()
	var selected: Dictionary = {
		"Classic": {"density": "classic", "collapsed": false, "tab": 0, "graph": "off", "blueprint": false},
		"Creative": {"density": "compact", "collapsed": true, "tab": 0, "graph": "off", "blueprint": false},
		"Engineering": {"density": "compact", "collapsed": false, "tab": 2, "graph": "compact", "blueprint": false},
		"Architecture": {"density": "compact", "collapsed": false, "tab": 0, "graph": "off", "blueprint": true},
		"Play": {"density": "classic", "collapsed": true, "tab": 0, "graph": "off", "blueprint": false},
		"Diagnostics": {"density": "compact", "collapsed": true, "tab": 2, "graph": "laboratory", "blueprint": false}
	}[value]
	set_density(selected.density)
	tabs.current_tab = selected.tab
	set_collapsed(selected.collapsed)
	_set_netgraph_mode(selected.graph)
	blueprint.set_enabled(selected.blueprint)
	if value == "Architecture": blueprint.configure({"coordinates": true, "boundaries": true})
	_sync_preference_menu()
	return true


func set_density(value: String) -> void:
	if value not in ["classic", "compact"]: return
	density = value
	_apply_theme()
	_sync_preference_menu()


func set_text_scale(value: int) -> void:
	if value not in Preferences.SCALES: return
	text_scale = value
	_apply_theme()
	if is_instance_valid(_netgraph) and _netgraph.has_method("set_ui_scale"):
		_netgraph.set_ui_scale(float(value) / 100.0)
	_sync_preference_menu()


func _apply_theme() -> void:
	# Only this control subtree's theme changes. Root Window DPI policy and the
	# authoritative World/camera mapping remain untouched.
	var selected: Theme = _base_theme.duplicate() if _base_theme != null else Theme.new()
	selected.default_font_size = roundi(13.0 * float(text_scale) / 100.0)
	if density == "compact":
		for type_name: String in ["Button", "OptionButton", "MenuButton"]:
			for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
				var box := StyleBoxFlat.new()
				box.bg_color = Color(0.065, 0.078, 0.095) if state != "hover" else Color(0.12, 0.17, 0.22)
				box.border_color = Color(0.18, 0.25, 0.32) if state != "focus" else Color(0.35, 0.68, 0.84)
				box.set_border_width_all(1)
				box.content_margin_left = 5
				box.content_margin_right = 5 if type_name != "OptionButton" else 19
				box.content_margin_top = 2
				box.content_margin_bottom = 2
				selected.set_stylebox(state, type_name, box)
	wb.theme = selected
	_shelf_cap = 260.0 * float(text_scale) / 100.0
	_fit_shelf.call_deferred()


func preferences() -> Dictionary:
	var result: Dictionary = Preferences.defaults()
	result.preset = preset
	result.density = density
	result.text_scale = text_scale
	result.collapsed = collapsed
	result.tab = tabs.current_tab
	result.blueprint = blueprint.enabled
	result.grid_spacing = blueprint.grid_spacing
	result.grid_coordinates = blueprint.coordinates
	result.grid_boundaries = blueprint.boundaries
	result.netgraph_mode = _netgraph_mode()
	var navigation: Variant = wb.get("camera_navigation")
	if is_instance_valid(navigation): result.navigation = navigation.preferences()
	return result


func apply_preferences(value: Dictionary) -> bool:
	var error := Preferences.validate(value)
	if not error.is_empty(): _show_preferences_message(error, true); return false
	if _preferences_blocked(): return false
	_cancel_active_gesture()
	preset = value.preset
	_preset_row()
	set_density(value.density)
	set_text_scale(int(value.text_scale))
	tabs.current_tab = int(value.tab)
	set_collapsed(value.collapsed)
	blueprint.configure({"spacing": int(value.grid_spacing), "coordinates": value.grid_coordinates, "boundaries": value.grid_boundaries})
	blueprint.set_enabled(value.blueprint)
	_set_netgraph_mode(value.netgraph_mode)
	var navigation: Variant = wb.get("camera_navigation")
	if is_instance_valid(navigation): navigation.configure(value.navigation)
	_sync_preference_menu()
	return true


func save_preferences() -> bool:
	if _preferences_blocked(): return false
	var result := Preferences.save(preferences())
	_show_preferences_message(result.message, not result.ok)
	return result.ok


func reload_preferences() -> bool:
	if _preferences_blocked(): return false
	var result := Preferences.read()
	_show_preferences_message(result.message, not result.ok)
	if not result.ok: return false
	return apply_preferences(result.value)


func restore_defaults() -> void:
	if apply_preferences(Preferences.defaults()):
		_show_preferences_message("Default interface restored for this session. Save preferences to keep it.")


func register_workspace_actions(actions: Node) -> void:
	for value: String in Preferences.PRESETS:
		actions.register_action("workspace." + value.to_lower(), "Workspace · " + value,
			"Apply a presentation-only workspace preset.", apply_preset.bind(value))
	actions.register_action("workspace.controls", "Show / hide control shelf", "Keep canvas, status and Stop accessible.", toggle_collapsed, Callable(), "Ctrl+F1")
	actions.register_action("workspace.save", "Save interface preferences", "Remember this interface for future sessions.", save_preferences)
	actions.register_action("workspace.defaults", "Restore default interface", "Recover the familiar Workbench controls.", restore_defaults)
	actions.register_action("workspace.blueprint", "Toggle blueprint guides", "Visual grid only; no snapping or World edits.", func() -> void: blueprint.set_enabled(not blueprint.enabled))
	for mode: String in Preferences.MODES:
		actions.register_action("telemetry." + mode, "Netgraph · " + mode.capitalize(), "Choose the observer detail level.", _set_netgraph_mode.bind(mode))


func _preferences_blocked() -> bool:
	# Unlike the exit owner's internal recheck, preference actions never ignore
	# the launcher confirmation or another protected modal.
	return not is_instance_valid(wb) or wb.modal_input_blocked()


func _show_preferences_message(value: String, problem: bool = false) -> void:
	preferences_message = value
	_preferences_problem = problem
	wb.message = value
	workspace_menu.tooltip_text = "Workspace presets, observation levels and saved interface preferences.\n" + value
	if problem: workspace_menu.tooltip_text += "\nUse Restore default interface, then explicitly Save preferences if wanted."
	_sync_preference_menu()
