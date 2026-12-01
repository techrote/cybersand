extends Control

const World = preload("res://scripts/atmosphere_lab/atmosphere_world.gd")
const Specimens = preload("res://scripts/atmosphere_lab/specimens.gd")
const View = preload("res://scripts/atmosphere_lab/atmosphere_view.gd")
const Wind = preload("res://scripts/atmosphere_lab/wind_field.gd")
var world = World.new()
var view: Control
var current_specimen: Dictionary = {}
var specimen_index: int = 6
var paused: bool = false
var traversing: bool = false
var transport_mode: String = "cached"
var probe_position := Vector2(1024, 500)
var event_serial: int = 0
var _last_event: String = ""
var _capture_options: Dictionary = {}
var _update_times: Array[int] = []
var _catalogue: Array[Dictionary] = Specimens.catalogue()
var _list: ItemList
var _title: Label
var _subtitle: Label
var _pause_button: Button
var _traverse_button: Button
var _transport_button: Button
var _mode_choice: OptionButton
var _source_choice: OptionButton
var _metrics: Array[Label] = []
var _inspector: Label
var _status: Label
var _vectors: CheckButton
var _lattice: CheckButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_parse_arguments()
	_load_specimen(specimen_index)
	if not _capture_options.is_empty():
		paused = true
		set_physics_process(false)
		_capture.call_deferred()

