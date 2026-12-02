extends Control
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Fixture = preload("res://scripts/machinery_lab/crane_fixture.gd")
const Controls = preload("res://scripts/machinery_lab/controls.gd")
const Telemetry = preload("res://scripts/machinery_lab/telemetry.gd")
const Experiments = preload("res://scripts/pixeltanks/pixeltanks_experiments.gd")
const SPECIMENS: Array[String] = ["excavator", "bulldozer", "recovery", "crane", "engineering", "telescope", "ballast", "turret_azimuth", "turret_elevation"]
const TITLES: Array[String] = ["Excavator / native cargo", "Bulldozer / grading", "Recovery tractor / winch", "Crane / payload", "Engineering vehicle", "Telescoping actuator", "Movable ballast / trim", "Planar turret / azimuth", "Planar turret / elevation"]
const NATIVE_MODELS: Dictionary = {"excavator": "excavator", "bulldozer": "terraformer", "recovery": "proteus", "crane": "atlas", "engineering": "centipede"}
var controls = Controls.new()
var telemetry = Telemetry.new()
var runtime: Node
var fixture: RefCounted
var current: String = "excavator"
var paused: bool = true
var last_error: String = ""
var aim := Vector2(1.0, -0.5)
var _texture: TextureRect
var _picker: OptionButton
var _run: Button
var _state: Label
var _metrics: Label
var _mechanics: Label
var _help: Label
var _scope: Label
var _notice: Label
var _timer: float = 0.0
var _render_timer: float = 0.0
var _saved: Dictionary = {}
var _grade: OptionButton
var _grade_line: Line2D
var _demo_running: bool = false
var _demo_tick: int = 0

func _ready() -> void:
	_build_ui()
	open_specimen("excavator")

func _label(parent: Node, text_value: String, size_value: int, colour: Color = Color("d9e3e9")) -> Label:
	var node := Label.new()
	node.text = text_value
	node.add_theme_font_size_override("font_size", size_value)
	node.add_theme_color_override("font_color", colour)
	parent.add_child(node)
	return node

func _button(parent: Node, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("10191f")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]: margins.add_theme_constant_override("margin_" + side, 20)
	add_child(margins)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margins.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_label(header, "MACHINERY LAB", 27, Color("eebd64")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(header, "RESEARCH  /  DRAFT–HOLD", 15, Color("93b4c1"))
	_label(column, "Leverage, material custody and bounded mechanical work", 16, Color("a8b8c1"))
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	column.add_child(toolbar)
	_picker = OptionButton.new()
	_picker.custom_minimum_size.x = 300
	_picker.focus_mode = Control.FOCUS_NONE
	for caption: String in TITLES: _picker.add_item(caption)
	_picker.item_selected.connect(func(index: int) -> void: open_specimen(SPECIMENS[index]))
	toolbar.add_child(_picker)
	_run = _button(toolbar, "Run  [Space]", toggle_pause)
	_button(toolbar, "Step  [.]", func() -> void: single_step({}))
	_button(toolbar, "Reset  [R]", func() -> void: open_specimen(current))
	_button(toolbar, "Save state", save_state)
	_button(toolbar, "Reconstruct", reconstruct)
	_button(toolbar, "Demo cycle", start_demo)
	var options := HBoxContainer.new()
	column.add_child(options)
	_label(options, "Blade profile", 14, Color("a8b8c1"))
	_grade = OptionButton.new()
	_grade.focus_mode = Control.FOCUS_NONE
	for caption: String in ["Free pushing", "Level", "Ramp", "Trench"]: _grade.add_item(caption)
	_grade.item_selected.connect(set_grade)
	options.add_child(_grade)
	_label(options, "  Loose earth can slump after grading. Supports need solid footing.", 13, Color("92aab7"))
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)
	var view_column := VBoxContainer.new()
	view_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(view_column)
	_texture = TextureRect.new()
	_texture.custom_minimum_size = Vector2(680, 400)
	_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_texture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_texture.gui_input.connect(_canvas_input)
	view_column.add_child(_texture)
	_scope = _label(view_column, "", 13, Color("92aab7"))
	_scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var inspector := VBoxContainer.new()
	inspector.custom_minimum_size.x = 300
	inspector.add_theme_constant_override("separation", 16)
	content.add_child(inspector)
	_state = _label(inspector, "PAUSED", 21, Color("77d1b1"))
	_metrics = _label(inspector, "", 15)
	_mechanics = _label(inspector, "", 14, Color("b8cbd6"))
	_mechanics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help = _label(column, "", 15)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice = _label(column, "Cloud apparatus. Physical owner acceptance remains open.", 13, Color("e2b778"))
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _new_runtime() -> Node:
	return Runtime.new()

