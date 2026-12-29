extends PanelContainer

# Presentation and authoring requests go through the Workbench mediator. This
# panel has no references to native Worlds, texture packets or physics bodies.
const IDS: Array[String] = ["play", "scripted", "effects", "background"]
const NAMES: Array[String] = ["Play · actors and collision", "Rear architecture", "Atmosphere / effects", "Background"]
const GROWTH: Array[String] = ["", "falls", "background", "scripted", "effects"]
const WALLS: Array[String] = ["near", "scripted", "all", "stay"]
const WALL_NAMES: Array[String] = ["All but the farthest layer fall with Play", "Only Rear architecture falls with Play", "Every rear layer falls with Play", "Stay as drawn"]
const GROWTH_NAMES: Array[String] = ["Stays where it grew", "Falls", "Clings to Background", "Clings to Rear architecture", "Clings to Atmosphere / effects"]
const DEMOS: Array[String] = ["industrial-assembly", "arcology", "cavern"]
const AuthoringPanel = preload("res://scripts/depth/workbench_strata_authoring_panel.gd")
const OpticsPanel = preload("res://scripts/depth/workbench_strata_optics_panel.gd")
const DistrictPanel = preload("res://scripts/depth/workbench_strata_district_panel.gd")
var controller: Node
var _syncing: bool = false
var _active := OptionButton.new()
var _enabled := CheckButton.new()
var _mode := OptionButton.new()
var _visible := CheckBox.new()
var _locked := CheckBox.new()
var _solo := CheckBox.new()
var _opacity := HSlider.new()
var _depth := HSlider.new()
var _growth := OptionButton.new()
var _walls := OptionButton.new()
var _kept := Label.new()
var _parallax := HSlider.new()
var _fog := HSlider.new()
var _sky := preload("res://scripts/depth/strata_far_picker.gd").new()
var _target := Label.new()
var _clock := Label.new()
var _status := Label.new()
var _demo := OptionButton.new()
var _values: Dictionary = {}
var _tabs := TabContainer.new()
var _authoring: Node
var _optics: Node
var _demo_ids: Array[String] = []
var _scene_description := Label.new()
var _scene_seed := SpinBox.new()
var _demo_seeds: Array[int] = []
var _load_confirmation := ConfirmationDialog.new()
var _pending_scene_load: Dictionary = {}