func _build_ui() -> void:
	var theme_value := Theme.new()
	theme_value.default_font_size = 14
	theme_value.set_color("font_color", "Label", Color("d4e0e3"))
	theme_value.set_color("font_color", "Button", Color("ccdcdf"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("10212a")
	panel.border_color = Color("28404b")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	theme_value.set_stylebox("panel", "PanelContainer", panel)
	theme = theme_value
	var background := ColorRect.new()
	background.color = Color("09151d")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + edge, 20)
	add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)
	var mast := HBoxContainer.new()
	stack.add_child(mast)
	var brand := _label("CYBERSAND  /  PIXELFLYERS", 12, Color("7fc7c3"))
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mast.add_child(brand)
	mast.add_child(_label("ATMOSPHERE-LAB-001    ·    RESEARCH / DRAFT-HOLD", 12, Color("aeb7c8")))
	stack.add_child(_label("Atmosphere Laboratory", 29, Color("edf3f1")))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(body)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 226
	body.add_child(sidebar)
	sidebar.add_child(_label("SPECIMEN FOUNDRY", 11, Color("79aaa9")))
	_list = ItemList.new()
	_list.custom_minimum_size.x = 226
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("v_separation", 13)
	_list.add_theme_font_size_override("font_size", 14)
	_list.focus_mode = Control.FOCUS_NONE
	for entry: Dictionary in _catalogue: _list.add_item(str(entry.title))
	_list.item_selected.connect(_load_specimen)
	sidebar.add_child(_list)
	var note := _label("LOCAL AIR, GLOBAL WEATHER\n\n30 Hz semantic clock\nCloud transport at 10 Hz\nBounded active material\n\nCloud evidence only.\nAircraft forces stay downstream.", 12, Color("839da8"))
	note.custom_minimum_size.y = 155
	sidebar.add_child(note)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 8)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(main)
	_title = _label("", 24, Color("f2e2d0")); main.add_child(_title)
	_subtitle = _label("", 13, Color("95aeb8")); main.add_child(_subtitle)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 7)
	main.add_child(controls)
	_pause_button = _button("Pause", _toggle_pause); controls.add_child(_pause_button)
	controls.add_child(_button("Step", _one_step))
	controls.add_child(_button("Reset", func(): _load_specimen(specimen_index)))
	_traverse_button = _button("Traverse 2048/s", _toggle_traverse); controls.add_child(_traverse_button)
	_mode_choice = OptionButton.new()
	_mode_choice.focus_mode = Control.FOCUS_NONE
	for name_value: String in ["Natural", "Vertical flow", "Optical density", "Heat proxies"]: _mode_choice.add_item(name_value)
	_mode_choice.item_selected.connect(func(value: int): view.mode = value; view.queue_redraw())
	controls.add_child(_mode_choice)
	_vectors = CheckButton.new(); _vectors.text = "Vectors"; _vectors.focus_mode = Control.FOCUS_NONE
	_vectors.toggled.connect(func(value: bool): view.vectors = value; view.queue_redraw())
	controls.add_child(_vectors)
	_lattice = CheckButton.new(); _lattice.text = "Lattice"; _lattice.focus_mode = Control.FOCUS_NONE
	_lattice.toggled.connect(func(value: bool): view.lattice = value; view.queue_redraw())
	controls.add_child(_lattice)
	view = View.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.probe_changed.connect(_probe_changed)
	view.inject_requested.connect(_inject)
	view.pan_requested.connect(_pan)
	main.add_child(view)
	var source_row := HBoxContainer.new()
	source_row.add_theme_constant_override("separation", 8)
	main.add_child(source_row)
	source_row.add_child(_label("SEED AIR", 11, Color("83b8b3")))
	_source_choice = OptionButton.new()
	_source_choice.focus_mode = Control.FOCUS_NONE
	for name_value: String in ["Smoke", "Dust", "Vapour", "Thermal", "Exhaust", "Clean heat", "Spray", "Ash"]: _source_choice.add_item(name_value)
	source_row.add_child(_source_choice)
	source_row.add_child(_button("At probe", func(): _inject(probe_position)))
	var sources := CheckButton.new(); sources.text = "Sources"; sources.button_pressed = true; sources.focus_mode = Control.FOCUS_NONE
	sources.toggled.connect(func(value: bool): view.sources_visible = value; view.queue_redraw())
	source_row.add_child(sources)
	var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; source_row.add_child(spacer)
	_transport_button = _button("Transport: cached", _toggle_transport)
	_transport_button.tooltip_text = "Starts a fresh specimen with direct or cached transport. Probe wind always uses the analytical field."
	source_row.add_child(_transport_button)
	var metric_row := HBoxContainer.new()
	metric_row.add_theme_constant_override("separation", 8)
	main.add_child(metric_row)
	for caption: String in ["LOCAL WIND · CELLS/S", "UPWARD FLOW · CELLS/S", "SIGHTLINE PROXY · 256", "PARTICULATE POOL", "SEMANTIC TIME"]:
		var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metric_row.add_child(card)
		var card_margin := MarginContainer.new()
		for edge: String in ["left", "right", "top", "bottom"]: card_margin.add_theme_constant_override("margin_" + edge, 10)
		card.add_child(card_margin)
		var values := VBoxContainer.new(); card_margin.add_child(values)
		values.add_child(_label(caption, 10, Color("8ba7ae")))
		var value := _label("—", 20, Color("dcebea")); values.add_child(value); _metrics.append(value)
	_inspector = _label("", 12, Color("9bb7bf")); main.add_child(_inspector)
	_status = _label("", 11, Color("83a7ad")); main.add_child(_status)
	stack.add_child(_label("CLICK inspect   ·   SHIFT+CLICK seed   ·   MIDDLE DRAG pan   ·   WHEEL zoom   ·   SPACE pause   ·   R reset   ·   TAB next   ·   V vectors   ·   T lattice   ·   → step", 11, Color("77949f")))

func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	return button

func _load_specimen(index: int) -> void:
	specimen_index = clampi(index, 0, _catalogue.size() - 1)
	current_specimen = Specimens.make(str(_catalogue[specimen_index].id))
	var config: Dictionary = current_specimen.config.duplicate(true)
	config.focus = Vector2(1024, 600)
	config.velocity_mode = transport_mode
	if not world.configure(config):
		_status.text = "REFUSED: " + world.last_error
		paused = true
		return
	Specimens.seed(world, current_specimen)
	traversing = false
	probe_position = Vector2(1024, 500)
	event_serial = 0
	_last_event = ""
	_update_times.clear()
	view.world = world
	view.specimen_id = current_specimen.id
	view.probe_position = probe_position
	view.zoom = 1.0
	view.sync(true)
	_list.select(specimen_index)
	_title.text = current_specimen.title
	_title.add_theme_color_override("font_color", Color(str(current_specimen.color)))
	_subtitle.text = current_specimen.subtitle
	_traverse_button.text = "Traverse 2048/s"
	_pause_button.text = "Run" if paused else "Pause"
	_transport_button.text = "Transport: " + transport_mode
	_refresh()

