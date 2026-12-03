extends Control
## Experimental private-space owner. No native World or production save data.
## Fluid2D is dynamically admitted; absence of the extension is a hard refusal.
const SERVER := &"RapierPhysicsServer2D"
const RADIUS_SETTING := "physics/rapier/fluid/fluid_particle_radius_2d"
const DT := 1.0 / 60.0
const SIZE := Vector2i(1024, 640)
const MAX_PARTICLES := 8192
const MAX_BODIES := 128
const SCENES := ["Liquid sandbox", "Released dam", "Floating bodies", "Waterwheel", "Viscosity bench"]
const PRESETS := ["Water-like", "Heavy (density x2)", "Viscous XSPH", "Cohesive AKINCI"]
var container: SubViewportContainer
var viewport: SubViewport
var board: Node2D
var fluid: Node2D
var mesh: MultiMesh
var space := RID()
var bodies: Array[Dictionary] = []
var wheel: RigidBody2D
var points := PackedVector2Array()
var radius: float = 6.0
var old_radius: Variant
var owns_setting := false
var running := false
var fault := ""
var generation := 0
var steps := 0
var external_created := 0
var external_removed := 0
var pending_remove := 0
var expected_count := 0
var refused := 0
var last_step_us := 0
var last_observe_us := 0
var last_render_us := 0
var cap := 2048
var selected_scene := 0
var selected_preset := 0
var action := 0
var faucet := false
var emitter_position := Vector2(180, 65)
var emission_rate := 24.0
var emitter_velocity := 160.0
var emission_credit := 0.0
var status: Label
var message: Label
var pause_button: Button
var probe_count := -1
var probe_wheel := false
var probe_graphical := false

func _ready() -> void:
	set_physics_process(false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--salva-probe="):
			probe_count = int(arg.get_slice("=", 1))
		elif arg == "--salva-wheel":
			probe_wheel = true
		elif arg == "--salva-graphical":
			probe_graphical = true
	_build_ui()
	if not ClassDB.class_exists(SERVER) or not ClassDB.class_exists(&"Fluid2D") \
			or not ClassDB.class_has_method(SERVER, &"space_step") \
			or not ClassDB.class_has_method(SERVER, &"space_flush_queries") \
			or str(ProjectSettings.get_setting("physics/2d/physics_engine", "")) != "Rapier2D":
		_fail("Selected Rapier/Fluid2D interface unavailable")
		if probe_count >= 0:
			get_tree().quit(2)
		return
	for method in [&"get_points", &"get_velocities", &"add_points_and_velocities", &"delete_points"]:
		if not ClassDB.class_has_method(&"Fluid2D", method):
			_fail("Fluid2D missing " + str(method))
			if probe_count >= 0:
				get_tree().quit(2)
			return
	# Only this explicit scene changes the process-local radius, before creating
	# the private World2D. Never edit project.godot or change an existing space.
	old_radius = ProjectSettings.get_setting(RADIUS_SETTING, null)
	ProjectSettings.set_setting(RADIUS_SETTING, radius)
	owns_setting = true
	if probe_count >= 0:
		_run_probe.call_deferred()
	else:
		_reset()
		set_physics_process(true)

func _exit_tree() -> void:
	if owns_setting:
		ProjectSettings.set_setting(RADIUS_SETTING, old_radius)

func _build_ui() -> void:
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE)
	add_child(layout)
	var heading := Label.new()
	heading.text = "SALVA FLOW  /  EXPERIMENTAL PRIVATE SPACE  /  F2: launcher"
	layout.add_child(heading)
	var row := HBoxContainer.new()
	layout.add_child(row)
	var controls := VBoxContainer.new()
	controls.custom_minimum_size.x = 270
	row.add_child(controls)
	_add_label(controls, "Environment (reset)")
	_options(controls, SCENES, func(i: int):
		selected_scene = i
		_reset())
	_add_label(controls, "Fluid preset (reset)")
	_options(controls, PRESETS, func(i: int):
		selected_preset = i
		_reset())
	pause_button = _button(controls, "Resume", _toggle_running)
	_button(controls, "Single step (paused)", _single_step)
	_button(controls, "Reset / discard external liquid", _reset)
	_add_label(controls, "Click action")
	_options(controls, ["Paint liquid", "Erase liquid (next step)", "Place movable box", "Place static obstacle", "Move faucet"], func(i: int): action = i)
	var toggle := CheckButton.new()
	toggle.text = "Continuous external faucet"
	controls.add_child(toggle)
	toggle.toggled.connect(func(on: bool): faucet = on)
	_add_label(controls, "Particles per second")
	_spin(controls, 1, 60, emission_rate, func(v: float): emission_rate = v)
	_add_label(controls, "Emission speed (px/s)")
	_spin(controls, 0, 600, emitter_velocity, func(v: float): emitter_velocity = v)
	_add_label(controls, "Particle cap (never deletes)")
	_spin(controls, 64, MAX_PARTICLES, cap, func(v: float): cap = int(v))
	_button(controls, "Clear liquid (next step)", _clear_liquid)
	_button(controls, "Return to ordinary launcher", func(): get_tree().change_scene_to_file.call_deferred("res://feature_launcher.tscn"))
	status = Label.new()
	controls.add_child(status)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 260
	controls.add_child(message)
	container = SubViewportContainer.new()
	container.custom_minimum_size = Vector2(SIZE)
	container.stretch = false
	container.mouse_filter = Control.MOUSE_FILTER_STOP
	container.gui_input.connect(_author_input)
	row.add_child(container)
	_add_label(layout, "Blue = authoritative particle readback. Ochre = bodies. Liquid is externally created/removed, not native Water. No saving in this scene.")

