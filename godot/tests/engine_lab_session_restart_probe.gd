extends SceneTree

# Optional public-operation comparison. The baseline is an exact source overlay
# supplied explicitly by the caller; ordinary execution loads the current Lab.
# A ten-second trace restarted after three seconds must still be active eight
# seconds later. No engine or native implementation is changed by this probe.
const Support = preload("res://tests/test_workbench_engine_lab_sessions.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var source: String = OS.get_environment("CYBERSAND_ENGINE_LAB_COMPARE_SCRIPT")
	if source.is_empty(): source = "res://scripts/workbench_engine_lab.gd"
	var script = load(source)
	var host = Support.Host.new()
	var workbench = Support.Workbench.new()
	var lab = script.new()
	root.add_child(host)
	host.add_child(workbench)
	lab.host = host
	lab.workbench = workbench
	lab.hide()
	workbench.add_child(lab)
	lab._status = Label.new()
	lab.add_child(lab._status)
	lab._output = TextEdit.new()
	lab.add_child(lab._output)
	var workers := SpinBox.new()
	workers.max_value = 32
	lab.add_child(workers)
	lab._widgets["workers"] = workers
	var started: int = Time.get_ticks_usec()
	lab.start_pose_trace(false)
	await create_timer(3.0).timeout
	lab.finish_pose_trace()
	var restarted: int = Time.get_ticks_usec()
	lab.start_pose_trace(false)
	await create_timer(8.0).timeout
	var observed: int = Time.get_ticks_usec()
	var retained: bool = lab._trace_running and host.workbench_pose_trace.active
	print("ENGINE_LAB_RESTART_COMPARISON ", JSON.stringify({
		"script":source, "script_sha256":FileAccess.get_sha256(source),
		"first_start_usec":started, "restart_usec":restarted, "observed_usec":observed,
		"elapsed_from_first_seconds":float(observed-started)/1000000.0,
		"elapsed_from_restart_seconds":float(observed-restarted)/1000000.0,
		"new_trace_retained":retained, "completed_traces":host.probe.finished,
		"expected":"Second requested ten-second trace remains active eight seconds after restart"}))
	lab.finish_pose_trace()
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if retained else 1)
