extends SceneTree

# The production Window and real Godot Timers consume copied observations from
# small supported-interface hosts. The separate test_workbench_engine_lab and
# test_workbench_pose_trace fixtures retain actual native/physical coverage.
const EngineLab = preload("res://scripts/workbench_engine_lab.gd")
const Trace = preload("res://scripts/workbench_pose_trace.gd")
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []

class Actor extends RefCounted:
	var tick: int = 30

class Worker extends RefCounted:
	func engine_lab_pixel_pacing() -> Dictionary:
		return {"target_hz":60, "sample_wake":true}

class Probe extends RefCounted:
	var finished: int = 0
	var scripted: bool = false
	var scripted_changes: int = 0
	var last_trace: Dictionary = {}

class Workbench extends Control:
	var applied: Dictionary = {"session":"fixture"}
	var selected: int = 1
	func pilot_id() -> int:
		return selected

class Host extends Control:
	var paused: bool = false
	var latest_snapshot: Dictionary = {"tick_index":100, "render_world_generation":1}
	var physical_actor_session = Actor.new()
	var simulation_worker = Worker.new()
	var workbench_pose_trace = Trace.new()
	var _microscenario_request_serial: int = 1
	var pending_microscenario_apply: Dictionary = {}
	var engine_lab_scripted_input: bool = false
	var engine_lab_replay_active: bool = false
	var render_snapshot_hz: int = 60
	var engine_lab_ack_delay_frames: int = 0
	var engine_lab_wait_native_sample: bool = true
	var last_uploaded_render_snapshot_serial: int = 14
	var workbench_presentation_totals: Dictionary = {"budget_vetoes":0}
	var frame_time_ms: float = 16.0
	var probe = Probe.new()
	var admit_scripted: bool = true
	func material_publication_status() -> Dictionary:
		return {"requested_mode":"full", "backend":"full"}
	func engine_lab_set_scripted_input(enabled: bool) -> bool:
		if enabled and not admit_scripted: return false
		engine_lab_scripted_input = enabled
		probe.scripted = enabled
		probe.scripted_changes += 1
		return true
	func begin_workbench_pose_trace(settings: Dictionary) -> bool:
		return workbench_pose_trace.begin(settings)
	func finish_workbench_pose_trace() -> Dictionary:
		if workbench_pose_trace.active: probe.finished += 1
		probe.last_trace = workbench_pose_trace.finish()
		return probe.last_trace

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("ENGINE_LAB_SESSION: " + label)

func _fixture() -> Dictionary:
	var host := Host.new()
	var workbench := Workbench.new()
	var lab = EngineLab.new()
	root.add_child(host)
	host.add_child(workbench)
	lab.host = host
	lab.workbench = workbench
	lab.hide()
	workbench.add_child(lab)
	var status := Label.new()
	lab.add_child(status)
	lab._status = status
	var output := TextEdit.new()
	lab.add_child(output)
	lab._output = output
	var workers := SpinBox.new()
	workers.max_value = 32
	lab.add_child(workers)
	lab._widgets["workers"] = workers
	return {"host":host, "workbench":workbench, "lab":lab}

func _await_finished(lab: Window) -> void:
	var deadline: int = Time.get_ticks_msec() + 2000
	while lab._capturing and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not lab._capturing, "owned timer completes within bounded wait")

func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _trace_has_cancellation(path: String) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return false
	while not file.eof_reached():
		var row: Variant = JSON.parse_string(file.get_line())
		if row is Dictionary and row.get("event","") == "engine_lab_capture_cancelled":
			return true
	return false

func _request_ownership() -> void:
	var fixture: Dictionary = _fixture()
	var lab: Window = fixture.lab
	var host: Host = fixture.host
	check(not lab.is_processing(), "idle capture adds no process observer")
	lab.start_pose_trace(false)
	var first_timer: Timer = lab._capture_timer
	var first_serial: int = lab._capture_serial
	check(lab._capturing and lab._trace_running and first_timer.get_parent() == lab,
		"first trace owns a one-shot Timer under its Window")
	check(first_timer.one_shot and first_timer.ignore_time_scale,
		"capture deadline measures wall time independently of simulation time scale")
	lab.finish_pose_trace()
	check(host.probe.finished == 1 and first_timer.is_stopped() and not lab.is_processing(),
		"Stop completes exactly one trace and stops its Timer and observer")
	lab.start_pose_trace(false)
	var second_timer: Timer = lab._capture_timer
	var second_serial: int = lab._capture_serial
	check(second_serial > first_serial and second_timer != first_timer,
		"restart owns a distinct request and Timer")
	first_timer.timeout.emit()
	check(lab._capturing and lab._trace_running and host.probe.finished == 1,
		"late old timeout cannot complete a restarted trace")
	lab.start_benchmark(false)
	check(lab._capture_serial == second_serial and lab._capture_timer == second_timer,
		"duplicate capture action does not replace the active request")
	# This copied-host cleanup control intentionally compresses its own clock;
	# the separate native fixture keeps the production ten-second interval.
	lab._capture_deadline_usec = Time.get_ticks_usec()
	second_timer.start(0.02)
	await _await_finished(lab)
	check(host.probe.finished == 2 and not host.workbench_pose_trace.active,
		"new request completes only through its own timeout")
	check(not is_instance_valid(first_timer), "retired Timer leaves the ordinary scene tree")
	observations.append({"case":"stop_restart", "first_request":first_serial,
		"second_request":second_serial, "completed_traces":host.probe.finished})
	host.queue_free()
	await process_frame

