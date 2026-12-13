extends Control
## Common visual comparison. All physics state comes from the unchanged
## fixture/bridge owner. This scene only schedules admitted ticks and draws.
const Fixture = preload("res://track_lab/fixture.gd")
const Terrain = preload("res://track_lab/terrain.gd")
const Scenarios = preload("res://track_lab/scenarios.gd")
const TITLES: Array[String] = ["Raycast suspension", "Physical wheels", "Bogie suspension", "Continuous footprint", "Articulated links"]
const PROFILES: Array[String] = ["drive", "crawl", "reverse", "rapid", "hold", "sleep", "disturb", "micro"]
const BG := Color("0b111c")
const PANEL := Color("121e2d")
const EDGE := Color("293b50")
const TEXT := Color("dfebf8")
const MUTED := Color("8da2b9")
const CYAN := Color("64dbe5")
const AMBER := Color("ecb775")

class WorldCanvas extends Node2D:
	var scene: Control
	func _draw() -> void:
		if is_instance_valid(scene):
			scene.draw_world(self)

var _fixture: Node2D
var _world: WorldCanvas
var _view: SubViewport
var _architecture: int = 0
var _arch_buttons: Array[Button] = []
var _course: OptionButton
var _material: OptionButton
var _profile: OptionButton
var _manual: CheckButton
var _contacts: CheckButton
var _pause_button: Button
var _spring: HSlider
var _damping: HSlider
var _travel: HSlider
var _wheel_count: OptionButton
var _wheel_note: Label
var _rest_label: Label
var _zoom_slider: HSlider
var _preferred_wheel_count: int = 4
var _status: Label
var _slip_label: Label
var _contact_semantics: Label
var _metrics: Dictionary = {}
var _paused: bool = true
var _reset_pending: bool = false
var _accumulator: float = 0.0
var _elapsed: int = 0
var _zoom: float = 3.6
var _history: Array[Vector2] = []
var _last_command: Dictionary = {}
var _damage_name: String = "intact"
var _capture_path: String = ""
var _quit_after_capture: bool = false
var _capture_queued: bool = false
var _start_architecture: String = "raycast"
var _start_course: String = "bumps"
var _start_material: String = "rock"
var _start_profile: String = "drive"
var _ui_clock: float = 0.0

func _ready() -> void:
	_parse_arguments()
	if not _capture_path.is_empty() and DisplayServer.get_name() == "headless":
		push_error("Track Lab capture requires a graphical display. Use Xvfb on Linux or a normal Windows desktop; headless physics runs cannot produce this screenshot.")
		print("TRACK_LAB_CAPTURE " + JSON.stringify({"path":_capture_path,"error":ERR_UNAVAILABLE,"reason":"graphical_display_required","physical_owner_qualification":false}))
		get_tree().quit(2)
		return
	_build_theme()
	_build_ui()
	_reset_fixture()
	if not _capture_path.is_empty():
		if _fixture.initialized and str(_fixture.failure).is_empty():
			_paused = false
			_update_pause()
		else:
			_request_capture()

func _parse_arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="): _capture_path = argument.trim_prefix("--capture=")
		elif argument == "--quit-after-capture": _quit_after_capture = true
		elif argument.begins_with("--architecture="): _start_architecture = argument.trim_prefix("--architecture=")
		elif argument.begins_with("--course="): _start_course = argument.trim_prefix("--course=")
		elif argument.begins_with("--material="): _start_material = argument.trim_prefix("--material=")
		elif argument.begins_with("--profile="): _start_profile = argument.trim_prefix("--profile=")
	if not Fixture.ARCHITECTURES.has(_start_architecture): _start_architecture = "raycast"
	if not Terrain.COURSES.has(_start_course): _start_course = "bumps"
	if not Terrain.MATERIALS.has(_start_material): _start_material = "rock"
	if not PROFILES.has(_start_profile): _start_profile = "drive"
	_architecture = Fixture.ARCHITECTURES.find(_start_architecture)

