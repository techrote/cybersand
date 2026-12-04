extends Node2D

const Specimen = preload("res://scripts/mechanical_consumer_specimen.gd")
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"
const LABELS: Array[String] = ["Water + propulsor", "Virtual tracks", "Distributed flight forces", "Finite rotary equipment", "Native Sand boom", "Destructible Wood glider"]
const WORKERS: Array[int] = [1, 2, 4, 6]

class ExitWitness extends Node:
	var previous: WeakRef
	var report: Dictionary
	var frames: int = 0
	func _process(_delta: float) -> void:
		frames += 1
		if frames < 8:
			return
		var tree: SceneTree = get_tree()
		var failures: Array = report.failures
		report["checks"] = int(report.get("checks", 0)) + 3
		if previous.get_ref() != null:
			failures.append("old consumer scene released")
		if tree.current_scene == null or tree.current_scene.scene_file_path != "res://feature_launcher.tscn":
			failures.append("ordinary launcher return")
		if not (tree.get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty():
			failures.append("mechanical leases released after launcher return")
		report["ok"] = failures.is_empty()
		print("MECHANICAL_CONSUMER_WORKSHOP_SMOKE ", JSON.stringify(report))
		tree.quit(0 if report.ok else 1)
		set_process(false)

class Custody extends RefCounted:
	var specimen: RefCounted
	var owner_id: int
	var complete: bool = false
	var resources: Dictionary = {}
	func _init(value: RefCounted) -> void:
		specimen = value
		owner_id = value.get_instance_id()
	func retry() -> Dictionary:
		if specimen != null:
			var receipt: Dictionary = specimen.retire()
			resources = specimen.candidate.resources() if specimen.candidate != null else {}
			complete = receipt.get("complete", false)
			if complete:
				specimen = null
		return rows()
	func rows() -> Dictionary:
		return {"owner_id": owner_id, "complete": complete,
			"terrain_rids": int(resources.get("terrain_rids", 0)),
			"retained_worlds": int(resources.get("retained_worlds", 0)), "resources": resources,
			"scope": "consumer host and actual deferred semantic resource retirement"}

var _specimen: RefCounted
var _retirements: Array[RefCounted] = []
var _observation: Dictionary = {}
var _geometry: Array = []
var _captured: Dictionary = {}
var _mode: int = 0
var _workers: int = 1
var _paused: bool = false
var _faulted: bool = false
var _steps: int = 0
var _replacements: int = 0
var _status_clock: float = 0.0
var _diagnostics: bool = false
var _smoke_running: bool = false
var _picker: OptionButton
var _pause_button: Button
var _drive: HSlider
var _steer: HSlider
var _brake: CheckButton
var _erode_button: Button
var _sever_button: Button
var _status: Label
var _scope: Label
var _notice: Label
var _sprite: Sprite2D
var _texture: ImageTexture
var _center := Vector2(128, 128)
var _scale: float = 2.0
var _screen_center := Vector2.ZERO

func _ready() -> void:
	_make_ui()
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.z_index = -1
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; render_mode unshaded; void fragment(){float m=round(texture(TEXTURE,UV).r*255.0);vec3 c=vec3(0.035,0.055,0.085);if(m==1.0)c=vec3(0.30,0.38,0.46);else if(m==2.0)c=vec3(0.77,0.66,0.35);else if(m==3.0)c=vec3(0.15,0.46,0.70);else if(m>0.0)c=vec3(0.55,0.60,0.66);COLOR=vec4(c,1.0);}"
	var surface := ShaderMaterial.new()
	surface.shader = shader
	_sprite.material = surface
	add_child(_sprite)
	_start.call_deferred()

func _start() -> void:
	# The semantic host creates its private SubViewport under SceneTree.root.
	# Scene _ready runs while that parent is still admitting the scene itself.
	if _specimen == null:
		select_specimen(0)
	print("MECHANICAL_CONSUMER_WORKSHOP_READY ", JSON.stringify({"ok": not _faulted,
		"scene": scene_file_path, "engine": Engine.get_version_info().string,
		"platform": OS.get_name(), "display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method()}))
	if OS.get_cmdline_user_args().has("--mechanical-consumer-smoke"):
		_run_smoke.call_deferred()

func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side: String in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / MECHANICAL CONSUMERS"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "DRAFT / HOLD    W/S drive · A/D steer · Shift brake · P pause · N single step · R fresh world · F2 launcher"
	subtitle.modulate = Color(0.65, 0.77, 0.87)
	column.add_child(subtitle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	column.add_child(row)
	_picker = OptionButton.new()
	for label: String in LABELS:
		_picker.add_item(label)
	_picker.item_selected.connect(select_specimen)
	row.add_child(_picker)
	_pause_button = _button(row, "Pause", func() -> void: set_paused(not _paused))
	_button(row, "Single step", func() -> void: set_paused(true); step_once())
	_button(row, "Fresh world", func() -> void: select_specimen(_mode))
	_button(row, "Pause + capture", capture_state)
	_button(row, "Reconstruct", reconstruct)
	_button(row, "Physics Workshop", func() -> void: get_tree().change_scene_to_file("res://rapier_synthesis.tscn"))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)
	for text: String in ["Drive", "Steer"]:
		var label := Label.new()
		label.text = text
		controls.add_child(label)
		var slider := HSlider.new()
		slider.min_value = -1.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.custom_minimum_size.x = 150
		controls.add_child(slider)
		if text == "Drive":
			_drive = slider
		else:
			_steer = slider
	_brake = CheckButton.new()
	_brake.text = "Brake / brace"
	controls.add_child(_brake)
	_button(controls, "Neutral controls", neutral_controls)
	var workers := OptionButton.new()
	for count: int in WORKERS:
		workers.add_item("%d native workers" % count)
	workers.item_selected.connect(func(index: int) -> void:
		_workers = WORKERS[index]
		select_specimen(_mode))
	controls.add_child(workers)
	var diagnostics := CheckButton.new()
	diagnostics.text = "Timing"
	diagnostics.toggled.connect(func(enabled: bool) -> void: _diagnostics = enabled)
	controls.add_child(diagnostics)
	var damage_row := HBoxContainer.new()
	damage_row.add_theme_constant_override("separation", 12)
	column.add_child(damage_row)
	_erode_button = _button(damage_row, "Erode glider wing", func() -> void: damage_airframe("erode_wing"))
	_sever_button = _button(damage_row, "Sever glider tail", func() -> void: damage_airframe("sever_tail"))
	_status = Label.new()
	column.add_child(_status)
	_scope = Label.new()
	_scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scope.modulate = Color(0.66, 0.77, 0.86)
	column.add_child(_scope)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate = Color(0.94, 0.79, 0.46)
	column.add_child(_notice)

func select_specimen(index: int) -> bool:
	if index < 0 or index >= Specimen.FAMILIES.size():
		return false
	var replacement: RefCounted = Specimen.new()
	var prepared: Dictionary = replacement.initialize(get_tree(), Specimen.FAMILIES[index], _workers)
	if not prepared.get("ok", false):
		_retire(replacement)
		_fail(prepared)
		return false
	_retire(_specimen)
	_specimen = replacement
	_mode = index
	_picker.select(index)
	_captured.clear()
	_faulted = false
	_replacements += 1
	_steps = 0
	_drive.value = 0.2
	_steer.value = 0.0
	_brake.button_pressed = false
	_erode_button.disabled = index != 5
	_sever_button.disabled = index != 5
	_scope.text = _specimen.scope()
	_notice.text = "White cross: centre of mass. Green point: propulsor. Cyan arrows: delivered forces or contact impulses."
	if index == 0:
		_notice.text = "Pressure lift in zero gravity. Thrust stops when the green propulsor leaves actual Water. Reset to repeat the interaction."
	elif index == 4:
		_notice.text = "W lowers the boom into Sand; S lifts it; Shift brakes. Cyan arcs mark passive joint limits. Sand remains in the native World."
	elif index == 5:
		_drive.value = 0.0
		_notice.text = "One launch impulse, then native gravity and distributed aero. W flaps; S airbrake; A/D pitch. Erode removes four real Wood cells; sever admits the tail as a continuing fragment. Damage pauses the specimen."
	_observation = _specimen.snapshot()
	_geometry = _specimen.geometry()
	_publish_cells()
	_refresh_view()
	_refresh_status()
	return true

func set_paused(value: bool) -> void:
	_paused = value
	_pause_button.text = "Resume" if value else "Pause"
	if value and _specimen != null:
		_specimen.cancel_controls()

func neutral_controls() -> void:
	_drive.value = 0.0
	_steer.value = 0.0
	_brake.button_pressed = false
	if _specimen != null:
		_specimen.cancel_controls()

func _controls() -> Dictionary:
	var drive: float = _drive.value
	var steer: float = _steer.value
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): drive = 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): drive = -1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): steer = -1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): steer = 1.0
	return {"drive": drive, "steer": steer,
		"brake": _brake.button_pressed or Input.is_physical_key_pressed(KEY_SHIFT)}

