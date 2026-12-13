extends Node2D
## Opt-in real World evaluator; all scene/server calls stay on the main owner.
const Session = preload("res://scripts/rapier_owned_session.gd")
const ActorSession = preload("res://scripts/physical_actor_session.gd")
const EXTENT := Vector2i(1024, 512)
const COUNTS: Array[int] = [1, 2, 3, 6, 8, 12, 32, 64, 128, 256]
const WORKERS: Array[int] = [1, 2, 4, 6]
const SPECIMENS: Dictionary = {
	"bodies": {"label":"Bodies + sand", "count":32, "goal":"Watch coherent bodies meet native sand. Try 32, then 256 bodies; launch, pause and single-step."},
	"terrain": {"label":"Terrain removal", "count":2, "goal":"Remove the left support. The left body should fall; the right body should remain supported."},
	"fragments": {"label":"Coherent fragments", "count":64, "goal":"Let the fragment pile settle, then launch it. Look for persistent jitter, tunnelling or lost bodies."},
	"mechanism": {"label":"Articulated mechanism", "count":8, "goal":"Eight pinned links hang from a fixed anchor. Look for stretching or broken constraint behavior."},
	"vehicle": {"label":"Vehicle proxy", "count":3, "goal":"A hull and two pinned wheels move across native terrain. Check wheel attachment and smooth movement."},
	"breakup": {"label":"Breakup proxy", "count":8, "goal":"Release the eight real pins. Detached bodies should keep their motion and collide with terrain."},
	"water": {"label":"Body in Water", "count":1, "goal":"Watch a rotating body displace Water in a closed basin. Record the motion, fluid contact and exact Water quantity."}
}
const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"
const RETIREMENT_META: StringName = &"_cybersand_physics_retirement_custody_v1"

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
var _pending_sample_serial: int = -1
var _native_response_outcome: Dictionary = {}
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
var _observation_us: int = 0
var _native_step_us: int = 0
var _native_exchange_us: int = 0
var _diagnostics_us: int = 0
var _diagnostics_enabled: bool = false
var _last_status_usec: int = 0
var _rate_started_usec: int = 0
var _rate_started_step: int = 0
var _native_ticks_per_second: float = 0.0
var _replacement_us: int = 0
var _failures: Array[String] = []
var _smoke: bool = false
var _smoke_finishing: bool = false
var _status: Label
var _notice: Label
var _pause_button: Button
var _sprite: Sprite2D
var _texture: ImageTexture
var _specimen: String = "bodies"
var _joints: Array[RID] = []
var _joint_anchors: Array[Dictionary] = []
var _static_anchor: RID
var _break_requested: bool = false
var _sleep_request: int = -1
var _joint_error_max: float = 0.0
var _joint_points := PackedVector2Array()
var _command_latency_us: int = 0
var _joint_error: float = 0.0
var _step_samples: Array[int] = []
var _frame_samples: Array[int] = []
var _previous_frame_usec: int = 0
var _sleeping_count: int = 0
var _contacts: int = 0
var _case_observations: Dictionary = {}
var _package_identity: Dictionary = {}
var _case_picker: OptionButton
var _count_picker: OptionButton
var _notes: LineEdit
var _metrics: Label
var _world_origin := Vector2(32, 280)
var _world_scale: float = 1.0
var _native_workers: int = 1
var _query_status: Dictionary = {}
var _capture_status: Dictionary = {}
var _retirements: Array[RefCounted] = []
var _water_statistics: Dictionary = {}

