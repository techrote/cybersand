extends Node2D
## Opt-in real World evaluator; all scene/server calls stay on the main owner.
const Session = preload("res://scripts/rapier_owned_session.gd")
const EXTENT := Vector2i(1024, 512)
const COUNTS: Array[int] = [1, 8, 32, 64, 256]
const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"

class ExitWitness extends Node:
	var report: Dictionary
	var previous_scene: WeakRef
	var space_id: int
	var frames: int = 0

	func _process(_delta: float) -> void:
		frames += 1
		if frames < 6: return
		var tree: SceneTree = get_tree()
		var scene: Node = tree.current_scene
		var failures: Array = report.failures
		if scene == null or scene.scene_file_path != "res://feature_launcher.tscn":
			failures.append("F2 launcher transition")
		if previous_scene.get_ref() != null:
			failures.append("old scene released")
		if tree.get_meta(LEASES_META, {}).has(space_id):
			failures.append("retired space lease released")
		report.ok = failures.is_empty()
		report.failures = failures
		report.scene_transition = "actual FeatureNavigation return_to_launcher"
		print("RAPIER_SYNTHESIS_WORKSHOP_SMOKE ", JSON.stringify(report))
		tree.quit(0 if report.ok else 1)
		set_process(false)

var _world: Object
var _viewport: SubViewport
var _session
var _bodies: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _pending_response := PackedFloat32Array()
var _pending_tick: int = -1
var _publication: Dictionary = {}
var _sequence: int = 0
var _count: int = 32
var _paused: bool = false
var _support: bool = true
var _remove_requested: bool = false
var _impulse_requested: bool = false
var _total_steps: int = 0
var _replacements: int = 0
var _stale_refusals: int = 0
var _transaction_us: int = 0
var _publication_us: int = 0
var _replacement_us: int = 0
var _failures: Array[String] = []
var _smoke: bool = false
var _smoke_finishing: bool = false
var _status: Label
var _notice: Label
var _pause_button: Button
var _sprite: Sprite2D
var _texture: ImageTexture
var _world_origin := Vector2(32, 212)
var _world_scale: float = 1.0

func _ready() -> void:
	_smoke = OS.get_cmdline_user_args().has("--rapier-synthesis-smoke")
	_make_ui()
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"RapierPhysicsServer2D"):
		_fail("Selected native and Rapier extensions must both be loaded")
		return
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.z_index = -1
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; render_mode unshaded; void fragment(){float m=round(texture(TEXTURE,UV).r*255.0); vec3 c=vec3(0.035,0.055,0.085); if(m==1.0)c=vec3(0.30,0.38,0.46); else if(m==2.0)c=vec3(0.91,0.69,0.29); else if(m>0.0)c=vec3(0.27,0.63,0.73); COLOR=vec4(c,1.0);}"
	var surface := ShaderMaterial.new()
	surface.shader = shader
	_sprite.material = surface
	add_child(_sprite)
	get_viewport().size_changed.connect(_layout_world)
	_layout_world()
	_replace_world()
	print("RAPIER_SYNTHESIS_WORKSHOP_READY ", JSON.stringify({"engine":Engine.get_version_info().string, "platform":OS.get_name(), "bodies":_count}))

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / PHYSICS OWNER"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "DRAFT / HOLD     Real cellular World + selected Rapier backend     F2 returns to launcher"
	subtitle.modulate = Color(0.65, 0.77, 0.87)
	column.add_child(subtitle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var picker := OptionButton.new()
	for count: int in COUNTS: picker.add_item("%d bodies" % count)
	picker.select(2)
	picker.item_selected.connect(func(index: int) -> void:
		_count = COUNTS[index]
		_replace_world())
	row.add_child(picker)
	_button(row, "Launch bodies", func() -> void: _impulse_requested = true)
	_pause_button = _button(row, "Pause", func() -> void:
		_paused = not _paused
		_pause_button.text = "Resume" if _paused else "Pause")
	_button(row, "Single step", func() -> void:
		_paused = true
		_pause_button.text = "Resume"
		_tick())
	_button(row, "Remove support", func() -> void: _remove_requested = true)
	_button(row, "Replace World", _replace_world)
	_button(row, "Return to launcher", func() -> void: get_node("/root/FeatureNavigation").return_to_launcher())
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 17)
	column.add_child(_status)
	_notice = Label.new()
	_notice.text = "Gold: native sand. Blue: rigid bodies. Terrain and materials come from the live native World."
	_notice.modulate = Color(0.65, 0.77, 0.87)
	column.add_child(_notice)

