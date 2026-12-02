extends SceneTree
const Candidate = preload("res://tools/rapier_continuity/semantic_candidate.gd")
const Specimens = preload("res://tools/rapier_continuity/specimens.gd")
const HORIZONS := [0, 1, 10, 120, 600]
# Registered before execution: coarse apparatus envelopes, not product tolerances.
const LIMITS := {"initial_position": 0.002, "initial_velocity": 0.002,
	"first_velocity_delta": 150.0, "first_omega_delta": 15.0, "pin_error": 8.0,
	"absolute_position": 10000.0, "absolute_speed": 4000.0,
	"absolute_omega": 200.0, "first_acceleration_delta": 9000.0}
var checks: Array = []
var report: Dictionary = {}

func _init() -> void:
	call_deferred("_run")

func check(condition: bool, name: String) -> bool:
	checks.append({"name": name, "ok": condition})
	return condition

func clean(c: RefCounted) -> bool:
	var counts: Dictionary = c.retire()
	return counts == {"registered_bodies": 0, "registered_shapes": 0, "registered_joints": 0, "registered_space": 0}

func delta(a: Dictionary, b: Dictionary) -> Dictionary:
	var result := {"position": 0.0, "orientation": 0.0, "velocity": 0.0, "omega": 0.0, "sleep_mismatch": 0}
	if a.is_empty() or b.is_empty() or a.rows.size() != b.rows.size():
		return {}
	for i in range(a.rows.size()):
		if a.rows[i].id != b.rows[i].id:
			return {}
		var x: Array = a.rows[i].values
		var y: Array = b.rows[i].values
		result.position = maxf(result.position, Vector2(x[0], x[1]).distance_to(Vector2(y[0], y[1])))
		result.orientation = maxf(result.orientation, absf(wrapf(x[2] - y[2], -PI, PI)))
		result.velocity = maxf(result.velocity, Vector2(x[3], x[4]).distance_to(Vector2(y[3], y[4])))
		result.omega = maxf(result.omega, absf(x[5] - y[5]))
		result.sleep_mismatch += int(x[6] != y[6])
	return result

func envelope(o: Dictionary, ledger: Dictionary) -> bool:
	if o.is_empty() or o.material_units != ledger or o.pin_error > LIMITS.pin_error or not is_finite(o.kinetic_energy):
		return false
	for row in o.rows:
		var v: Array = row.values
		if absf(v[0]) > LIMITS.absolute_position or absf(v[1]) > LIMITS.absolute_position or Vector2(v[3], v[4]).length() > LIMITS.absolute_speed or absf(v[5]) > LIMITS.absolute_omega:
			return false
	return true