func _ready() -> void:
	_retry_retirements()
	_smoke = OS.get_cmdline_user_args().has("--rapier-synthesis-smoke")
	_load_package_identity()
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
	print("RAPIER_SYNTHESIS_WORKSHOP_READY ", JSON.stringify({"ok":_failures.is_empty() and _session != null and _session.is_initialized(), "engine":Engine.get_version_info().string, "platform":OS.get_name(), "bodies":_count,
		"executable_path":OS.get_executable_path(), "project_path":ProjectSettings.globalize_path("res://"),
		"scene":scene_file_path, "scene_path":scene_file_path, "display":DisplayServer.get_name(), "renderer":RenderingServer.get_current_rendering_method()}))

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	for side: String in ["left", "right"]: margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 20)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	margin.add_child(column)
	var title := Label.new()
	title.text = "CYBERSAND / PHYSICS WORKSHOP"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "DRAFT / HOLD    Native matter · rigid bodies · reconstruction    F2 returns to launcher"
	subtitle.modulate = Color(0.65, 0.77, 0.87)
	column.add_child(subtitle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	_case_picker = OptionButton.new()
	for key: String in SPECIMENS: _case_picker.add_item(SPECIMENS[key].label)
	_case_picker.item_selected.connect(func(index: int) -> void: select_specimen(SPECIMENS.keys()[index]))
	row.add_child(_case_picker)
	_count_picker = OptionButton.new()
	for count: int in COUNTS: _count_picker.add_item("%d bodies" % count)
	_count_picker.select(COUNTS.find(_count))
	_count_picker.item_selected.connect(func(index: int) -> void:
		_count = COUNTS[index]
		_replace_world())
	row.add_child(_count_picker)
	_button(row, "Launch bodies", func() -> void: _impulse_requested = true)
	_pause_button = _button(row, "Pause", func() -> void:
		_paused = not _paused
		_pause_button.text = "Resume" if _paused else "Pause")
	_button(row, "Single step", func() -> void:
		_paused = true
		_pause_button.text = "Resume"
		_tick())
	_button(row, "Replace World", _replace_world)
	_button(row, "Return to launcher", func() -> void: get_node("/root/FeatureNavigation").return_to_launcher())
	var observations := HBoxContainer.new()
	observations.add_theme_constant_override("separation", 10)
	column.add_child(observations)
	_button(observations, "Remove support", request_support_removal)
	_button(observations, "Release joints", request_breakup)
	_button(observations, "Sleep", func() -> void: request_sleep(true))
	_button(observations, "Wake", func() -> void: request_sleep(false))
	_button(observations, "Record PASS", func() -> void: _record_from_ui("PASS"))
	_button(observations, "Record FAIL", func() -> void: _record_from_ui("FAIL"))
	_notes = LineEdit.new()
	_notes.placeholder_text = "Observation / reproduction note (optional)"
	_notes.max_length = 4096
	_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	observations.add_child(_notes)
	_button(observations, "Open reports", func() -> void:
		var directory: String = ProjectSettings.globalize_path("user://rapier-synthesis-evaluation")
		DirAccess.make_dir_recursive_absolute(directory)
		OS.shell_open(directory))
	var diagnostics := HBoxContainer.new()
	diagnostics.add_theme_constant_override("separation", 10)
	column.add_child(diagnostics)
	var workers := OptionButton.new()
	for count: int in WORKERS: workers.add_item("%d native workers" % count)
	workers.item_selected.connect(func(index: int) -> void:
		_native_workers = WORKERS[index]
		_replace_world())
	diagnostics.add_child(workers)
	_button(diagnostics, "Query current bodies", query_current_bodies)
	_button(diagnostics, "Capture frontier", inspect_capture_frontier)
	_button(diagnostics, "Reconstruction bench", func() -> void: get_tree().change_scene_to_file("res://rapier_continuity.tscn"))
	_button(diagnostics, "Collision bench", func() -> void: get_tree().change_scene_to_file("res://rapier_collision_bench.tscn"))
	_button(diagnostics, "Ordinary Workbench", func() -> void:
		get_tree().set_meta("cybersand_feature", "shared_workbench")
		get_tree().change_scene_to_file("res://main.tscn"))
	var live := CheckButton.new()
	live.text = "Live diagnostics"
	live.toggled.connect(func(enabled: bool) -> void:
		_diagnostics_enabled = enabled
		_metrics.visible = enabled
		_update_status(true))
	diagnostics.add_child(live)
	var consumers := HBoxContainer.new()
	consumers.add_theme_constant_override("separation", 10)
	column.add_child(consumers)
	_button(consumers, "Vehicle mechanics", func() -> void: get_tree().change_scene_to_file("res://mechanical_consumer_workshop.tscn"))
	_button(consumers, "Destructible matter + segments", func() -> void: get_tree().change_scene_to_file("res://object_shard_workshop.tscn"))
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 16)
	column.add_child(_status)
	_metrics = Label.new()
	_metrics.add_theme_font_size_override("font_size", 14)
	_metrics.modulate = Color(0.65, 0.77, 0.87)
	_metrics.visible = _diagnostics_enabled
	column.add_child(_metrics)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.modulate = Color(0.85, 0.79, 0.57)
	column.add_child(_notice)

