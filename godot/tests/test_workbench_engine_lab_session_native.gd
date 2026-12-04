extends SceneTree

# Ordinary launcher, actual native Workbench, live controls and F2 route. This
# checks session scoping; it is not a performance or physical-display claim.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const EngineLab = preload("res://scripts/workbench_engine_lab.gd")
const TIMEOUT_MS: int = 90000
const READINESS_OBSERVATION_LIMIT: int = 4
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var _readiness_observation_count: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("ENGINE_LAB_SESSION_NATIVE: " + label)
	return condition

func _until(predicate: Callable, readiness_phase: String = "") -> bool:
	var deadline: int = Time.get_ticks_msec() + TIMEOUT_MS
	var probe: Dictionary = {}
	if not readiness_phase.is_empty():
		probe = {"phase":readiness_phase, "started_usec":Time.get_ticks_usec(),
			"deadline_msec":deadline, "predicate_calls":0,
			"last_predicate_usec":-1, "last_predicate_result":null}
		_observe_readiness(probe,"begin")
	while Time.get_ticks_msec() < deadline:
		var accepted: bool = predicate.call()
		if not probe.is_empty():
			probe.predicate_calls = int(probe.predicate_calls) + 1
			probe.last_predicate_usec = Time.get_ticks_usec()
			probe.last_predicate_result = accepted
		if accepted:
			if not probe.is_empty(): _observe_readiness(probe,"accepted")
			return true
		await process_frame
	if not probe.is_empty(): _observe_readiness(probe,"deadline")
	return false


func _readiness_operands() -> Dictionary:
	# Only copied values from Main's already-consumed application state. No
	# worker query, render readback, snapshot copy or retained Object reference.
	var state: Dictionary = {"scene_present":current_scene != null, "main_scene":false,
		"workbench_present":false, "applied_nonempty":false, "pending_apply_empty":false,
		"snapshot_present":false, "predicate_value":false}
	if current_scene == null: return state
	state.scene_path = str(current_scene.scene_file_path).substr(0,160)
	state.main_scene = current_scene.scene_file_path == "res://main.tscn"
	if not state.main_scene: return state
	var host: Control = current_scene
	state.host = host.get_instance_id()
	state.workbench_present = host.shared_workbench != null
	state.applied_nonempty = host.shared_workbench != null and not host.shared_workbench.applied.is_empty()
	state.pending_apply_empty = host.pending_microscenario_apply.is_empty()
	state.snapshot_present = host.latest_snapshot != null
	state.predicate_value = state.workbench_present and state.applied_nonempty \
		and state.pending_apply_empty and state.snapshot_present
	state.worker_start_error = int(host.worker_start_error)
	state.rapier_start_error = int(host.rapier_start_error)
	state.pending_serial = int(host.pending_microscenario_apply.get("serial",0))
	state.pending_route = str(host.pending_microscenario_apply.get("route","")).substr(0,64)
	state.pending_hash = str(host.pending_microscenario_apply.get("hash","")).substr(0,128)
	state.prepared_owner_present = host._pending_physical_candidate != null
	state.prepared_ready_sent = bool(host._prepared_physical_ready_sent)
	state.microscenario_error = str(host.microscenario_error).substr(0,512)
	state.consumed_snapshot_serial = int(host.consumed_snapshot_serial)
	state.uploaded_serial = int(host.last_uploaded_render_snapshot_serial)
	state.uploaded_generation = int(host.last_uploaded_world_generation)
	state.uploaded_revision = int(host.last_uploaded_revision)
	if host.shared_workbench != null:
		state.panel_pending_serial = int(host.shared_workbench._pending_request_serial)
		state.panel_message = str(host.shared_workbench.message).substr(0,512)
	if host.latest_snapshot != null:
		state.snapshot_serial = int(host.latest_snapshot.serial)
		state.snapshot_generation = int(host.latest_snapshot.render_world_generation)
		state.snapshot_tick = int(host.latest_snapshot.tick_index)
		state.snapshot_failed = bool(host.latest_snapshot.simulation_failed)
		state.snapshot_error = str(host.latest_snapshot.last_tick_error).substr(0,512)
		state.snapshot_request_serial = int(host.latest_snapshot.lab_context.get("scenario_request_serial",0))
		state.snapshot_request_applied_present = host.latest_snapshot.lab_context.has("scenario_request_applied")
		state.snapshot_request_applied = bool(host.latest_snapshot.lab_context.get("scenario_request_applied",false))
		state.snapshot_micro_active = bool(host.latest_snapshot.lab_context.get("micro_active",false))
		state.snapshot_definition_hash = str(host.latest_snapshot.lab_context.get("microscenario",{}).get("definition_hash","")).substr(0,128)
	return state