func _cancellation_and_boundaries() -> void:
	var fixture: Dictionary = _fixture()
	var lab: Window = fixture.lab
	var host: Host = fixture.host
	var workbench: Workbench = fixture.workbench
	lab.start_benchmark(true)
	var abandoned_serial: int = lab._capture_serial
	check(lab._capturing and host.probe.scripted, "scripted benchmark owns its input")
	lab.cancel_capture("Cancelled by user.")
	var cancelled: Dictionary = JSON.parse_string(lab._output.text)
	check(not lab._capturing and not host.probe.scripted and lab._capture_timer == null,
		"Cancel releases Timer and scripted input without finishing a rate report")
	check(cancelled.get("capture_status","") == "cancelled" and not cancelled.has("native_hz"),
		"cancelled result does not claim a completed benchmark")
	lab.start_benchmark(false)
	lab._capture_timeout(abandoned_serial)
	check(lab._capturing, "cancelled benchmark completion cannot finish a successor")
	lab.cancel_capture()
	for boundary: String in ["world", "request", "pending", "actor", "pilot", "pause"]:
		lab.start_benchmark(true)
		check(lab._capturing, boundary + " control starts an ordinary capture")
		match boundary:
			"world": host.latest_snapshot.render_world_generation += 1
			"request": host._microscenario_request_serial += 1
			"pending": host.pending_microscenario_apply = {"serial":99}
			"actor": host.physical_actor_session = Actor.new()
			"pilot": workbench.selected += 1
			"pause": host.paused = true
		await process_frame
		await process_frame
		check(not lab._capturing and not host.probe.scripted,
			boundary + " transition cancels before a combined rate can be published")
		host.pending_microscenario_apply.clear()
		host.paused = false
	lab.start_pose_trace(true)
	host.latest_snapshot.render_world_generation += 1
	await process_frame
	await process_frame
	var partial: Dictionary = JSON.parse_string(lab._output.text)
	check(partial.get("capture_status","") == "cancelled" and partial.has("partial_trace"),
		"cancelled trace is clearly classified and retains its partial evidence")
	check(_trace_has_cancellation(str(host.probe.last_trace.get("path",""))),
		"saved partial trace itself records the cancellation reason")
	lab.start_benchmark(false)
	host.latest_snapshot.tick_index = 1
	lab._capture_deadline_usec = Time.get_ticks_usec()
	lab._capture_timer.timeout.emit()
	check(not lab._capturing and "counters restarted" in lab._status.text,
		"restarted observed counters refuse a negative completed rate")
	host.queue_free()
	await process_frame

func _admission_and_exit() -> void:
	var fixture: Dictionary = _fixture()
	var lab: Window = fixture.lab
	var host: Host = fixture.host
	host.paused = true
	lab.start_benchmark(false)
	check(not lab._capturing, "paused Workbench refuses new capture")
	host.paused = false
	host.pending_microscenario_apply = {"serial":2}
	lab.start_pose_trace(false)
	check(not lab._capturing, "pending replacement refuses new capture")
	host.pending_microscenario_apply.clear()
	host.workbench_pose_trace.begin({"owner":"other caller"})
	var calls_before: int = host.probe.scripted_changes
	lab.start_pose_trace(true)
	check(not lab._capturing and host.workbench_pose_trace.active \
		and host.probe.scripted_changes == calls_before,
		"refused trace admission neither finishes another capture nor changes its input")
	host.finish_workbench_pose_trace()
	host.engine_lab_scripted_input = true
	lab.start_benchmark(true)
	check(not lab._capturing and host.engine_lab_scripted_input,
		"another scripted-input owner is retained on refusal")
	host.engine_lab_scripted_input = false
	host.admit_scripted = false
	lab.start_pose_trace(true)
	check(not lab._capturing and not host.workbench_pose_trace.active,
		"refused scripted input closes only the newly prepared trace")
	host.admit_scripted = true
	lab.start_pose_trace(true)
	var probe: Probe = host.probe
	var trace = host.workbench_pose_trace
	var finished_before: int = probe.finished
	host.queue_free()
	await process_frame
	await process_frame
	check(not probe.scripted and not trace.active and probe.finished == finished_before + 1,
		"normal scene exit completes owned cleanup once")
	check(_trace_has_cancellation(str(probe.last_trace.get("path",""))),
		"scene-exit partial trace records session-close cancellation")