func _toggle_running() -> void:
	running = not running and fault.is_empty()
	_status()

func _single_step() -> void:
	if not running:
		_step()

func _add_label(parent: Node, value: String) -> void:
	var label := Label.new()
	label.text = value
	parent.add_child(label)

func _button(parent: Node, value: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func _options(parent: Node, names: Array, callback: Callable) -> void:
	var option := OptionButton.new()
	for name in names:
		option.add_item(str(name))
	parent.add_child(option)
	option.item_selected.connect(callback)

func _spin(parent: Node, low: float, high: float, value: float, callback: Callable) -> void:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = 1
	spin.value = value
	parent.add_child(spin)
	spin.value_changed.connect(callback)

func _fail(reason: String) -> void:
	fault = reason
	running = false
	push_error("SALVA_GENESIS: " + reason)
	_status()

func _status() -> void:
	if not is_instance_valid(status):
		return
	pause_button.text = "Pause" if running else "Resume"
	status.text = ("Generation %d | steps %d\nTime %.3f s | FPS %d\nParticles %d / %d\nBodies %d | pending erase %d\nExternal +%d / -%d\nRefused %d\nStep %.2f ms | read %.2f ms\nBatch upload %.2f ms" %
		[generation, steps, steps * DT, Engine.get_frames_per_second(), points.size(), cap, bodies.size(), pending_remove,
		external_created, external_removed, refused, last_step_us / 1000.0,
		last_observe_us / 1000.0, last_render_us / 1000.0])
	if not fault.is_empty():
		message.text = "HOLD: " + fault

func _reset() -> void:
	if not owns_setting:
		return
	running = false
	# Retire the entire private space. Never try to replace live points using
	# set_points: the selected upstream implementation defers old deletions.
	if is_instance_valid(viewport):
		viewport.free()
	fluid = null
	wheel = null
	bodies.clear()
	points = PackedVector2Array()
	expected_count = 0
	pending_remove = 0
	external_created = 0
	external_removed = 0
	refused = 0
	steps = 0
	last_step_us = 0
	last_observe_us = 0
	last_render_us = 0
	emission_credit = 0
	generation += 1
	fault = ""
	message.text = "Paused. Edits are external sources/sinks. Reset ends the preceding generation."
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if probe_count >= 0 and not probe_graphical:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(viewport)
	space = viewport.world_2d.space
	if not space.is_valid():
		_fail("Private World2D space unavailable")
		return
	PhysicsServer2D.space_set_active(space, false)
	board = Node2D.new()
	viewport.add_child(board)
	board.draw.connect(_draw_board)
	var particles := MultiMeshInstance2D.new()
	mesh = MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 1.6, radius * 1.6)
	mesh.mesh = quad
	particles.multimesh = mesh
	particles.modulate = Color("#40b6ff")
	particles.z_index = 1
	board.add_child(particles)
	_make_box(Vector2(512, 625), Vector2(1024, 30), false)
	_make_box(Vector2(12, 320), Vector2(24, 640), false)
	_make_box(Vector2(1012, 320), Vector2(24, 640), false)
	if probe_count < 0:
		match selected_scene:
			0:
				_make_box(Vector2(620, 460), Vector2(90, 30), true, 35.0)
				_make_box(Vector2(420, 350), Vector2(180, 24), false)
				_seed_grid(Vector2(95, 90), 16, 15)
			1:
				_make_box(Vector2(460, 550), Vector2(65, 110), false)
				_seed_grid(Vector2(45, 100), 22, 28)
			2:
				_seed_grid(Vector2(45, 340), 64, 19)
				_make_box(Vector2(270, 260), Vector2(65, 45), true, 15.0)
				_make_box(Vector2(490, 260), Vector2(65, 45), true, 150.0)
				_make_box(Vector2(740, 260), Vector2(65, 45), true, 600.0)
			3:
				_make_wheel()
				emitter_position = Vector2(415, 70)
				_seed_grid(Vector2(365, 80), 8, 12)
			4:
				_make_box(Vector2(570, 440), Vector2(360, 24), false)
				_seed_grid(Vector2(85, 85), 20, 22)
	elif probe_wheel:
		_make_wheel()
	_render()
	_status()