func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _layout_world() -> void:
	var size: Vector2 = get_viewport_rect().size
	_world_scale = maxf(0.1, minf((size.x - 64.0) / EXTENT.x, (size.y - 264.0) / EXTENT.y))
	_world_origin = Vector2((size.x - EXTENT.x * _world_scale) * 0.5, 212)
	if _sprite != null:
		_sprite.position = _world_origin
		_sprite.scale = Vector2.ONE * _world_scale
	queue_redraw()

func _replace_world() -> void:
	if not _failures.is_empty() or _sprite == null: return
	var start: int = Time.get_ticks_usec()
	var old_generation: int = _session.generation() if _session != null else 0
	_retire_world()
	_world = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not _world.diagnostic_reset({"workers":1, "extent":EXTENT}):
		_fail("Native World admission failed")
		return
	_world.simulation_window_enabled = false
	_world.diagnostic_fill_rect(Vector2i(0, 476), Vector2i(1024, 12), 1)
	_world.diagnostic_fill_rect(Vector2i(128, 370), Vector2i(768, 6), 1)
	_world.diagnostic_fill_rect(Vector2i(408, 252), Vector2i(176, 52), 2)
	_viewport = SubViewport.new()
	_viewport.world_2d = World2D.new()
	_viewport.size = Vector2i(2, 2)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	PhysicsServer2D.space_set_active(_viewport.world_2d.space, false)
	for index: int in range(_count):
		var body := RigidBody2D.new()
		body.position = Vector2(160 + (index % 32) * 22, 56 + (index / 32) * 22)
		body.mass = 1.0
		body.max_contacts_reported = 4
		var shape := RectangleShape2D.new()
		shape.size = Vector2(12, 12)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		_viewport.add_child(body)
		_bodies.append(body)
		_sizes.append(shape.size)
	_session = Session.new()
	if _session.initialize(_viewport.world_2d.space, _bodies, _sizes) != OK:
		_fail("Physics owner admission failed")
		return
	_session.rebuild_hard_surface_colliders_from_rectangles_chunked(_world.get_hard_surface_rectangles(), EXTENT.x, EXTENT.y)
	for index: int in range(_bodies.size()):
		_session.reset_body(index, _bodies[index].position, 0.0)
	_sequence = 0
	_support = true
	_remove_requested = false
	_impulse_requested = false
	_publication = _session.observe()
	if old_generation > 0:
		_replacements += 1
		var refusal: Dictionary = _session.submit_commands({"generation":old_generation, "sequence":1,
			"target_step":1, "commands":[{"kind":"impulse", "body_id":1, "impulse":Vector2(0, -40), "torque":0.0}]})
		if refusal.get("accepted", true) or refusal.get("reason", "") != "generation":
			_fail("Replacement accepted an old-generation command")
		else:
			_stale_refusals += 1
	_replacement_us = Time.get_ticks_usec() - start
	_publish_cells()
	_update_status()
	queue_redraw()

func _physics_process(_delta: float) -> void:
	if _smoke_finishing or not _failures.is_empty(): return
	if _smoke:
		if _total_steps == 30: _impulse_requested = true
		if _total_steps == 60: _remove_requested = true
		if _total_steps == 120: _replace_world()
		if _total_steps >= 240:
			_finish_smoke()
			return
	if not _paused: _tick()