func _physics_process(_delta: float) -> void:
	if paused: return
	_advance_once()

func _advance_once() -> void:
	if traversing:
		var x: float = 512.0 + pingpong(float(world.tick) * 2048.0 / 30.0, world.world_size.x - 1024.0)
		world.focus(Vector2(x, 600))
		probe_position = world.world_focus + Vector2(0, -50)
		view.probe_position = probe_position
	Specimens.drive(world, str(current_specimen.id))
	if not world.advance():
		paused = true
		_status.text = "QUARANTINED: " + world.last_error
		return
	_update_times.append(world.last_update_usec)
	if _update_times.size() > 300: _update_times.pop_front()
	view.sync()
	if world.tick % 3 == 0: _refresh()

func _toggle_pause() -> void:
	paused = not paused
	_pause_button.text = "Run" if paused else "Pause"

func _one_step() -> void:
	paused = true
	_pause_button.text = "Run"
	_advance_once()
	_refresh()

func _toggle_traverse() -> void:
	traversing = not traversing
	_traverse_button.text = "Stop traverse" if traversing else "Traverse 2048/s"

func _toggle_transport() -> void:
	transport_mode = "analytic" if transport_mode == "cached" else "cached"
	_load_specimen(specimen_index)

func _probe_changed(position: Vector2) -> void:
	probe_position = position
	_refresh()

func _pan(position: Vector2) -> void:
	traversing = false
	_traverse_button.text = "Traverse 2048/s"
	if world.focus(position): view.sync(true)
	_refresh()

func _inject(position: Vector2) -> void:
	var kind: String = ["smoke", "dust", "vapour", "thermal", "exhaust", "clean_exhaust", "spray", "ash"][_source_choice.selected]
	var source: Dictionary
	event_serial += 1
	if kind == "thermal":
		source = Wind.make_primitive(kind, position, Vector2(100, 250), 80.0, "hand-thermal-" + str(event_serial))
		source.lifetime_ticks = 600
	elif kind in ["vapour", "spray"]:
		source = {"kind": kind, "position": position, "radius": 72.0, "amount": 0.8}
	else:
		source = {"id": "hand-" + str(event_serial), "kind": kind, "position": position,
			"radius": 12.0, "amount": 1.5, "burst": 18, "heat": 2.5 if kind in ["smoke", "clean_exhaust"] else 0.5}
	var receipt: Dictionary = world.emit(source)
	_last_event = ("Added " + kind) if receipt.accepted else ("Refused " + kind + ": " + str(receipt.reason))
	view.sync(true)
	_refresh()

func _refresh() -> void:
	if not world.is_configured(): return
	var sample: Dictionary = world.sample(probe_position)
	if not sample.valid: return
	var diag: Dictionary = world.diagnostics()
	var velocity: Vector2 = sample.velocity
	_metrics[0].text = "%+.1f, %+.1f" % [velocity.x, velocity.y]
	_metrics[1].text = "%+.1f" % float(sample.vertical_flow)
	_metrics[2].text = "%.0f%%" % (100.0 * world.transmittance(probe_position - Vector2(128, 0), probe_position + Vector2(128, 0)))
	_metrics[3].text = "%d / %d" % [diag.plumes.particle_count, diag.plumes.capacity]
	_metrics[4].text = "%.1fs  ·  %d" % [float(world.tick) / 30.0, world.tick]
	_inspector.text = "Probe (%.0f, %.0f)  ·  air density %.3f  ·  humidity %.2f  ·  cloud %.2f  ·  %d cloud cells  ·  %s transport" % [probe_position.x, probe_position.y, sample.density, sample.humidity_proxy, sample.cloud_density, diag.clouds.active_cells, transport_mode]
	var p95: float = 0.0
	if not _update_times.is_empty():
		var ordered: Array[int] = _update_times.duplicate(); ordered.sort()
		p95 = float(ordered[mini(ordered.size() - 1, floori(ordered.size() * 0.95))]) / 1000.0
	var timing_text: String = "Simulation update p95 not sampled" if _update_times.is_empty() else "Simulation update p95 %.2f ms" % p95
	_status.text = timing_text + "  ·  %d cached vectors  ·  active material is discarded on departure" % int(diag.cache.samples)
	if not _last_event.is_empty(): _status.text += "  ·  " + _last_event

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	# Global shortcuts precede GUI focus; an open selector retains its own keyboard input.
	if _mode_choice.get_popup().visible or _source_choice.get_popup().visible: return
	match event.keycode:
		KEY_SPACE: _toggle_pause()
		KEY_R: _load_specimen(specimen_index)
		KEY_TAB: _load_specimen((specimen_index + 1) % _catalogue.size())
		KEY_V: _vectors.button_pressed = not _vectors.button_pressed
		KEY_T: _lattice.button_pressed = not _lattice.button_pressed
		KEY_RIGHT: _one_step()
		_: return
	get_viewport().set_input_as_handled()