func _make_box(center: Vector2, extent: Vector2, dynamic: bool, mass_value: float = 30.0) -> PhysicsBody2D:
	return _make_body(center, [Rect2(-extent * 0.5, extent)], dynamic, mass_value)

func _make_body(center: Vector2, rectangles: Array, dynamic: bool, mass_value: float) -> PhysicsBody2D:
	if bodies.size() >= MAX_BODIES:
		refused += 1
		return null
	var body: PhysicsBody2D
	if dynamic:
		var rigid := RigidBody2D.new()
		rigid.mass = mass_value
		rigid.can_sleep = false
		body = rigid
	else:
		body = StaticBody2D.new()
	body.position = center
	for rect: Rect2 in rectangles:
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		collision.position = rect.get_center()
		body.add_child(collision)
	board.add_child(body)
	bodies.append({"body": body, "rects": rectangles, "dynamic": dynamic, "pose": Transform2D(0.0, center)})
	return body

func _make_wheel() -> void:
	var center := Vector2(512, 340)
	wheel = _make_body(center, [Rect2(-95, -9, 190, 18), Rect2(-9, -95, 18, 190)],
		true, 80.0) as RigidBody2D
	if wheel == null:
		_fail("Rotor creation failed")
		return
	var anchor := _make_box(center, Vector2(8, 8), false)
	anchor.collision_layer = 0
	anchor.collision_mask = 0
	var pin := PinJoint2D.new()
	pin.position = center
	board.add_child(pin)
	pin.node_a = pin.get_path_to(anchor)
	pin.node_b = pin.get_path_to(wheel)
	pin.disable_collision = true

