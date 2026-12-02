extends SceneTree
const Fixture = preload("res://scripts/joint_machinery/advanced_fixture.gd")
const State = preload("res://scripts/joint_machinery/semantic_state.gd")
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func _run() -> void:
	for kind: String in Fixture.EXTRA:
		await _mechanism(kind)
	for kind: String in ["four_bar", "crank_slider", "guided_suspension", "reaction_wheel", "impact_suspension"]:
		await _continuation(kind)
	_finish()

func _mechanism(kind: String) -> void:
	var f = Fixture.new()
	var admitted: Error = f.setup(root, kind)
	_check(admitted == OK, kind + ": admission")
	if admitted != OK:
		f.shutdown()
		await process_frame
		return
	var min_x: float = INF
	var max_x: float = -INF
	var peak_pin: float = 0.0
	var peak_relation: float = 0.0
	var peak_alignment: float = 0.0
	var min_length: float = INF
	var max_length: float = 0.0
	var peak_deceleration: float = 0.0
	var previous_v: float = 0.0
	var first_contact: int = -1
	var contact_ticks: int = 0
	var landing_speed: float = 0.0
	var phase_a: Dictionary = {}
	var phase_b: Dictionary = {}
	var free_impulses: int = 0
	var completed: int = 0
	for i: int in range(720):
		var c: Dictionary = {}
		if kind == "scissor_lift": c.target = -1.25 if i < 360 else -0.65
		if kind == "gear_clutch":
			c.target = 1.0 if i < 240 else -1.0
			c.engaged = i < 240 or i >= 480
		var o: Dictionary = f.step(c)
		if not bool(o.get("finite", false)) or not str(o.get("fault","")).is_empty(): break
		completed += 1
		_check(int(o.actual_steps) == i + 1, kind + ": exact step")
		peak_pin = maxf(peak_pin, float(o.pin_error))
		var receipt: Dictionary = o.receipt
		var effort_cap: float = 16000.0 if kind == "scissor_lift" else (6500.0 if kind == "impact_suspension" else 12000.0)
		var power_cap: float = 60000.0 if kind == "scissor_lift" else (400000.0 if kind == "impact_suspension" else 40000.0)
		_check(absf(float(receipt.effort)) <= effort_cap + 0.01, kind + ": bounded drive effort")
		_check(float(receipt.absolute_work_bound) <= power_cap * DT + 0.01, kind + ": bounded drive impulse work")
		match kind:
			"crank_slider":
				var theta: float = float(o.relative_angle)
				var predicted: float = 15.0 * cos(theta) + sqrt(45.0 * 45.0 - pow(15.0 * sin(theta), 2.0))
				peak_relation = maxf(peak_relation, absf(float(o.output_x) - predicted))
				peak_alignment = maxf(peak_alignment, float(o.guide_y_error))
				min_x = minf(min_x, float(o.output_x))
				max_x = maxf(max_x, float(o.output_x))
			"scissor_lift":
				min_x = minf(min_x, float(o.deck_y))
				max_x = maxf(max_x, float(o.deck_y))
				peak_alignment = maxf(peak_alignment, absf(float(o.deck_angle)))
			"gear_clutch":
				var gear: Dictionary = o.transmission
				_check(bool(gear.admitted) and float(gear.absolute_work_bound) <= 40000.0 * DT + 0.01, kind + ": bounded transmission work")
				_check(maxf(absf(float(gear.input_torque)), maxf(absf(float(gear.output_torque)), absf(float(gear.carrier_reaction_torque)))) <= 12000.01, kind + ": all three torque limits")
				_check(absf(float(gear.input_torque) + float(gear.output_torque) + float(gear.carrier_reaction_torque)) < 0.001, kind + ": explicit housing reaction")
				if i >= 240 and i < 480 and absf(float(gear.impulse)) > 0.000001: free_impulses += 1
			"impact_suspension":
				min_length = minf(min_length, float(o.length))
				max_length = maxf(max_length, float(o.length))
				var vy: float = float(o.chassis_vy)
				peak_deceleration = maxf(peak_deceleration, (previous_v - vy) / DT)
				previous_v = vy
				if int(o.shoe_contacts) > 0:
					contact_ticks += 1
					if first_contact < 0:
						first_contact = i
						landing_speed = vy
		if i == (239 if kind == "gear_clutch" else 359): phase_a = o
		if i == 479: phase_b = o
	var final: Dictionary = f.observation()
	_check(completed == 720 and int(final.actual_steps) == 720, kind + ": complete trajectory")
	_check(peak_pin < 1.0, kind + ": native pin geometry")
	if completed == 720:
		match kind:
			"crank_slider":
				_check(max_x - min_x > 24.0 and peak_relation < 1.5 and peak_alignment < 1.0, kind + ": measured reciprocating kinematics")
			"scissor_lift":
				_check(max_x - min_x > 10.0 and absf(float(final.deck_y) - float(phase_a.deck_y)) > 7.0, kind + ": lifts and lowers actual deck under load")
				_check(peak_alignment < 0.25, kind + ": deck remains guided")
			"gear_clutch":
				_check(float(phase_a.input_omega) > 0.5 and float(phase_a.output_omega) < -0.8 and float(phase_a.ratio_error) < 0.35, kind + ": initial engaged ratio")
				_check(free_impulses == 0 and float(phase_b.input_omega) < -0.5 and float(phase_b.output_omega) < -0.5, kind + ": independent shafts with clutch open")
				_check(float(final.input_omega) < -0.5 and float(final.output_omega) > 0.8 and float(final.ratio_error) < 0.35, kind + ": reversed re-engagement")
			"impact_suspension":
				_check(first_contact >= 0 and contact_ticks > 60 and landing_speed > 20.0, kind + ": actual falling floor contact")
				_check(min_length < 21.0 and float(final.length) > min_length + 3.0 and float(final.length) < 31.0, kind + ": compression and recovery")
				_check(absf(float(final.chassis_vy)) < 5.0 and absf(float(final.shoe_y) - 44.0) < 2.0, kind + ": supported settled load")
				_check(peak_deceleration > 100.0, kind + ": measured chassis deceleration")
	var ids: Array[int] = []
	for part: RigidBody2D in f.bodies: ids.append(part.get_instance_id())
	f.release()
	var release_row: Dictionary = f.step()
	_check(int(release_row.joint_count) == 0 and float(release_row.receipt.effort) == 0, kind + ": actual release")
	var row: Dictionary = {"case": kind, "semantic_ticks": completed, "final": final, "phase_a": phase_a, "phase_b": phase_b,
		"pin_error": peak_pin, "output_min": min_x if is_finite(min_x) else 0.0, "output_max": max_x if is_finite(max_x) else 0.0,
		"relation_error": peak_relation, "alignment_error": peak_alignment, "compression_min": min_length if is_finite(min_length) else 0.0,
		"span_max": max_length, "first_contact": first_contact, "contact_ticks": contact_ticks, "landing_speed": landing_speed,
		"peak_chassis_deceleration": peak_deceleration, "clutch_open_impulses": free_impulses, "timing": f.timing()}
	f.shutdown()
	await process_frame
	for id: int in ids: _check(not is_instance_id_valid(id), kind + ": body retired")
	rows.append(row)