func _build_theme() -> void:
	var look := Theme.new()
	look.default_font_size = 16
	look.set_color("font_color", "Label", TEXT)
	look.set_color("font_color", "Button", TEXT)
	look.set_color("font_hover_color", "Button", Color.WHITE)
	look.set_color("font_pressed_color", "Button", CYAN)
	for type: String in ["Button", "OptionButton"]:
		look.set_stylebox("normal", type, _box(Color("1b2a3c"), EDGE))
		look.set_stylebox("hover", type, _box(Color("263e53"), CYAN.darkened(0.4)))
		look.set_stylebox("pressed", type, _box(Color("19434f"), CYAN))
		look.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), CYAN.darkened(0.3)))
	look.set_stylebox("panel", "PanelContainer", _box(PANEL, EDGE, 14))
	look.set_constant("separation", "VBoxContainer", 10)
	look.set_constant("separation", "HBoxContainer", 10)
	theme = look
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _box(color: Color, border: Color, padding: int = 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

func _label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)
	var heading := HBoxContainer.new()
	page.add_child(heading)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 3)
	heading.add_child(title_box)
	title_box.add_child(_label("TRACK LAB  /  001", 31, Color.WHITE))
	title_box.add_child(_label("Comparative locomotion  ·  neutral chassis  ·  matched proving ground", 16, MUTED))
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", _box(Color("31291f"), Color("6f593e")))
	heading.add_child(badge)
	badge.add_child(_label("RESEARCH  /  DRAFT–HOLD\nCloud observations · owner feel pending", 14, AMBER))
	var architecture_row := HBoxContainer.new()
	page.add_child(architecture_row)
	for index: int in range(TITLES.size()):
		var button: Button = _button("%d   %s" % [index + 1, TITLES[index]], _select_architecture.bind(index))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 48
		architecture_row.add_child(button)
		_arch_buttons.append(button)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	page.add_child(columns)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	var selectors := HBoxContainer.new()
	left.add_child(selectors)
	_course = _selector(selectors, "PROVING GROUND", Terrain.COURSES, _start_course)
	_material = _selector(selectors, "SURFACE", Terrain.MATERIALS.keys(), _start_material)
	_profile = _selector(selectors, "INPUT SCRIPT", PROFILES, _start_profile)
	_course.item_selected.connect(func(_i: int) -> void: _schedule_reset())
	_material.item_selected.connect(func(_i: int) -> void: _schedule_reset())
	_profile.item_selected.connect(func(_i: int) -> void: _schedule_reset())
	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.add_theme_stylebox_override("panel", _box(Color("101b2a"), EDGE, 1))
	left.add_child(stage_panel)
	var viewport_box := SubViewportContainer.new()
	viewport_box.stretch = true
	viewport_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport_box.custom_minimum_size = Vector2(700, 420)
	stage_panel.add_child(viewport_box)
	_view = SubViewport.new()
	_view.size = Vector2i(1200, 700)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport_box.add_child(_view)
	_world = WorldCanvas.new()
	_world.scene = self
	_view.add_child(_world)
	viewport_box.gui_input.connect(_stage_input)
	var transport := HBoxContainer.new()
	left.add_child(transport)
	_pause_button = _button("▶  Run script   [P]", _toggle_pause)
	_pause_button.custom_minimum_size = Vector2(210, 42)
	transport.add_child(_pause_button)
	transport.add_child(_button("Reset same conditions   [R]", _schedule_reset))
	_manual = CheckButton.new()
	_manual.text = "Manual   [M]"
	_manual.toggled.connect(func(_value: bool) -> void: _update_pause())
	transport.add_child(_manual)
	_contacts = CheckButton.new()
	_contacts.text = "Contact overlay"
	_contacts.button_pressed = true
	transport.add_child(_contacts)
	var zoom_label := _label("Zoom", 14, MUTED)
	transport.add_child(zoom_label)
	var zoom := HSlider.new()
	_zoom_slider = zoom
	zoom.min_value = 2.0
	zoom.max_value = 7.0
	zoom.step = 0.1
	zoom.value = _zoom
	zoom.custom_minimum_size.x = 130
	zoom.value_changed.connect(func(value: float) -> void: _zoom = value)
	transport.add_child(zoom)
	var help := _label("A / D  reverse / forward     Q / E  individual track     Shift  reverse track     Space  brake     1–5  compare", 14, MUTED)
	left.add_child(help)
	var dimension_note := _label("SIDE PROFILE: longitudinal drive = (left + right) / 2. Yaw and neutral steer are qualified in the separate planar fixture.", 14, AMBER)
	dimension_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(dimension_note)
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size.x = 355
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(side_scroll)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sidebar.add_theme_constant_override("separation", 14)
	side_scroll.add_child(sidebar)
	var telemetry := _card(sidebar, "LIVE TELEMETRY")
	for entry: Array in [["time", "Script time"], ["speed", "Chassis speed"], ["pitch", "Pitch"], ["slip", "Command-relative slip"], ["command_error", "Command-speed error"], ["support", "Reported normal load"], ["travel", "Suspension compression"], ["footprints", "Loaded footprint rows"], ["contacts", "Solver contacts"], ["bodies", "Bodies / joints"], ["sleep", "Sleeping bodies"], ["mechanics", "Mechanics / solver"], ["input", "Left / right / brake"]]:
		var row := HBoxContainer.new()
		telemetry.add_child(row)
		var key := _label(str(entry[1]), 14, MUTED)
		if str(entry[0]) == "slip": _slip_label = key
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
		var value := _label("—", 14, TEXT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_metrics[str(entry[0])] = value
	_contact_semantics = _label("", 12, MUTED)
	_contact_semantics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	telemetry.add_child(_contact_semantics)
	var suspension := _card(sidebar, "SUSPENSION / MATCHED INPUTS")
	_spring = _slider(suspension, "Spring / station", 35.0, 240.0, 110.0, 1.0)
	_damping = _slider(suspension, "Damping / station", 2.0, 40.0, 16.0, 0.5)
	_travel = _slider(suspension, "Travel · cells", 5.0, 18.0, 10.0, 0.5)
	_rest_label = _label("Unloaded extension: 7.0 cells", 13, MUTED)
	suspension.add_child(_rest_label)
	_travel.value_changed.connect(func(value: float) -> void: _rest_label.text = "Unloaded extension: %.1f cells" % minf(7.0,value*0.7))
	_wheel_count = _selector(suspension, "ROAD WHEELS / SUPPORT STATIONS", ["2", "4", "6"], "4")
	_wheel_count.item_selected.connect(func(_index: int) -> void:
		if Fixture.ARCHITECTURES[_architecture] != "articulated": _preferred_wheel_count = int(_selected(_wheel_count))
	)
	_wheel_note = _label("Count applies to the selected support model.", 12, MUTED)
	_wheel_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	suspension.add_child(_wheel_note)
	suspension.add_child(_button("Apply tuning & reset", _schedule_reset))
	suspension.add_child(_label("6 mass · 40 × 10 cells · 46 cells/s\n220 force · 8,000 power · gravity 156", 13, MUTED))
	var damage := _card(sidebar, "BOUNDED DAMAGE & DISTURBANCE")
	var damage_grid := GridContainer.new()
	damage_grid.columns = 2
	damage_grid.add_theme_constant_override("h_separation", 8)
	damage_grid.add_theme_constant_override("v_separation", 8)
	damage.add_child(damage_grid)
	for item: Array in [["Lost wheel", "lost_wheel"], ["Soft suspension", "damaged_suspension"], ["Thrown belt", "thrown_track"], ["Reduced grip", "reduced_traction"]]:
		var button: Button = _button(str(item[0]), _apply_damage.bind(str(item[1])))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		damage_grid.add_child(button)
	damage.add_child(_button("Campaign disturbance", _disturb))
	damage.add_child(_button("Repair by fresh reset", _schedule_reset))
	_status = _label("Preparing common fixture…", 14, CYAN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar.add_child(_status)
	sidebar.move_child(_status,0)
	var scope := _label("Static terrain coefficients are authored laboratory parameters. Normal loads may be model estimates. No deformable soil, weapon systems or vehicle integration is simulated here.", 13, MUTED)
	scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sidebar.add_child(scope)

func _selector(parent: Node, title: String, choices: Array, selected: String) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 5)
	parent.add_child(column)
	column.add_child(_label(title, 12, MUTED))
	var selector := OptionButton.new()
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item: Variant in choices:
		selector.add_item(str(item).replace("_", " ").capitalize())
		selector.set_item_metadata(selector.item_count - 1, str(item))
		if str(item) == selected: selector.select(selector.item_count - 1)
	column.add_child(selector)
	return selector

func _selected(selector: OptionButton) -> String:
	return str(selector.get_item_metadata(selector.selected))

func _card(parent: Node, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(_label(title, 13, CYAN))
	return column

func _slider(parent: Node, title: String, low: float, high: float, initial: float, increment: float) -> HSlider:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _label(title, 14, MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := _label("%.1f" % initial, 14)
	row.add_child(value)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = increment
	slider.value = initial
	parent.add_child(slider)
	slider.value_changed.connect(func(number: float) -> void: value.text = "%.1f" % number)
	return slider

func _schedule_reset() -> void:
	if _reset_pending: return
	_paused = true
	_reset_pending = true
	call_deferred("_reset_fixture")

func _reset_fixture() -> void:
	_reset_pending = false
	_sync_wheel_selector()
	_refresh_measurement_labels()
	for value: Label in _metrics.values(): value.text = "—"
	if is_instance_valid(_fixture):
		_fixture.shutdown()
		_fixture.free()
	_fixture = Fixture.new()
	add_child(_fixture)
	var overrides: Dictionary = {"spring_rate":_spring.value, "damping":_damping.value, "travel":_travel.value, "rest_length":minf(7.0,_travel.value*0.7), "wheel_count":int(_selected(_wheel_count))}
	var result: Error = _fixture.configure(Fixture.ARCHITECTURES[_architecture], _selected(_course), _selected(_material), overrides)
	if result != OK:
		_paused = true
		_status.text = "Fixture refused: %s.\n%s" % [error_string(result),str(_fixture.failure) if not str(_fixture.failure).is_empty() else "Check the selected runtime and suspension parameters."]
		_status.add_theme_color_override("font_color", Color("f58c87"))
		_update_pause()
		return
	for _index: int in range(180):
		var settled_row: Dictionary = _fixture.advance({"left":0.0, "right":0.0, "brake":0.0})
		if not str(settled_row.get("fault","")).is_empty(): break
	_elapsed = 0
	_accumulator = 0.0
	_history.clear()
	_damage_name = "intact"
	_last_command = {"left":0.0, "right":0.0, "brake":0.0}
	_paused = true
	for index: int in range(_arch_buttons.size()):
		_arch_buttons[index].button_pressed = index == _architecture
	_status.text = "180 settling ticks complete.\n%s · %s · %s\nChoose Run or press a manual drive key." % [TITLES[_architecture], _selected(_course).replace("_", " "), _selected(_material).replace("_", " ")]
	_status.add_theme_color_override("font_color", CYAN)
	if not str(_fixture.failure).is_empty():
		_status.text = "Observed settling failure: " + str(_fixture.failure) + "\nReset or change the authored tuning to compare."
		_status.add_theme_color_override("font_color",Color("f58c87"))
	_update_pause()
	_refresh_metrics()
	_world.queue_redraw()
	if not str(_fixture.failure).is_empty() and not _capture_path.is_empty(): _request_capture()

func _sync_wheel_selector() -> void:
	var fixed_reference: bool = Fixture.ARCHITECTURES[_architecture] == "articulated"
	_wheel_count.disabled = fixed_reference
	var desired: int = 4 if fixed_reference else _preferred_wheel_count
	for index: int in range(_wheel_count.item_count):
		if int(_wheel_count.get_item_metadata(index)) == desired: _wheel_count.select(index)
	_wheel_note.text = "Articulated reference fixes four physical wheels and 32 links." if fixed_reference else "Count applies to the selected support model."

func _select_architecture(index: int) -> void:
	_architecture = index
	_schedule_reset()

func _toggle_pause() -> void:
	if not is_instance_valid(_fixture) or not _fixture.initialized: return
	_paused = not _paused
	_accumulator = 0.0
	_update_pause()

func _update_pause() -> void:
	if _pause_button == null: return
	_pause_button.text = ("▶  Run manual   [P]" if _manual.button_pressed else "▶  Run script   [P]") if _paused else "Ⅱ  Pause   [P]"

func _manual_command() -> Dictionary:
	var drive: float = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var direction: float = -1.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	var left: float = drive
	var right: float = drive
	if Input.is_physical_key_pressed(KEY_Q): left = direction
	if Input.is_physical_key_pressed(KEY_E): right = direction
	return {"left":left, "right":right, "brake":float(Input.is_physical_key_pressed(KEY_SPACE))}

func _process(delta: float) -> void:
	if is_instance_valid(_fixture) and _fixture.initialized and not _paused and not _reset_pending:
		_accumulator = minf(_accumulator + delta, Fixture.DT * 8.0)
		var count: int = 0
		while _accumulator >= Fixture.DT and count < 8:
			_last_command = _manual_command() if _manual.button_pressed else Scenarios.command(_selected(_profile), _elapsed)
			var scripted_event: Dictionary = {} if _manual.button_pressed else Scenarios.event(_selected(_profile),_elapsed)
			if not scripted_event.is_empty():
				_fixture.disturb(scripted_event.impulse,float(scripted_event.spin))
			var row: Dictionary = _fixture.advance(_last_command)
			_elapsed += 1
			_accumulator -= Fixture.DT
			count += 1
			_history.append(Vector2(absf(Vector2(row.get("velocity",Vector2.ZERO)).x), float(row.get("slip_abs_mean",0.0))))
			if _history.size() > 240: _history.pop_front()
			if not str(row.get("fault", "")).is_empty():
				_paused = true
				_status.text = "Observed failure: " + str(row.fault) + "\nReset to reproduce from identical conditions."
				_status.add_theme_color_override("font_color", Color("f58c87"))
				_update_pause()
				if not _capture_path.is_empty(): _request_capture()
				break
			if not _capture_path.is_empty() and _elapsed >= 240 and not _capture_queued:
				_request_capture()
				break
	_ui_clock += delta
	if _ui_clock >= 0.10:
		_ui_clock = 0.0
		_refresh_metrics()
	if _world != null: _world.queue_redraw()

func _refresh_metrics() -> void:
	if not is_instance_valid(_fixture) or not _fixture.latest.has("velocity"): return
	var row: Dictionary = _fixture.latest
	_metrics.time.text = "%5.2f s · %d ticks" % [_elapsed * Fixture.DT, _elapsed]
	_metrics.speed.text = "%6.2f cells/s" % Vector2(row.velocity).x
	_metrics.pitch.text = "%5.1f°" % rad_to_deg(float(row.pitch))
	_metrics.slip.text = "%5.1f%%" % (100.0 * float(row.slip_abs_mean)) if int(row.footprint_contacts) > 0 else "— (no contacts)"
	_metrics.command_error.text = "%5.1f%%" % (100.0 * float(row.command_speed_error_abs_mean)) if int(row.footprint_contacts) > 0 and bool(row.command_speed_error_active) else ("— (coasting)" if not bool(row.command_speed_error_active) else "— (no contacts)")
	_metrics.support.text = "%6.1f" % float(row.normal_load)
	_metrics.travel.text = "%5.1f%%" % (100.0 * float(row.suspension_fraction_mean))
	_metrics.footprints.text = str(row.footprint_contacts)
	_metrics.contacts.text = str(row.solver_contact_points)
	_metrics.bodies.text = "%d / %d" % [int(row.body_count), int(row.joint_count)]
	_metrics.sleep.text = "%d / %d" % [int(row.sleeping_bodies), int(row.body_count)]
	_metrics.mechanics.text = "%d / %d µs" % [int(row.mechanics_us), int(row.solver_us)]
	_metrics.input.text = "%.2f / %.2f / %.1f" % [float(_last_command.get("left",0)),float(_last_command.get("right",0)),float(_last_command.get("brake",0))]

func _slip_title() -> String:
	if Fixture.ARCHITECTURES[_architecture] == "articulated": return "Measured link slip"
	if Fixture.ARCHITECTURES[_architecture] in ["wheels", "bogie"]: return "Measured wheel slip"
	return "Command-relative slip"

func _refresh_measurement_labels() -> void:
	_slip_label.text = _slip_title()
	match Fixture.ARCHITECTURES[_architecture]:
		"wheels", "bogie":
			_contact_semantics.text = "Slip uses measured wheel speed. Cyan: measured normal impulse / dt. Amber: motor traction request. Measured tangential traction is unavailable."
		"articulated":
			_contact_semantics.text = "Slip uses measured link motion. Cyan: measured normal impulse / dt. Per-contact traction request and measured tangential traction are unavailable; missing amber arrows do not mean zero force."
		_:
			_contact_semantics.text = "Slip uses commanded belt speed. Cyan: modeled normal load. Amber: requested traction. Applied traction is a modeled impulse, not a measured solver reaction."

func _apply_damage(kind: String) -> void:
	if not is_instance_valid(_fixture) or not _fixture.initialized: return
	_fixture.model.damage(kind)
	_damage_name = kind.replace("_", " ")
	_status.text = "Applied: " + _damage_name + "\nFresh reset reconstructs an intact assembly."
	_status.add_theme_color_override("font_color", AMBER)

func _disturb() -> void:
	if not is_instance_valid(_fixture) or not _fixture.initialized: return
	var disturbance: Dictionary = Scenarios.event("disturb",300)
	_fixture.disturb(disturbance.impulse,float(disturbance.spin))
	_paused = false
	_update_pause()
	_status.text = "Applied campaign impulse: downward 180, pitch 300.\nObserve contact recovery and suspension saturation."

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = event.physical_keycode
	if key >= KEY_1 and key <= KEY_5:
		_select_architecture(int(key - KEY_1))
	elif key == KEY_R: _schedule_reset()
	elif key == KEY_P: _toggle_pause()
	elif key == KEY_M:
		_manual.button_pressed = not _manual.button_pressed
		_update_pause()
	elif key in [KEY_A,KEY_D,KEY_Q,KEY_E]:
		_manual.button_pressed = true
		_paused = false
		_update_pause()
	else: return
	get_viewport().set_input_as_handled()

func _stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom_slider.value = minf(7.0, _zoom + 0.2)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom_slider.value = maxf(2.0, _zoom - 0.2)

func draw_world(canvas: Node2D) -> void:
	var size: Vector2 = Vector2(_view.size)
	canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("101b2a"))
	if not is_instance_valid(_fixture) or not _fixture.initialized: return
	var pose: Transform2D = PhysicsServer2D.body_get_state(_fixture.chassis.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var focus := Vector2(pose.origin.x + 76.0, pose.origin.y - 30.0)
	var offset: Vector2 = size * Vector2(0.43,0.50) - focus * _zoom
	canvas.draw_set_transform(offset,0.0,Vector2.ONE * _zoom)
	var left_x: float = -offset.x / _zoom
	var right_x: float = (size.x-offset.x) / _zoom
	var top_y: float = -offset.y / _zoom
	var bottom_y: float = (size.y-offset.y) / _zoom
	for x: int in range(int(floor(left_x / 20.0)),int(ceil(right_x / 20.0))+1):
		canvas.draw_line(Vector2(x*20,top_y),Vector2(x*20,bottom_y),Color("1b2a3a"),0.25)
	for y: int in range(int(floor(top_y / 20.0)),int(ceil(bottom_y / 20.0))+1):
		canvas.draw_line(Vector2(left_x,y*20),Vector2(right_x,y*20),Color("1b2a3a"),0.25)
	var material: String = _selected(_material)
	var terrain_color := Color("354555")
	if material in ["sand","clay"]: terrain_color = Color("665440")
	elif material in ["mud","wet_sediment"]: terrain_color = Color("3d443d")
	elif material == "snow": terrain_color = Color("657383")
	for polygon: PackedVector2Array in _fixture.course.polygons:
		canvas.draw_colored_polygon(polygon,terrain_color)
		var boundary: PackedVector2Array = polygon.duplicate()
		boundary.append(polygon[0])
		canvas.draw_polyline(boundary,terrain_color.lightened(0.25),0.55,true)
	_fixture.model.draw(canvas)
	var hull := PackedVector2Array()
	for point: Vector2 in [Vector2(-20,-5),Vector2(20,-5),Vector2(20,5),Vector2(-20,5)]:
		hull.append(pose * point)
	canvas.draw_colored_polygon(hull,Color("638c9b"))
	hull.append(hull[0])
	canvas.draw_polyline(hull,CYAN,0.65,true)
	canvas.draw_line(pose * Vector2(8,-5),pose * Vector2(8,5),Color("314f60"),0.6)
	canvas.draw_circle(pose.origin,1.3,AMBER)
	canvas.draw_line(pose.origin + Vector2(-2.5,0),pose.origin + Vector2(2.5,0),Color("1c2d3b"),0.35)
	canvas.draw_line(pose.origin + Vector2(0,-2.5),pose.origin + Vector2(0,2.5),Color("1c2d3b"),0.35)
	if _contacts.button_pressed:
		for contact: Dictionary in _fixture.footprint:
			var load: float = float(contact.get("normal_load",0))
			if load <= 0.0: continue
			var point: Vector2 = contact.get("position",Vector2.ZERO)
			var normal: Vector2 = contact.get("normal",Vector2.UP)
			var tangent: Vector2 = contact.get("tangent",Vector2.RIGHT)
			canvas.draw_circle(point,0.8,CYAN)
			canvas.draw_line(point,point + normal * minf(20.0,load/936.0*35.0),CYAN,0.5,true)
			if bool(contact.get("traction_requested_available",true)):
				var request: float = float(contact.get("traction_requested",0.0))
				canvas.draw_line(point,point + tangent * clampf(request/220.0*20.0,-20.0,20.0),AMBER,0.5,true)
	var goal_x: float = float(_fixture.course.goal_x)
	canvas.draw_line(Vector2(goal_x,70),Vector2(goal_x,180),Color(0.4,0.8,0.55,0.5),0.5)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(goal_x,70),Vector2(goal_x+11,74),Vector2(goal_x,78)]),Color("7fbd8b"))
	canvas.draw_set_transform(Vector2.ZERO)
	var font: Font = get_theme_default_font()
	canvas.draw_string(font,Vector2(20,31),"SIDE PROFILE   /   %s" % TITLES[_architecture].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,16,TEXT)
	canvas.draw_string(font,Vector2(20,54),"%s · μ %.2f · %s" % [_selected(_course).replace("_"," "),float(_fixture.cfg.terrain_mu),_damage_name],HORIZONTAL_ALIGNMENT_LEFT,-1,14,MUTED)
	if Fixture.ARCHITECTURES[_architecture] == "continuous":
		canvas.draw_string(font,Vector2(20,77),"Outline: unloaded nominal envelope · dots: loaded contact samples",HORIZONTAL_ALIGNMENT_LEFT,-1,13,AMBER)
	canvas.draw_string(font,Vector2(size.x-180,31),"PAUSED" if _paused else "MANUAL" if _manual.button_pressed else "SCRIPT RUNNING",HORIZONTAL_ALIGNMENT_LEFT,-1,14,AMBER if _paused else CYAN)
	_draw_chart(canvas,size,font)