func step_once() -> Dictionary:
	if _specimen == null or _faulted:
		return {"ok": false, "reason": "no_active_specimen"}
	var result: Dictionary = _specimen.turn(_controls())
	if not result.get("ok", false):
		_fail(result)
		return result
	_steps += 1
	var prior_revision: int = int(_observation.get("roster_revision", 0))
	_observation = _specimen.snapshot()
	if int(_observation.get("roster_revision", 0)) != prior_revision:
		_geometry = _specimen.geometry()
	_publish_cells()
	_refresh_view()
	return result

func damage_airframe(operation: String) -> Dictionary:
	set_paused(true)
	var result: Dictionary = _specimen.damage_airframe(operation)
	if result.get("ok", false):
		_observation = _specimen.snapshot()
		_geometry = _specimen.geometry()
		_notice.text = "Native edit removed %d Wood cells; %d active mechanical bodies. Resume or single-step to continue." % [result.removed, result.active_bodies]
		_publish_cells()
		_refresh_view()
		_refresh_status()
	else:
		_notice.text = "Material edit refused: " + str(result.get("reason", "unknown"))
	return result

func capture_state() -> Dictionary:
	set_paused(true)
	var captured: Dictionary = _specimen.capture_state()
	if captured.get("ok", false):
		_captured = captured.state.duplicate(true)
		_notice.text = "Captured supported mechanics and admitted actuator state. Reconstruct creates a fresh owner generation."
	else:
		_notice.text = "Capture is available for the three specimens without native material. Use Fresh world to restart native material specimens."
	return captured