func _tick() -> void:
	if _world == null or _session == null or not _failures.is_empty(): return
	var start: int = Time.get_ticks_usec()
	# Consume this World's completed response at its ordinary owner turn.
	if _pending_tick >= 0:
		_session.apply_cellular_results(_pending_tick, _pending_response)
		_pending_response = PackedFloat32Array()
		_pending_tick = -1
	if _remove_requested and _support:
		_world.diagnostic_fill_rect(Vector2i(128, 370), Vector2i(768, 6), 0)
		if not _session.queue_hard_surface_chunk_snapshot(_world.get_hard_surface_chunk_rectangles()):
			_fail("Terrain mutation admission failed")
			return
		_support = false
	_remove_requested = false
	_session.process_hard_surface_collider_budget(32, 0)
	if _session.pending_hard_surface_chunks() > 0:
		_update_status()
		return
	if _impulse_requested:
		var commands: Array = []
		for index: int in range(_count):
			commands.append({"kind":"impulse", "body_id":index + 1, "impulse":Vector2(24 if index % 2 == 0 else -24, -55), "torque":2.0})
		var admitted: Dictionary = _session.submit_commands({"generation":_session.generation(),
			"sequence":_sequence + 1, "target_step":_session.next_step(), "commands":commands})
		if not admitted.get("accepted", false):
			_fail("Command refused: " + str(admitted.get("reason")))
			return
		_sequence += 1
		_impulse_requested = false
	var receipt: Dictionary = _session.advance()
	if not receipt.get("accepted", false):
		_fail("Physics step refused: " + str(receipt.get("reason")))
		return
	_publication = _session.observe()
	_publication_us = int(receipt.get("publication_usec", 0))
	_world.prepare_rigid_body_coupling(_session.pack_body_states())
	if not _world.simulation_tick():
		_fail("Native simulation tick failed")
		return
	_pending_response = _world.rigid_body_results().duplicate()
	_pending_tick = int(_world.get_tick_index())
	_total_steps += 1
	_transaction_us = Time.get_ticks_usec() - start
	if _total_steps % 3 == 0: _publish_cells()
	_update_status()
	queue_redraw()

func _publish_cells() -> void:
	var bytes: PackedByteArray = _world.get_cells()
	if bytes.size() != EXTENT.x * EXTENT.y:
		_fail("Native render projection has wrong extent")
		return
	var image := Image.create_from_data(EXTENT.x, EXTENT.y, false, Image.FORMAT_R8, bytes)
	if _texture == null:
		_texture = ImageTexture.create_from_image(image)
		_sprite.texture = _texture
	else:
		_texture.update(image)

func _update_status() -> void:
	if _session == null: return
	_status.text = "Generation %d    Step %d    Bodies %d    Work %.2f ms    Publish %.2f ms    Replace %.2f ms    Late commands refused %d" % [
		_session.generation(), _session.manual_step_count(), _count, _transaction_us / 1000.0,
		_publication_us / 1000.0, _replacement_us / 1000.0, _stale_refusals]

func _draw() -> void:
	var values: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
	for offset: int in range(0, values.size(), Session.OBSERVATION_STRIDE):
		var position := Vector2(values[offset], values[offset + 1])
		var size := Vector2(values[offset + 7], values[offset + 8])
		draw_set_transform(_world_origin + position * _world_scale, values[offset + 2], Vector2.ONE * _world_scale)
		draw_rect(Rect2(-size * 0.5, size), Color(0.30, 0.72, 0.92) if values[offset + 9] == 0 else Color(0.45, 0.55, 0.65))
		draw_line(Vector2.ZERO, Vector2(size.x * 0.45, 0), Color(0.05, 0.13, 0.21), 1.0)
	draw_set_transform(Vector2.ZERO)

func _retire_world() -> void:
	_pending_response = PackedFloat32Array()
	_pending_tick = -1
	_publication = {}
	if _session != null:
		_session.shutdown()
		_session = null
	if is_instance_valid(_viewport): _viewport.free()
	_viewport = null
	_bodies.clear()
	_sizes = PackedVector2Array()
	_world = null

func _finish_smoke() -> void:
	_smoke_finishing = true
	var witness := ExitWitness.new()
	witness.previous_scene = weakref(self)
	witness.space_id = _viewport.world_2d.space.get_id()
	witness.report = {"schema":"cybersand-rapier-synthesis-workshop/v1", "ok":false,
		"engine":Engine.get_version_info().string, "platform":OS.get_name(), "steps":_total_steps,
		"replacements":_replacements, "stale_refusals":_stale_refusals, "failures":_failures.duplicate()}
	if _total_steps != 240 or _replacements != 1 or _stale_refusals != 1:
		witness.report.failures.append("smoke completed required transactions")
	get_tree().root.add_child(witness)
	get_node("/root/FeatureNavigation").return_to_launcher()

func _fail(message: String) -> void:
	_failures.append(message)
	if _notice != null: _notice.text = "STOPPED: " + message
	push_error(message)
	if _smoke:
		print("RAPIER_SYNTHESIS_WORKSHOP_SMOKE ", JSON.stringify({"ok":false, "failures":_failures}))
		get_tree().quit(1)

func _exit_tree() -> void:
	_retire_world()
