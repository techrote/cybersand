extends Node2D
## Comparative 2D research instrument. Neutral flow is not a final flight model.
const Host = preload("res://scripts/airframe_lab/host.gd")
const SCENARIOS := ["intact", "puncture", "leading_edge", "trailing_edge", "large_hole", "wingtip", "partial_sever", "spar_failure", "linkage_loss", "control_loss", "wing_root", "tail_loss", "engine_loss", "payload_loss", "catastrophic"]
const SCENARIO_NAMES := ["Intact reference", "Small skin puncture", "Missing leading edge", "Missing trailing edge", "Large wing hole", "Left wingtip loss", "Partial wing sever", "Root spar failure", "Severed control linkage", "Lost left aileron", "Left wing separation", "Tail separation", "Engine attachment loss", "Left payload release", "Catastrophic crosscuts"]
var host: Node2D
var fixture_select: OptionButton
var scenario_select: OptionButton
var impact_select: OptionButton
var run_button: Button
var metrics: Label
var status: Label
var lift_label: Label
var mass_label: Label
var material_label: Label
var body_label: Label
var pressure_slider: HSlider
var command_slider: HSlider
var pressure_reference := 1.0
var _elapsed := 0.0
var _silhouette := true

func _ready() -> void:
	var camera := Camera2D.new()
	camera.position = Vector2(144, 90)
	camera.zoom = Vector2(5, 5)
	add_child(camera)
	camera.make_current()
	host = Host.new()
	add_child(host)
	pressure_reference = host.pressure
	_build_ui()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_capture.call_deferred(argument.trim_prefix("--capture="))

