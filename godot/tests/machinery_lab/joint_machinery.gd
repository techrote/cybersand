extends SceneTree
const Fixture = preload("res://scripts/joint_machinery/fixture.gd")
const Act = preload("res://scripts/joint_machinery/actuation.gd")
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func _run() -> void:
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "Selected backend registered")
	if not failures.is_empty():
		_finish()
		return
	for speed: float in [0.0, 0.001, 1.0, 100.0]:
		for inv: float in [0.001, 0.1, 1.0, 100.0]:
			for sign_value: float in [-1.0, 1.0]:
				var j: float = Act.bounded_impulse(100000.0 * sign_value, speed, inv, 100.0, 20.0, DT)
				_check(absf(j) <= 100.0 * DT + 0.000001, "Effort bound")
				_check(absf(j * speed) + 0.5 * inv * j * j <= 20.0 * DT + 0.000001, "Absolute work bound")
				_check(j * sign_value > 0.0, "Requested direction")
	_check(Act.bounded_impulse(10, 0, 1, 100, 0, DT) == 0.0, "Zero power admits no impulse from rest")
	_check(Act.bounded_impulse(NAN, 1, 1, 100, 1, DT) == 0.0, "Nonfinite request refused")
	_check(Act.bounded_impulse(10, 1, -1, 100, 1, DT) == 0.0, "Negative inverse mass refused")
	for kind: String in Fixture.KINDS:
		await _specimen(kind, false)
	await _specimen("loaded_hinge", true)
	_finish()

