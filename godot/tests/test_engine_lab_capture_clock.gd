extends SceneTree

# Execute the real Lab capture state machine with a controlled monotonic clock
# and copied counters. This isolates the capped-delta defect without sleeping
# for ninety seconds or claiming that a mock World is native/browser evidence.
const Lab = preload("res://scripts/workbench_engine_lab.gd")
const PoseTrace = preload("res://scripts/workbench_pose_trace.gd")
var checks := 0
var failures: Array[String] = []
var files: Array[String] = []

class WorkbenchStub extends Control:
	var applied := {"fixture":"capture_clock"}

class HostStub extends Control:
	var paused := false
	var scripted := false
	var scripted_releases := 0
	var workbench_pose_trace := PoseTrace.new()
	var trace_results: Array[Dictionary] = []

	func engine_lab_set_scripted_input(enabled: bool) -> bool:
		if enabled and paused: return false
		scripted = enabled
		if not enabled: scripted_releases += 1
		return true

	func begin_workbench_pose_trace(settings: Dictionary) -> bool:
		return workbench_pose_trace.begin(settings)

	func finish_workbench_pose_trace() -> Dictionary:
		var result: Dictionary = workbench_pose_trace.finish()
		trace_results.append(result)
		return result

class ClockLab extends Lab:
	var now_usec := 1000000
	var native_ticks := 100
	var rapier_steps := 100
	var process_frames := 10
	var reports: Array[Dictionary] = []

	func _monotonic_usec() -> int:
		return now_usec

	func configuration() -> Dictionary:
		return {"fixture":"controlled_wall_clock", "fixed_quanta_unchanged":true}

	func _sample() -> Dictionary:
		return {"time_usec":now_usec, "native_ticks":native_ticks, "rapier_steps":rapier_steps,
			"process_frames":process_frames, "physics_frames":process_frames*2,
			"render_uploaded_serial":process_frames, "guard":{"finite_edge":2},
			"fps_now":3, "frame_time_ms":1000.0/30.0}

	func _write_benchmark(report: Dictionary) -> void:
		reports.append(report.duplicate(true))

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, explanation: String) -> void:
	checks += 1
	if not value:
		failures.append(explanation)
		push_error("ENGINE_LAB_CAPTURE_CLOCK: "+explanation)

func _advance(lab: ClockLab, usec: int, delta: float = 1.0/30.0) -> void:
	lab.now_usec = usec
	lab.process_frames += 1
	if not lab.host.paused:
		lab.native_ticks += 2
		lab.rapier_steps += 2
	lab._process(delta)

func _trace_summary(report: Dictionary) -> Dictionary:
	var path: String = str(report.get("path",""))
	check(not path.is_empty() and FileAccess.file_exists(path),"original pose JSONL was written")
	if path.is_empty() or not FileAccess.file_exists(path): return {}
	files.append(path)
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	var header: Dictionary = JSON.parse_string(lines[0])
	var summary: Dictionary = JSON.parse_string(lines[-1])
	check(header.type == "header" and header.schema == PoseTrace.SCHEMA,
		"pose header and schema stay intact")
	var expected: Dictionary = JSON.parse_string(JSON.stringify(report.capture_clock))
	check(summary.type == "summary" and summary.capture_clock == expected,
		"original pose footer retains exact capture clock metadata")
	return summary