func _ensure_fluid() -> bool:
	if is_instance_valid(fluid):
		return true
	if not fault.is_empty():
		return false
	fluid = ClassDB.instantiate(&"Fluid2D") as Node2D
	if fluid == null:
		_fail("Fluid2D creation refused")
		return false
	fluid.set("density", 2000.0 if selected_preset == 1 else 1000.0)
	fluid.set("debug_draw", false)
	fluid.set("lifetime", 0.0)
	var effects: Array[Resource] = []
	if selected_preset >= 2:
		var effect_class := &"FluidEffect2DViscosityXSPH" if selected_preset == 2 else &"FluidEffect2DSurfaceTensionAKINCI"
		if not ClassDB.class_exists(effect_class):
			fluid.free()
			fluid = null
			_fail("Fluid effect unavailable: " + str(effect_class))
			return false
		var effect := ClassDB.instantiate(effect_class) as Resource
		if effect == null:
			fluid.free()
			fluid = null
			_fail("Fluid effect creation failed")
			return false
		if selected_preset == 2:
			effect.set("fluid_viscosity_coefficient", 0.5)
		else:
			effect.set("fluid_tension_coefficient", 0.5)
		effects.append(effect)
		fluid.set("effects", effects)
	board.add_child(fluid)
	fluid.set_process(false)
	if absf(float(fluid.get("radius")) - radius) > 0.001:
		_fail("Fluid node radius differs from authored spacing")
		return false
	return true

func _seed_grid(origin: Vector2, width: int, height: int, limit: int = MAX_PARTICLES) -> bool:
	var batch := PackedVector2Array()
	for y in range(height):
		for x in range(width):
			if batch.size() < mini(cap - expected_count, limit):
				batch.append(origin + Vector2(x, y) * radius * 2.0)
	return _add(batch, Vector2.ZERO)

func _inside(p: Vector2) -> bool:
	return Rect2(30, 12, SIZE.x - 60, SIZE.y - 48).has_point(p)

func _open_point(p: Vector2) -> bool:
	if not _inside(p):
		return false
	for q in points:
		if p.distance_squared_to(q) < pow(radius * 1.75, 2):
			return false
	for item in bodies:
		var body: PhysicsBody2D = item.body
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		for rect: Rect2 in item.rects:
			if rect.grow(radius).has_point(pose.affine_inverse() * p):
				return false
	return true

func _add(batch: PackedVector2Array, velocity: Vector2) -> bool:
	if not fault.is_empty() or pending_remove > 0 or batch.is_empty() \
			or expected_count + batch.size() > cap or not velocity.is_finite():
		refused += 1
		return false
	for p in batch:
		if not p.is_finite() or not _inside(p):
			refused += 1
			return false
	if not _ensure_fluid():
		return false
	var velocities := PackedVector2Array()
	velocities.resize(batch.size())
	velocities.fill(velocity)
	fluid.call("add_points_and_velocities", batch, velocities)
	var before := expected_count
	_observe()
	if not fault.is_empty() or points.size() != before + batch.size():
		_fail("Admission count mismatch: material disposition unknown")
		return false
	expected_count = points.size()
	external_created += batch.size()
	_render()
	_status()
	return true

func _queue_remove(indices: PackedInt32Array) -> void:
	if pending_remove > 0 or indices.is_empty() or not fault.is_empty() or not is_instance_valid(fluid):
		refused += 1
		return
	var seen := {}
	for i in indices:
		if i < 0 or i >= expected_count or seen.has(i):
			refused += 1
			return
		seen[i] = true
	pending_remove = indices.size()
	fluid.call("delete_points", indices)
	# Still particle-owned until the next explicit completed step.
	message.text = "Removal pending; advance one step for retirement readback."
	_status()

func _clear_liquid() -> void:
	var ids := PackedInt32Array()
	ids.resize(points.size())
	for i in range(ids.size()):
		ids[i] = i
	_queue_remove(ids)

func _observe() -> void:
	var started := Time.get_ticks_usec()
	points = PackedVector2Array()
	if is_instance_valid(fluid):
		points = fluid.call("get_points")
	last_observe_us = Time.get_ticks_usec() - started
	for p in points:
		if not p.is_finite():
			_fail("Nonfinite particle readback")
			break

