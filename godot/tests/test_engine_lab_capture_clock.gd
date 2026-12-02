extends SceneTree

# Execute the real Lab capture state machine with a controlled monotonic clock
# and copied counters. This isolates the capped-delta defect without sleeping
# for ninety seconds or claiming that a mock World is native/browser evidence.
const Lab = preload("res://scripts/workbench_engine_lab.gd")
const PoseTrace = preload("res://scripts/workbench_pose_trace.gd")
var checks := 0
var failures: Array[String] = []
var files: Array[String] = []
var real_clock_observation: Dictionary = {}
var embedded_input_observation: Dictionary = {}

class WorkbenchStub extends Control:
	var applied := {"fixture":"capture_clock"}

class ActorSessionStub extends RefCounted:
	var epoch := 1

class HostStub extends Control:
	var paused := false
	var scripted := false
	var scripted_releases := 0
	var latest_snapshot := {"render_world_generation":1}
	var physical_actor_session := ActorSessionStub.new()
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

class EmbeddedClockLab extends ClockLab:
	func _refresh() -> void:
		# The fixture owns minimal scroll content, while open/focus/input use
		# the production Lab and its real embedded-window policy.
		pass

class LiveClockLab extends ClockLab:
	func _monotonic_usec() -> int:
		return Time.get_ticks_usec()

	func _sample() -> Dictionary:
		var result: Dictionary = super._sample()
		result.time_usec = Time.get_ticks_usec()
		result.process_frames = Engine.get_process_frames()
		result.physics_frames = Engine.get_physics_frames()
		return result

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

func _real_slow_clock(host: HostStub, workbench: WorkbenchStub) -> void:
	var lab := LiveClockLab.new()
	workbench.add_child(lab)
	lab.host = host
	lab.workbench = workbench
	lab._status = Label.new()
	lab._output = TextEdit.new()
	lab.add_child(lab._status)
	lab.add_child(lab._output)
	var previous_fps: int = Engine.max_fps
	var previous_catchup: int = Engine.max_physics_steps_per_frame
	Engine.max_fps = 2
	Engine.max_physics_steps_per_frame = 1
	# Retain the predecessor's actual timer as a counterfactual. It never owns
	# work or calls an application method; only its remaining time is observed.
	var legacy_timer := create_timer(10.0)
	lab.start_benchmark(false)
	var timeout_usec := Time.get_ticks_usec()+18000000
	while lab.reports.is_empty() and Time.get_ticks_usec() < timeout_usec:
		await process_frame
	check(lab.reports.size() == 1,"actual two-FPS Godot loop completes ten-wall-second capture")
	if not lab.reports.is_empty():
		var report: Dictionary = lab.reports[0]
		real_clock_observation = {"capture_clock":report.capture_clock,
			"elapsed_seconds":report.elapsed_seconds,"legacy_timer_seconds_left":legacy_timer.time_left,
			"process_frames":report.counts.process_frames,
			"scope":"actual Godot loop at 2 FPS / one physics catch-up; copied World counters"}
		check(report.capture_clock.first_callback_after_deadline and report.elapsed_seconds >= 10.0,
			"real engine receipt identifies the first callback after the monotonic deadline")
		check(report.capture_clock.process_delta_seconds < report.elapsed_seconds/2.0 \
			and legacy_timer.time_left > 5.0,"real capped-delta timer remains unfinished when wall-owned capture completes")
	legacy_timer.time_left = 0.0
	Engine.max_fps = previous_fps
	Engine.max_physics_steps_per_frame = previous_catchup
	lab.free()

func _owner_change_cases(host: HostStub, workbench: WorkbenchStub) -> void:
	var lab := ClockLab.new()
	workbench.add_child(lab)
	lab.host = host
	lab.workbench = workbench
	lab._status = Label.new()
	lab._output = TextEdit.new()
	lab.add_child(lab._status)
	lab.add_child(lab._output)
	for kind: String in ["world_generation","actor_session_id","actor_epoch"]:
		lab.start_benchmark(true)
		var clock: Dictionary = lab.capture_clock_status()
		match kind:
			"world_generation": host.latest_snapshot.render_world_generation += 1
			"actor_session_id": host.physical_actor_session = ActorSessionStub.new()
			"actor_epoch": host.physical_actor_session.epoch += 1
		lab.native_ticks = 0
		lab.rapier_steps = 0
		_advance(lab,int(clock.deadline_usec))
		var retired: Dictionary = lab.capture_clock_status()
		check(not lab._capturing and not host.scripted and lab.reports.is_empty(),
			"owner fence cancels instead of subtracting mixed counters: "+kind)
		check(retired.completion_reason == "owner_changed" \
			and retired.owner_identity[kind] != retired.observed_owner_identity[kind],
			"cancellation retains both owner identities: "+kind)
		var decoded: Dictionary = JSON.parse_string(JSON.stringify(retired))
		check(retired.owner_identity.actor_session_id is String \
			and decoded.owner_identity.actor_session_id == retired.owner_identity.actor_session_id \
			and decoded.observed_owner_identity.actor_session_id == retired.observed_owner_identity.actor_session_id,
			"actor-session identity survives JavaScript/JSON integer limits: "+kind)
		check("World or actor session changed" in lab._status.text,
			"owner replacement is explained in the Lab: "+kind)
	lab.start_pose_trace(true)
	host.latest_snapshot.render_world_generation += 1
	# Stop is also an owner boundary: it must notice replacement even when no
	# Lab process callback has run since the owner action.
	lab.finish_pose_trace()
	var partial: Dictionary = _trace_summary(host.trace_results[-1])
	check(partial.capture_clock.completion_reason == "owner_changed" \
		and partial.capture_clock.owner_identity.world_generation != partial.capture_clock.observed_owner_identity.world_generation,
		"manual Stop after replacement preserves an explicitly partial pose receipt")
	check("Partial pose trace" in lab._status.text and not host.scripted,
		"partial pose completion stays visible and releases the scripted pilot")
	lab.free()


