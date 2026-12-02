extends Node2D
const Candidate = preload("res://tools/rapier_continuity/semantic_candidate.gd")
const Specimens = preload("res://tools/rapier_continuity/specimens.gd")
var control: RefCounted
var restored: RefCounted
var checkpoint: Dictionary = {}
var generation := 1
var specimen := 0
var paused := true
var status := "Starting"
var restore_usec := 0
var paired_exact := true
var paired_valid := true
var matched_rows := 0
var accumulator := 0.0

func _ready() -> void:
	reset_specimen()
	if "--continuity-smoke" in OS.get_cmdline_user_args():
		call_deferred("_smoke")

func _smoke() -> void:
	for i in range(20):
		step_pair()
	capture_now()
	restore_now()
	for i in range(10):
		step_pair()
	var ok: bool = restored != null and matched_rows == 11 and paired_valid
	_retire_all()
	print("CONTINUITY_LAB_SMOKE ", JSON.stringify({"ok": ok}))
	get_tree().quit(0 if ok else 1)

func _retire_all() -> void:
	if restored != null:
		restored.retire()
		restored = null
	if control != null:
		control.retire()
		control = null

func _exit_tree() -> void:
	_retire_all()

func reset_specimen() -> void:
	_retire_all()
	checkpoint.clear()
	paused = true
	matched_rows = 0
	paired_exact = true
	paired_valid = true
	control = Candidate.new()
	var d := Specimens.make(Specimens.CASES[specimen])
	d.frontier.generation = generation
	var result: Dictionary = control.stage(d)
	generation += 1
	if not result.ok or not control.admit_for_fixture(generation):
		status = "Stage refused: " + str(result.reason)
		control.retire()
		control = null
	else:
		status = "Paused. Step or run to a mechanically interesting capture."
	queue_redraw()

func capture_now() -> void:
	if control == null:
		return
	paused = true
	if restored != null:
		restored.retire()
		restored = null
	matched_rows = 0
	var frontier := Specimens.frontier(control.description.frontier.generation, control.completed_steps)
	var captured: Dictionary = control.capture(frontier)
	if not captured.ok:
		status = "Capture refused: " + str(captured.reason)
		checkpoint.clear()
	else:
		checkpoint = captured.description
		status = "Captured step %d. Press R to reconstruct without stepping." % control.completed_steps
	queue_redraw()

func restore_now() -> void:
	if control == null or checkpoint.is_empty():
		status = "No checkpoint."
		queue_redraw()
		return
	if control.completed_steps != checkpoint.frontier.physics_step:
		status = "Control is beyond checkpoint. Capture again for a matched comparison."
		queue_redraw()
		return
	paused = true
	var candidate := Candidate.new()
	var start := Time.get_ticks_usec()
	var result := candidate.stage(checkpoint)
	restore_usec = Time.get_ticks_usec() - start
	generation += 1
	if not result.ok or not candidate.admit_for_fixture(generation):
		candidate.retire()
		status = "Reconstruction refused: " + str(result.reason)
		queue_redraw()
		return
	if restored != null:
		restored.retire()
	restored = candidate
	paired_exact = true
	paired_valid = true
	matched_rows = 0
	compare_pair()
	status = "Candidate admitted in %.3f ms. Space to run; N to step." % (restore_usec / 1000.0)
	queue_redraw()

func compare_pair() -> void:
	if control == null or restored == null:
		return
	var a: Dictionary = control.observe()
	var b: Dictionary = restored.observe()
	if a.is_empty() or b.is_empty() or a.step != b.step:
		paired_valid = false
		return
	matched_rows += 1
	paired_exact = paired_exact and a.bits == b.bits
	paired_valid = paired_valid and a.material_units == b.material_units and a.pin_error <= 8.0 and b.pin_error <= 8.0
	if matched_rows == 1:
		paired_valid = paired_valid and a.bits == b.bits
	if not paired_valid:
		paused = true

func step_pair() -> void:
	if control == null:
		return
	if not control.step_fixture():
		status = "Control refused step."
		paused = true
		return
	if restored != null:
		if not restored.step_fixture():
			status = "Restored candidate refused step."
			paired_valid = false
			paused = true
			return
		compare_pair()
	queue_redraw()