func mount(mediator: Node) -> void:
	controller = mediator
	name = "StrataTheatrePanel"
	custom_minimum_size = Vector2(390, 0)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	var heading := Label.new()
	heading.text = "STRATA THEATRE"
	heading.add_theme_font_size_override("font_size", 19)
	outer.add_child(heading)
	_tabs.custom_minimum_size = Vector2(472, 420)
	_tabs.use_hidden_tabs_for_min_size = false
	_tabs.clip_tabs = true
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_tabs)
	var rows := _page("Layers")
	_enabled.text = "Layered presentation"
	_enabled.tooltip_text = "Switch the view without resetting the current play scene."
	_enabled.toggled.connect(func(value: bool) -> void: _presentation({"enabled":value}))
	rows.add_child(_enabled)
	_mode.add_item("Stack · all visible planes")
	_mode.add_item("Flat · selected plane")
	_mode.item_selected.connect(func(index: int) -> void: _presentation({"mode":"stack" if index == 0 else "flat"}))
	rows.add_child(_mode)
	_target.add_theme_color_override("font_color", Color("91f3d0"))
	_target.add_theme_font_size_override("font_size", 16)
	rows.add_child(_target)
	for title: String in NAMES: _active.add_item(title)
	_active.item_selected.connect(func(index: int) -> void: _presentation({"active":IDS[index]}))
	rows.add_child(_active)
	var visibility := HBoxContainer.new()
	rows.add_child(visibility)
	_visible.text = "Visible"
	_locked.text = "Locked"
	_solo.text = "Solo"
	visibility.add_child(_visible)
	visibility.add_child(_locked)
	visibility.add_child(_solo)
	_visible.toggled.connect(func(value: bool) -> void: _layer({"visible":value}))
	_locked.toggled.connect(func(value: bool) -> void: _layer({"locked":value}))
	_solo.toggled.connect(func(value: bool) -> void: _presentation({"solo":IDS[_active.selected] if value else ""}))
	_slider(rows, "Opacity", _opacity, 0.0, 1.0, 0.05, func(value: float) -> void: _layer({"opacity":value}))
	_slider(rows, "Relative depth", _depth, 0.0, 1.0, 0.05, func(value: float) -> void: _layer({"depth":value}))
	_slider(rows, "Parallax strength", _parallax, 0.0, 2.0, 0.05, func(value: float) -> void: _presentation({"parallax_strength":value}))
	_slider(rows, "Distance haze", _fog, 0.0, 1.0, 0.05, func(value: float) -> void: _presentation({"fog_strength":value}))
	_sky.mount(controller)
	rows.add_child(_sky)
	var growth_row := HBoxContainer.new()
	rows.add_child(growth_row)
	var growth_label := Label.new()
	growth_label.text = "Growth in mid-air"
	growth_label.custom_minimum_size.x = 130
	growth_row.add_child(growth_label)
	for caption: String in GROWTH_NAMES: _growth.add_item(caption)
	_growth.fit_to_longest_item = false
	_growth.clip_text = true
	_growth.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_growth.tooltip_text = "Plants, moss, fungi and kelp in the play layer that touch nothing firm. Clings: they hold wherever the chosen layer has something drawn behind them, and fall where it is empty."
	_growth.item_selected.connect(func(index: int) -> void: _presentation({"growth":GROWTH[index]}))
	growth_row.add_child(_growth)
	var wall_row := HBoxContainer.new()
	rows.add_child(wall_row)
	var wall_label := Label.new()
	wall_label.text = "Back walls"
	wall_label.custom_minimum_size.x = 130
	wall_row.add_child(wall_label)
	for caption: String in WALL_NAMES: _walls.add_item(caption)
	_walls.fit_to_longest_item = false
	_walls.clip_text = true
	_walls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_walls.tooltip_text = "Once Play breaks: a back wall holds on to the structure drawn around it and comes down where that is gone. What was drawn far from any structure is scenery and stays."
	_walls.item_selected.connect(func(index: int) -> void: controller.set_back_walls(WALLS[index]))
	wall_row.add_child(_walls)
	var keep := Button.new()
	keep.text = "Keep selection"
	keep.tooltip_text = "The selected area of the rear layers never comes down."
	keep.pressed.connect(func() -> void: controller.keep_wall(controller.selection))
	wall_row.add_child(keep)
	var free_all := Button.new()
	free_all.text = "Clear kept"
	free_all.pressed.connect(func() -> void: controller.clear_kept_walls())
	wall_row.add_child(free_all)
	wall_row.add_child(_kept)
	_clock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_clock)
	var history := HBoxContainer.new()
	rows.add_child(history)
	_button(history, "Undo selected plane", "undo_layer")
	_button(history, "Redo selected plane", "redo_layer")
	var note := Label.new()
	note.text = "Use the ordinary brush or eraser on the selected plane. Hidden, solo-excluded and locked planes do not receive edits while layered presentation is enabled. Switching it off restores ordinary Play editing; stored layer settings apply when enabled again. Rear planes stay still; play remains live."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color("b4c1cc"))
	rows.add_child(note)
	_button(rows, "Reset presentation settings", "reset_presentation")
	_button(rows, "Fit scene in the ordinary camera", "fit_scene")
	_authoring = AuthoringPanel.new()
	add_child(_authoring)
	_authoring.mount(controller, _tabs)
	var scene_rows := _page("Scenes")
	var demo_label := Label.new()
	demo_label.text = "Open a complete example scene"
	scene_rows.add_child(demo_label)
	var catalogue: Array = []
	if controller != null and controller.has_method("scene_catalogue"): catalogue = controller.call("scene_catalogue")
	if catalogue.is_empty():
		for i: int in DEMOS.size():
			catalogue.append({"id":DEMOS[i],"label":["Industrial assembly hall", "Science-fiction arcology", "Organic / industrial cavern"][i],"description":"Native four-plane reference scene, 1024 × 768."})
	for entry: Dictionary in catalogue:
		_demo_ids.append(str(entry.get("id", "")))
		_demo_seeds.append(int(entry.get("seed", -1)))
		_demo.add_item(str(entry.get("label", entry.get("name", entry.get("id", "Scene")))))
		_demo.set_item_metadata(_demo.item_count - 1, str(entry.get("description", "")))
	scene_rows.add_child(_demo)
	_scene_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scene_rows.add_child(_scene_description)
	var seed_row := HBoxContainer.new()
	var seed_label := Label.new()
	seed_label.text = "Procedural seed"
	seed_row.add_child(seed_label)
	_scene_seed.min_value = 0
	_scene_seed.max_value = 2147483647
	_scene_seed.step = 1
	_scene_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_scene_seed)
	scene_rows.add_child(seed_row)
	_demo.item_selected.connect(func(index: int) -> void:
		_scene_description.text = str(_demo.get_item_metadata(index))
		seed_row.visible = _demo_seeds[index] >= 0
		if seed_row.visible: _scene_seed.set_value_no_signal(_demo_seeds[index]))
	seed_row.visible = _demo.item_count > 0 and _demo_seeds[0] >= 0
	if _demo.item_count > 0:
		_scene_description.text = str(_demo.get_item_metadata(0))
		if seed_row.visible: _scene_seed.set_value_no_signal(_demo_seeds[0])
	var demo_button := Button.new()
	demo_button.text = "Load selected example…"
	demo_button.tooltip_text = "Loads a new authored scene, including its play layout and actor. Save your current scene first."
	demo_button.pressed.connect(_request_scene_load)
	scene_rows.add_child(demo_button)
	_load_confirmation.name = "StrataSceneReplacementConfirmation"
	_load_confirmation.title = "Replace authored scene?"
	_load_confirmation.dialog_autowrap = true
	_load_confirmation.ok_button_text = "Replace authored scene"
	_load_confirmation.transient = true
	_load_confirmation.exclusive = true
	add_child(_load_confirmation)
	_load_confirmation.confirmed.connect(_confirm_scene_load)
	_load_confirmation.canceled.connect(func() -> void: _pending_scene_load.clear())
	_button(scene_rows, "Fit loaded scene", "fit_scene")
	var scene_note := Label.new()
	scene_note.text = "Loading replaces the authored scene through the ordinary Workbench. Save existing work first. Stack / Flat and atmosphere switches preserve the current Play World; a complete scene load deliberately installs a new authored start."
	scene_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scene_rows.add_child(scene_note)
	# Append to preserve established Layers/Import/Parts/Atmosphere/Scenes routes.
	_optics = OpticsPanel.new()
	add_child(_optics)
	_optics.mount(controller,_tabs)
	if controller != null and controller.has_method("native_worldgen_catalogue"):
		var districts: Node = DistrictPanel.new()
		add_child(districts)
		districts.mount(controller,_tabs)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color("cad5e0"))
	outer.add_child(_status)
	if controller != null and controller.has_method("document"):
		refresh(controller.call("document"))