func reconstruct() -> Dictionary:
	set_paused(true)
	if _captured.is_empty():
		return {"ok": false, "reason": "capture_required"}
	var result: Dictionary = _specimen.reconstruct(_captured)
	if result.get("ok", false):
		_observation = _specimen.snapshot()
		_geometry = _specimen.geometry()
		_notice.text = "Reconstructed the captured public state. Old-generation consumer tickets are retired; resume or single-step to continue."
		_refresh_view()
	else:
		_notice.text = "Reconstruction refused: " + str(result.get("reason", "unknown"))
	return result

func _physics_process(_delta: float) -> void:
	if not _paused:
		step_once()

func _process(delta: float) -> void:
	_retry_retirements()
	_status_clock += delta
	if _status_clock >= 0.25:
		_status_clock = 0.0
		_refresh_status()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_P: set_paused(not _paused)
		KEY_N: set_paused(true); step_once()
		KEY_R: select_specimen(_mode)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(_drive):
		neutral_controls()
		set_paused(true)

func _publish_cells() -> void:
	_sprite.visible = _specimen != null and _specimen.native != null
	if not _sprite.visible:
		return
	var bytes: PackedByteArray = _specimen.native.get_cells()
	if bytes.size() != Specimen.EXTENT.x * Specimen.EXTENT.y:
		_fail({"reason": "native_render_extent"})
		return
	var image := Image.create_from_data(Specimen.EXTENT.x, Specimen.EXTENT.y, false, Image.FORMAT_R8, bytes)
	if _texture == null:
		_texture = ImageTexture.create_from_image(image)
		_sprite.texture = _texture
	else:
		_texture.update(image)