func _process(delta: float) -> void:
	if paused:
		accumulator = 0.0
		return
	accumulator = minf(accumulator + delta, Candidate.DT * 4.0)
	while accumulator >= Candidate.DT and not paused:
		accumulator -= Candidate.DT
		step_pair()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE: paused = not paused
		KEY_N:
			paused = true
			step_pair()
		KEY_C: capture_now()
		KEY_R: restore_now()
		KEY_X: reset_specimen()
		KEY_TAB:
			specimen = (specimen + 1) % Specimens.CASES.size()
			reset_specimen()
		KEY_ESCAPE: get_tree().quit()
	queue_redraw()

func label_at(at: Vector2, value: String, size: int = 22, color: Color = Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func panel(c: RefCounted, offset: Vector2, title_text: String) -> void:
	draw_rect(Rect2(offset, Vector2(660, 435)), Color("#18252d"))
	label_at(offset + Vector2(12, 25), title_text, 22, Color("#9dc8d9"))
	if c == null:
		label_at(offset + Vector2(16, 70), "No admitted specimen", 20)
		return
	var obs: Dictionary = c.observe()
	if obs.is_empty():
		label_at(offset + Vector2(16, 70), "Observation unavailable", 20)
		return
	var poses: Dictionary = {}
	for row in obs.rows:
		var v: Array = row.values
		poses[row.id] = Transform2D(v[2], Vector2(v[0], v[1]))
	for body in c.description.bodies:
		var pose: Transform2D = poses[body.id]
		for s in body.shapes:
			var t: Transform2D = pose * s.local
			var h: Vector2 = s.half
			var points := PackedVector2Array()
			for p in [Vector2(-h.x,-h.y), Vector2(h.x,-h.y), Vector2(h.x,h.y), Vector2(-h.x,h.y)]:
				points.append(offset + Vector2(10, 45) + t * p)
			var color := Color("#586773") if body.mode == "static" else Color("#e1b56f")
			draw_colored_polygon(points, color)
			points.append(points[0])
			draw_polyline(points, Color("#edf2f4"), 1.0)
	for pin in c.description.pins:
		var a: Vector2 = offset + Vector2(10, 45) + poses[pin.a] * pin.anchor_a
		var b: Vector2 = offset + Vector2(10, 45) + poses[pin.b] * pin.anchor_b
		draw_line(a,b,Color.RED,2.0)
		draw_circle(a,4.0,Color("#92e6c5"))
	label_at(offset + Vector2(12, 421), "Step %d | Pin error %.4f | Kinetic energy %.2f" % [obs.step, obs.pin_error, obs.kinetic_energy], 17)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1920, 1080)), Color("#101820"))
	label_at(Vector2(40, 62), "RAPIER / STATE CONTINUITY LAB", 40)
	label_at(Vector2(42, 104), "Isolated mechanical experiments   |   DRAFT / HOLD   |   " + Specimens.CASES[specimen].to_upper(), 24, Color("#9dc8d9"))
	panel(control, Vector2(40, 155), "UNINTERRUPTED CONTROL")
	panel(restored, Vector2(730, 155), "SEMANTIC RECONSTRUCTION")
	var classification := "Not compared"
	if restored != null:
		classification = "Invalid observed pair" if not paired_valid else ("Exact observed projection so far" if paired_exact else "Divergent observed projection — unqualified")
	label_at(Vector2(42, 640), classification, 28, Color("#e1b56f"))
	label_at(Vector2(42, 680), status, 22)
	label_at(Vector2(42, 720), "Matched rows: %d   |   %s   |   restore %.3f ms" % [matched_rows, "PAUSED" if paused else "RUNNING", restore_usec / 1000.0], 20)
	label_at(Vector2(42, 755), "Registered resources: control %s / restored %s" % [str(control.resource_counts()) if control != null else "-", str(restored.resource_counts()) if restored != null else "-"], 17)
	label_at(Vector2(42, 800), "SPACE Run/Pause    N Step    C Capture    R Restore    X Reset    TAB Next specimen    ESC Exit", 20)
	label_at(Vector2(42, 847), "Only rectangle compounds and pins. Material ledger is representative; native coupling, warm starts and restart are unsupported.", 19, Color("#9dc8d9"))