func _specimen(kind: String, overload: bool) -> void:
	var f = Fixture.new()
	var admission: Error = f.setup(root, kind)
	var label: String = kind + ("_limited" if overload else "")
	_check(admission == OK, label + " admission")
	if admission != OK:
		f.shutdown()
		await process_frame
		return
	var start: Dictionary = f.observation()
	var worst_pin: float = 0.0
	var worst_momentum: float = 0.0
	var worst_angular: float = 0.0
	var worst_effort: float = 0.0
	var worst_work: float = 0.0
	var high: float = -INF
	var low: float = INF
	var saturated: int = 0
	var slack: int = 0
	var taut: int = 0
	var finite: bool = true
	var reached: Dictionary = {}
	var brake_start: float = 0.0
	var brake_end: float = 0.0
	var previous: int = 0
	var complete: int = 0
	for i: int in range(720):
		var c: Dictionary = {}
		if overload: c.effort = 1000.0
		if kind == "reaction_wheel" and i >= 240 and i < 480:
			c.mode = "brake"
			if i == 240: brake_start = absf(float(f.observation().relative_omega))
		if kind == "reaction_wheel" and i >= 480: c.target = -1.0
		if kind == "four_bar": c.target = -0.95 if i < 360 else -0.45
		var o: Dictionary = f.step(c)
		if not bool(o.get("finite", false)) or not str(o.get("fault", "")).is_empty():
			finite = false
			break
		complete += 1
		_check(int(o.actual_steps) == previous + 1, label + " actual step once")
		previous = int(o.actual_steps)
		var receipt: Dictionary = o.receipt
		var effort_cap: float = 1000.0 if overload else (12000.0 if kind in ["loaded_hinge", "reaction_wheel", "four_bar"] else 2000.0)
		var power_cap: float = 40000.0 if kind in ["loaded_hinge", "reaction_wheel", "four_bar"] else (100000.0 if kind == "tether" else 10000.0)
		worst_effort = maxf(worst_effort, absf(float(receipt.effort)))
		worst_work = maxf(worst_work, float(receipt.absolute_work_bound))
		_check(absf(float(receipt.effort)) <= effort_cap + 0.01, label + " effort ceiling")
		_check(float(receipt.absolute_work_bound) <= power_cap * DT + 0.01, label + " impulse-work bound")
		worst_pin = maxf(worst_pin, float(o.pin_error))
		worst_momentum = maxf(worst_momentum, float(o.momentum))
		worst_angular = maxf(worst_angular, absf(float(o.angular_momentum) - float(start.angular_momentum)))
		var observed: float = float(o.relative_angle) if kind in ["loaded_hinge", "four_bar"] else float(o.length)
		high = maxf(high, observed)
		low = minf(low, observed)
		if bool(receipt.saturated): saturated += 1
		if bool(receipt.get("slack", false)): slack += 1
		if kind == "tether" and float(receipt.impulse) < -0.000001: taut += 1
		if i == 359: reached = o
		if i == 479: brake_end = absf(float(o.relative_omega))
	var final: Dictionary = f.observation()
	_check(complete == 720 and finite, label + " complete finite actual trajectory")
	_check(int(final.actual_steps) == 720 and int(final.ticks) == 720, label + " no omitted steps")
	if kind in ["loaded_hinge", "reaction_wheel", "four_bar"]:
		_check(worst_pin < 1.0, label + " actual pin error < 1 cell")
	match kind:
		"loaded_hinge":
			if overload:
				_check(saturated > 100, label + " actual sustained saturation")
				_check(float(final.relative_angle) > -0.2, label + " finite effort cannot attain unloaded target")
			else:
				_check(float(final.relative_angle) < -0.2, label + " genuine upward motion against gravity")
				_check(absf(float(final.relative_angle) + 0.8) < 0.6, label + " loaded tracking error")
			_check(low >= -1.45 and high <= 1.45, label + " native angular limit envelope")
		"reaction_wheel":
			_check(brake_start > 0.5 and brake_end < 0.15, label + " actual braking")
			_check(float(final.relative_omega) < -0.5, label + " reverse drive")
			_check(worst_momentum < 0.1 and worst_angular < 1.0, label + " isolated reciprocal momentum")
		"four_bar":
			_check(absf(float(reached.get("relative_angle", 0.0)) + 0.95) < 0.2 and absf(float(final.relative_angle) + 0.45) < 0.2, label + " both linkage targets")
			_check(absf(wrapf(Body.pose(f.bodies[2]).get_rotation(), -PI, PI)) < 0.15, label + " parallel crossbar orientation")
		"oscillator":
			_check(low < 65.0 and absf(float(final.length) - 48.0) < 2.0, label + " actual spring settling")
			_check(worst_momentum < 0.1 and worst_angular < 1.0, label + " free pair reciprocal momentum")
		"tether":
			_check(slack > 0 and taut > 0, label + " slack and actual tensile phases")
			_check(float(final.length) < 130.0, label + " finite hanging extension")
		"guided_suspension":
			_check(high > 40.0 and absf(float(final.length) - (45.0 + 3.0 * 156.0 / 60.0)) < 5.0, label + " compliance under gravity")
			_check(absf(Body.pose(f.bodies[1]).origin.x) < 1.0, label + " actual guide lateral error")
	var ids: Array[int] = []
	for p: RigidBody2D in f.bodies: ids.append(p.get_instance_id())
	var invalid: Dictionary = Act.rotary(f.bodies[0], f.bodies[0], "torque", 10, 1, 1, 1, 10, 10, DT)
	_check(not bool(invalid.admitted), label + " self pair refused")
	f.release()
	var released: Dictionary = f.step()
	_check(int(released.joint_count) == 0 and float(released.receipt.effort) == 0.0, label + " constraint and effort retirement")
	for i: int in range(ids.size()):
		_check(f.bodies[i].get_instance_id() == ids[i], label + " release retains body identity")
	var timing: Dictionary = f.timing()
	var row: Dictionary = {"case": label, "semantic_ticks": complete, "pin_error_cells": worst_pin, "momentum_max": worst_momentum,
		"angular_momentum_delta_max": worst_angular, "peak_effort": worst_effort, "peak_work_bound": worst_work,
		"saturated_ticks": saturated, "slack_ticks": slack, "taut_ticks": taut, "range": [low if complete > 0 else 0, high if complete > 0 else 0],
		"start": start, "final": final, "brake_start": brake_start, "brake_end": brake_end, "timing": timing}
	var retiring: Array[RID] = []
	for part: RigidBody2D in f.bodies: retiring.append(part.get_rid())
	f.shutdown()
	await process_frame
	_check(f.bodies.is_empty() and f.joints.is_empty() and f.bridge == null, label + " owner inventory emptied")
	# Node lifetime is observable without reading freed physics handles.
	for id: int in ids: _check(not is_instance_id_valid(id), label + " body node retired")
	rows.append(row)

func _finish() -> void:
	var result: Dictionary = {"checks": checks, "failures": failures, "rows": rows, "owner_physically_qualified": false}
	var serialized: String = JSON.stringify(result)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--machinery-output="):
			var file := FileAccess.open(arg.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if file == null:
				failures.append("Could not write evidence receipt")
			else:
				file.store_string(serialized + "\n")
				file.close()
	print("JOINT_MACHINERY_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