func _button(row: HBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _layout_world() -> void:
	var size: Vector2 = get_viewport_rect().size
	var extent: Vector2i = _extent()
	_world_scale = maxf(0.1, minf((size.x - 64.0) / extent.x, (size.y - 426.0) / extent.y))
	_world_origin = Vector2((size.x - extent.x * _world_scale) * 0.5, 362)
	if _sprite != null:
		_sprite.position = _world_origin
		_sprite.scale = Vector2.ONE * _world_scale
	queue_redraw()

func _extent() -> Vector2i:
	return Vector2i(128,128) if _specimen == "water" else EXTENT

func select_specimen(key: String) -> bool:
	if not SPECIMENS.has(key) or not _failures.is_empty(): return false
	_specimen = key
	_count = int(SPECIMENS[key].count)
	_count_picker.select(COUNTS.find(_count))
	_count_picker.disabled = key not in ["bodies", "fragments"]
	_case_picker.select(SPECIMENS.keys().find(key))
	_notes.clear()
	_replace_world()
	return _session != null and _session.is_initialized() and _failures.is_empty()

func request_support_removal() -> bool:
	if not _support or _specimen not in ["bodies", "terrain"]: return false
	_remove_requested = true
	return true

func request_sleep(sleeping: bool) -> bool:
	if _session == null or not _failures.is_empty(): return false
	_sleep_request = 1 if sleeping else 0
	return true

func request_breakup() -> bool:
	if _specimen != "breakup" or _joints.is_empty(): return false
	_break_requested = true
	return true

func _replace_world() -> void:
	if not _failures.is_empty() or _sprite == null: return
	var start: int = Time.get_ticks_usec()
	var old_generation: int = _session.generation() if _session != null else 0
	_retire_world()
	_world = ClassDB.instantiate(&"CyberNativeCellWorld")
	var extent: Vector2i = _extent()
	if not _world.diagnostic_reset({"workers":_native_workers, "extent":extent}):
		_fail("Native World admission failed")
		return
	_world.simulation_window_enabled = false
	_water_statistics = {}
	if _specimen == "water":
		_world.diagnostic_fill_rect(Vector2i(8,8),Vector2i(1,83),1)
		_world.diagnostic_fill_rect(Vector2i(87,8),Vector2i(1,83),1)
		_world.diagnostic_fill_rect(Vector2i(8,90),Vector2i(80,1),1)
		_world.diagnostic_fill_rect(Vector2i(9,55),Vector2i(78,35),3)
		_water_statistics = {"initial_water_integer":int(_world.water_experiment_observation(Vector2i.ZERO,extent).water_integer),
			"native_contact_reports":0,"absolute_native_impulse":0.0,"displaced_cells":0,"unresolved_cells":0}
	else:
		var floor_y: int = 400 if _specimen == "vehicle" else 476
		_world.diagnostic_fill_rect(Vector2i(0, floor_y), Vector2i(1024, 12), 1)
	_support = _specimen in ["bodies", "terrain"]
	if _specimen == "bodies":
		_world.diagnostic_fill_rect(Vector2i(128, 370), Vector2i(768, 6), 1)
		_world.diagnostic_fill_rect(Vector2i(408, 252), Vector2i(176, 52), 2)
	elif _specimen == "terrain":
		for x: int in [396, 428]:
			_world.diagnostic_fill_rect(Vector2i(x, 310), Vector2i(8, 4), 1)
	_viewport = SubViewport.new()
	_viewport.world_2d = World2D.new()
	_viewport.size = Vector2i(2, 2)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	PhysicsServer2D.space_set_active(_viewport.world_2d.space, false)
	for index: int in range(_count): _make_body(index)
	_session = Session.new()
	if _session.initialize(_viewport.world_2d.space, _bodies, _sizes) != OK:
		_fail("Physics owner admission failed")
		return
	_session.rebuild_hard_surface_colliders_from_rectangles_chunked(_world.get_hard_surface_rectangles(), extent.x, extent.y)
	for index: int in range(_bodies.size()): _session.reset_body(index, _bodies[index].position, _bodies[index].rotation)
	if _specimen in ["mechanism", "breakup"]:
		_static_anchor = PhysicsServer2D.body_create()
		PhysicsServer2D.body_set_mode(_static_anchor, PhysicsServer2D.BODY_MODE_STATIC)
		PhysicsServer2D.body_set_space(_static_anchor, _viewport.world_2d.space)
		PhysicsServer2D.body_set_state(_static_anchor, PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0, Vector2(396, 100)))
		for index: int in range(_count):
			_pin(index, index - 1, Vector2(396 + index * 8, 100), Vector2(-4, 0), Vector2.ZERO if index == 0 else Vector2(4, 0))
	elif _specimen == "vehicle":
		for index: int in range(1, 3):
			_pin(index, 0, _bodies[index].position, Vector2.ZERO, _bodies[index].position - _bodies[0].position)
	_sequence = 0
	_remove_requested = false
	_impulse_requested = false
	_break_requested = false
	_sleep_request = -1
	_joint_error = 0.0
	_joint_error_max = 0.0
	_joint_points.clear()
	_sleeping_count = 0
	_contacts = 0
	_command_latency_us = 0
	_query_status = {}
	_capture_status = {}
	_step_samples.clear()
	_frame_samples.clear()
	_previous_frame_usec = 0
	_last_status_usec = 0
	_rate_started_usec = Time.get_ticks_usec()
	_rate_started_step = _total_steps
	_native_ticks_per_second = 0.0
	_publication = _session.observe()
	if old_generation > 0:
		_replacements += 1
		var refusal: Dictionary = _session.submit_commands({"generation":old_generation, "sequence":1,
			"target_step":1, "commands":[{"kind":"impulse", "body_id":1, "impulse":Vector2(0, -40), "torque":0.0}]})
		if refusal.get("accepted", true) or refusal.get("reason", "") != "generation":
			_fail("Replacement accepted an old-generation command")
		else: _stale_refusals += 1
	_replacement_us = Time.get_ticks_usec() - start
	_notice.text = str(SPECIMENS[_specimen].goal) + " Record PASS after at least 180 steps; FAIL is available immediately."
	_publish_cells()
	_layout_world()
	_update_status()
	queue_redraw()

func _make_body(index: int) -> void:
	var body := RigidBody2D.new()
	var dimensions := Vector2(12, 12)
	body.position = Vector2(160 + (index % 32) * 22, 56 + (index / 32) * 22)
	if _specimen == "terrain":
		dimensions = Vector2(6, 6)
		body.position = Vector2(400 + index * 32, 280)
	elif _specimen == "fragments":
		body.position = Vector2(376 + (index % 16) * 15, 460 - (index / 16) * 15)
	elif _specimen in ["mechanism", "breakup"]:
		dimensions = Vector2(6, 6)
		body.position = Vector2(400 + index * 8, 100)
		body.collision_mask = 0
	elif _specimen == "vehicle":
		dimensions = Vector2(30, 8) if index == 0 else Vector2(8, 8)
		body.position = Vector2(400, 380) if index == 0 else Vector2(390 + (index - 1) * 20, 387)
	elif _specimen == "water":
		dimensions = Vector2(8,14)
		body.position = Vector2(48,52)
		body.rotation = 0.23
		body.gravity_scale = 0.094
	body.mass = 2.0 if _specimen == "vehicle" and index == 0 else 1.0
	body.max_contacts_reported = 8
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	if _specimen == "water":
		body.linear_damp = 0.15
		body.angular_damp = 0.35
	var collision := CollisionShape2D.new()
	if _specimen == "vehicle" and index > 0:
		var circle := CircleShape2D.new()
		circle.radius = 4.0
		collision.shape = circle
	else:
		var rectangle := RectangleShape2D.new()
		rectangle.size = dimensions
		collision.shape = rectangle
	body.add_child(collision)
	_viewport.add_child(body)
	_bodies.append(body)
	_sizes.append(dimensions)