func _step() -> void:
	if not fault.is_empty() or not space.is_valid():
		return
	if faucet and pending_remove == 0:
		emission_credit += emission_rate * DT
		if emission_credit >= 1.0:
			emission_credit = fmod(emission_credit, 1.0)
			if _open_point(emitter_position):
				_add(PackedVector2Array([emitter_position]), Vector2(0, emitter_velocity))
			else:
				refused += 1
	if not fault.is_empty():
		return
	var started := Time.get_ticks_usec()
	ClassDB.class_call_static(SERVER, &"space_step", space, DT)
	ClassDB.class_call_static(SERVER, &"space_flush_queries", space)
	last_step_us = Time.get_ticks_usec() - started
	steps += 1
	_observe()
	if points.size() != expected_count - pending_remove:
		_fail("Completed-step population mismatch")
		return
	external_removed += pending_remove
	expected_count -= pending_remove
	if pending_remove > 0:
		message.text = "Removal readback confirmed."
	pending_remove = 0
	if expected_count != external_created - external_removed:
		_fail("External particle ledger mismatch")
		return
	if probe_count < 0 or probe_graphical:
		_render()
	_status()

func _physics_process(_delta: float) -> void:
	# No accumulator that skips or fabricates time. One explicit interval per
	# scheduled callback, and no steps when paused. Host FPS is separate.
	if running:
		_step()

func _render() -> void:
	if not is_instance_valid(board) or mesh == null:
		return
	var started := Time.get_ticks_usec()
	var buffer := PackedFloat32Array()
	buffer.resize(points.size() * 8)
	for i in range(points.size()):
		var k := i * 8
		buffer[k] = 1.0
		buffer[k + 3] = roundf(points[i].x)
		buffer[k + 5] = 1.0
		buffer[k + 7] = roundf(points[i].y)
	for item in bodies:
		var body: PhysicsBody2D = item.body
		item.pose = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	if mesh.instance_count != points.size():
		mesh.instance_count = points.size()
	if not buffer.is_empty():
		mesh.buffer = buffer
	board.queue_redraw()
	last_render_us = Time.get_ticks_usec() - started

func _draw_board() -> void:
	board.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color("#111e2a"))
	for item in bodies:
		board.draw_set_transform_matrix(item.pose)
		for rect: Rect2 in item.rects:
			board.draw_rect(rect, Color("#d9aa62") if item.dynamic else Color("#637888"))
	board.draw_set_transform_matrix(Transform2D.IDENTITY)
	board.draw_circle(emitter_position, radius * 1.5, Color("#8be8b0"), false, 2.0)

func _author_input(event: InputEvent) -> void:
	if not fault.is_empty() or not is_instance_valid(board):
		return
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p: Vector2 = event.position
	if not _inside(p):
		return
	match action:
		0:
			if _open_point(p):
				_add(PackedVector2Array([p]), Vector2.ZERO)
		1:
			var ids := PackedInt32Array()
			for i in range(points.size()):
				if p.distance_squared_to(points[i]) <= 36.0 * 36.0:
					ids.append(i)
			_queue_remove(ids)
		2:
			_make_box(p, Vector2(44, 44), true)
		3:
			_make_box(p, Vector2(86, 22), false)
		4:
			emitter_position = p
	_render()
	_status()

func _mean_y() -> float:
	var total := 0.0
	for p in points:
		total += p.y
	return total / maxf(points.size(), 1)

func _percentile(values: Array[int], fraction: float) -> int:
	return values[clampi(ceili(fraction * values.size()) - 1, 0, values.size() - 1)]

