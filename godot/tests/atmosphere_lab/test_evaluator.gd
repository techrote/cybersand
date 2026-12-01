extends SceneTree
const Evaluator = preload("res://scripts/atmosphere_lab/evaluator.gd")
var checks: int = 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	root.push_input(event)

func _run() -> void:
	var app = Evaluator.new()
	root.add_child(app)
	app.paused = true
	await process_frame
	check(app.world.is_configured(), "evaluator configures a world")
	check(app.view.size.x >= 640 and app.view.size.y >= 420, "usable inspection canvas")
	for i: int in 13:
		app._load_specimen(i)
		check(app.world.tick == 0 and not app.traversing, "fresh specimen " + str(i))
		app._one_step()
		check(app.paused and app.world.tick == 1, "single semantic step " + str(i))
		check(not app._inspector.text.is_empty(), "probe inspector populated " + str(i))
		app.view.mode = i % 4
		app.view.vectors = true
		app.view.lattice = true
		app.view.sync(true)
		await process_frame
	app._load_specimen(0)
	app._source_choice.select(0)
	app._inject(app.probe_position)
	check(app.world.plumes.diagnostics().particle_count == 18, "source button emits real puffs")
	check(app._last_event == "Added smoke" and app.event_serial == 1, "source feedback")
	app.traversing = true
	app.world.focus(Vector2(7800, 600))
	app.probe_position = Vector2(7800, 550)
	app.view.zoom = 2.0
	app._toggle_transport()
	check(app.transport_mode == "analytic" and app.world.velocity_mode == "analytic", "direct transport selected")
	check(app.world.tick == 0 and app.world.world_focus == Vector2(1024, 600), "transport comparison fresh time/focus")
	check(not app.traversing and app.probe_position == Vector2(1024, 500) and app.view.probe_position == app.probe_position, "transport comparison resets traversal and visible probe")
	check(app.event_serial == 0 and app._last_event.is_empty() and app.view.zoom == 1.0, "fresh comparison clears source feedback/identity/zoom")
	app._toggle_transport()
	check(app.transport_mode == "cached", "cached transport restored")
	var before: int = app.specimen_index
	key(KEY_TAB)
	check(app.specimen_index == (before + 1) % 13, "Tab reaches global shortcut before GUI focus")
	app.paused = true
	key(KEY_SPACE)
	check(not app.paused and not app._source_choice.get_popup().visible, "Space toggles once without opening source selector")
	key(KEY_SPACE)
	check(app.paused, "Space pauses")
	key(KEY_RIGHT)
	check(app.world.tick == 1 and app.paused, "arrow steps once")
	app._source_choice.get_popup().popup(Rect2i(100, 100, 200, 200))
	key(KEY_SPACE)
	check(app.paused, "open selector retains keyboard ownership")
	app._source_choice.get_popup().hide()
	app._toggle_traverse()
	for i: int in 9: app._one_step()
	check(app.traversing and app.world.world_focus.x != 1024.0, "neutral camera traverses")
	app._pan(Vector2(7900, 600))
	check(not app.traversing and app.world.world_focus.x == 7900.0, "manual pan ends automated route")
	app.view.zoom = 0.5
	app._pan(Vector2(-4000, -2000))
	for mode: int in 4:
		app.view.mode = mode
		app.view.sync(true)
		await process_frame
	check(app.view._cloud_texture != null and app.view._cloud_texture.get_width() == 64, "bounded full-view cloud texture exists outside active region")
	app._load_specimen(4)
	app.view.zoom = 0.5
	app.view.sync(true)
	var rect: Rect2 = app.world.clouds.diagnostics().active_rect
	var outside: Vector2 = app.view.to_world(Vector2(8, app.view.size.y * 0.3))
	check(not rect.has_point(outside), "wide cloud-bank view reaches beyond retained cells")
	check(app.world.clouds.sample(outside).cloud_density > 0.0, "distant procedural clouds remain visible candidates")
	app.queue_free()
	await process_frame
	print("ATMOSPHERE_TEST:" + JSON.stringify({"suite": "evaluator", "checks": checks, "failures": failures, "passed": failures.is_empty(), "receipts": {"specimens": 13, "diagnostic_modes": 4, "physical_owner_acceptance": false, "pixel_review": false}}))
	quit(0 if failures.is_empty() else 1)