func _pin(first_slot: int, second_slot: int, point: Vector2, a: Vector2, b: Vector2) -> void:
	var first: RID = _bodies[first_slot].get_rid()
	var second: RID = _static_anchor if second_slot < 0 else _bodies[second_slot].get_rid()
	var joint: RID = PhysicsServer2D.joint_create()
	PhysicsServer2D.joint_make_pin(joint, point, first, second)
	PhysicsServer2D.joint_disable_collisions_between_bodies(joint, true)
	_joints.append(joint)
	_joint_anchors.append({"first":first, "second":second, "a":a, "b":b})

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

func _process(_delta: float) -> void:
	_retry_retirements()
	var now: int = Time.get_ticks_usec()
	if _previous_frame_usec > 0:
		_frame_samples.append(now - _previous_frame_usec)
		if _frame_samples.size() > 360: _frame_samples.pop_front()
	_previous_frame_usec = now
	_update_status()

func _tick() -> void:
	if _world == null or _session == null or not _failures.is_empty(): return
	var start: int = Time.get_ticks_usec()
	if _remove_requested and _support:
		if _specimen == "terrain":
			_world.diagnostic_fill_rect(Vector2i(396, 310), Vector2i(8, 4), 0)
		else:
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
	var preflight: Dictionary = _session.can_advance()
	if not preflight.get("accepted", false):
		_fail("Owner preflight refused: " + str(preflight.get("reason")))
		return
	# Retain completed native effects across terrain/owner admission holds.
	if _pending_tick >= 0:
		var refusal: String = _pending_response_refusal()
		if not refusal.is_empty():
			_native_response_outcome = {"accepted":false,"reason":refusal,"tick":_pending_tick,"phase":"preflight"}
			_fail("Native response refused: " + refusal)
			return
		var affected: int = _session.apply_cellular_results(_pending_tick, _pending_response)
		var stale: int = _session.last_stale_results_rejected()
		_native_response_outcome = {"accepted":stale==0,"validated_rows":_count,"affected_bodies":affected,
			"stale_rejections":stale,"tick":_pending_tick,"phase":"applied" if stale==0 else "quarantined",
			"count_scope":"affected bodies have a nonzero applied correction or impulse; valid zero-effect rows are consumed"}
		if stale>0:
			_fail("Native response quarantined after stale sample refusal")
			return
		_pending_response = PackedFloat32Array()
		_pending_tick = -1
		_pending_sample_serial = -1
	if _break_requested:
		_release_joints()
		for body: RigidBody2D in _bodies:
			body.collision_mask = 1
			PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
		_break_requested = false
	var commands: Array = []
	if _specimen == "water" and _session.manual_step_count() == 0:
		commands.append({"kind":"velocity","body_id":1,"linear":Vector2(3,12),"angular":0.35})
	if _sleep_request >= 0:
		for index: int in range(_count):
			commands.append({"kind":"sleep", "body_id":index + 1, "sleeping":_sleep_request == 1})
		_sleep_request = -1
	if _impulse_requested:
		for index: int in range(_count):
			commands.append({"kind":"impulse", "body_id":index + 1, "impulse":Vector2(24 if index % 2 == 0 else -24, -55), "torque":2.0})
		_impulse_requested = false
	# A deliberately simple force proxy, not a wheel motor/vehicle programme.
	if _specimen == "vehicle":
		var state: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
		if state.size() >= Session.OBSERVATION_STRIDE:
			commands.append({"kind":"impulse", "body_id":1, "impulse":Vector2(clampf((30.0 - state[3]) * 0.05, -2.0, 2.0), 0), "torque":0.0})
	if not commands.is_empty():
		var admitted: Dictionary = _session.submit_commands({"generation":_session.generation(),
			"sequence":_sequence + 1, "target_step":_session.next_step(), "commands":commands})
		if not admitted.get("accepted", false):
			_fail("Command refused: " + str(admitted.get("reason")))
			return
		_sequence += 1
	var receipt: Dictionary = _session.advance()
	if not receipt.get("accepted", false):
		_fail("Physics step refused: " + str(receipt.get("reason")))
		return
	var observe_started: int = Time.get_ticks_usec()
	_publication = _session.observe()
	_observation_us = Time.get_ticks_usec() - observe_started
	_publication_us = int(receipt.get("publication_usec", 0)) + _observation_us
	_command_latency_us = int(receipt.get("command_latency_usec", 0))
	var exchange_started: int = Time.get_ticks_usec()
	var packed: PackedFloat32Array = _session.pack_body_states()
	_pending_sample_serial = int(packed[CyberRigidBodyCoupling.INPUT_SAMPLE_SERIAL])
	_world.prepare_rigid_body_coupling(packed)
	_native_exchange_us = Time.get_ticks_usec() - exchange_started
	var native_started: int = Time.get_ticks_usec()
	if not _world.simulation_tick():
		_fail("Native simulation tick failed")
		return
	_native_step_us = Time.get_ticks_usec() - native_started
	exchange_started = Time.get_ticks_usec()
	_pending_response = _world.rigid_body_results().duplicate()
	_native_exchange_us += Time.get_ticks_usec() - exchange_started
	_pending_tick = int(_world.get_tick_index())
	_total_steps += 1
	var received_refusal: String = _pending_response_refusal()
	if not received_refusal.is_empty():
		_native_response_outcome = {"accepted":false,"reason":received_refusal,"tick":_pending_tick,
			"phase":"received","completed_turn":true}
		_fail("Completed native response refused: " + received_refusal)
		return
	if _specimen == "water":
		for offset: int in range(0,_pending_response.size(),CyberRigidBodyCoupling.RESULT_STRIDE):
			_water_statistics.native_contact_reports += int(_pending_response[offset+CyberRigidBodyCoupling.RESULT_CONTACT_COUNT])
			_water_statistics.absolute_native_impulse += absf(_pending_response[offset+CyberRigidBodyCoupling.RESULT_IMPULSE_X])+absf(_pending_response[offset+CyberRigidBodyCoupling.RESULT_IMPULSE_Y])
			_water_statistics.displaced_cells += int(_pending_response[offset+CyberRigidBodyCoupling.RESULT_DISPLACED_COUNT])
			_water_statistics.unresolved_cells += int(_pending_response[offset+CyberRigidBodyCoupling.RESULT_UNRESOLVED_COUNT])
	if int(_publication.get("generation", -1)) != _session.generation() or int(_publication.get("step", -1)) != _pending_tick:
		_fail("Physics/native publication identity diverged")
		return
	var values: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
	if values.size() != _count * Session.OBSERVATION_STRIDE:
		_fail("Publication body count changed")
		return
	for value: float in values:
		if not is_finite(value):
			_fail("Non-finite physics observation")
			return
	var diagnostic_started: int = Time.get_ticks_usec()
	_observe_diagnostics()
	_diagnostics_us = Time.get_ticks_usec() - diagnostic_started
	_transaction_us = Time.get_ticks_usec() - start
	_step_samples.append(_transaction_us)
	if _step_samples.size() > 360: _step_samples.pop_front()
	if _total_steps % 3 == 0: _publish_cells()
	_update_status()
	queue_redraw()