func _draw_chart(canvas: Node2D, size: Vector2, font: Font) -> void:
	var panel := Rect2(16,size.y-103,size.x-32,87)
	canvas.draw_rect(panel,Color(0.045,0.075,0.12,0.94))
	canvas.draw_string(font,panel.position+Vector2(13,22),"LAST 4 SECONDS",HORIZONTAL_ALIGNMENT_LEFT,-1,12,MUTED)
	canvas.draw_string(font,panel.position+Vector2(150,22),"Speed / 46 cells·s⁻¹",HORIZONTAL_ALIGNMENT_LEFT,-1,12,CYAN)
	canvas.draw_string(font,panel.position+Vector2(330,22),"Slip proxy / 200%",HORIZONTAL_ALIGNMENT_LEFT,-1,12,AMBER)
	var overlay_legend: String = "Cyan: modeled load · amber: requested traction"
	if Fixture.ARCHITECTURES[_architecture] in ["wheels", "bogie"]:
		overlay_legend = "Cyan: measured load · amber: motor request · tangential traction unavailable"
	elif Fixture.ARCHITECTURES[_architecture] == "articulated":
		overlay_legend = "Cyan: measured load · tangential traction / per-contact request unavailable"
	canvas.draw_string(font,panel.position+Vector2(550,22),overlay_legend,HORIZONTAL_ALIGNMENT_LEFT,-1,12,MUTED)
	var chart := Rect2(panel.position+Vector2(13,34),Vector2(panel.size.x-26,39))
	canvas.draw_line(chart.position+Vector2(0,chart.size.y),chart.end,EDGE,1.0)
	if _history.size() < 2: return
	var speed_points := PackedVector2Array()
	var slip_points := PackedVector2Array()
	for index: int in range(_history.size()):
		var x: float = chart.position.x + float(index)/239.0*chart.size.x
		speed_points.append(Vector2(x,chart.end.y-clampf(_history[index].x/46.0,0,1.0)*chart.size.y))
		slip_points.append(Vector2(x,chart.end.y-clampf(_history[index].y/2.0,0,1.0)*chart.size.y))
	canvas.draw_polyline(speed_points,CYAN,1.6,true)
	canvas.draw_polyline(slip_points,AMBER,1.2,true)

func _request_capture() -> void:
	if _capture_queued: return
	_capture_queued = true
	_paused = true
	_update_pause()
	call_deferred("_capture")

func _capture() -> void:
	_refresh_metrics()
	_world.queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result: Error = get_viewport().get_texture().get_image().save_png(_capture_path)
	var fault: String = str(_fixture.failure) if is_instance_valid(_fixture) else "missing_fixture"
	print("TRACK_LAB_CAPTURE " + JSON.stringify({"path":_capture_path,"error":int(result),"architecture":Fixture.ARCHITECTURES[_architecture],"course":_selected(_course),"script_ticks":_elapsed,"settle_ticks":mini(180,int(_fixture.tick_count)),"fault":fault,"reached_requested_ticks":_elapsed>=240,"physical_owner_qualification":false}))
	if _quit_after_capture: get_tree().quit(0 if result == OK and fault.is_empty() and _elapsed>=240 else 1)

func _exit_tree() -> void:
	if is_instance_valid(_fixture): _fixture.shutdown()