func open_specimen(kind: String) -> bool:
	if kind not in SPECIMENS: return false
	close_specimen()
	current = kind
	last_error = ""
	_saved.clear()
	telemetry = Telemetry.new()
	controls.selected_axis = 0
	_grade.disabled = kind not in ["bulldozer", "engineering"]
	_grade.select(0)
	_picker.select(SPECIMENS.find(kind))
	if NATIVE_MODELS.has(kind):
		runtime = _new_runtime()
		add_child(runtime)
		var model: String = str(NATIVE_MODELS[kind])
		var definition: Dictionary = Definitions.entry(model, "sampled")
		if kind == "engineering": definition.equipment = {"kind": "blade"}
		var environment: String = "excavation" if kind == "excavator" else "granular" if kind in ["bulldozer", "engineering"] else "constraints" if kind == "recovery" else "articulation"
		if not runtime.configure({"vehicle": model, "definition": definition, "architecture": "sampled",
			"environment": environment, "extent": Vector2i(512,512), "workers": 1}):
			last_error = runtime.last_error
			_update_hud()
			return false
		_texture.texture = runtime.viewport.get_texture()
		runtime.set_view(Rect2i(0, 190, 512, 288))
		if kind == "crane" and not Experiments.prepare(runtime, "crane_load"):
			last_error = "Initial lifting load could not be placed."
			return false
		if kind == "excavator":
			for index: int in range(240): single_step({"brake": true, "outriggers": index == 120})
			if not last_error.is_empty(): return false
			var bucket: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
			var mouth: Vector2 = Equipment._pose(bucket) * Vector2(3,5)
			if not runtime.paint(Vector2i(mouth + Vector2(0,2)), 2, 6):
				last_error = "Initial cutting bank could not be authored."
				return false
		runtime.refresh_render(true)
		_scope.text = "Native cells + real Rapier machinery · conserved cargo · model units (not calibrated SI)"
	else:
		fixture = Fixture.new()
		var result: Error = fixture.setup(self, kind, {"fixed_base": kind != "ballast", "floor": true, "generation": get_instance_id()})
		if result != OK:
			last_error = fixture.fault
			_update_hud()
			return false
		_texture.texture = fixture.viewport.get_texture()
		_scope.text = "Isolated Rapier mechanism · " + ("free physical chassis and sliding weight" if kind == "ballast" else "fixed reaction frame, not a stability claim")
	_help.text = Controls.help(current) + "   ·   Space pause · R reset · . single step"
	_notice.text = "Cloud apparatus. Physical owner acceptance remains open."
	_update_hud()
	return true

func close_specimen() -> void:
	controls.clear()
	paused = true
	_demo_running = false
	if _texture != null: _texture.texture = null
	_grade_line = null
	if is_instance_valid(runtime):
		runtime.close()
		runtime.free()
	runtime = null
	if fixture != null: fixture.shutdown()
	fixture = null

func toggle_pause() -> void:
	controls.clear()
	_demo_running = false
	paused = not paused
	if is_instance_valid(runtime): runtime.set_paused(paused)
	_update_hud()

func single_step(command: Dictionary = {}) -> Dictionary:
	if not last_error.is_empty(): return {}
	var observed: Dictionary
	if is_instance_valid(runtime):
		var input: Dictionary = command.duplicate(true)
		input["aim"] = aim
		observed = runtime.step(input, true)
		if runtime.failed: last_error = runtime.last_error
		if not telemetry.record(float(observed.step_ms), float(observed.physics_ms), runtime._bodies, int(observed.equipment.joint_count) + int(observed.vehicle.get("joint_count",0))):
			last_error = "Nonfinite physical observation."
	else:
		if fixture == null: return {}
		var started: int = Time.get_ticks_usec()
		observed = fixture.step(command)
		if not fixture.fault.is_empty(): last_error = fixture.fault
		if not telemetry.record((Time.get_ticks_usec() - started) / 1000.0,
			fixture.bridge.last_step_time_ms(), fixture._bodies, int(observed.get("joint_count", 0))):
			last_error = "Nonfinite physical observation."
	if not last_error.is_empty():
		paused = true
		controls.clear()
	return observed

func _physics_process(_delta: float) -> void:
	if not paused:
		single_step(_demo_input() if _demo_running else controls.command(current))
		if _demo_running:
			_demo_tick += 1
			if _demo_tick >= 1080:
				_demo_running = false
				paused = true
				controls.clear()
				if is_instance_valid(runtime): runtime.set_paused(true)
				_notice.text = "Demo cycle completed. Inspect the load, cargo and stability measurements."

func _process(delta: float) -> void:
	_timer += delta
	_render_timer += delta
	if _render_timer >= 0.1:
		_render_timer = 0.0
		if is_instance_valid(runtime) and runtime.active(): runtime.refresh_render()
	if _timer >= 0.25:
		_timer = 0.0
		_update_hud()