func _root_mouse_button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	# Targets below are already in the embedding viewport's coordinate space.
	# The default treats them as screen pixels and reapplies the project's
	# canvas_items/letterbox conversion, missing the actual root Pause button.
	root.push_input(event,true)

func _embedded_window_refocus(host: HostStub, workbench: WorkbenchStub) -> void:
	var previous_size: Vector2i = root.size
	var previous_embedding: bool = root.gui_embed_subwindows
	root.size = Vector2i(1280,800)
	root.gui_embed_subwindows = true
	var pause_button := Button.new()
	pause_button.text = "Fixture root Pause"
	pause_button.position = Vector2(10,5)
	pause_button.size = Vector2(200,40)
	pause_button.pressed.connect(func() -> void: host.paused = true)
	root.add_child(pause_button)
	var lab := EmbeddedClockLab.new()
	lab.hide()
	workbench.add_child(lab)
	lab.host = host
	lab.workbench = workbench
	lab._status = Label.new()
	lab._status.hide()
	lab.add_child(lab._status)
	Lab.WindowPolicy.configure(lab,root,Vector2i(900,730),Vector2i(740,520))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20,20)
	scroll.size = Vector2(400,200)
	lab.add_child(scroll)
	var contents := VBoxContainer.new()
	contents.custom_minimum_size = Vector2(360,1200)
	scroll.add_child(contents)
	for index: int in range(30):
		var label := Label.new()
		label.text = "Ordinary scroll row "+str(index)
		contents.add_child(label)
	lab.open()
	await process_frame
	await process_frame
	check(lab.visible and lab.has_focus(),"ordinary Lab open owns embedded window focus")
	host.paused = false
	lab.start_benchmark(false)
	var started: Dictionary = lab.capture_clock_status()
	var pause_point: Vector2 = pause_button.get_global_transform_with_canvas()*(pause_button.size*0.5)
	_root_mouse_button(pause_point,MOUSE_BUTTON_LEFT,true)
	_root_mouse_button(pause_point,MOUSE_BUTTON_LEFT,false)
	await process_frame
	check(host.paused and not lab.has_focus(),"ordinary root Pause click transfers embedded focus")
	var wheel_point := Vector2(lab.position)+Vector2(100,100)
	embedded_input_observation = {"coordinate_space":"root viewport local",
		"root_visible_rect":str(root.get_visible_rect()),"root_final_transform":str(root.get_final_transform()),
		"pause_point":[pause_point.x,pause_point.y],"pause_rect":str(pause_button.get_global_rect()),
		"wheel_point":[wheel_point.x,wheel_point.y],"pause_delivered":host.paused,
		"lab_focused_after_root_pause":lab.has_focus()}
	var scroll_before: int = scroll.scroll_vertical
	_root_mouse_button(wheel_point,MOUSE_BUTTON_WHEEL_DOWN,true)
	_root_mouse_button(wheel_point,MOUSE_BUTTON_WHEEL_DOWN,false)
	await process_frame
	check(scroll.scroll_vertical == scroll_before,
		"wheel alone does not implicitly focus an unfocused embedded Lab")
	lab.open()
	await process_frame
	check(lab.has_focus(),"reopening the visible Lab restores its embedded focus")
	var reactivated: Dictionary = lab.capture_clock_status()
	check(host.paused and reactivated.active and reactivated.started_usec == started.started_usec \
		and reactivated.deadline_usec == started.deadline_usec,
		"Lab reactivation preserves explicit pause and the original capture deadline")
	_root_mouse_button(wheel_point,MOUSE_BUTTON_WHEEL_DOWN,true)
	_root_mouse_button(wheel_point,MOUSE_BUTTON_WHEEL_DOWN,false)
	await process_frame
	check(scroll.scroll_vertical > scroll_before,"ordinary wheel scrolls the reactivated Lab")
	lab.free()
	pause_button.free()
	root.gui_embed_subwindows = previous_embedding
	root.size = previous_size
	host.paused = false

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
	_owner_change_cases(host,workbench)
	await _embedded_window_refocus(host,workbench)
	await _real_slow_clock(host,workbench)
	host.free()
	for path: String in files: DirAccess.remove_absolute(path)
	print("ENGINE_LAB_CAPTURE_CLOCK_RESULT ",JSON.stringify({"checks":checks,"failures":failures,
		"real_clock_observation":real_clock_observation,
		"embedded_input_observation":embedded_input_observation,
		"scope":"actual Lab, pose writer and slow Godot loop; copied World counters; no browser or native-throughput claim"}))
	quit(int(not failures.is_empty()))
