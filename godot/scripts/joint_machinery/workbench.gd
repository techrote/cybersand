extends Control
const Fixture = preload("res://scripts/joint_machinery/advanced_fixture.gd")
const State = preload("res://scripts/joint_machinery/semantic_state.gd")
const TITLES: Array[String] = ["Loaded hinge / stall", "Reaction wheel / brake", "Four-bar linkage", "Free spring-mass pair", "Slack / taut tether", "Guided suspension", "Crank-slider transmission", "Loaded scissor lift", "Geared clutch", "Impact suspension"]
var fixture: RefCounted
var paused: bool = true
var demo: bool = false
var accumulator: float = 0.0
var picker: OptionButton
var modes: OptionButton
var texture: TextureRect
var status: Label
var play: Button
var target: HSlider
var effort: HSlider
var power: HSlider
var damping: HSlider
var stiffness: HSlider
var load: HSlider
var gravity: HSlider
var speed: HSlider
var zoom: HSlider
var title: Label
var sliders: Dictionary = {}
var kinds: Array[String] = Fixture.ALL_KINDS
var clutch: CheckButton
var saved: Dictionary = {}
var saved_controls: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("111b24")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "top", "right", "bottom"]: margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	_label(col, "MECHANICAL WORKBENCH   /   RAPIER RESEARCH", 26)
	_label(col, "Experimental · Draft/HOLD · Actual rigid bodies · Authored units · Fixed 60 Hz semantic step", 16)
	var toolbar := HBoxContainer.new()
	col.add_child(toolbar)
	picker = OptionButton.new()
	for name_value: String in TITLES: picker.add_item(name_value)
	picker.item_selected.connect(func(index: int) -> void: _open(index, true))
	toolbar.add_child(picker)
	play = _button(toolbar, "Run [Space]", _toggle)
	_button(toolbar, "Step [.]", func() -> void: _single_step())
	_button(toolbar, "Reset [R]", func() -> void: _open(picker.selected, false))
	_button(toolbar, "Scripted demo", _start_demo)
	_button(toolbar, "Release constraints", func() -> void:
		if fixture != null: fixture.release()
		_update_status())
	_button(toolbar, "Machinery Lab (donor)", func() -> void:
		_close()
		get_tree().change_scene_to_file("res://machinery_lab.tscn"))
	var operations := HBoxContainer.new()
	col.add_child(operations)
	_button(operations, "Save semantic state", _save)
	_button(operations, "Reconstruct fresh owner", _reconstruct)
	_button(operations, "Native motion work lab", func() -> void:
		_close()
		get_tree().change_scene_to_file("res://joint_machinery_native.tscn"))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(split)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = 350
	panel.add_theme_constant_override("separation", 6)
	split.add_child(panel)
	_label(panel, "ACTUATOR", 20)
	modes = OptionButton.new()
	for mode: String in ["position", "velocity", "torque", "brake", "free"]: modes.add_item(mode)
	panel.add_child(modes)
	clutch = CheckButton.new()
	clutch.text = "Transmission clutch engaged"
	clutch.button_pressed = true
	panel.add_child(clutch)
	target = _slider(panel, "Target", -1.3, 1.3, 0.01, -0.8)
	effort = _slider(panel, "Effort ceiling", 0, 20000, 50, 12000)
	power = _slider(panel, "Power ceiling", 0, 60000, 50, 40000)
	damping = _slider(panel, "Damping / velocity gain", 0, 12000, 1, 8000)
	stiffness = _slider(panel, "Spring stiffness", 0, 240, 1, 60)
	load = _slider(panel, "Load multiplier (reset)", 0.25, 4, 0.25, 1)
	gravity = _slider(panel, "Gravity multiplier (reset)", 0, 2, 0.1, 1)
	speed = _slider(panel, "Playback rate", 0.1, 1, 0.1, 1)
	zoom = _slider(panel, "Viewport zoom", 1, 6, 0.25, 3)
	zoom.value_changed.connect(func(value: float) -> void:
		if fixture != null: fixture.camera.zoom = Vector2(value, value))
	modes.item_selected.connect(func(_index: int) -> void: _target_bounds())
	var screen := VBoxContainer.new()
	screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(screen)
	title = _label(screen, "", 20)
	texture = TextureRect.new()
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texture.custom_minimum_size = Vector2(480, 270)
	screen.add_child(texture)
	status = _label(screen, "", 16)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_open(0, true)

func _label(parent: Node, caption: String, font: int) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", font)
	parent.add_child(l)
	return l