func acceleration_delta(prev_a: Dictionary, prev_b: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var peak := 0.0
	for i in range(a.rows.size()):
		var u: Array = a.rows[i].values
		var v: Array = b.rows[i].values
		var pu: Array = prev_a.rows[i].values
		var pv: Array = prev_b.rows[i].values
		var diff := Vector2(u[3] - pu[3] - v[3] + pv[3], u[4] - pu[4] - v[4] + pv[4])
		peak = maxf(peak, diff.length() / Candidate.DT)
	return peak

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in Specimens.CASES:
		push_error("continuity fixture: <case> <absolute report path>")
		quit(2)
		return
	var case_name: String = args[0]
	report = {"schema": "continuity-fixture-1", "case": case_name, "limits": LIMITS, "horizons": HORIZONS,
		"checks": checks, "trace": [], "classification": "NOT_MEASURED", "scope": "isolated actual Rapier; representative value ledger, no native World"}
	_experiment(case_name)
	var ok := not checks.is_empty()
	for c in checks:
		ok = ok and c.ok
	report.ok = ok
	var out := FileAccess.open(args[1], FileAccess.WRITE)
	if out == null:
		push_error("continuity report output failed")
		quit(3)
		return
	out.store_string(JSON.stringify(report, "\t", false, true))
	out.close()
	print("RAPIER_STATE_CONTINUITY ", JSON.stringify({"case": case_name, "ok": ok, "class": report.classification}))
	quit(0 if ok else 1)

func _experiment(case_name: String) -> void:
	var a := Candidate.new()
	var b := Candidate.new()
	var source := Specimens.make(case_name)
	var initial := a.stage(source)
	report.initial_stage = initial
	if not check(initial.ok, "initial stage") or not check(a.admit_for_fixture(2), "initial admission"):
		check(clean(a), "initial rejection registered retirement")
		return
	var warmup := 20 if case_name == "moving" else 120
	for i in range(warmup):
		if not a.step_fixture():
			check(false, "warmup step")
			clean(a)
			return
	var before := a.observe()
	var boundary := Specimens.frontier(2, warmup)
	for key in ["native_pending", "response_pending", "commands_pending", "terrain_pending", "geometry_pending", "query_pending", "replacing"]:
		var pending := boundary.duplicate(true)
		pending[key] = true
		var refusal := a.capture(pending)
		check(not refusal.ok and refusal.reason == key, "pending refusal " + key)
	check(not a.capture(Specimens.frontier(1, warmup)).ok, "stale generation refusal")
	check(not a.capture(Specimens.frontier(2, warmup + 1)).ok, "stale step refusal")
	var snapshot := a.capture(boundary)
	check(before == a.observe(), "capture immediate projection neutrality")
	if not check(snapshot.ok, "coherent capture"):
		check(clean(a), "capture failure registered retirement")
		return
	var d: Dictionary = snapshot.description
	var duplicate: Dictionary = d.duplicate(true)
	duplicate.material_units.append(duplicate.material_units[0].duplicate(true))
	var bad := Candidate.new()
	check(not bad.stage(duplicate).ok and bad.resource_counts().registered_space == 0, "duplicate material before allocation")
	check(clean(bad), "malformed candidate retirement")
	bad = Candidate.new()
	var unknown: Dictionary = d.duplicate(true)
	unknown.material_units[0].owner = 99999
	check(not bad.stage(unknown).ok and bad.resource_counts().registered_space == 0, "missing material owner refusal")
	check(clean(bad), "missing-owner retirement")
	bad = Candidate.new()
	var missing_pin: Dictionary = d.duplicate(true)
	missing_pin.pins.append({"id": 99, "a": 1, "b": 99999, "anchor_a": Vector2.ZERO, "anchor_b": Vector2.ZERO, "disable_collision": true})
	check(not bad.stage(missing_pin).ok and bad.resource_counts().registered_space == 0, "unknown pin body refusal")
	check(clean(bad), "bad pin retirement")
	for cycle in range(16):
		bad = Candidate.new()
		var failed := bad.stage(d, 1)
		check(not failed.ok and failed.reason == "injected_partial_allocation", "injected allocation refusal %d" % cycle)
		check(clean(bad), "registered partial retirement %d" % cycle)
	check(before == a.observe(), "rejected candidates preserve active projection")
	var begin := Time.get_ticks_usec()
	var restored := b.stage(d)
	report.restore_usec = Time.get_ticks_usec() - begin
	report.restored_stage = restored
	if not check(restored.ok, "restored stage"):
		check(clean(b), "restore rejection registered retirement")
		check(clean(a), "control retirement")
		return
	check(not b.step_fixture(), "staged candidate cannot step")
	check(not b.admit_for_fixture(2), "stale candidate generation")
	if not check(b.admit_for_fixture(3), "fresh fixture admission"):
		clean(a)
		clean(b)
		return
	var ledger := Candidate.inventory(d)
	var exact := true
	var valid := true
	var prev_a: Dictionary = {}
	var prev_b: Dictionary = {}
	var peaks := {"position": 0.0, "orientation": 0.0, "velocity": 0.0, "omega": 0.0,
		"pin_error": 0.0, "acceleration_delta": 0.0, "energy_delta": 0.0, "sleep_mismatch_rows": 0}
	for turn in range(601):
		if turn > 0:
			if not a.step_fixture() or not b.step_fixture():
				valid = false
				break
		var left := a.observe()
		var right := b.observe()
		var diff := delta(left, right)
		if diff.is_empty() or not envelope(left, ledger) or not envelope(right, ledger):
			valid = false
			report.failure_turn = turn
			break
		if left.step != warmup + turn or right.step != warmup + turn:
			valid = false
			break
		exact = exact and left.bits == right.bits
		for key in ["position", "orientation", "velocity", "omega"]:
			peaks[key] = maxf(peaks[key], diff[key])
		peaks.pin_error = maxf(peaks.pin_error, maxf(left.pin_error, right.pin_error))
		peaks.energy_delta = maxf(peaks.energy_delta, absf(left.kinetic_energy - right.kinetic_energy))
		peaks.sleep_mismatch_rows += int(diff.sleep_mismatch > 0)
		var accel := 0.0
		if turn > 0:
			accel = acceleration_delta(prev_a, prev_b, left, right)
			peaks.acceleration_delta = maxf(peaks.acceleration_delta, accel)
		if turn == 0:
			valid = valid and diff.position <= LIMITS.initial_position and diff.velocity <= LIMITS.initial_velocity and diff.orientation <= 0.002 and diff.omega <= 0.002 and diff.sleep_mismatch == 0
		if turn == 1:
			valid = valid and diff.velocity <= LIMITS.first_velocity_delta and diff.omega <= LIMITS.first_omega_delta and accel <= LIMITS.first_acceleration_delta
		report.trace.append({"turn": turn, "control": left, "restored": right, "delta": diff, "acceleration_delta": accel})
		prev_a = left
		prev_b = right
	report.peaks = peaks
	report.classification = "MECHANICALLY_INVALID" if not valid else ("EXACT_OBSERVED_PROJECTION" if exact else "SEMANTIC_ENVELOPE_ONLY")
	check(valid and report.trace.size() == 601, "complete mechanically bounded continuation")
	# Repeated replacement from the immutable original checkpoint; no new clock turns.
	for cycle in range(8):
		var trial := Candidate.new()
		var trial_result := trial.stage(d)
		check(trial_result.ok, "repeat stage %d" % cycle)
		if trial_result.ok:
			check(trial.admit_for_fixture(4 + cycle), "repeat fresh generation %d" % cycle)
			var observed := trial.observe()
			check(not observed.is_empty() and observed.material_units == ledger, "repeat ledger %d" % cycle)
		check(clean(trial), "repeat registered retirement %d" % cycle)
	check(clean(b), "restored retirement")
	check(clean(a), "control retirement")