func _refresh_view() -> void:
	var size: Vector2 = get_viewport_rect().size
	_scale = maxf(0.6, minf((size.y - 320.0) / 256.0, (size.x - 80.0) / 300.0))
	_screen_center = Vector2(size.x * 0.5, 290.0 + (size.y - 310.0) * 0.5)
	_center = Vector2(128, 128)
	if _mode in [1, 2] and _observation.get("states", PackedFloat64Array()).size() >= 10:
		_center = Vector2(_observation.states[0], _observation.states[1] - (0.0 if _mode == 2 else -8.0))
	_sprite.position = _point(Vector2.ZERO)
	_sprite.scale = Vector2.ONE * _scale
	queue_redraw()

func _point(world: Vector2) -> Vector2:
	return _screen_center + (world - _center) * _scale

func _arrow(origin: Vector2, force: Vector2, gain: float = 0.4) -> void:
	if force.length_squared() < 0.000001:
		return
	var delta: Vector2 = force * gain
	if delta.length() > 70.0:
		delta = delta.normalized() * 70.0
	var from: Vector2 = _point(origin)
	var end: Vector2 = from + delta
	var back: Vector2 = -delta.normalized() * 7.0
	draw_line(from, end, Color(0.25, 0.9, 0.92), 2.0, true)
	draw_line(end, end + back.rotated(0.5), Color(0.25, 0.9, 0.92), 2.0, true)
	draw_line(end, end + back.rotated(-0.5), Color(0.25, 0.9, 0.92), 2.0, true)

func _draw() -> void:
	if _observation.is_empty() or _geometry.is_empty():
		return
	if _mode != 0:
		for index: int in range(-9, 10):
			var x: float = floorf(_center.x / 16.0) * 16.0 + index * 16.0
			var y: float = floorf(_center.y / 16.0) * 16.0 + index * 16.0
			draw_line(_point(Vector2(x, _center.y - 128)), _point(Vector2(x, _center.y + 128)), Color(0.10, 0.16, 0.22), 1.0)
			draw_line(_point(Vector2(_center.x - 144, y)), _point(Vector2(_center.x + 144, y)), Color(0.10, 0.16, 0.22), 1.0)
	var states: PackedFloat64Array = _observation.states
	var ids: PackedInt64Array = _observation.body_ids
	var poses: Dictionary = {}
	for index: int in range(ids.size()):
		var at: int = index * 10
		var pose := Transform2D(states[at + 2], Vector2(states[at], states[at + 1]))
		poses[ids[index]] = pose
		var description: Dictionary = _geometry[index]
		var colour := Color(0.93, 0.52, 0.23) if not description.static else Color(0.39, 0.48, 0.57)
		if _mode == 2: colour = Color(0.79, 0.83, 0.91)
		if states[at + 9] == 1.0 and not description.static: colour = colour.darkened(0.35)
		for shape: Dictionary in description.shapes:
			if shape.disabled or shape.kind != "rectangle":
				continue
			var polygon := PackedVector2Array()
			for sign: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				polygon.append(_point(pose * (Transform2D(shape.pose) * (Vector2(shape.data) * sign * 0.5))))
			draw_colored_polygon(polygon, colour)
			polygon.append(polygon[0])
			draw_polyline(polygon, colour.lightened(0.25), 1.0, true)
		var com: Vector2 = _point(pose * Vector2(description.com))
		draw_line(com - Vector2(4, 0), com + Vector2(4, 0), Color.WHITE, 1.5)
		draw_line(com - Vector2(0, 4), com + Vector2(0, 4), Color.WHITE, 1.5)
	var plan: Dictionary = _specimen.last.get("plan", {})
	if _mode == 0 and poses.has(101):
		var propulsor: Vector2 = Transform2D(poses[101]) * Vector2(_specimen.definition.propulsor_mount)
		draw_circle(_point(propulsor), 4.0, Color(0.3, 0.95, 0.57))
		_arrow(propulsor, plan.get("control_force", Vector2.ZERO))
	elif _mode == 1:
		for contact: Dictionary in plan.get("contacts", []):
			draw_circle(_point(contact.point), 3.0, Color(0.3, 0.95, 0.57))
			_arrow(contact.point, contact.impulse, 70.0)
	elif _mode == 2 and poses.has(101):
		for force: Dictionary in plan.get("model", {}).get("forces", []):
			_arrow(Transform2D(poses[101]).origin + Vector2(force.offset), force.force, 2.0)
	elif _mode == 3:
		draw_arc(_point(Vector2(128, 128)), 34.0 * _scale, -0.85, 0.85, 32, Color(0.3, 0.75, 0.9), 2.0, true)
	elif _mode == 4:
		draw_arc(_point(Vector2(84, 136)), 67.0 * _scale, -0.65, 0.85, 32, Color(0.3, 0.75, 0.9), 2.0, true)
		draw_circle(_point(Vector2(84, 136)), 4.0, Color(0.3, 0.95, 0.57))
		if poses.has(202):
			for action: Dictionary in _specimen.last.get("native_action", {}).get("bodies", []):
				if action.get("id") == 2 and action.has("impulse"):
					_arrow(Transform2D(poses[202]).origin, action.impulse, 12.0)
	elif _mode == 5:
		for body: Dictionary in plan.get("bodies", []):
			if poses.has(body.id):
				for force: Dictionary in body.model.get("forces", []):
					_arrow(Transform2D(poses[body.id]).origin + Vector2(force.offset), force.force, 0.005)