func _button(parent: Node, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _slider(parent: Node, caption: String, lo: float, hi: float, stride: float, value: float) -> HSlider:
	var l := _label(parent, caption + ": " + str(value), 14)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = stride
	s.value = value
	s.value_changed.connect(func(v: float) -> void: l.text = caption + ": " + str(snappedf(v, 0.01)))
	parent.add_child(s)
	sliders[caption] = s
	return s

func _angular() -> bool:
	return picker.selected in [0,1,2,6,7,8]

func _target_bounds() -> void:
	if not _angular():
		target.min_value = 12.0
		target.max_value = 120.0
		target.step = 0.5
		return
	var mode: String = modes.get_item_text(modes.selected)
	if mode == "torque":
		target.min_value = -12000.0
		target.max_value = 12000.0
		target.step = 50.0
	else:
		target.min_value = -1.3
		target.max_value = 1.3
		target.step = 0.01
		if picker.selected == 7 and mode == "position":
			target.min_value = -1.3
			target.max_value = -0.45
		if picker.selected == 2 and mode == "position":
			target.min_value = -1.15
			target.max_value = -0.25

func _close() -> void:
	if is_instance_valid(texture): texture.texture = null
	if fixture != null:
		fixture.shutdown()
		fixture = null

func _open(index: int, defaults: bool) -> void:
	_close()
	paused = true
	demo = false
	accumulator = 0.0
	play.text = "Run [Space]"
	picker.select(index)
	_configure_controls(index, defaults)
	fixture = Fixture.new()
	var err: Error = fixture.setup(self, kinds[index], load.value, gravity.value)
	if err != OK:
		status.text = "REFUSED: " + str(err) + " " + fixture.fault
		_close()
		return
	fixture.camera.zoom = Vector2(zoom.value, zoom.value)
	texture.texture = fixture.viewport.get_texture()
	_title_for(index)
	_update_status()

func _configure_controls(index: int, defaults: bool) -> void:
	power.max_value = 400000 if index == 9 else (100000 if index == 4 else 60000)
	power.step = 100 if index in [4,9] else 50
	damping.max_value = 12000 if _angular() else 1000
	if defaults:
		modes.select(1 if index in [1,6,8] else 0)
		_target_bounds()
		target.value = [-0.8,1.0,-0.8,48.0,90.0,45.0,1.0,-1.05,1.0,30.0][index]
		effort.value = 16000 if index == 7 else (6500 if index == 9 else (12000 if _angular() else 2000))
		power.value = 400000 if index == 9 else (100000 if index == 4 else (60000 if index == 7 else (40000 if _angular() else 10000)))
		damping.value = [8000,1800,1800,6,40,12,1800,8000,1800,55][index]
		stiffness.value = 100 if index == 9 else (12 if index == 3 else 60)
		clutch.button_pressed = true
	modes.disabled = not _angular()
	stiffness.editable = not _angular()
	clutch.disabled = index != 8

func _title_for(index: int) -> void:
	title.text = TITLES[index] + ("   |   actual floor impact" if index == 9 else "   |   isolated contact-free apparatus")

func _save() -> void:
	if fixture == null: return
	paused = true
	demo = false
	play.text = "Run [Space]"
	var candidate: Dictionary = State.capture(fixture)
	if candidate.is_empty():
		status.text += "\nCheckpoint refused."
		return
	saved = candidate
	saved_controls = {"mode": modes.selected, "target": target.value, "effort": effort.value,
		"power": power.value, "damping": damping.value, "stiffness": stiffness.value,
		"clutch": clutch.button_pressed}
	_update_status()
	status.text += "\nSaved semantic checkpoint at tick %d." % int(saved.ticks)

func _reconstruct() -> void:
	if saved.is_empty(): return
	paused = true
	demo = false
	play.text = "Run [Space]"
	var index: int = kinds.find(str(saved.kind))
	if index < 0: return
	var candidate = Fixture.new()
	var admission: Error = candidate.setup(self, kinds[index], float(saved.load), float(saved.gravity))
	if admission != OK:
		candidate.shutdown()
		status.text += "\nPrivate owner admission refused; prior owner retained."
		return
	var result: Dictionary = State.restore(candidate, saved)
	if not bool(result.ok):
		candidate.shutdown()
		status.text += "\nReconstruction refused: " + str(result.reason) + "; prior owner retained."
		return
	_close()
	fixture = candidate
	picker.select(index)
	load.value = float(saved.load)
	gravity.value = float(saved.gravity)
	_configure_controls(index, true)
	modes.select(int(saved_controls.mode))
	_target_bounds()
	target.value = float(saved_controls.target)
	effort.value = float(saved_controls.effort)
	power.value = float(saved_controls.power)
	damping.value = float(saved_controls.damping)
	stiffness.value = float(saved_controls.stiffness)
	clutch.button_pressed = bool(saved_controls.clutch)
	fixture.camera.zoom = Vector2(zoom.value, zoom.value)
	texture.texture = fixture.viewport.get_texture()
	_title_for(index)
	_update_status()
	status.text += "\nFresh owner restored public state. Solver caches are not preserved."

func _toggle() -> void:
	if fixture == null or not fixture.fault.is_empty(): return
	paused = not paused
	demo = false
	play.text = "Run [Space]" if paused else "Pause [Space]"

func _start_demo() -> void:
	_open(picker.selected, true)
	if fixture == null: return
	demo = true
	paused = false
	play.text = "Pause [Space]"

func _single_step() -> void:
	if fixture == null or not fixture.fault.is_empty(): return
	var command: Dictionary = {"mode": modes.get_item_text(modes.selected), "target": target.value,
		"effort": effort.value, "power": power.value, "damping": damping.value, "stiffness": stiffness.value, "engaged": clutch.button_pressed}
	if demo:
		var phase: int = int(fixture.ticks / 180) % 3
		if picker.selected == 1:
			command.mode = "brake" if phase == 1 else "velocity"
			command.target = -1.0 if phase == 2 else 1.0
		elif picker.selected == 2:
			command.target = [-0.95, -0.4, -0.8][phase]
		elif picker.selected == 0:
			command.target = [-0.8, 0.6, -0.4][phase]
		elif picker.selected == 6:
			command.target = [-1.0, 1.0, 1.0][phase]
		elif picker.selected == 7:
			command.target = [-1.25, -0.65, -1.05][phase]
		elif picker.selected == 8:
			command.target = 1.0 if phase == 0 else -1.0
			command.engaged = phase != 1
		elif picker.selected == 9:
			command.target = 30.0
		else:
			command.target = target.value * [1.0, 0.8, 1.1][phase]
	var observed: Dictionary = fixture.step(command)
	if not str(observed.get("fault", "")).is_empty():
		paused = true
		demo = false
		play.text = "Run [Space]"
	_update_status()

func _process(delta: float) -> void:
	if paused or fixture == null: return
	accumulator = minf(accumulator + delta * speed.value, Fixture.DT * 4.0)
	while accumulator >= Fixture.DT and not paused:
		accumulator -= Fixture.DT
		_single_step()

func _update_status() -> void:
	if fixture == null: return
	var o: Dictionary = fixture.observation()
	var receipt: Dictionary = o.receipt
	var times: Dictionary = fixture.timing()
	status.text = ("Ticks %d / actual steps %d  |  bodies %d  |  joints %d\n" +
		"Relative angle %.3f rad  |  relative angular speed %.3f rad/s  |  span %.2f cells\n" +
		"Pin error %.3f cells  |  effort %.2f  |  estimated absolute impulse-work bound %.3f  |  %s\n" +
		"Controller + bridge p50/p95/p99 %.3f / %.3f / %.3f ms  |  linear momentum %.3f\n" +
		"%s") % [o.ticks, o.actual_steps, o.body_count, o.joint_count, o.relative_angle, o.relative_omega, o.length,
		o.pin_error, float(receipt.get("effort", 0)), float(receipt.get("absolute_work_bound", 0)),
		"SATURATED" if bool(receipt.get("saturated", false)) else ("SLACK" if bool(receipt.get("slack", false)) else "within requested limit"),
		float(times.get("p50_ms", 0)), float(times.get("p95_ms", 0)), float(times.get("p99_ms", 0)), o.momentum,
		("REFUSAL: " + str(o.fault)) if not str(o.fault).is_empty() else ("Released; no further actuator effort" if o.released else "Actual server observations. No calibrated machine ratings.")]

	if fixture.kind == "crank_slider":
		status.text += "\nSlider position %.2f cells | guide lateral error %.3f" % [o.output_x,o.guide_y_error]
	elif fixture.kind == "scissor_lift":
		status.text += "\nDeck height %.2f cells | angle %.3f rad" % [-o.deck_y,o.deck_angle]
	elif fixture.kind == "gear_clutch":
		status.text += "\nInput %.3f rad/s | output %.3f rad/s | 2:1 slip %.3f rad/s" % [o.input_omega,o.output_omega,o.ratio_error]
	elif fixture.kind == "impact_suspension":
		status.text += "\nChassis vertical velocity %.2f cells/s | shoe contacts %d" % [o.chassis_vy,o.shoe_contacts]
	if int(o.get("restored_tick_offset",0)) > 0:
		status.text += "\nRestored semantic offset %d ticks; actual step count is for this owner." % int(o.restored_tick_offset)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_SPACE: _toggle()
		KEY_PERIOD: _single_step()
		KEY_R: _open(picker.selected, false)
		_: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(play):
		paused = true
		demo = false
		play.text = "Run [Space]"

func _exit_tree() -> void:
	_close()
