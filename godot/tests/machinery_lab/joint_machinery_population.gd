extends SceneTree
const Population = preload("res://scripts/joint_machinery/population.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func _run() -> void:
	for count: int in Population.COUNTS:
		for mode: String in Population.MODES:
			await _case(count, mode)
	_finish()

func _case(count: int, mode: String) -> void:
	var f = Population.new()
	var label: String = "%s_%d" % [mode, count]
	var admitted: Error = f.start_population(root, count, mode)
	_check(admitted == OK, label + ": real space admitted")
	if admitted != OK:
		f.shutdown()
		return
	for tick: int in range(360):
		if not f.advance_population(): break
	var row: Dictionary = f.population_receipt()
	_check(int(row.ticks) == 360 and int(row.actual_steps) == 360 and int(row.measured_ticks) == 300, label + ": complete warmup/measurement steps")
	_check(int(row.body_count) == count and int(row.joint_count) == int(row.expected_joints), label + ": matched topology inventory")
	_check(str(row.fault).is_empty() and float(row.max_pin_error_cells) < 1.0, label + ": finite bounded constraint geometry")
	_check(float(row.semantic_steps_per_second) > 0.0 and int(row.observed_step.samples) == 300 and int(row.solver.samples) == 300, label + ": actual observation and solver samples")
	if mode == "sleeping_loop":
		_check(int(row.min_sleeping) == count and int(row.peak_active) == 0, label + ": maintained all-sleeping cohort")
	else:
		_check(int(row.peak_active) > 0 and int(row.min_sleeping) < count, label + ": real active cohort")
	row["retirement"] = f.retire_population()
	_check(bool(row.retirement.empty_owner) and int(row.retirement.retired_nodes) == int(row.retirement.expected_nodes), label + ": all registered nodes retired")
	rows.append(row)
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
	print("JOINT_MACHINERY_POPULATION_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