func _update_hud() -> void:
	if _state == null: return
	_run.text = "Run  [Space]" if paused else "Pause  [Space]"
	_state.text = "REFUSED" if not last_error.is_empty() else "PAUSED" if paused else "OPERATING"
	var stats: Dictionary = telemetry.summary()
	var step_scope: String = "Coupled step" if is_instance_valid(runtime) else "Control + bridge"
	_metrics.text = "Steps  %d\nPeak bodies  %d    Peak joints  %d\nPeak reported contacts  %d\n\nPhysics p95  %.3f ms\nPhysics p99  %.3f ms\n%s p95  %.3f ms\n\nSleep transitions  %d\nWake transitions  %d" % [
		stats.total_steps, stats.max_bodies, stats.max_joints, stats.max_reported_contacts,
		stats.physics_p95_ms, stats.physics_p99_ms, step_scope, stats.step_p95_ms, stats.sleep_transitions, stats.wake_transitions]
	if not last_error.is_empty():
		_mechanics.text = last_error
		return
	if is_instance_valid(runtime) and runtime.active():
		var item: Dictionary = runtime.equipment.refresh_observation()
		var tether: Dictionary = item.tether
		var selection: String = "Actuators  none" if item.actuators.is_empty() else "Selected actuator  %d / %d" % [controls.selected_axis + 1,item.actuators.size()]
		var support: String = "not fitted" if item.outriggers.is_empty() else "deployed" if item.outriggers_deployed else "folded"
		var text_value: String = "%s\nBucket cells  %d\nCarried model mass  %.3f\nSupports  %s\nHook  %s\n\nTether  %s\nTension  %.2f\n" % [
			selection, int(item.bucket_cells), float(item.bucket_mass_estimate),
			support, "attached" if item.grapple_attached else "released",
			"attached" if tether.active else str(tether.get("reason", "released")), float(tether.get("tension", 0.0))]
		for actuator: Dictionary in item.actuators:
			text_value += "\n%s  %.1f° / %.1f°%s" % [actuator.name, rad_to_deg(float(actuator.angle)), rad_to_deg(float(actuator.target)), " LIMIT" if actuator.saturated else ""]
		var audit: Dictionary = item.get("excavation", {})
		text_value += "\n\nCollected  %d    Deposited  %d\nMaterial audit  %s" % [int(audit.get("removed",0)), int(audit.get("deposited",0)), "balanced" if audit.get("accounting_verified",false) else "unavailable"]
		if current in ["bulldozer", "engineering"]: text_value += "\nPush transfers  %d" % int(audit.get("pushed",0))
		_mechanics.text = text_value
	elif fixture != null:
		var item: Dictionary = fixture.observation()
		var angular: bool = current.begins_with("turret")
		_mechanics.text = "Target  %.2f %s\nMeasured  %.2f %s\n\nApplied %s  %.2f\nEffort cap  %.2f\nPulse impulse  %.2f\nActuator work  %.2f\n\nPayload  %s\nWeight  %s\nChassis tilt  %.1f°" % [
			rad_to_deg(float(item.target)) if angular else float(item.target), "°" if angular else "cells",
			rad_to_deg(float(item.get("angle",0.0))) if angular else float(item.get("extension",0.0)), "°" if angular else "cells",
			str(item.effort_kind), float(item.applied_effort), float(item.effort_cap), float(item.pulse_impulse), float(item.absolute_actuator_work),
			"attached" if item.attachment_active else "released", "jettisoned" if item.released else "retained", rad_to_deg(float(item.chassis_angle))]

func save_state() -> void:
	paused = true
	_demo_running = false
	controls.clear()
	if is_instance_valid(runtime):
		runtime.set_paused(true)
		_saved = runtime.capture_state()
	else:
		_saved = fixture.capture_state() if fixture != null else {}
	_notice.text = "State copied; live hooks and tethers release on reconstruction."
	_update_hud()

func reconstruct() -> bool:
	if _saved.is_empty():
		_notice.text = "Save a state before reconstructing it."
		return false
	paused = true
	_demo_running = false
	controls.clear()
	var ok: bool = false
	if is_instance_valid(runtime):
		ok = runtime.restore_state(_saved)
		if ok:
			_texture.texture = runtime.viewport.get_texture()
			_refresh_grade_marker()
		else: last_error = runtime.last_error
	else:
		var candidate = Fixture.new()
		if candidate.setup(self,current,{"fixed_base":current != "ballast","floor":true,"generation":get_instance_id()}) == OK:
			ok = candidate.restore_state(_saved)
		if ok:
			var retired: RefCounted = fixture
			fixture = candidate
			_texture.texture = fixture.viewport.get_texture()
			retired.shutdown()
		else: candidate.shutdown()
		if not ok: last_error = "Mechanism reconstruction refused."
	if ok: last_error = ""
	_notice.text = "Machinery state reconstructed. Live attachments released." if ok else "Reconstruction refused; current state retained."
	_update_hud()
	return ok