func _refresh_status() -> void:
	if _specimen == null or _observation.is_empty():
		return
	var asleep: int = 0
	for index: int in range(_geometry.size()):
		if not _geometry[index].static:
			asleep += int(_observation.states[index * 10 + 9] == 1.0)
	var last: Dictionary = _specimen.last
	var native_tick: int = int(last.get("native_tick", -1))
	_status.text = "%s   Mechanical steps %d   Native ticks %s   Time %.2f s   Sleeping %d   Generation %d   Worlds %d" % [
		"Paused" if _paused else "Running", _observation.step, str(native_tick) if native_tick >= 0 else "—",
		_specimen.elapsed, asleep, _observation.generation, _replacements]
	if _mode == 0:
		_status.text += "   Propulsor %s" % ("wet" if last.get("plan", {}).get("wetness", 0.0) > 0.0 else "dry")
	elif _mode == 4:
		var contacts: int = 0
		var displaced: int = 0
		var unresolved: int = 0
		for row: Dictionary in last.get("native_contact", []):
			contacts += int(row.get("contacts", 0))
			displaced += int(row.get("displaced", 0))
			unresolved += int(row.get("unresolved", 0))
		_status.text += "   Native contacts %d   Displaced %d   Unresolved %d" % [contacts, displaced, unresolved]
	elif _mode == 5:
		_status.text += "   Bodies %d   Wood removed %d   Segments/interval %d   Terrain responses %d" % [
			_observation.body_ids.size(), last.get("erased_cells", 0), last.get("segment_count", 4), last.get("terrain_response_observations", 0)]
	if _diagnostics:
		var cost: Dictionary = last.get("consumer_cost", {})
		if _mode == 5:
			_status.text += "\nCombined material/force/solver turn %d µs · last consumer sample/queue %d/%d µs" % [
				last.get("turn_usec", 0), cost.get("sample_usec", 0), cost.get("deliver_usec", 0)]
		else:
			_status.text += "\nLast turn %d µs · native %d µs · mechanics %d µs · consumer sample/queue %d/%d µs" % [
				last.get("turn_usec", 0), last.get("native_usec", 0), last.get("mechanical_usec", 0),
				cost.get("sample_usec", 0), cost.get("deliver_usec", 0)]

func _fail(receipt: Dictionary) -> void:
	_faulted = true
	set_paused(true)
	_notice.text = "Stopped at a refused boundary: " + str(receipt.get("reason", "unknown")) + ". Use Fresh world to recover."
	push_error("MECHANICAL_CONSUMER_WORKSHOP " + str(receipt))

func _retire(value: RefCounted) -> void:
	if value == null:
		return
	var custody := Custody.new(value)
	if not custody.retry().complete:
		_retirements.append(custody)

func _retry_retirements() -> void:
	for index: int in range(_retirements.size() - 1, -1, -1):
		if _retirements[index].retry().complete:
			_retirements.remove_at(index)

func _exit_tree() -> void:
	_retire(_specimen)
	_specimen = null
	_retry_retirements()
	if not _retirements.is_empty():
		var custody: Array = get_tree().get_meta(RETIREMENT_META, [])
		custody.append_array(_retirements)
		get_tree().set_meta(RETIREMENT_META, custody)
		_retirements.clear()