func _continuation(kind: String) -> void:
	var f = Fixture.new()
	var admission: Error = f.setup(root, kind)
	var label: String = kind + "_continuation"
	_check(admission == OK, label + ": original admitted")
	if admission != OK:
		f.shutdown()
		return
	var original_ticks: int = 0
	var post_ticks: int = 0
	var restored: int = 0
	var invalid_refusals: int = 0
	var max_pose_delta: float = 0.0
	var max_velocity_delta: float = 0.0
	for cycle: int in range(2):
		for i: int in range(120):
			var observed: Dictionary = f.step()
			if not bool(observed.get("finite", false)) or not str(observed.get("fault", "")).is_empty(): break
			original_ticks += 1
		var saved: Dictionary = State.capture(f)
		if saved.is_empty(): break
		var portable: Variant = JSON.parse_string(JSON.stringify(saved))
		if not portable is Dictionary: break
		var candidate = Fixture.new()
		var ready: Error = candidate.setup(root, kind)
		_check(ready == OK, label + ": private candidate admitted")
		if ready != OK:
			candidate.shutdown()
			break
		var pristine: Dictionary = State.capture(candidate)
		var invalid: Dictionary = portable.duplicate(true)
		invalid.parts[1].velocity[0] = NAN
		_check(not bool(State.restore(candidate, invalid).ok), label + ": nonfinite motion refused")
		invalid_refusals += 1
		invalid = portable.duplicate(true)
		invalid.parts[0].id = "unknown"
		_check(not bool(State.restore(candidate, invalid).ok), label + ": changed semantic identity refused")
		invalid_refusals += 1
		if not candidate.pins.is_empty() or not candidate.guides.is_empty():
			invalid = portable.duplicate(true)
			invalid.parts[1].position[0] += 500.0
			_check(not bool(State.restore(candidate, invalid).ok), label + ": disconnected geometry refused")
			invalid_refusals += 1
		_check(State.capture(candidate) == pristine, label + ": refusal leaves fresh owner unchanged")
		var receipt: Dictionary = State.restore(candidate, portable)
		_check(bool(receipt.ok), label + ": valid semantic restore: " + str(receipt.reason))
		if not bool(receipt.ok):
			candidate.shutdown()
			break
		restored += 1
		_check(candidate.ticks == int(saved.ticks) and candidate.bridge.manual_step_count() == 0, label + ": semantic offset separate from actual steps")
		_check(not bool(State.restore(candidate, portable).ok), label + ": candidate cannot restore twice")
		for index: int in range(f.bodies.size()):
			max_pose_delta = maxf(max_pose_delta, Body.pose(candidate.bodies[index]).origin.distance_to(Body.pose(f.bodies[index]).origin))
			max_velocity_delta = maxf(max_velocity_delta, Body.velocity(candidate.bodies[index]).distance_to(Body.velocity(f.bodies[index])))
			_check(candidate.bodies[index].get_instance_id() != f.bodies[index].get_instance_id(), label + ": distinct new process-local identity")
		f.shutdown()
		f = candidate
		await process_frame
		for i: int in range(60):
			var observed: Dictionary = f.step()
			if not bool(observed.get("finite", false)) or not str(observed.get("fault","")).is_empty(): break
			post_ticks += 1
	_check(restored == 2 and original_ticks == 240 and post_ticks == 120, label + ": repeated continuation")
	_check(max_pose_delta < 0.01 and max_velocity_delta < 0.01, label + ": immediate public state continuity")
	rows.append({"case": label, "semantic_ticks": original_ticks + post_ticks, "reconstructions": restored,
		"invalid_refusals": invalid_refusals, "immediate_pose_delta": max_pose_delta, "immediate_velocity_delta": max_velocity_delta,
		"final": f.observation()})
	f.shutdown()
	await process_frame

func _finish() -> void:
	var result: Dictionary = {"checks": checks, "failures": failures, "rows": rows, "owner_physically_qualified": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--machinery-output="):
			var file := FileAccess.open(arg.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if file == null: failures.append("Could not write evidence")
			else:
				file.store_string(JSON.stringify(result) + "\n")
				file.close()
	print("JOINT_MACHINERY_ADVANCED_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