func _benchmark_completion() -> void:
	var fixture: Dictionary = _fixture()
	var lab: Window = fixture.lab
	var host: Host = fixture.host
	lab.start_benchmark(false)
	host.latest_snapshot.tick_index += 5
	host.physical_actor_session.tick += 3
	host.last_uploaded_render_snapshot_serial += 2
	lab._capture_deadline_usec = Time.get_ticks_usec()
	lab._capture_timer.start(0.02)
	await _await_finished(lab)
	var display: Dictionary = JSON.parse_string(lab._output.text)
	var report: Dictionary = _read_json(str(display.get("path","")))
	check(report.get("capture_status","") == "completed" \
		and report.get("counts",{}).get("native_ticks",-1) == 5 \
		and report.get("counts",{}).get("rapier_steps",-1) == 3,
		"unchanged session publishes the observed counter differences")
	check(report.has("session_identity") and report.has("capture_request") \
		and not lab.is_processing() and lab._capture_before.is_empty(),
		"completed report identifies its session and clears retained sample state")
	var first_path: String = str(display.get("path",""))
	lab.start_benchmark(false)
	lab._capture_deadline_usec = Time.get_ticks_usec()
	lab._capture_timer.timeout.emit()
	display = JSON.parse_string(lab._output.text)
	check(str(display.get("path","")) != first_path,
		"rapid repeat captures cannot overwrite the earlier same-second report")
	host.queue_free()
	await process_frame

func _monotonic_capture_deadline() -> void:
	var fixture: Dictionary = _fixture()
	var lab: Window = fixture.lab
	var host: Host = fixture.host
	lab.start_benchmark(false)
	var timer: Timer = lab._capture_timer
	var serial: int = lab._capture_serial
	var owner: Dictionary = lab._capture_owner.duplicate(true)
	var deadline: int = lab._capture_deadline_usec
	check(deadline == int(lab._capture_before.time_usec) + int(EngineLab.BENCH_SECONDS * 1000000.0),
		"benchmark deadline starts at its actual monotonic counter sample")
	# Deliberately deliver the current request's Timer early, without modifying
	# either production duration or deadline. No completed report may appear.
	timer.timeout.emit()
	check(lab._capturing and lab._output.text.is_empty() and Time.get_ticks_usec() < deadline,
		"early current-request timeout cannot complete the native measurement interval")
	check(lab._capture_timer == timer and not timer.is_stopped() and lab._capture_deadline_usec == deadline \
		and lab._capture_serial == serial and lab._capture_owner == owner,
		"early timeout rearms only the same owned Timer for the remaining deadline")
	lab.cancel_capture("Early Timer regression cancellation.")
	check(not lab._capturing and lab._capture_timer == null and lab._capture_deadline_usec == 0,
		"cancellation retires the monotonic deadline with its Timer")
	lab.start_benchmark(false)
	var successor_timer: Timer = lab._capture_timer
	var successor_serial: int = lab._capture_serial
	var successor_deadline: int = lab._capture_deadline_usec
	timer.timeout.emit()
	check(lab._capturing and lab._capture_serial == successor_serial and lab._capture_timer == successor_timer \
		and lab._capture_deadline_usec == successor_deadline and successor_serial > serial,
		"obsolete callback cannot shorten or rearm a successor deadline")
	host.pending_microscenario_apply = {"serial":42}
	successor_timer.timeout.emit()
	var refused: Dictionary = JSON.parse_string(lab._output.text)
	check(not lab._capturing and lab._capture_deadline_usec == 0 and refused.get("capture_status","") == "cancelled",
		"owner replacement cancels before any early-timeout rearm")
	host.pending_microscenario_apply.clear()
	lab.start_pose_trace(false)
	var trace_timer: Timer = lab._capture_timer
	trace_timer.timeout.emit()
	check(lab._capturing and lab._trace_running and host.probe.finished == 0,
		"early owned timeout cannot finish a trace before its monotonic deadline")
	lab.finish_pose_trace()
	check(not lab._capturing and lab._capture_deadline_usec == 0 and host.probe.finished == 1,
		"explicit trace Stop remains available before the automatic deadline")
	observations.append({"case":"monotonic_deadline", "request":serial,
		"successor_request":successor_serial, "deadline_usec":deadline,
		"successor_deadline_usec":successor_deadline, "completed_traces":host.probe.finished})
	host.queue_free()
	await process_frame

func _run() -> void:
	await _request_ownership()
	await _cancellation_and_boundaries()
	await _admission_and_exit()
	await _benchmark_completion()
	await _monotonic_capture_deadline()
	print("ENGINE_LAB_SESSION_RESULT ", JSON.stringify({"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":checks, "ok":failures.is_empty(), "failures":failures, "observations":observations,
		"scope":"Production Engine Lab Window and Timer; copied application observations. Existing real-native and graphical suites remain separate."}))
	quit(0 if failures.is_empty() else 1)