func _pending_response_refusal() -> String:
	if _pending_tick != int(_world.get_tick_index()) or _pending_tick != _session.manual_step_count(): return "completed_frontier"
	if _native_response_outcome.get("accepted",false) and int(_native_response_outcome.get("tick",-1))==_pending_tick: return "already_consumed"
	if _pending_response.size() != _count*CyberRigidBodyCoupling.RESULT_STRIDE: return "row_count"
	for value: float in _pending_response:
		if not is_finite(value): return "nonfinite"
	for index: int in range(_count):
		var offset: int = index*CyberRigidBodyCoupling.RESULT_STRIDE
		if _pending_response[offset+CyberRigidBodyCoupling.RESULT_BODY_ID] != float(index+1): return "body_identity"
		if _pending_response[offset+CyberRigidBodyCoupling.RESULT_SAMPLE_SERIAL] != float(_pending_sample_serial): return "sample_identity"
	return ""

func _observe_diagnostics() -> void:
	_sleeping_count = 0
	_contacts = 0
	var values: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
	for offset: int in range(0, values.size(), Session.OBSERVATION_STRIDE):
		if values[offset + 9] != 0.0: _sleeping_count += 1
	if _diagnostics_enabled:
		for body: RigidBody2D in _bodies:
			var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
			if direct != null: _contacts += direct.get_contact_count()
	_joint_error = 0.0
	_joint_points.clear()
	for entry: Dictionary in _joint_anchors:
		var first: Transform2D = PhysicsServer2D.body_get_state(entry.first, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var second: Transform2D = PhysicsServer2D.body_get_state(entry.second, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var a: Vector2 = first * Vector2(entry.a)
		var b: Vector2 = second * Vector2(entry.b)
		_joint_points.append(a)
		_joint_points.append(b)
		_joint_error = maxf(_joint_error, a.distance_to(b))
	_joint_error_max = maxf(_joint_error_max, _joint_error)

func _release_joints() -> void:
	for joint: RID in _joints:
		if joint.is_valid(): PhysicsServer2D.free_rid(joint)
	_joints.clear()
	_joint_anchors.clear()
	_joint_points.clear()
	_joint_error = 0.0

func _publish_cells() -> void:
	var bytes: PackedByteArray = _world.get_cells()
	var extent: Vector2i = _extent()
	if bytes.size() != extent.x * extent.y:
		_fail("Native render projection has wrong extent")
		return
	var image := Image.create_from_data(extent.x, extent.y, false, Image.FORMAT_R8, bytes)
	if _texture == null or _texture.get_size() != Vector2(extent):
		_texture = ImageTexture.create_from_image(image)
		_sprite.texture = _texture
	else:
		_texture.update(image)

func _sample_tails(samples: Array[int]) -> Dictionary:
	if samples.is_empty(): return {"p50":0, "p95":0, "p99":0, "max":0}
	var sorted: Array[int] = samples.duplicate()
	sorted.sort()
	var result: Dictionary = {"max":sorted[-1]}
	for pair: Array in [["p50",0.5], ["p95",0.95], ["p99",0.99]]:
		result[pair[0]] = sorted[clampi(int(ceil(float(pair[1]) * sorted.size())) - 1, 0, sorted.size() - 1)]
	return result

func _timing_status() -> Dictionary:
	# One sort per bounded window, only when displayed or explicitly recorded.
	var step: Dictionary = _sample_tails(_step_samples)
	var frame: Dictionary = _sample_tails(_frame_samples)
	return {"window":360, "step_samples":_step_samples.size(), "frame_samples":_frame_samples.size(),
		"coupled_step_p50_us":step.p50, "coupled_step_p95_us":step.p95,
		"coupled_step_p99_us":step.p99, "coupled_step_max_us":step.max,
		"frame_p95_us":frame.p95, "frame_p99_us":frame.p99, "frame_max_us":frame.max,
		"rapier_step_us":int(_session.last_step_time_ms()*1000.0) if _session != null else 0,
		"query_flush_us":int(_session.last_flush_time_ms()*1000.0) if _session != null else 0,
		"observation_us":_observation_us, "publication_us":_publication_us,
		"native_step_us":_native_step_us, "native_exchange_us":_native_exchange_us,
		"diagnostics_us":_diagnostics_us, "native_ticks_per_second":_native_ticks_per_second,
		"graphical_fps":Engine.get_frames_per_second(), "contact_diagnostics_enabled":_diagnostics_enabled,
		"scope":"step includes owner, observation, native and diagnostics; excludes cell texture refresh/render. Frame is wall time between process callbacks.",
		"publication_scope":"completed snapshot capture plus actual observation flatten/copy; not display latency",
		"rate_scope":"completed native ticks per elapsed wall second, independent of graphical FPS; paused intervals count as zero progression"}

func query_current_bodies() -> void:
	if _session == null or _viewport == null: return
	var before: int = _session.manual_step_count()
	var started: int = Time.get_ticks_usec()
	var misses: Array[int] = []
	var count: int = mini(_bodies.size(), 32)
	for index: int in range(count):
		var body: RigidBody2D = _bodies[index]
		var query := PhysicsPointQueryParameters2D.new()
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		query.position = pose.origin
		var found: bool = false
		for hit: Dictionary in _viewport.world_2d.direct_space_state.intersect_point(query, 4096):
			if hit.get("rid") == body.get_rid(): found = true
		if not found: misses.append(index + 1)
	_query_status = {"sampled_bodies":count, "missed_ids":misses, "elapsed_usec":Time.get_ticks_usec()-started,
		"manual_step_unchanged":before == _session.manual_step_count(), "scope":"point query at current body origin; at most 32 bodies"}
	_notice.text = "Current-position queries: %d / %d bodies found, %.3f ms; physical step unchanged: %s" % [
		count-misses.size(),count,float(_query_status.elapsed_usec)/1000.0,str(_query_status.manual_step_unchanged)]
	if not _query_status.manual_step_unchanged: _fail("Query advanced physical time")

func inspect_capture_frontier() -> void:
	if _session == null or _world == null: return
	_capture_status = _session.capture_frontier({"generation":_session.generation(),
		"physics_step":_session.manual_step_count(), "native_tick":int(_world.get_tick_index()),
		"native_pending":false, "response_pending":_pending_tick >= 0,
		"material_pending":_remove_requested, "replacing":false})
	_notice.text = "Capture frontier: " + str(_capture_status.get("reason", "unknown")) + ". Coupled native responses must be represented; use the separate mechanical bench for supported reconstruction."

func evaluation_status() -> Dictionary:
	var values: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
	var ids: PackedInt64Array = _publication.get("body_ids", PackedInt64Array())
	var bodies: Array[Dictionary] = []
	for offset: int in range(0, values.size(), Session.OBSERVATION_STRIDE):
		bodies.append({"id":ids[offset / Session.OBSERVATION_STRIDE], "x":values[offset], "y":values[offset + 1],
			"angle":values[offset + 2], "vx":values[offset + 3], "vy":values[offset + 4],
			"angular_velocity":values[offset + 5], "mass":values[offset + 6], "sleeping":values[offset + 9] != 0.0})
	return {"schema":"cybersand-physics-evaluator-state/v1", "specimen":_specimen,
		"generation":_session.generation() if _session != null else 0,
		"physics_steps":_session.manual_step_count() if _session != null else 0,
		"native_tick":int(_world.get_tick_index()) if _world != null else 0,
		"body_count":_bodies.size(), "joint_count":_joints.size(), "support_present":_support,
		"terrain_pending":_session.pending_hard_surface_chunks() if _session != null else 0,
		"bodies":bodies, "publication":_publication.duplicate(true), "failures":_failures.duplicate(),
		"sleeping_bodies":_sleeping_count, "active_bodies":_count-_sleeping_count,
		"contacts":_contacts, "contact_scope":"optional sum capped at 8 per body; not unique contacts; zero when diagnostics disabled",
		"joint_error_px":_joint_error, "joint_error_max_px":_joint_error_max,
		"command_sequence":_sequence, "command_latency_us":_command_latency_us,
		"publication_us":_publication_us, "replacement_us":_replacement_us,
		"replacements":_replacements, "stale_refusals":_stale_refusals,
		"main_thread_owner":OS.get_thread_caller_id() == OS.get_main_thread_id(),
		"native_workers":int(_world.get_worker_threads()) if _world != null else 0, "worker_relationship":"independent native and Rapier pools",
		"query_diagnostics":_query_status.duplicate(true), "capture_frontier":_capture_status.duplicate(true),
		"retirements":retirement_rows(),
		"command_status":_session.command_status() if _session != null else {},
		"paused":_paused, "total_steps":_total_steps,
		"timing":_timing_status(),
		"recent_timings":{"step_us":_step_samples.duplicate(), "frame_interval_us":_frame_samples.duplicate()},
		"observation_statistics":_session.observation_statistics() if _session != null else {},
		"water_interaction":water_interaction_status(),
		"native_response":_native_response_outcome.duplicate(true),
		"observations":_case_observations.duplicate(true)}

func water_interaction_status() -> Dictionary:
	if _specimen != "water" or _world == null: return {}
	var result: Dictionary = _water_statistics.duplicate(true)
	result.water_integer = int(_world.water_experiment_observation(Vector2i.ZERO,_extent()).water_integer)
	result.quantity_preserved = result.water_integer == result.initial_water_integer
	result.scope = "Current default Water policy; observed contact, displacement and native response. No equilibrium or reciprocal-energy claim."
	return result

func _load_package_identity() -> void:
	var executable: String = OS.get_executable_path()
	_package_identity = {"source_commit":"development-unpackaged", "manifest_present":false,
		"executable_path":executable, "project_path":ProjectSettings.globalize_path("res://")}
	var manifest_path: String = executable.get_base_dir().path_join("physics-package.json")
	if not FileAccess.file_exists(manifest_path): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if typeof(parsed) != TYPE_DICTIONARY: return
	var manifest: Dictionary = parsed
	_package_identity.source_commit = str(manifest.get("source_commit", "unknown"))
	_package_identity.manifest_present = true
	_package_identity.manifest_sha256 = FileAccess.get_sha256(manifest_path)
	_package_identity.manifest_path = manifest_path
	# The generated launcher independently verifies the sealed manifest/files.
	# Merely reading a manifest here does not assert launcher verification.
	_package_identity.verification_scope = "identity read by scene; verification evidence belongs to generated launcher"

func record_observation(verdict: String, note: String, output_dir: String = "") -> Dictionary:
	if verdict not in ["PASS", "FAIL"]:
		return {"ok":false, "accepted":false, "reason":"verdict must be PASS or FAIL"}
	if note.length() > 4096:
		return {"ok":false, "accepted":false, "reason":"note exceeds 4096 characters"}
	var state: Dictionary = evaluation_status()
	if verdict == "PASS":
		for custody: Dictionary in state.retirements:
			if not custody.get("complete", false):
				return {"ok":false, "accepted":false, "reason":"Prior resource retirement remains pending"}
		if not _failures.is_empty() or int(state.physics_steps) < 180:
			return {"ok":false, "accepted":false, "reason":"PASS requires 180 completed steps and no diagnostic failure"}
		if _specimen == "terrain" and _support:
			return {"ok":false, "accepted":false, "reason":"Remove the left support before recording this case"}
		if _specimen == "breakup" and not _joints.is_empty():
			return {"ok":false, "accepted":false, "reason":"Release joints before recording breakup"}
	var directory: String = output_dir if not output_dir.is_empty() else "user://rapier-synthesis-evaluation"
	directory = ProjectSettings.globalize_path(directory)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return {"ok":false, "accepted":false, "reason":"Cannot create observation directory: " + directory}
	var stamp: String = Time.get_datetime_string_from_system(true).replace(":", "-")
	var path: String = directory.path_join("%s-%s-%s-%d.json" % [stamp, _specimen, verdict.to_lower(), Time.get_ticks_usec()])
	var report: Dictionary = {"schema":"cybersand-physics-owner-observation/v1", "verdict":verdict, "note":note,
		"recorded_utc":Time.get_datetime_string_from_system(true), "package":_package_identity.duplicate(true),
		"runtime":{"engine":Engine.get_version_info().string, "os":OS.get_name(), "os_version":OS.get_version(),
			"processor":OS.get_processor_name(), "logical_processors":OS.get_processor_count(),
			"renderer":RenderingServer.get_current_rendering_method(), "video_adapter":RenderingServer.get_video_adapter_name(),
			"display":DisplayServer.get_name(), "viewport_width":int(get_viewport_rect().size.x), "viewport_height":int(get_viewport_rect().size.y)},
		"evaluation":state, "owner_physical_acceptance":false,
		"scope":"One declared observation, not automatic hardware acceptance or promotion. Review all specimens, replacement, F2 and process exit."}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"ok":false, "accepted":false, "reason":"Cannot write observation: " + path}
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.flush()
	var error: Error = file.get_error()
	file.close()
	if error != OK:
		return {"ok":false, "accepted":false, "reason":"Observation write failed: " + error_string(error)}
	_case_observations[_specimen] = {"verdict":verdict, "path":path, "generation":state.generation,
		"physics_steps":state.physics_steps, "body_count":state.body_count}
	return {"ok":true, "accepted":true, "path":path, "verdict":verdict}

func _record_from_ui(verdict: String) -> void:
	var result: Dictionary = record_observation(verdict, _notes.text)
	_notice.text = ("Saved " + verdict + ": " + str(result.path)) if result.get("ok", false) else str(result.get("reason", "Observation failed"))
	if result.get("ok",false): preload("res://scripts/export_path_actions.gd").show_for(_notice,str(result.path))
	_update_status()

func _update_status(force: bool = false) -> void:
	if _session == null: return
	var now: int = Time.get_ticks_usec()
	if not force and _last_status_usec > 0 and now-_last_status_usec < 250000: return
	_last_status_usec = now
	if _rate_started_usec > 0 and now-_rate_started_usec >= 250000:
		_native_ticks_per_second = float(_total_steps-_rate_started_step)*1000000.0/float(now-_rate_started_usec)
		_rate_started_step = _total_steps
		_rate_started_usec = now
	_status.text = "Generation %d    Physics / native ticks %d / %d    Bodies %d    Joints %d    Terrain queue %d    Late commands refused %d    %.1f native ticks/s    %d FPS" % [
		_session.generation(), _session.manual_step_count(), int(_world.get_tick_index()), _count, _joints.size(),
		_session.pending_hard_surface_chunks(), _stale_refusals, _native_ticks_per_second, Engine.get_frames_per_second()]
	if _specimen == "water":
		var water: Dictionary = water_interaction_status()
		_status.text += "\nWater quantity %d / %d    Native contact reports %d    Displaced / unresolved cells %d / %d" % [
			water.water_integer,water.initial_water_integer,water.native_contact_reports,water.displaced_cells,water.unresolved_cells]
	if not _diagnostics_enabled: return
	var timing: Dictionary = _timing_status()
	_metrics.text = "Step p50 / p95 / p99 / max %.2f / %.2f / %.2f / %.2f ms    Rapier %.2f ms    Native %.2f ms    Observe %.2f ms    Flush %.2f ms\nNative workers %d    Active / sleeping %d / %d    Contact reports %d (cap 8/body)    Pin error / max %.3f / %.3f px    Records %d / %d" % [
		timing.coupled_step_p50_us/1000.0, timing.coupled_step_p95_us/1000.0,
		timing.coupled_step_p99_us/1000.0, timing.coupled_step_max_us/1000.0,
		timing.rapier_step_us/1000.0, _native_step_us/1000.0, _observation_us/1000.0, timing.query_flush_us/1000.0,
		int(_world.get_worker_threads()), _count-_sleeping_count, _sleeping_count, _contacts,
		_joint_error, _joint_error_max, _case_observations.size(), SPECIMENS.size()]

func _draw_cohort(values: PackedFloat64Array, origin: Vector2, zoom: float) -> void:
	for offset: int in range(0, values.size(), Session.OBSERVATION_STRIDE):
		var position := Vector2(values[offset], values[offset + 1])
		var size := Vector2(values[offset + 7], values[offset + 8])
		draw_set_transform(origin + position * zoom, values[offset + 2], Vector2.ONE * zoom)
		var color := Color(0.30, 0.72, 0.92) if values[offset + 9] == 0 else Color(0.45, 0.55, 0.65)
		if _specimen == "vehicle" and offset > 0:
			draw_circle(Vector2.ZERO, size.x * 0.5, color)
		else:
			draw_rect(Rect2(-size * 0.5, size), color)
		draw_line(Vector2.ZERO, Vector2(size.x * 0.45, 0), Color(0.05, 0.13, 0.21), 1.0)
	draw_set_transform(Vector2.ZERO)
	for index: int in range(0, _joint_points.size(), 2):
		var a: Vector2 = origin + _joint_points[index] * zoom
		var b: Vector2 = origin + _joint_points[index + 1] * zoom
		draw_line(a, b, Color(1.0, 0.75, 0.25), 1.5)
		draw_circle(a, 2.0, Color(1.0, 0.75, 0.25))

func _draw() -> void:
	var values: PackedFloat64Array = _publication.get("states", PackedFloat64Array())
	_draw_cohort(values, _world_origin, _world_scale)
	if _specimen in ["mechanism", "vehicle", "breakup"] and not values.is_empty():
		var bounds := Rect2(Vector2(values[0], values[1]), Vector2.ZERO)
		for offset: int in range(0, values.size(), Session.OBSERVATION_STRIDE):
			bounds = bounds.expand(Vector2(values[offset], values[offset + 1]))
		bounds = bounds.grow(12.0)
		var inset := Rect2(Vector2(get_viewport_rect().size.x - 440, _world_origin.y + 20), Vector2(400, 220))
		draw_rect(inset, Color(0.055, 0.08, 0.12))
		draw_rect(inset, Color(0.25, 0.38, 0.48), false, 1.0)
		draw_string(ThemeDB.fallback_font, inset.position + Vector2(12, 24), "COHORT DETAIL / detached observation", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.8, 0.9))
		var zoom: float = minf(5.0, minf(370.0 / bounds.size.x, 165.0 / bounds.size.y))
		var center: Vector2 = inset.position + Vector2(200, 125)
		_draw_cohort(values, center - bounds.get_center() * zoom, zoom)

