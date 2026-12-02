extends "res://tests/test_workbench_canvas.gd"

# A second OS process reuses only the preceding canvas writer's isolated user
# profile. The driver supplies the writer PID and the closed saved-file digest;
# missing or unrelated inputs fail before this process constructs a World.
var restart_output := ""
var writer_process_id := 0
var expected_saved_sha256 := ""
var saved_name := ""
var saved_relative_path := ""
var saved_path := ""
var saved_sha256 := ""
var readback_completed := false
var refusal_witnesses: Dictionary = {}


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): restart_output = argument.trim_prefix("--wb-evidence=")
		if argument.begins_with("--wb-writer-pid="): writer_process_id = int(argument.trim_prefix("--wb-writer-pid="))
		if argument.begins_with("--wb-saved-sha256="): expected_saved_sha256 = argument.trim_prefix("--wb-saved-sha256=")
	saved_name = OS.get_environment("CYBERSAND_WORKBENCH_TEST_NAME")
	if saved_name.is_empty(): saved_name = "canvas-regression"
	OS.set_environment("CYBERSAND_WORKBENCH_REOPEN", "1")
	super._initialize()


func run() -> void:
	check(writer_process_id > 0 and writer_process_id != OS.get_process_id(),
		"reopen uses a distinct OS process from the completed writer")
	check(not restart_output.is_empty(), "reopen has an explicit evidence destination")
	check(expected_saved_sha256.length() == 64 and expected_saved_sha256.is_valid_hex_number(),
		"reopen requires the writer's closed-file SHA-256")
	saved_path = Setup._path(saved_name)
	saved_relative_path = "workbench/setup-" + saved_name + ".json"
	check(not saved_path.is_empty() and FileAccess.file_exists(saved_path),
		"the preceding writer's named save exists in the reused isolated profile")
	if not saved_path.is_empty() and FileAccess.file_exists(saved_path):
		saved_sha256 = FileAccess.get_sha256(saved_path)
	check(not saved_sha256.is_empty() and saved_sha256 == expected_saved_sha256,
		"saved input matches the externally captured writer digest before startup")
	if failures == 0:
		# The inherited branch launches the actual feature launcher/Main, calls
		# the existing Load owner, inspects native cells and Rapier actors, then
		# completes one acknowledged native tick and shuts Main down normally.
		await super.run()
		check(readback_completed, "the saved-document native inspection actually completed")
	_emit_restart_receipt()
	quit(0 if failures == 0 else 1)


func inspect() -> void:
	var before_checks: int = failures
	await super.inspect()
	if failures != before_checks: return
	readback_completed = true
	var retained: Dictionary = panel.applied.duplicate(true)
	var native: Dictionary = main.simulation_worker.paint_state()
	var epoch: int = main._physical_epoch
	var missing_name := "wb-reopen-absent-" + str(OS.get_process_id())
	if check(not FileAccess.file_exists(Setup._path(missing_name)), "missing-file refusal fixture is actually absent"):
		refusal_witnesses["missing"] = _refused_unchanged(missing_name, retained, native, epoch)
	var corrupt_name := "wb-reopen-corrupt-" + str(OS.get_process_id())
	var corrupt_path := Setup._path(corrupt_name)
	if check(not FileAccess.file_exists(corrupt_path), "corrupt-file refusal uses a fresh fixture name"):
		var file := FileAccess.open(corrupt_path, FileAccess.WRITE)
		if check(file != null, "corrupt saved-input fixture opens in the isolated profile"):
			file.store_string("{")
			file.close()
			refusal_witnesses["corrupt"] = _refused_unchanged(corrupt_name, retained, native, epoch)
			check(FileAccess.get_file_as_string(corrupt_path) == "{", "refused corrupt input is preserved for recovery")
	panel._name.text = saved_name
	check(refusal_witnesses.get("missing", false) and refusal_witnesses.get("corrupt", false),
		"both missing and corrupt saved inputs refuse without changing the restored World")
	check(FileAccess.get_sha256(saved_path) == saved_sha256, "reopen and refusal paths preserve the original saved bytes")


func _refused_unchanged(name: String, retained: Dictionary, native: Dictionary, epoch: int) -> bool:
	panel._name.text = name
	var refused: bool = not panel.load_setup()
	var current: Dictionary = main.simulation_worker.paint_state()
	var unchanged: bool = panel.applied == retained and main.pending_microscenario_apply.is_empty() \
		and main._physical_epoch == epoch and current.generation == native.generation \
		and current.revision == native.revision and current.tick == native.tick
	check(refused and unchanged, "missing/corrupt Load preserves acknowledged native and authored authority: " + name)
	return refused and unchanged


func _emit_restart_receipt() -> void:
	var record := {"schema":"wb-canvas-reopen-v1", "checks":checks, "failures":failures,
		"graphical":DisplayServer.get_name() != "headless", "process_id":OS.get_process_id(),
		"writer_process_id":writer_process_id, "user_data_dir":OS.get_user_data_dir(),
		"saved_name":saved_name, "saved_relative_path":saved_relative_path,
		"saved_file_sha256":saved_sha256, "expected_saved_file_sha256":expected_saved_sha256,
		"saved_file_sha256_after":FileAccess.get_sha256(saved_path) if FileAccess.file_exists(saved_path) else "",
		"reopen_mode":OS.get_environment("CYBERSAND_WORKBENCH_REOPEN") == "1",
		"readback_completed":readback_completed, "refusal_witnesses":refusal_witnesses,
		"elapsed_ms":Time.get_ticks_msec() - start_ms}
	if not restart_output.is_empty():
		DirAccess.make_dir_recursive_absolute(restart_output)
		var file := FileAccess.open(restart_output.path_join("canvas-reopen.json"), FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record, "  "))
			file.close()
		else:
			check(false, "restart receipt can be written")
			record.failures = failures
			record.checks = checks
	print("WB_CANVAS_REOPEN ", JSON.stringify(record))