func _request_scene_load() -> void:
	if not is_instance_valid(controller) or _demo.selected < 0 or _demo.selected >= _demo_ids.size(): return
	_pending_scene_load = {"id":_demo_ids[_demo.selected],
		"seed":int(_scene_seed.value) if _demo_seeds[_demo.selected] >= 0 else -1,
		"fence":controller.replacement_fence()}
	_load_confirmation.dialog_text = "Replace the current authored scene with %s?\nUnsaved edits and live progression will be replaced.\nSave start first to retain authored work; it does not save evolved simulation." % _demo.get_item_text(_demo.selected)
	_load_confirmation.popup_centered_clamped(Vector2i(640,220),0.9)
	_load_confirmation.get_cancel_button().grab_focus()


func _confirm_scene_load() -> void:
	var request: Dictionary = _pending_scene_load.duplicate()
	_pending_scene_load.clear()
	if request.is_empty() or not is_instance_valid(controller): return
	if str(request.fence) != controller.replacement_fence():
		controller._refuse("The current authored scene or Play owner changed while confirmation was open. Review the selection again.")
		return
	controller.load_demo(str(request.id),int(request.seed))


func refresh(document: Dictionary, status: String = "") -> void:
	if document.is_empty():
		_status.text = status
		return
	_syncing = true
	var settings: Dictionary = document.get("presentation", {})
	var active: String = str(settings.get("active", "play"))
	var index: int = maxi(0, IDS.find(active))
	_active.select(index)
	_enabled.set_pressed_no_signal(bool(settings.get("enabled", false)))
	_mode.select(0 if str(settings.get("mode", "stack")) == "stack" else 1)
	var plane := {}
	for entry: Dictionary in document.get("planes", []):
		if str(entry.get("id", "")) == active: plane = entry
	_visible.set_pressed_no_signal(bool(plane.get("visible", true)))
	_locked.set_pressed_no_signal(bool(plane.get("locked", false)))
	_solo.set_pressed_no_signal(str(settings.get("solo", "")) == active)
	_opacity.set_value_no_signal(float(plane.get("opacity", 1.0)))
	_depth.set_value_no_signal(float(plane.get("depth", 0.0)))
	_sky.refresh(settings)
	_growth.select(maxi(0,GROWTH.find(str(settings.get("growth","")))))
	_walls.select(maxi(0,WALLS.find(str(settings.get("back_walls","near")))))
	_kept.text = "%d kept" % settings.get("keep_walls",[]).size() if not settings.get("keep_walls",[]).is_empty() else ""
	_parallax.set_value_no_signal(float(settings.get("parallax_strength", 0.75)))
	_fog.set_value_no_signal(float(settings.get("fog_strength", 0.20)))
	_depth.editable = active != "play"
	_depth.tooltip_text = "Play stays aligned with actors and collision." if active == "play" else "Changes parallax and distance haze; material pixels keep their size."
	for slider: HSlider in [_opacity, _depth, _parallax, _fog]:
		(_values[slider] as Label).text = "%.2f" % slider.value
	var effective_name: String = active if _enabled.button_pressed else "play"
	_target.text = "EDIT TARGET: " + effective_name.to_upper()
	if not _enabled.button_pressed: _target.text += "  ·  layered view off"
	elif _locked.button_pressed: _target.text += "  ·  LOCKED"
	elif not _visible.button_pressed or _opacity.value <= 0.0: _target.text += "  ·  HIDDEN"
	elif not str(settings.get("solo", "")).is_empty() and str(settings.solo) != active: _target.text += "  ·  EXCLUDED BY SOLO"
	_clock.text = "Clock: ordinary play simulation. Actors and collision live on this plane." if effective_name == "play" else "Clock: static · 0 Hz · paused. Painting changes this plane; it has no actors or cross-plane collisions."
	_status.text = status
	_syncing = false
	if is_instance_valid(_authoring): _authoring.refresh(document, status)
	if is_instance_valid(_optics): _optics.refresh(document,status)

func _page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_tabs.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	return rows


func refresh_optics(document: Dictionary, status: String = "") -> void:
	_status.text = status
	if is_instance_valid(_optics): _optics.refresh(document,status)

func _slider(parent: Control, caption: String, slider: HSlider, low: float, high: float,
		step: float, action: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 130
	row.add_child(label)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size.x = 38
	row.add_child(value)
	_values[slider] = value
	slider.value_changed.connect(func(number: float) -> void:
		value.text = "%.2f" % number
		if not _syncing: action.call(number))

func _button(parent: Control, caption: String, method: String) -> void:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		if controller != null: controller.call(method))
	parent.add_child(button)

func _presentation(patch: Dictionary) -> void:
	if not _syncing and controller != null: controller.call("set_presentation", patch)

func _layer(patch: Dictionary) -> void:
	if not _syncing and controller != null: controller.call("set_layer_settings", IDS[_active.selected], patch)