func _run_probe() -> void:
	# Separate process per population, real selected backend, no synthetic motion.
	if probe_count < 0 or probe_count > 2048:
		_fail("Probe population outside registered bounds")
		get_tree().quit(2)
		return
	_reset()
	if not fault.is_empty():
		get_tree().quit(2)
		return
	cap = MAX_PARTICLES
	if probe_count > 0:
		var width := 8 if probe_wheel else mini(64, probe_count)
		var origin := Vector2(390, 40) if probe_wheel else Vector2(40, 36)
		if not _seed_grid(origin, width, ceili(float(probe_count) / width), probe_count):
			_fail("Probe seed failed")
			get_tree().quit(2)
			return
	var paused_points := points.duplicate()
	await get_tree().process_frame
	await get_tree().physics_frame
	_observe()
	var pause_ok := points == paused_points and steps == 0
	var initial_y := _mean_y()
	var times: Array[int] = []
	var reads: Array[int] = []
	var frames: Array[int] = []
	var uploads: Array[int] = []
	for i in range(60):
		var frame_begin := Time.get_ticks_usec()
		_step()
		if not fault.is_empty():
			break
		times.append(last_step_us)
		reads.append(last_observe_us)
		if probe_graphical:
			uploads.append(last_render_us)
			await get_tree().process_frame
			frames.append(Time.get_ticks_usec() - frame_begin)
	var gravity_ok := probe_count == 0 or _mean_y() > initial_y + 1.0
	var angular_speed := 0.0
	if is_instance_valid(wheel):
		angular_speed = float(PhysicsServer2D.body_get_state(wheel.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var motion_sample := _mean_y()
	var measured_steps := steps
	var ledger_ok := expected_count == probe_count
	if probe_count > 0 and fault.is_empty():
		_queue_remove(PackedInt32Array([0]))
		_observe()
		var deferred_ok := points.size() == probe_count
		_step()
		ledger_ok = ledger_ok and deferred_ok and external_removed == 1 and points.size() == probe_count - 1
	var prior_fault := fault
	var first_generation := generation
	_reset()
	var reset_ok := generation == first_generation + 1 and points.is_empty() and not is_instance_valid(fluid)
	times.sort()
	reads.sort()
	frames.sort()
	uploads.sort()
	var ok := pause_ok and gravity_ok and ledger_ok and reset_ok and measured_steps == 60 and prior_fault.is_empty() and fault.is_empty()
	var receipt := {"status": "PASS" if ok else "FAIL", "particles": probe_count, "wheel": probe_wheel,
		"graphical": probe_graphical, "pause_ok": pause_ok, "gravity_ok": gravity_ok,
		"ledger_ok": ledger_ok, "reset_ok": reset_ok, "steps": measured_steps, "fault": prior_fault,
		"simulated_seconds": measured_steps * DT, "mean_y_before": initial_y,
		"mean_y_after": motion_sample, "wheel_angular_velocity": angular_speed,
		"step_us_p50": _percentile(times, 0.5) if not times.is_empty() else -1,
		"step_us_p95": _percentile(times, 0.95) if not times.is_empty() else -1,
		"step_us_p99": _percentile(times, 0.99) if not times.is_empty() else -1,
		"step_us_max": times.back() if not times.is_empty() else -1,
		"read_us_p50": _percentile(reads, 0.5) if not reads.is_empty() else -1,
		"graphical_frame_us_p50": _percentile(frames, 0.5) if not frames.is_empty() else -1,
		"graphical_frame_us_p95": _percentile(frames, 0.95) if not frames.is_empty() else -1,
		"graphical_frame_us_p99": _percentile(frames, 0.99) if not frames.is_empty() else -1,
		"graphical_frame_us_max": frames.back() if not frames.is_empty() else -1,
		"render_upload_us_p50": _percentile(uploads, 0.5) if not uploads.is_empty() else -1,
		"project_path": ProjectSettings.globalize_path("res://"),
		"executable_path": OS.get_executable_path(),
		"scope": "external particle count; manual space step + flush; no native ticks, mass or force qualification"}
	print("SALVA_GENESIS_RESULT " + JSON.stringify(receipt))
	get_tree().quit(0 if ok else 1)