func _retire_world() -> void:
	_pending_response = PackedFloat32Array()
	_pending_tick = -1
	_pending_sample_serial = -1
	_native_response_outcome = {}
	_publication = {}
	_release_joints()
	if _static_anchor.is_valid(): PhysicsServer2D.free_rid(_static_anchor)
	_static_anchor = RID()
	if _session != null:
		var custody := ActorSession.RetirementCustody.new(_session,
			_viewport.world_2d if is_instance_valid(_viewport) else null)
		if not custody.retry().get("complete", false): _retirements.append(custody)
		_session = null
	if is_instance_valid(_viewport): _viewport.free()
	_viewport = null
	_bodies.clear()
	_sizes = PackedVector2Array()
	_world = null

func _retry_retirements() -> void:
	# The same value custody protocol is consumed by ordinary Main. Retrying
	# closes old resources only; it never changes a successor space or steps it.
	var tree: SceneTree = get_tree()
	if tree.has_meta(RETIREMENT_META):
		for custody: RefCounted in tree.get_meta(RETIREMENT_META):
			if not _retirements.has(custody): _retirements.append(custody)
		tree.remove_meta(RETIREMENT_META)
	var pending: Array[RefCounted] = []
	for custody: RefCounted in _retirements:
		if not custody.retry().get("complete", false): pending.append(custody)
	_retirements = pending

func retirement_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for custody: RefCounted in _retirements: result.append(custody.rows())
	return result

func _handoff_retirements() -> void:
	_retry_retirements()
	if _retirements.is_empty(): return
	get_tree().set_meta(RETIREMENT_META, _retirements.duplicate())
	# A scene handoff is not final process retirement. Keep exact pending rows
	# visible and owned for the next Main/workshop, including failed cleanup.
	print("RAPIER_EVALUATOR_RETIREMENT_HANDOFF ", JSON.stringify(retirement_rows()))
	_retirements.clear()

func _finish_smoke() -> void:
	_smoke_finishing = true
	var witness := ExitWitness.new()
	witness.previous_scene = weakref(self)
	witness.space_id = _viewport.world_2d.space.get_id()
	witness.report = {"schema":"cybersand-rapier-synthesis-workshop/v1", "ok":false,
		"engine":Engine.get_version_info().string, "platform":OS.get_name(), "steps":_total_steps,
		"executable_path":OS.get_executable_path(), "project_path":ProjectSettings.globalize_path("res://"),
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
	_handoff_retirements()
