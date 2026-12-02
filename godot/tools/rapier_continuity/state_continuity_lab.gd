extends Node2D
const Candidate = preload("res://tools/rapier_continuity/semantic_candidate.gd")
const Specimens = preload("res://tools/rapier_continuity/specimens.gd")
var control: Candidate
var restored: Candidate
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
var previous_control: Dictionary = {}
var previous_restored: Dictionary = {}
var peaks: Dictionary = {}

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
	reset_comparison()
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
	var frontier := Specimens.frontier(control.description.frontier.generation, control.completed_steps)
	var captured: Dictionary = control.capture(frontier)
	if not captured.ok:
		status = "Capture refused; previous comparison retained: " + str(captured.reason)
	else:
		if restored != null:
			restored.retire()
			restored = null
		reset_comparison()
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
	if not result.ok:
		candidate.retire()
		status = "Reconstruction refused: " + str(result.reason)
		queue_redraw()
		return
	# Compare the isolated candidate before replacing the existing comparison.
	# Exact bit equality is diagnostic, not the semantic admission criterion.
	var metrics := measure_pair(control.observe(), candidate.observe(), {}, {}, Candidate.inventory(checkpoint))
	if not initial_valid(metrics):
		candidate.retire()
		status = "Reconstruction refused: initial mechanical envelope."
		queue_redraw()
		return
	generation += 1
	if not candidate.admit_for_fixture(generation):
		candidate.retire()
		status = "Reconstruction refused: fixture generation admission."
		queue_redraw()
		return
	if restored != null:
		restored.retire()
	restored = candidate
	reset_comparison()
	status = "Candidate admitted in %.3f ms. Space to run; N to step." % (restore_usec / 1000.0)
	compare_pair()
	queue_redraw()

func reset_comparison() -> void:
	paired_exact = true
	paired_valid = true
	matched_rows = 0
	previous_control.clear()
	previous_restored.clear()
	peaks = {"position": 0.0, "orientation": 0.0, "velocity": 0.0, "omega": 0.0,
		"acceleration_delta": 0.0, "sleep_mismatch": 0}

# Mirrors the registered isolated fixture envelopes. The hosted Python
# reducer separately re-evaluates the raw observations; this is interactive
# observed-pair diagnostics, not a production qualification verdict.
static func measure_pair(a: Dictionary, b: Dictionary, pa: Dictionary, pb: Dictionary, ledger: Dictionary) -> Dictionary:
	if a.is_empty() or b.is_empty() or a.step != b.step or a.rows.is_empty() or a.rows.size() != b.rows.size():
		return {}
	for obs in [a, b]:
		if obs.material_units != ledger or not is_finite(obs.pin_error) or obs.pin_error < 0.0 or obs.pin_error > 8.0 or not is_finite(obs.kinetic_energy) or obs.kinetic_energy < 0.0:
			return {}
		for row in obs.rows:
			var v: Array = row.values
			if v.size() != 7:
				return {}
			for value in v:
				if not is_finite(float(value)):
					return {}
			if absf(v[0]) > 10000.0 or absf(v[1]) > 10000.0 or Vector2(v[3], v[4]).length() > 4000.0 or absf(v[5]) > 200.0 or v[6] not in [0.0, 1.0]:
				return {}
	var d := {"position": 0.0, "orientation": 0.0, "velocity": 0.0, "omega": 0.0,
		"acceleration_delta": 0.0, "sleep_mismatch": 0}
	if not pa.is_empty() and (pb.is_empty() or pa.step + 1 != a.step or pb.step + 1 != b.step or pa.rows.size() != a.rows.size() or pb.rows.size() != b.rows.size()):
		return {}
	for i in range(a.rows.size()):
		if a.rows[i].id != b.rows[i].id:
			return {}
		var x: Array = a.rows[i].values
		var y: Array = b.rows[i].values
		d.position = maxf(d.position, Vector2(x[0], x[1]).distance_to(Vector2(y[0], y[1])))
		d.orientation = maxf(d.orientation, absf(wrapf(x[2] - y[2], -PI, PI)))
		d.velocity = maxf(d.velocity, Vector2(x[3], x[4]).distance_to(Vector2(y[3], y[4])))
		d.omega = maxf(d.omega, absf(x[5] - y[5]))
		d.sleep_mismatch += int(x[6] != y[6])
		if not pa.is_empty():
			if pa.rows[i].id != a.rows[i].id or pb.rows[i].id != b.rows[i].id:
				return {}
			var u: Array = pa.rows[i].values
			var v: Array = pb.rows[i].values
			var acceleration := Vector2(x[3] - u[3] - y[3] + v[3], x[4] - u[4] - y[4] + v[4]).length() / Candidate.DT
			d.acceleration_delta = maxf(d.acceleration_delta, acceleration)
	return d

static func initial_valid(d: Dictionary) -> bool:
	return not d.is_empty() and d.position <= 0.002 and d.orientation <= 0.002 and d.velocity <= 0.002 and d.omega <= 0.002 and d.sleep_mismatch == 0

static func first_turn_valid(d: Dictionary) -> bool:
	return not d.is_empty() and d.velocity <= 150.0 and d.omega <= 15.0 and d.acceleration_delta <= 9000.0

func compare_pair() -> void:
	if control == null or restored == null:
		return
	var a: Dictionary = control.observe()
	var b: Dictionary = restored.observe()
	var d := measure_pair(a, b, previous_control, previous_restored, Candidate.inventory(checkpoint))
	if d.is_empty():
		paired_valid = false
		paused = true
		status = "Invalid observation: progression, identity, ledger or absolute envelope."
		return
	matched_rows += 1
	paired_exact = paired_exact and a.bits == b.bits
	for key in peaks:
		peaks[key] = maxf(peaks[key], d[key])
	if matched_rows == 1:
		paired_valid = paired_valid and initial_valid(d)
	elif matched_rows == 2:
		paired_valid = paired_valid and first_turn_valid(d)
	previous_control = a
	previous_restored = b
	if not paired_valid:
		paused = true
		status = "Mechanical envelope exceeded; negative observation retained."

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

func panel(c: Candidate, offset: Vector2, title_text: String) -> void:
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
		classification = "Invalid observed pair" if not paired_valid else ("Exact observed projection so far" if paired_exact else "Semantic envelope so far — divergent projection")
	label_at(Vector2(42, 640), classification, 28, Color("#e1b56f"))
	label_at(Vector2(42, 680), status, 22)
	label_at(Vector2(42, 720), "Matched rows: %d   |   %s   |   restore %.3f ms" % [matched_rows, "PAUSED" if paused else "RUNNING", restore_usec / 1000.0], 20)
	label_at(Vector2(42, 755), "Registered resources: control %s / restored %s" % [str(control.resource_counts()) if control != null else "-", str(restored.resource_counts()) if restored != null else "-"], 17)
	if not peaks.is_empty():
		label_at(Vector2(42, 790), "Peak deltas: pose %.3f px | angle %.4f rad | speed %.3f px/s | omega %.3f rad/s" % [peaks.position, peaks.orientation, peaks.velocity, peaks.omega], 18)
		label_at(Vector2(42, 820), "Peak acceleration delta %.2f px/s² | maximum sleep mismatches %.0f" % [peaks.acceleration_delta, peaks.sleep_mismatch], 18)
	label_at(Vector2(42, 865), "SPACE Run/Pause    N Step    C Capture    R Restore    X Reset    TAB Next specimen    ESC Exit", 20)
	label_at(Vector2(42, 910), "Only rectangle compounds and pins. Material ledger is representative; native coupling, warm starts and restart are unsupported.", 19, Color("#9dc8d9"))