func _observe_readiness(probe: Dictionary, outcome: String) -> void:
	if _readiness_observation_count >= READINESS_OBSERVATION_LIMIT: return
	_readiness_observation_count += 1
	var observed_usec: int = Time.get_ticks_usec()
	var observed_msec: int = Time.get_ticks_msec()
	var last_predicate_usec: int = int(probe.last_predicate_usec)
	# The return-time operand sample is diagnostic only. A late true value
	# never changes the deadline-first wait decision or admits another retry.
	var row: Dictionary = {"phase":str(probe.phase)+"_readiness_"+outcome,
		"wait_outcome":outcome, "wait_started_usec":int(probe.started_usec),
		"deadline_msec":int(probe.deadline_msec), "observed_usec":observed_usec,
		"observed_msec":observed_msec, "elapsed_usec":observed_usec-int(probe.started_usec),
		"deadline_reached_at_observation":observed_msec >= int(probe.deadline_msec),
		"predicate_calls":int(probe.predicate_calls), "last_predicate_usec":last_predicate_usec,
		"last_predicate_result":probe.last_predicate_result,
		"since_last_predicate_usec":observed_usec-last_predicate_usec if last_predicate_usec >= 0 else -1,
		"operands":_readiness_operands()}
	observations.append(row)
	print("ENGINE_LAB_SESSION_NATIVE_READINESS ",JSON.stringify(row))

func _workbench_ready() -> bool:
	if current_scene == null or current_scene.scene_file_path != "res://main.tscn": return false
	var host: Control = current_scene
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() and host.latest_snapshot != null

func _confirm_launcher_exit() -> void:
	# Preserve Q5's existing confirmation and transaction fences. A direct F2
	# request is not permission to abandon the current authored session.
	if current_scene == null or current_scene.scene_file_path != "res://main.tscn": return
	var layout: Node = current_scene.shared_workbench.workspace_layout
	if not check(await _until(func() -> bool: return layout.exit_dialog.visible),
			"F2 preserves ordinary Workbench exit confirmation"): return
	layout.exit_dialog.hide()
	layout.exit_dialog.confirmed.emit()


func _launcher_ready() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn"

func _same_identity(observed: Dictionary, expected: Dictionary) -> bool:
	if observed.size() != expected.size(): return false
	for key: String in expected:
		if int(observed.get(key,-1)) != int(expected[key]): return false
	return true

func _observe_capture_exit(lab: Window, result: Dictionary) -> void:
	# Node.tree_exiting follows the script's _exit_tree while the node is still
	# valid. Copy values here; retain no retired Workbench or Lab in evidence.
	result.exit_callbacks = int(result.exit_callbacks) + 1
	result.capturing_after_exit = lab._capturing
	result.timer_present_after_exit = lab._capture_timer != null
	result.owner_empty_after_exit = lab._capture_owner.is_empty()
	result.counters_empty_after_exit = lab._capture_before.is_empty()
	result.polling_after_exit = lab.is_processing()
	var parsed: Variant = JSON.parse_string(lab._output.text) if is_instance_valid(lab._output) else null
	result.report = parsed if parsed is Dictionary else {}