func set_grade(index: int) -> void:
	if not is_instance_valid(runtime) or current not in ["bulldozer", "engineering"]: return
	if index < 0 or index > 3: return
	if runtime.equipment.set_grade_profile(_grade_points(index), index > 0) != OK:
		_notice.text = "Grade profile refused."
		return
	_refresh_grade_marker()
	_notice.text = "Blade guidance enabled. Only matter near the physical blade can move." if index > 0 else "Free pushing enabled."

static func _grade_points(index: int) -> PackedVector2Array:
	if index == 2: return PackedVector2Array([Vector2(110,354), Vector2(420,348)])
	if index == 3: return PackedVector2Array([Vector2(110,355), Vector2(420,355)])
	return PackedVector2Array([Vector2(110,351), Vector2(420,351)])

func _refresh_grade_marker() -> void:
	if is_instance_valid(_grade_line): _grade_line.queue_free()
	_grade_line = null
	_grade.select(0)
	if not is_instance_valid(runtime) or not runtime.equipment.grade_enabled: return
	_grade.select(-1)
	_grade.text = "Custom profile"
	for index: int in range(1,4):
		if runtime.equipment._profile == _grade_points(index):
			_grade.select(index)
			break
	_grade_line = Line2D.new()
	_grade_line.width = 0.8
	_grade_line.default_color = Color("77d1b1")
	_grade_line.points = runtime.equipment._profile.duplicate()
	runtime.viewport.add_child(_grade_line)

func start_demo() -> void:
	if not open_specimen(current): return
	_demo_running = true
	_demo_tick = 0
	paused = false
	if is_instance_valid(runtime): runtime.set_paused(false)
	_notice.text = "Scripted mechanical cycle running; pause to take control."

func _demo_input() -> Dictionary:
	var t: int = _demo_tick
	if current == "crane":
		var result: Dictionary = Experiments.input_for("crane_load", t, runtime.observation())
		result.erase("brace")
		return result
	if current == "excavator":
		var axes := Vector3.ZERO
		if t >= 60 and t < 300:
			var target := Vector3(-1.35,1.50,-0.80)
			var actuators: Array = runtime.equipment.refresh_observation().actuators
			for index: int in range(mini(3,actuators.size())): axes[index] = clampf((target[index] - float(actuators[index].target)) / 0.02, -0.3, 0.3)
		return {"brake": true, "tool": t < 60, "equipment_axis": axes, "dump": t >= 300 and t < 660}
	if current in ["bulldozer", "engineering"]:
		return {"drive": 0.45 if t >= 120 and t < 620 else -0.25 if t >= 620 and t < 850 else 0.0,
			"tool": t >= 120 and t < 620, "brake": t < 120 or t >= 850,
			"equipment_axis": Vector3(-0.35,0,0) if t < 90 else Vector3.ZERO}
	if current == "recovery":
		aim = (Vector2(194,318) - Equipment._pose(runtime.vehicle.chassis_body()).origin).normalized()
		return {"winch": t == 120, "reel": 1.0 if t >= 120 and t < 720 else 0.0, "release": t == 900}
	return {"actuator": 0.45 if t < 300 else -0.35 if t < 650 else 0.0, "pump": t == 150, "unweight": t == 750, "kick": t == 900}

func _canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_instance_valid(runtime):
		var aspect: Vector2 = Vector2(runtime.viewport.size)
		var scale_value: float = minf(_texture.size.x / aspect.x, _texture.size.y / aspect.y)
		var picture_size: Vector2 = aspect * scale_value
		var offset: Vector2 = (_texture.size - picture_size) * 0.5
		var fraction: Vector2 = (event.position - offset) / picture_size
		if fraction.x < 0.0 or fraction.x > 1.0 or fraction.y < 0.0 or fraction.y > 1.0: return
		var target: Vector2 = Vector2(runtime.view.position) + fraction * Vector2(runtime.view.size)
		aim = (target - Equipment._pose(runtime.vehicle.chassis_body()).origin).normalized()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey: return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if event.pressed and not event.echo:
		match code:
			KEY_SPACE:
				toggle_pause()
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				open_specimen(current)
				get_viewport().set_input_as_handled()
				return
			KEY_PERIOD:
				single_step(controls.command(current))
				get_viewport().set_input_as_handled()
				return
	controls.key(code, event.pressed, event.echo)
	if code in Controls.KEYS: get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		controls.clear()
		_demo_running = false
		paused = true
		if is_instance_valid(runtime): runtime.set_paused(true)

func _exit_tree() -> void:
	close_specimen()
