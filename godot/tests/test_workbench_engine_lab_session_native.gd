extends SceneTree

# Ordinary launcher, actual native Workbench, live controls and F2 route. This
# checks session scoping; it is not a performance or physical-display claim.
const WindowPolicy = preload("res://scripts/workbench_lab_window_policy.gd")
const EngineLab = preload("res://scripts/workbench_engine_lab.gd")
const TIMEOUT_MS: int = 90000
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("ENGINE_LAB_SESSION_NATIVE: " + label)
	return condition

func _until(predicate: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		await process_frame
	return false

func _workbench_ready() -> bool:
	if current_scene == null or current_scene.scene_file_path != "res://main.tscn": return false
	var host: Control = current_scene
	return host.shared_workbench != null and not host.shared_workbench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() and host.latest_snapshot != null

func _launcher_ready() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn"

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
	if check(await _until(_workbench_ready), "actual native Workbench session is ready"):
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
		check(not lab._capturing and "cancelled" in lab._status.text.to_lower(),
			"ordinary pause cancels the measurement without a mixed report")
		await _complete_uninterrupted_benchmark(host, lab)
		started = Time.get_ticks_usec()
		root.get_node("FeatureNavigation").return_to_launcher()
		if check(await _until(_launcher_ready), "ordinary F2 route returns to launcher"):
			await process_frame
			check(Engine.max_fps == 71 and Engine.physics_ticks_per_second == 73,
				"scene exit restores the observed entry clock settings")
			if DisplayServer.get_name() != "headless":
				check(int(DisplayServer.window_get_vsync_mode()) == int(original.vsync),
					"scene exit restores observed VSync after normal render dispatch")
			observations.append({"phase":"returned_to_launcher", "elapsed_usec":Time.get_ticks_usec()-started,
				"fps":Engine.max_fps, "physics_hz":Engine.physics_ticks_per_second})
			started = Time.get_ticks_usec()
			current_scene.launch("shared_workbench")
			if check(await _until(_workbench_ready), "launcher opens a second actual native Workbench"):
				var next_host: Control = current_scene
				var next_lab: Window = next_host.shared_workbench.engine_lab
				check(next_host.get_instance_id() != first_instance and next_lab._default_fps == 71 \
					and next_lab._default_rapier_hz == 73,
					"successor session inherits entry settings rather than retired experiments")
				observations.append({"phase":"second_workbench_ready", "elapsed_usec":Time.get_ticks_usec()-started,
					"host":next_host.get_instance_id(), "world_generation":int(next_host.latest_snapshot.render_world_generation)})
				root.get_node("FeatureNavigation").return_to_launcher()
				check(await _until(_launcher_ready), "second session returns normally")
	# Restore test-owned globals only after the live application owner is retired.
	if current_scene != null and current_scene.scene_file_path == "res://main.tscn":
		root.get_node("FeatureNavigation").return_to_launcher()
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