func _run_smoke() -> void:
	if _smoke_running:
		return
	_smoke_running = true
	get_tree().root.size = Vector2i(1920, 1080)
	set_paused(true)
	var failures: Array[String] = []
	var checks: int = 1
	if _faulted or _specimen == null:
		failures.append("ordinary initial scene admission")
	var rows: Array[Dictionary] = []
	var bounds: Array[Dictionary] = []
	var captures: Array[Dictionary] = []
	for mode: int in range(Specimen.FAMILIES.size()):
		checks += 1
		if not select_specimen(mode):
			failures.append("select " + Specimen.FAMILIES[mode])
			continue
		_drive.value = 0.0 if mode == 5 else (0.8 if Specimen.FAMILIES[mode] == "sand_boom" else 0.35)
		for step: int in range(600 if mode == 5 else (240 if Specimen.FAMILIES[mode] == "sand_boom" else 30)):
			if mode == 5 and step in [60, 90, 120]:
				checks += 1
				var changed: Dictionary = damage_airframe("sever_tail" if step == 120 else "erode_wing")
				if not changed.get("ok", false):
					failures.append("native glider damage sequence")
			checks += 1
			if not step_once().get("ok", false):
				failures.append("step " + Specimen.FAMILIES[mode])
				break
		if _specimen.native == null:
			checks += 2
			if not capture_state().get("ok", false) or not reconstruct().get("ok", false):
				failures.append("capture/reconstruct " + Specimen.FAMILIES[mode])
			if not step_once().get("ok", false):
				failures.append("continue " + Specimen.FAMILIES[mode])
		else:
			checks += 1
			if capture_state().get("ok", true):
				failures.append("native capture scope " + Specimen.FAMILIES[mode])
		_refresh_status()
		_refresh_view()
		await get_tree().process_frame
		for node: Node in find_children("*", "Control", true, false):
			if (not node is BaseButton and not node is Range) or not node.is_visible_in_tree():
				continue
			var rect: Rect2 = node.get_global_rect()
			checks += 1
			var fits: bool = rect.position.x >= 0.0 and rect.position.y >= 0.0 \
				and rect.end.x <= 1920.0 and rect.end.y <= 1080.0
			if not fits:
				failures.append("owner viewport control " + str(node.name))
			bounds.append({"family": Specimen.FAMILIES[mode], "control": str(node.name),
				"rectangle": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "fits": fits})
		var capture: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
		if not capture.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(capture)
			var path: String = capture.path_join("mechanical-consumer-%s.png" % Specimen.FAMILIES[mode])
			var image: Image = get_tree().root.get_texture().get_image()
			checks += 1
			var captured: bool = image != null and image.save_png(path) == OK
			if not captured:
				failures.append("actual rendered consumer capture " + Specimen.FAMILIES[mode])
			captures.append({"family": Specimen.FAMILIES[mode], "path": path, "saved": captured,
				"width": image.get_width() if image != null else 0, "height": image.get_height() if image != null else 0})
		rows.append({"family": Specimen.FAMILIES[mode], "generation": _observation.generation,
			"mechanical_steps": _observation.step, "native_tick": _specimen.last.get("native_tick", -1),
			"state": Array(_observation.states)})
		await get_tree().process_frame
	for workers: int in WORKERS:
		checks += 1
		_workers = workers
		if not select_specimen(0) or not step_once().get("ok", false):
			failures.append("native worker replacement %d" % workers)
		await get_tree().process_frame
	neutral_controls()
	var witness := ExitWitness.new()
	witness.previous = weakref(self)
	witness.report = {"checks": checks, "failures": failures, "measurements": rows, "control_bounds": bounds, "captures": captures,
		"world_replacements": _replacements, "native_worker_choices": WORKERS,
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scene": scene_file_path, "executable_path": OS.get_executable_path(),
		"project_path": ProjectSettings.globalize_path("res://"), "platform": OS.get_name(), "display": DisplayServer.get_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"scope": "actual consumer scene controls, reconstruction, worker replacement and ordinary launcher return"}
	get_tree().root.add_child(witness)
	get_tree().change_scene_to_file("res://feature_launcher.tscn")