func _run() -> void:
	var host := HostStub.new()
	var workbench := WorkbenchStub.new()
	var lab := ClockLab.new()
	root.add_child(host)
	host.add_child(workbench)
	workbench.add_child(lab)
	lab.host = host
	lab.workbench = workbench
	lab._status = Label.new()
	lab._output = TextEdit.new()
	lab.add_child(lab._status)
	lab.add_child(lab._output)
	check(lab.process_mode == Node.PROCESS_MODE_ALWAYS,"wall capture remains processable while SceneTree is paused")
	check(not lab.is_processing(),"idle Lab adds no per-frame capture callback")

	lab.start_benchmark(true)
	var start: int = lab.now_usec
	var deadline: int = int(lab.capture_clock_status().deadline_usec)
	check(lab._capturing and host.scripted and deadline-start == 10000000,"benchmark owns an exact ten-second monotonic deadline")
	lab.now_usec += 900000
	lab.start_benchmark(false)
	lab.start_pose_trace(false)
	check(int(lab.capture_clock_status().started_usec) == start and not lab._trace_running,
		"duplicate benchmark and trace requests preserve active capture")
	for frame: int in range(1,10): _advance(lab,start+frame*1000000)
	check(lab._capturing and lab.reports.is_empty(),"one-FPS capture does not finish before ten wall seconds")
	check(float(lab.capture_clock_status().process_delta_seconds) < 0.31,
		"capped process delta is recorded separately from nine seconds of wall time")
	host.paused = true
	lab.hide()
	var native_before_pause: int = lab.native_ticks
	_advance(lab,deadline-1)
	check(lab._capturing,"deadline comparison retains microsecond precision")
	_advance(lab,deadline+250000)
	check(not lab._capturing and not host.scripted and not lab.is_processing(),
		"first available callback completes hidden paused capture and releases scripted input")
	check(lab.native_ticks == native_before_pause,"diagnostic completion never advances paused native counters")
	check(lab.reports.size() == 1,"exactly one original clock report is emitted")
	var report: Dictionary = lab.reports[0]
	var clock: Dictionary = report.capture_clock
	check(report.schema == "engine-lab-001-actual-clock-v1" and is_equal_approx(report.elapsed_seconds,10.25),
		"existing clock schema and actual elapsed wall seconds are preserved")
	check(clock.owner == "Time.get_ticks_usec" and clock.timer == "none" and clock.first_callback_after_deadline,
		"completion receipt proves the monotonic first-callback contract")
	check(clock.deadline_lateness_usec == 250000 and clock.process_delta_seconds < 0.4,
		"slow-render lateness and capped engine delta remain distinguishable")
	check(report.counts.native_ticks == report.after.native_ticks-report.before.native_ticks \
		and report.counts.rapier_steps == report.after.rapier_steps-report.before.rapier_steps \
		and report.guard_delta.finite_edge == 0,"native, Rapier and guard counts remain actual sample differences")
	_advance(lab,deadline+2000000)
	check(lab.reports.size() == 1,"later callbacks cannot duplicate completed report")
	lab.start_benchmark(false)
	check(not lab._capturing,"paused session still refuses capture admission")

	host.paused = false
	lab.start_pose_trace(true)
	var old_deadline: int = int(lab.capture_clock_status().deadline_usec)
	_advance(lab,lab.now_usec+2000000)
	lab.finish_pose_trace()
	check(not lab._capturing and not host.scripted and host.trace_results.size() == 1,
		"manual trace Stop finalizes once and releases scripted input")
	var partial: Dictionary = _trace_summary(host.trace_results[-1])
	check(partial.capture_clock.completion_reason == "manual_stop" \
		and not partial.capture_clock.first_callback_after_deadline,"partial trace explicitly records manual completion")
	lab.finish_pose_trace()
	check(host.trace_results.size() == 1,"duplicate Stop does not rewrite a trace")
	lab.start_pose_trace(false)
	var replacement_deadline: int = int(lab.capture_clock_status().deadline_usec)
	_advance(lab,old_deadline+1)
	check(lab._capturing and host.trace_results.size() == 1,
		"previous trace's ten-second boundary cannot stop a newer trace")
	host.workbench_pose_trace._events_dropped = 4
	_advance(lab,replacement_deadline+500000)
	var completed: Dictionary = _trace_summary(host.trace_results[-1])
	check(completed.capture_clock.completion_reason == "deadline" \
		and completed.capture_clock.first_callback_after_deadline \
		and completed.events_dropped == 4,"pose footer retains deadline evidence independently of event loss")
	check(not lab._capturing and host.trace_results.size() == 2,"new trace completes once at its own deadline")

	lab.start_benchmark(true)
	var reports_before: int = lab.reports.size()
	workbench.remove_child(lab)
	check(not lab._capturing and not host.scripted and lab.reports.size() == reports_before,
		"F2-style tree retirement cancels clock capture without a stale file or scripted pilot")
	check(lab.capture_clock_status().completion_reason == "session_retired","cancelled capture retains truthful termination reason")
	workbench.add_child(lab)
	lab.start_pose_trace(true)
	_advance(lab,lab.now_usec+1000000)
	workbench.remove_child(lab)
	check(not lab._capturing and not host.scripted and host.trace_results.size() == 3,
		"pose teardown finalizes exactly one partial trace before owner retirement")
	var retired: Dictionary = _trace_summary(host.trace_results[-1])
	check(retired.capture_clock.completion_reason == "session_retired",
		"original retired pose trace discloses early termination")
	lab.free()
	host.free()
	for path: String in files: DirAccess.remove_absolute(path)
	print("ENGINE_LAB_CAPTURE_CLOCK_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"scope":"actual Lab and pose writer; controlled monotonic timestamps/counters; no browser or native-throughput claim"}))
	quit(int(not failures.is_empty()))