func _parse_arguments() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): _capture_options.directory = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--specimen="):
			var requested: String = arg.trim_prefix("--specimen=")
			_capture_options.specimen = requested
			for i: int in _catalogue.size():
				if _catalogue[i].id == requested: specimen_index = i
		elif arg.begins_with("--capture-tick="): _capture_options.tick = int(arg.trim_prefix("--capture-tick="))
		elif arg.begins_with("--capture-mode="): _capture_options.mode = int(arg.trim_prefix("--capture-mode="))

func _capture() -> void:
	var capture_tick: int = int(_capture_options.get("tick", 240))
	var capture_mode: int = int(_capture_options.get("mode", 0))
	if DisplayServer.get_name() == "headless" or capture_tick < 0 or capture_tick > 3600 \
			or capture_mode < 0 or capture_mode > 3 or not _capture_options.has("directory") \
			or str(_capture_options.get("specimen", current_specimen.id)) != str(current_specimen.id):
		push_error("Atmosphere capture requires a real graphical surface and valid capture arguments")
		get_tree().quit(2)
		return
	# Hosted desktops may clamp the OS window below the requested resolution.
	# Render to the exact base viewport, then let the OS window display that image.
	# Canvas-items stretch alone renders at the clamped window's pixel dimensions.
	var window: Window = get_tree().root
	window.content_scale_size = Vector2i(1440, 900)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_factor = 1.0
	view.mode = capture_mode
	_mode_choice.select(capture_mode)
	for i: int in capture_tick:
		Specimens.drive(world, str(current_specimen.id))
		if not world.advance():
			push_error(world.last_error); get_tree().quit(2); return
	view.sync(true)
	_refresh()
	await get_tree().process_frame
	view.sync(true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var directory: String = str(_capture_options.directory)
	DirAccess.make_dir_recursive_absolute(directory)
	var stem: String = str(current_specimen.id) + "-" + str(capture_mode)
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(directory.path_join(stem + ".png")) != OK:
		push_error("Atmosphere image write failed"); get_tree().quit(2); return
	var receipt: Dictionary = {"schema": "atmosphere-graphical-capture-v1", "specimen": current_specimen.id,
		"tick": world.tick, "mode": capture_mode, "width": image.get_width(), "height": image.get_height(),
		"window_width": DisplayServer.window_get_size().x, "window_height": DisplayServer.window_get_size().y,
		"capture_scaling": "fixed viewport, aspect retained",
		"display": DisplayServer.get_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(), "engine": Engine.get_version_info().string,
		"clouds": world.clouds.diagnostics(), "plumes": world.plumes.diagnostics(), "physical_owner_acceptance": false}
	var receipt_file := FileAccess.open(directory.path_join(stem + ".json"), FileAccess.WRITE)
	if receipt_file == null:
		push_error("Atmosphere capture receipt write failed"); get_tree().quit(2); return
	receipt_file.store_string(JSON.stringify(receipt, "\t") + "\n")
	receipt_file.close()
	print("ATMOSPHERE_CAPTURE:" + JSON.stringify(receipt))
	get_tree().quit(0)