func _observe_successor_after_cancel(host: Control, lab: Window, retired: Dictionary) -> void:
	check(not lab._capturing and lab._capture_timer == null and lab._capture_owner.is_empty(),
		"reopened native session starts without the cancelled request or its Timer")
	if not check(host.shared_workbench.toggle_pause() and not host.paused,
			"ordinary Play starts the reopened native session independently"):
		return
	lab.start_benchmark(false)
	if not check(lab._capturing,"reopened native session admits its own measurement"):
		return
	var request: int = lab._capture_serial
	var owner: Dictionary = lab._capture_owner.duplicate(true)
	check(owner == lab._session_identity() and int(owner.host) != int(retired.owner.host),
		"successor measurement belongs to its new host even with session-local request numbers")
	# A complete new ten-second interval also passes the retired Timer's old
	# deadline, without manually firing a callback or changing either Timer.
	if not check(await _until(func() -> bool: return not lab._capturing),
			"successor request completes naturally across the retired request's old deadline"):
		lab.cancel_capture("Reopened session fixture reached its ordinary watchdog.")
		return
	var parsed: Variant = JSON.parse_string(lab._output.text)
	var display: Dictionary = parsed if parsed is Dictionary else {}
	var path: String = str(display.get("path",""))
	var report: Dictionary = {}
	if check(not path.is_empty() and FileAccess.file_exists(path),
			"successor measurement writes its declared native report"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if saved is Dictionary: report = saved
	check(display.get("capture_status","") == "completed" \
		and int(display.get("capture_request",-1)) == request \
		and report.get("capture_status","") == "completed" \
		and int(report.get("capture_request",-1)) == request \
		and _same_identity(report.get("session_identity",{}),owner),
		"successor result carries only its admitted request and owner")
	check(float(report.get("elapsed_seconds",0.0)) >= EngineLab.BENCH_SECONDS-0.25 \
		and int(report.get("counts",{}).get("native_ticks",0)) > 0,
		"successor observes its full native interval instead of an obsolete early completion")
	check(int(retired.timeout_deliveries) == 0 \
		and Time.get_ticks_usec()-int(retired.started_usec) >= int(EngineLab.BENCH_SECONDS*1000000.0),
		"cancelled Timer delivers no completion across its original deadline")
	check(current_scene == host and lab._session_identity() == owner \
		and Engine.max_fps == 71 and Engine.physics_ticks_per_second == 73,
		"retired request cannot alter the reopened owner or its inherited clock settings")
	observations.append({"phase":"successor_after_cancelled_capture", "request":request,
		"owner":owner, "retired_timeout_deliveries":int(retired.timeout_deliveries),
		"retired_elapsed_usec":Time.get_ticks_usec()-int(retired.started_usec),
		"report_path":path, "report_sha256":FileAccess.get_sha256(path) if not path.is_empty() else "",
		"display":display, "report":report})

func _complete_uninterrupted_benchmark(host: Control, lab: Window) -> void:
	if not check(host.shared_workbench.toggle_pause() and not host.paused,
			"ordinary Play resumes the same native session for a complete measurement"):
		return
	var owner := {"host":host.get_instance_id(),
		"world_generation":int(host.latest_snapshot.render_world_generation),
		"request_serial":int(host._microscenario_request_serial),
		"actor_session":host.physical_actor_session.get_instance_id() \
			if host.physical_actor_session != null else 0,
		"pilot":host.shared_workbench.pilot_id()}
	var started: int = Time.get_ticks_usec()
	lab.start_benchmark(false)
	if not check(lab._capturing, "same native session admits an uninterrupted manual benchmark"):
		return
	var request: int = lab._capture_serial
	# Leave the production ten-second Timer unchanged. Only its natural timeout
	# may finish this request; the ordinary fixture watchdog bounds the wait.
	if not check(await _until(func() -> bool: return not lab._capturing),
			"production Timer completes the native benchmark within the existing watchdog"):
		lab.cancel_capture("Native session fixture reached its ordinary watchdog.")
		return
	var display_value: Variant = JSON.parse_string(lab._output.text)
	var display: Dictionary = display_value if display_value is Dictionary else {}
	check(display.get("capture_status", "") == "completed" \
		and int(display.get("capture_request", -1)) == request,
		"actual completed display belongs to the uninterrupted request")
	var path: String = str(display.get("path", ""))
	var report: Dictionary = {}
	if check(not path.is_empty() and FileAccess.file_exists(path),
			"completed native benchmark writes its declared report"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if saved is Dictionary: report = saved
	check(report.get("schema", "") == "engine-lab-001-actual-clock-v1" \
		and report.get("capture_status", "") == "completed" \
		and int(report.get("capture_request", -1)) == request,
		"saved native report records completed status and the same request")
	var reported_owner: Dictionary = report.get("session_identity", {})
	var same_owner: bool = reported_owner.size() == owner.size()
	for key: String in owner:
		same_owner = same_owner and int(reported_owner.get(key, -1)) == int(owner[key])
	check(same_owner and current_scene == host and lab._session_identity() == owner,
		"completed report and still-active Workbench retain the same World and assembly owner")
	var elapsed: float = float(report.get("elapsed_seconds", 0.0))
	var wall_seconds: float = float(Time.get_ticks_usec()-started)/1000000.0
	# Timer delivery is frame-quantized; do not impose a performance ceiling.
	check(elapsed >= EngineLab.BENCH_SECONDS-0.25 and wall_seconds >= EngineLab.BENCH_SECONDS-0.25,
		"native measurement retains the production ten-second interval")
	var counts: Dictionary = report.get("counts", {})
	check(int(counts.get("native_ticks", 0)) > 0 and int(counts.get("process_frames", 0)) > 0 \
		and int(counts.get("physics_frames", 0)) > 0 and int(counts.get("rapier_steps", -1)) >= 0,
		"completed native report contains observed simulation and application progress")
	check(lab._capture_timer == null and lab._capture_before.is_empty() and not lab.is_processing(),
		"natural completion releases the request Timer, retained counters and polling")
	check(Engine.max_fps == 83 and Engine.physics_ticks_per_second == 97,
		"completed measurement retains current-session overrides until F2")
	observations.append({"phase":"uninterrupted_native_benchmark", "wall_seconds":wall_seconds,
		"report_path":path, "report_sha256":FileAccess.get_sha256(path) if not path.is_empty() else "",
		"report":report})

func _run() -> void:
	var original := {"fps":Engine.max_fps, "physics":Engine.physics_ticks_per_second,
		"vsync":int(DisplayServer.window_get_vsync_mode()),
		"workers":ProjectSettings.get_setting("cybersand/native_worker_threads",0)}
	Engine.max_fps = 71
	Engine.physics_ticks_per_second = 73
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	# An unmounted helper has not claimed these global values.
	var helper = EngineLab.new()
	helper.hide()
	root.add_child(helper)
	helper.queue_free()
	await process_frame
	await process_frame
	check(Engine.max_fps == 71 and Engine.physics_ticks_per_second == 73,
		"unmounted helper teardown leaves global settings unchanged")
	set_meta("cybersand_launch_args_consumed",true)
	set_meta("cybersand_feature","shared_workbench")
	var started: int = Time.get_ticks_usec()
	check(change_scene_to_file("res://main.tscn") == OK, "ordinary Workbench scene request accepted")
	if check(await _until(_workbench_ready,"first_workbench"), "actual native Workbench session is ready"):
		var host: Control = current_scene
		var first_instance: int = host.get_instance_id()
		var lab: Window = host.shared_workbench.engine_lab
		observations.append({"phase":"first_workbench_ready", "elapsed_usec":Time.get_ticks_usec()-started,
			"host":first_instance, "world_generation":int(host.latest_snapshot.render_world_generation)})
		check(lab._owns_session_settings and lab._default_fps == 71 and lab._default_rapier_hz == 73,
			"mounted Engine Lab captures observed entry values")
		lab._widgets["fps"].value = 83
		lab._widgets["rapier"].value = 97
		check(Engine.max_fps == 83 and Engine.physics_ticks_per_second == 97,
			"ordinary controls apply current-session clock settings")
		lab.open()
		await process_frame
		check(lab.visible, "ordinary Engine Lab opens its retained controls")
		if DisplayServer.get_name() != "headless":
			var requested: int = DisplayServer.VSYNC_DISABLED \
				if int(original.vsync) != DisplayServer.VSYNC_DISABLED else DisplayServer.VSYNC_ENABLED
			lab._widgets["vsync"].select(requested)
			lab._widgets["vsync"].item_selected.emit(requested)
			await process_frame
			await process_frame
			observations.append({"phase":"session_vsync_request", "requested":requested,
				"observed":int(DisplayServer.window_get_vsync_mode()), "entry":int(original.vsync)})
			if OS.get_name() == "Windows":
				check(int(DisplayServer.window_get_vsync_mode()) == requested,
					"Windows ordinary VSync control accepts the current-session request")
		lab.close_requested.emit()
		check(not lab.visible and Engine.max_fps == 83 and Engine.physics_ticks_per_second == 97,
			"hiding the panel preserves this session's live settings")
		check(host.shared_workbench.toggle_pause() and not host.paused,
			"ordinary Play starts the native Workbench")
		lab.start_benchmark(false)
		check(lab._capturing, "real native Workbench accepts a manual measurement")
		check(host.shared_workbench.toggle_pause() and host.paused,
			"ordinary Pause stops the measured activity")
		await process_frame
		await process_frame
		var pause_observation := {"phase":"ordinary_pause_cancel", "capturing":lab._capturing,
			"status":lab._status.text, "timer_present":lab._capture_timer != null,
			"result":JSON.parse_string(lab._output.text)}
		observations.append(pause_observation)
		print("ENGINE_LAB_SESSION_NATIVE_OBSERVATION ",JSON.stringify(pause_observation))
		check(not lab._capturing and "cancelled" in lab._status.text.to_lower(),
			"ordinary pause cancels the measurement without a mixed report")
		await _complete_uninterrupted_benchmark(host, lab)
		lab.start_benchmark(false)
		var retired := {"phase":"active_capture_exit", "request":lab._capture_serial,
			"owner":lab._capture_owner.duplicate(true), "started_usec":Time.get_ticks_usec(),
			"timeout_deliveries":0, "exit_callbacks":0}
		var retired_timer: WeakRef
		if check(lab._capturing and lab._capture_timer != null,
				"first native session admits a separate active capture before F2"):
			retired_timer = weakref(lab._capture_timer)
			lab._capture_timer.timeout.connect(func() -> void:
				retired.timeout_deliveries = int(retired.timeout_deliveries) + 1)
			lab.tree_exiting.connect(_observe_capture_exit.bind(lab,retired),CONNECT_ONE_SHOT)
		started = Time.get_ticks_usec()
		root.get_node("FeatureNavigation").return_to_launcher()
		await _confirm_launcher_exit()
		if check(await _until(_launcher_ready), "ordinary F2 route returns to launcher"):
			await process_frame
			var cancelled: Dictionary = retired.get("report",{})
			check(int(retired.exit_callbacks) == 1 and cancelled.get("capture_status","") == "cancelled" \
				and cancelled.get("reason","") == "Workbench session closed." \
				and int(cancelled.get("capture_request",-1)) == int(retired.request) \
				and _same_identity(cancelled.get("session_identity",{}),retired.owner),
				"ordinary F2 records cancellation of the exact active native request once")
			check(not bool(retired.get("capturing_after_exit",true)) \
				and not bool(retired.get("timer_present_after_exit",true)) \
				and bool(retired.get("owner_empty_after_exit",false)) \
				and bool(retired.get("counters_empty_after_exit",false)) \
				and not bool(retired.get("polling_after_exit",true)),
				"normal Lab exit releases request state and polling before the launcher resumes")
			check(retired_timer != null and retired_timer.get_ref() == null,
				"normal scene retirement destroys the cancelled request Timer")
			observations.append(retired.duplicate(true))
			check(Engine.max_fps == 71 and Engine.physics_ticks_per_second == 73,
				"scene exit restores the observed entry clock settings")
			if DisplayServer.get_name() != "headless":
				check(int(DisplayServer.window_get_vsync_mode()) == int(original.vsync),
					"scene exit restores observed VSync after normal render dispatch")
			observations.append({"phase":"returned_to_launcher", "elapsed_usec":Time.get_ticks_usec()-started,
				"fps":Engine.max_fps, "physics_hz":Engine.physics_ticks_per_second})
			started = Time.get_ticks_usec()
			current_scene.launch("shared_workbench")
			if check(await _until(_workbench_ready,"second_workbench"), "launcher opens a second actual native Workbench"):
				var next_host: Control = current_scene
				var next_lab: Window = next_host.shared_workbench.engine_lab
				check(next_host.get_instance_id() != first_instance and next_lab._default_fps == 71 \
					and next_lab._default_rapier_hz == 73,
					"successor session inherits entry settings rather than retired experiments")
				observations.append({"phase":"second_workbench_ready", "elapsed_usec":Time.get_ticks_usec()-started,
					"host":next_host.get_instance_id(), "world_generation":int(next_host.latest_snapshot.render_world_generation)})
				if not retired.owner.is_empty():
					await _observe_successor_after_cancel(next_host,next_lab,retired)
				root.get_node("FeatureNavigation").return_to_launcher()
				await _confirm_launcher_exit()
				check(await _until(_launcher_ready), "second session returns normally")
	# Restore test-owned globals only after the live application owner is retired.
	if current_scene != null and current_scene.scene_file_path == "res://main.tscn":
		root.get_node("FeatureNavigation").return_to_launcher()
		await _confirm_launcher_exit()
		await _until(_launcher_ready)
	Engine.max_fps = int(original.fps)
	Engine.physics_ticks_per_second = int(original.physics)
	WindowPolicy.request_vsync(int(original.vsync))
	ProjectSettings.set_setting("cybersand/native_worker_threads", original.workers)
	await process_frame
	await process_frame
	print("ENGINE_LAB_SESSION_NATIVE_RESULT ", JSON.stringify({"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"checks":checks, "failures":failures, "observations":observations,
		"display":DisplayServer.get_name(),
		"scope":"Actual native Workbench, ordinary control callbacks, pause and launcher/reopen; no physical-display acceptance."}))
	quit(0 if failures.is_empty() else 1)