func _label(text: String, size: int = 15, color: Color = Color("#c5d5e2")) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _box(color: Color, border: Color = Color("#273b50"), radius: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 13
	box.content_margin_right = 13
	box.content_margin_top = 9
	box.content_margin_bottom = 9
	return box

func _button(text: String, callback: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 37
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _box(Color("#214151") if accent else Color("#122538")))
	button.add_theme_stylebox_override("hover", _box(Color("#2d5766") if accent else Color("#233d55"), Color("#6a9db4")))
	button.add_theme_stylebox_override("pressed", _box(Color("#2c5964")))
	button.pressed.connect(callback)
	return button

func _row(parent: VBoxContainer, gap: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _heading(parent: VBoxContainer, text: String) -> void:
	var label := _label(text, 12, Color("#89b7c5"))
	label.custom_minimum_size.y = 22
	parent.add_child(label)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var canvas := Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(canvas)
	var eyebrow := _label("PIXELFLYERS  /  RESEARCH INSTRUMENT 001", 13, Color("#85c6cb"))
	eyebrow.position = Vector2(32, 25)
	canvas.add_child(eyebrow)
	var title := _label("Airframe destruction lab", 31, Color("#edf3f3"))
	title.position = Vector2(30, 47)
	canvas.add_child(title)
	var subtitle := _label("Cellular structure. Coherent flight. Measurable failure.", 16, Color("#9fb4c8"))
	subtitle.position = Vector2(32, 91)
	canvas.add_child(subtitle)
	var badge := _label("DRAFT / CLOUD RESEARCH", 12, Color("#e4b976"))
	badge.position = Vector2(840, 34)
	canvas.add_child(badge)
	var panel := PanelContainer.new()
	panel.position = Vector2(1070, 24)
	panel.size = Vector2(346, 852)
	panel.add_theme_stylebox_override("panel", _box(Color("#0c1b2b")))
	canvas.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var controls := VBoxContainer.new()
	controls.custom_minimum_size.x = 308
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 7)
	scroll.add_child(controls)
	_build_controls(controls)
	_build_readouts(canvas)

func _build_controls(controls: VBoxContainer) -> void:
	_heading(controls, "01  AIRFRAME")
	fixture_select = OptionButton.new()
	for name: String in ["Monoplane", "Long-span glider", "Twin-engine proxy", "Heavy / robust"]:
		fixture_select.add_item(name)
	fixture_select.item_selected.connect(func(_index: int) -> void: _reset())
	controls.add_child(fixture_select)
	_heading(controls, "02  DAMAGE TOPOLOGY")
	scenario_select = OptionButton.new()
	for name: String in SCENARIO_NAMES:
		scenario_select.add_item(name)
	scenario_select.select(1)
	controls.add_child(scenario_select)
	controls.add_child(_button("Apply selected damage  ·  D", _apply_damage, true))
	var playback := _row(controls)
	run_button = _button("Run  ·  Space", _toggle_run, true)
	run_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	playback.add_child(run_button)
	var reset_button := _button("Reset  ·  R", _reset)
	reset_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	playback.add_child(reset_button)
	_heading(controls, "03  NEUTRAL FLOW / CONTROL")
	controls.add_child(_label("Dynamic pressure × intact trim", 13))
	pressure_slider = HSlider.new()
	pressure_slider.min_value = 0.0
	pressure_slider.max_value = 2.0
	pressure_slider.step = 0.02
	pressure_slider.value = 1.0
	pressure_slider.value_changed.connect(func(value: float) -> void: host.pressure = pressure_reference * value)
	controls.add_child(pressure_slider)
	controls.add_child(_label("Aileron command: hold Q / E", 13))
	command_slider = HSlider.new()
	command_slider.min_value = -1.0
	command_slider.max_value = 1.0
	command_slider.step = 0.05
	command_slider.value_changed.connect(func(value: float) -> void: host.control = value)
	controls.add_child(command_slider)

	_heading(controls, "04  INSPECT / BREAK UP")
	var overlay_select := OptionButton.new()
	for name: String in ["Material roles", "Structural support", "Local strength"]:
		overlay_select.add_item(name)
	overlay_select.item_selected.connect(func(index: int) -> void: _set_overlay(["material", "support", "strength"][index]))
	controls.add_child(overlay_select)
	var gear_row := _row(controls)
	gear_row.add_child(_button("Gear  ·  G", func() -> void: host.toggle_gear()))
	gear_row.add_child(_button("Collapse left", func() -> void:
		if is_instance_valid(host.gear):
			host.gear.request_collapse(0, host.gear.generation)))
	controls.add_child(_button("Demote settled fragments", func() -> void: host.demote_settled()))
	_heading(controls, "05  CONTACT SPECIMEN")
	impact_select = OptionButton.new()
	for name: String in ["Belly landing", "Nose impact", "Wingtip strike", "Cartwheel", "High-speed ground", "Neutral ditching plane"]:
		impact_select.add_item(name)
	controls.add_child(impact_select)
	controls.add_child(_button("Set up contact specimen", func() -> void: host.setup_impact(impact_select.selected)))
	var saves := _row(controls)
	saves.add_child(_button("Save session", _save))
	saves.add_child(_button("Reconstruct", _restore))
	_heading(controls, "LIVE AUTHORITY")
	metrics = _label("", 13)
	controls.add_child(metrics)
	var scope := _label("Fixed-flow planar proxy.\nCoral dots await cellular return.\nNo owner flight-feel acceptance.", 12, Color("#7e96ab"))
	controls.add_child(scope)

func _build_readouts(canvas: Control) -> void:
	var legend := _label("SKIN  blue     SPARS / RIBS  amber     LINKAGES  violet     PAYLOAD  green", 13, Color("#a4bdce"))
	legend.position = Vector2(32, 714)
	canvas.add_child(legend)
	var captions := ["MATERIAL CUSTODY", "NATIVE MASS / COM", "LEFT / RIGHT LIFT AREA", "COHERENT OWNERS"]
	var values: Array[Label] = []
	for index: int in range(4):
		var card := PanelContainer.new()
		card.position = Vector2(32 + index * 254, 748)
		card.size = Vector2(242, 78)
		card.add_theme_stylebox_override("panel", _box(Color("#0d1e30")))
		canvas.add_child(card)
		var column := VBoxContainer.new()
		card.add_child(column)
		column.add_child(_label(captions[index], 11, Color("#84a7b9")))
		var value := _label("—", 20, Color("#e7eef1"))
		column.add_child(value)
		values.append(value)
	material_label = values[0]
	mass_label = values[1]
	lift_label = values[2]
	body_label = values[3]
	status = _label("", 13, Color("#9ab2c6"))
	status.position = Vector2(32, 842)
	canvas.add_child(status)

func _reset() -> void:
	if host.reset(fixture_select.selected):
		pressure_reference = host.pressure
		pressure_slider.value = 1.0
		command_slider.value = 0.0
		run_button.text = "Run  ·  Space"

func _apply_damage() -> void:
	host.request_damage(SCENARIOS[scenario_select.selected])

func _toggle_run() -> void:
	host.set_running(not host.running)
	run_button.text = "Pause  ·  Space" if host.running else "Run  ·  Space"

func _set_overlay(value: String) -> void:
	host.overlay = value
	for body: RigidBody2D in host._all_bodies():
		var visual := body.get_node_or_null("Matter")
		if visual != null:
			visual.overlay = value
			visual.queue_redraw()

func _save() -> void:
	var saved: Dictionary = host.export_session()
	var file := FileAccess.open("user://airframe_lab_session.json", FileAccess.WRITE)
	if file == null:
		host.last_result = {"accepted": false, "reason": "session_file_unavailable"}
		return
	file.store_string(JSON.stringify(saved, "\t"))
	host.last_result = {"accepted": true, "reason": "saved_application_values"}

func _restore() -> void:
	if not FileAccess.file_exists("user://airframe_lab_session.json"):
		host.last_result = {"accepted": false, "reason": "save_a_session_first"}
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://airframe_lab_session.json"))
	if saved is Dictionary and host.restore_session(saved):
		pressure_reference = host.pressure
		pressure_slider.value = 1.0
		command_slider.value = host.control
		run_button.text = "Run  ·  Space"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE: _toggle_run()
			KEY_R: _reset()
			KEY_D: _apply_damage()
			KEY_G: host.toggle_gear()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.position.x < 1055 and event.position.y > 130 and event.position.y < 700:
			host.request_puncture(get_global_mouse_position())

func _process(delta: float) -> void:
	host.control = -1.0 if Input.is_key_pressed(KEY_Q) else (1.0 if Input.is_key_pressed(KEY_E) else command_slider.value)
	_elapsed += delta
	if _elapsed < 0.1 or host.structure.is_empty():
		return
	_elapsed = 0.0
	_update_readouts()
	queue_redraw()

func _update_readouts() -> void:
	var s: Dictionary = host.structure
	var ledger: Dictionary = s.ledger
	var accounted := int(ledger.airframe_cells) + int(ledger.fragment_cells) + int(ledger.debris_cells) + int(ledger.returned_cells)
	material_label.text = "%d / %d" % [accounted, int(ledger.initial_cells)]
	material_label.modulate = Color.WHITE if int(ledger.cell_error) == 0 else Color("#ff7b67")
	var com := Vector2(s.properties.center_of_mass)
	mass_label.text = "%.2f  ·  x %+.2f" % [float(s.properties.mass), com.x]
	lift_label.text = "%.0f  /  %.0f" % [float(host.aero.left_effective_area), float(host.aero.right_effective_area)]
	body_label.text = "%d bodies · %d frags" % [host._all_bodies().size(), host.fragments.size()]
	var colliders := 0
	for body: RigidBody2D in host._all_bodies():
		for child: Node in body.get_children():
			if child is CollisionShape2D:
				colliders += 1
	var native_colliders: int = s.rectangles.size()
	for fragment: Dictionary in s.fragments:
		native_colliders += fragment.rectangles.size()
	var left_control := 0.0
	var right_control := 0.0
	for surface: Dictionary in host.aero.surfaces:
		if int(surface.kind) == 3:
			if int(surface.side) < 0:
				left_control += float(surface.control_authority)
			elif int(surface.side) > 0:
				right_control += float(surface.control_authority)
	var sample: Dictionary = host.native.forces(host.pressure, host.control)
	metrics.text = "Stage  %s\nCOM  (%+.2f, %+.2f)\nNative colliders  %d / 128 · gear %d\nLift %.1f · drag %.1f\nAileron authority L/R  %.2f / %.2f\nMaterial: body %d · fragments %d\nPending debris %d · returned %d\nDamage %.0f µs · aero rebuild %.0f µs" % [
		str(s.crash_stage).replace("_", " "), com.x, com.y, native_colliders, maxi(0, colliders - native_colliders),
		Vector2(sample.lift).length(), Vector2(sample.drag).length(), left_control, right_control,
		int(ledger.airframe_cells), int(ledger.fragment_cells), int(ledger.debris_cells), int(ledger.returned_cells),
		float(host.damage_microseconds), float(host.aero.rebuild_microseconds)]
	var reason := str(host.last_result.get("reason", "")).replace("_", " ")
	status.text = "%s  ·  %s\nClick the airframe to puncture · R reset · Space pause · Q / E control" % [
		"RUNNING" if host.running else "PAUSED", reason.left(110)]
	run_button.text = "Pause  ·  Space" if host.running else "Run  ·  Space"

func _draw() -> void:
	for x: int in range(0, 213, 10):
		draw_line(Vector2(x, 25), Vector2(x, 141), Color(0.23, 0.37, 0.49, 0.15), 0.12)
	for y: int in range(30, 141, 10):
		draw_line(Vector2(0, y), Vector2(212, y), Color(0.23, 0.37, 0.49, 0.15), 0.12)
	draw_rect(Rect2(-40, 137, 253, 6), Color("#13283b"))
	draw_line(Vector2(-40, 137), Vector2(212, 137), Color("#466278"), 0.3)
	if not is_instance_valid(host) or host.structure.is_empty():
		return
	if host.water_enabled:
		draw_rect(Rect2(0, 124, 212, 13), Color(0.12, 0.43, 0.55, 0.26))
		draw_line(Vector2(0, 124), Vector2(212, 124), Color("#6eaec0"), 0.3)
	if is_instance_valid(host.parent_body):
		if _silhouette:
			for cell: Dictionary in host.structure.cells:
				if int(cell.initial_strength) > 0 and int(cell.custody) != 1:
					var point: Vector2 = host.parent_body.to_global(Vector2(cell.center))
					draw_circle(point, 0.28, Color(0.45, 0.65, 0.75, 0.18))
		var forces: Dictionary = host.native.forces(host.pressure, host.control)
		for surface: Dictionary in forces.surfaces:
			if Vector2(surface.lift).length() < 0.001:
				continue
			var point: Vector2 = host.parent_body.to_global(Vector2(surface.lift_point))
			var direction := Vector2(surface.lift).rotated(host.parent_body.rotation)
			var arrow := direction.normalized() * clampf(direction.length() * 0.025, 2.0, 14.0)
			draw_line(point, point + arrow, Color("#8ad9d1"), 0.35)
			draw_circle(point + arrow, 0.65, Color("#8ad9d1"))
	for placement: Dictionary in host.parcel_placements.values():
		draw_rect(Rect2(Vector2(placement.position) - Vector2(0.35, 0.35), Vector2(0.7, 0.7)), Color("#ed957a"))

func _capture(path: String) -> void:
	for index: int in range(4):
		await get_tree().physics_frame
	scenario_select.select(SCENARIOS.find("wing_root"))
	_apply_damage()
	for index: int in range(4):
		await get_tree().physics_frame
	host.set_running(true)
	for index: int in range(16):
		await get_tree().physics_frame
	host.set_running(false)
	_update_readouts()
	queue_redraw()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var result := image.save_png(path)
	var capture_ok: bool = result == OK and PhysicsServer2D.get_class() == "RapierPhysicsServer2D" and int(host.structure.ledger.cell_error) == 0 and host.fragments.size() == 1
	print("AIRFRAME_RENDER_RESULT=" + JSON.stringify({"status": "passed" if capture_ok else "failed",
		"width": image.get_width(), "height": image.get_height(), "path": path,
		"actual_server": PhysicsServer2D.get_class(), "renderer": RenderingServer.get_current_rendering_method(),
		"material_error": host.structure.ledger.cell_error, "fragments": host.fragments.size(),
		"physical_owner_acceptance": false}))
	get_tree().quit(0 if capture_ok else 1)
