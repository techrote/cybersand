extends Node2D
# Actual Node2D/Rapier bodies; no native cellular coupling or owned-session claims.
var pieces: Array[RigidBody2D] = []
var paddles: Array[AnimatableBody2D] = []
var tick := 0
var started := 0
var limit := 0
var requested_count := 512
var samples: Array = []
var label := Label.new()
var first_y := 0.0
var identity := "unknown"
var backend_ok := false

func add_rect(body: PhysicsBody2D, at: Vector2, size: Vector2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)
	body.position = at
	add_child(body)

func _ready() -> void:
	var flags := OS.get_cmdline_user_args()
	limit = 600 if "--bench" in flags else (180 if "--smoke" in flags else 0)
	var count := OS.get_environment("BENCH_BODIES")
	if count.is_valid_int():
		requested_count = clampi(int(count), 32, 1024)
	var file := FileAccess.open("res://runtime-label.txt", FileAccess.READ)
	if file:
		identity = file.get_as_text().strip_edges()
	backend_ok = ClassDB.class_exists("RapierPhysicsServer2D") and ProjectSettings.get_setting("physics/2d/physics_engine") == "Rapier2D"
	if not backend_ok:
		push_error("Rapier backend not available")
		get_tree().quit(2)
		return
	add_rect(StaticBody2D.new(), Vector2(640, 680), Vector2(1160, 30))
	add_rect(StaticBody2D.new(), Vector2(65, 360), Vector2(24, 640))
	add_rect(StaticBody2D.new(), Vector2(1215, 360), Vector2(24, 640))
	for i in requested_count:
		var body := RigidBody2D.new()
		body.mass = 1.0
		add_rect(body, Vector2(145 + (i % 48) * 20, 580 - floori(i / 48.0) * 20), Vector2(16, 16))
		pieces.append(body)
	first_y = pieces[0].position.y
	for i in 2:
		var paddle := AnimatableBody2D.new()
		add_rect(paddle, Vector2(400 + i * 480, 555 - i * 60), Vector2(190, 18))
		paddles.append(paddle)
	label.position = Vector2(32, 12)
	label.add_theme_font_size_override("font_size", 18)
	add_child(label)
	started = Time.get_ticks_usec()
	print("MIGRATION_WORKSHOP_READY ", identity)

func _physics_process(delta: float) -> void:
	if not backend_ok:
		return
	tick += 1
	for i in paddles.size():
		paddles[i].rotation += delta * (1.7 if i == 0 else -1.7)
	if tick % 60 == 0:
		var sleeping := 0
		var finite := true
		var inside := 0
		var trace: Array = []
		for body in pieces:
			sleeping += int(body.sleeping)
			finite = finite and body.position.is_finite() and body.linear_velocity.is_finite() and is_finite(body.rotation)
			inside += int(body.position.y < 750 and body.position.x > 0 and body.position.x < 1280)
			trace.append([body.position.x, body.position.y, body.rotation, body.linear_velocity.x, body.linear_velocity.y, body.sleeping])
		samples.append({"tick":tick, "sleeping":sleeping, "inside":inside, "finite":finite, "trace_sha256":JSON.stringify(trace).sha256_text(), "first_y":pieces[0].position.y})
		label.text = "%s | requested threads: %s | bodies: %d | sleeping: %d\nTicks: %d | R: reset | Esc: exit | Profiling build logs per-stage observations" % [identity, OS.get_environment("GODOT_RAPIER_NUM_THREADS") if OS.has_environment("GODOT_RAPIER_NUM_THREADS") else "auto", pieces.size(), sleeping, tick]
		if limit == 0 and samples.size() > 10:
			samples.pop_front()
	if limit > 0 and tick >= limit:
		var moved := false
		var ok := samples.size() == limit / 60
		for row in samples:
			moved = moved or absf(row.first_y - first_y) > 1.0
			ok = ok and row.finite and row.inside == pieces.size()
		ok = ok and moved
		var report := {"ok":ok, "ticks":tick, "bodies":pieces.size(), "elapsed_usec":Time.get_ticks_usec()-started, "requested":OS.get_environment("GODOT_RAPIER_NUM_THREADS"), "samples":samples}
		print("MIGRATION_WORKSHOP_RESULT ", JSON.stringify(report))
		get_tree().quit(0 if ok else 1)
	if limit == 0:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720), Color("#101b2c"))
	draw_rect(Rect2(60,665,1160,30), Color("#536984"))
	draw_rect(Rect2(53,40,24,640), Color("#536984"))
	draw_rect(Rect2(1203,40,24,640), Color("#536984"))
	for body in pieces:
		if is_instance_valid(body):
			draw_set_transform(body.position, body.rotation)
			draw_rect(Rect2(-8,-8,16,16), Color("#718fa6") if body.sleeping else Color("#e2b969"))
	for paddle in paddles:
		if is_instance_valid(paddle):
			draw_set_transform(paddle.position,paddle.rotation)
			draw_rect(Rect2(-95,-9,190,18), Color("#6ac4ba"))
	draw_set_transform(Vector2.ZERO)

func _unhandled_key_input(event: InputEvent) -> void:
	if limit == 0 and event.is_pressed() and event is InputEventKey:
		if event.keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.keycode == KEY_ESCAPE:
			get_tree().quit()
