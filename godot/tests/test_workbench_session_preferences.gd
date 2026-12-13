extends SceneTree

# Optional write/read modes use separate processes and one isolated profile.
# Real controls and worker constructors are exercised without stepping a World.
const Preferences = preload("res://scripts/workbench_worker_preferences.gd")
const EngineLab = preload("res://scripts/workbench_engine_lab.gd")
const Launcher = preload("res://feature_launcher.tscn")
const SimulationWorker = preload("res://scripts/simulation_worker.gd")

class LabHost extends Control:
	var simulation_worker = SimulationWorker.new()
	var latest_snapshot = null
	var physical_actor_session = null
	var last_uploaded_render_snapshot_serial := 0
	var workbench_presentation_totals: Dictionary = {}
	var workbench_presentation_frame: Dictionary = {}
	var frame_time_ms := 0.0
	var render_snapshot_hz := 60
	var engine_lab_ack_delay_frames := 0
	var engine_lab_wait_native_sample := true
	var publication_admitted := true
	func material_publication_status() -> Dictionary:
		return {"requested_mode":"auto", "backend":"full", "submitted_bytes":0, "fallback_reason":""}
	func engine_lab_set_render_hz(value: int) -> void:
		render_snapshot_hz = value
	func engine_lab_set_rapier_hz(value: int) -> void:
		Engine.physics_ticks_per_second = value
	func engine_lab_set_ack_delay(value: int) -> void:
		engine_lab_ack_delay_frames = value
	func set_material_publication_mode(_mode: String) -> bool:
		return publication_admitted

class EmptyWorkbench extends Control:
	var applied: Dictionary = {}

var assertions := 0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, explanation: String) -> void:
	assertions += 1
	if not ok:
		failures.append(explanation)
		push_error("WORKBENCH_SESSION_PREFERENCES: " + explanation)

func _write_profile(text: String) -> void:
	var file := FileAccess.open(Preferences.PATH, FileAccess.WRITE)
	check(file != null, "isolated profile opens")
	if file != null:
		check(file.store_string(text), "isolated profile is written completely")
		file.close()

func _mount_lab(expected: int) -> void:
	var controller := LabHost.new()
	root.add_child(controller)
	var lab := EngineLab.new()
	controller.add_child(lab)
	lab.mount(controller, controller)
	check(int(lab._widgets["workers"].value) == expected,
		"actual Engine Lab control preserves requested " + str(expected))
	check(bool(lab._widgets["advanced"].button_pressed) == (expected > 16),
		"advanced control agrees with the saved worker range")
	check(int(lab.configuration().native_workers_next_launch) == expected,
		"configuration reports the actual displayed request")
	check(controller.simulation_worker._native_worker_request == 2,
		"opening settings does not change the constructed worker")
	controller.queue_free()
	await process_frame
	await process_frame

func _open_launcher(expected: int) -> void:
	var launcher: Control = Launcher.instantiate()
	root.add_child(launcher)
	await process_frame
	var next_worker = SimulationWorker.new()
	check(int(ProjectSettings.get_setting(Preferences.SETTING)) == expected,
		"launcher applies the saved request for the next session")
	check(next_worker._native_worker_request == expected,
		"new session worker receives the saved request")
	next_worker = null
	launcher.queue_free()
	await process_frame

func _write_and_check() -> void:
	var active_worker = SimulationWorker.new()
	check(active_worker._native_worker_request == 2, "active worker starts with its original request")
	for requested: int in [17, 32]:
		check(Preferences.save_request(requested).get("ok", false),
			"existing transaction helper saves worker preference")
		await _mount_lab(requested)
		check(active_worker._native_worker_request == 2,
			"saving the next request retains the active worker request")
		check(int(ProjectSettings.get_setting(Preferences.SETTING)) == 2,
			"saving the next request leaves current configuration alone")
	var retained := FileAccess.get_file_as_bytes(Preferences.PATH)
	for invalid: Variant in [-1, 33, 1.5, "4", true, null]:
		check(not Preferences.save_request(invalid).get("ok", true), "invalid request refused before writing")
		check(FileAccess.get_file_as_bytes(Preferences.PATH) == retained,
			"refused preference preserves the previous saved bytes")
	await _open_launcher(32)
	check(active_worker._native_worker_request == 2,
		"launcher return cannot reconfigure an existing worker")
	active_worker = null

func _invalid_profiles() -> void:
	for text: String in ["{\"native_threads\":1.5}", "{\"native_threads\":\"4\"}",
			"{\"native_threads\":true}", "{\"native_threads\":33}", "{}", "[]", "unfinished JSON"]:
		ProjectSettings.set_setting(Preferences.SETTING, 2)
		_write_profile(text)
		check(Preferences.read_saved(2) == 2, "invalid profile retains the current request")
		await _mount_lab(2)
		await _open_launcher(2)

func _advanced_rate_controls() -> void:
	var fps_before := Engine.max_fps
	var physics_before := Engine.physics_ticks_per_second
	Engine.max_fps = 600
	Engine.physics_ticks_per_second = 300
	check(Preferences.save_request(4).get("ok",false), "ordinary worker request prepared for advanced-rate test")
	var controller := LabHost.new()
	controller.render_snapshot_hz = 480
	controller.simulation_worker.set_engine_lab_pixel_pacing(360, false)
	root.add_child(controller)
	var lab := EngineLab.new()
	controller.add_child(lab)
	lab.mount(controller, controller)
	check(lab._widgets["advanced"].button_pressed,
		"existing advanced session rates enable their display range")
	for pair: Array in [["fps",600],["rapier",300],["render",480],["pixel",360]]:
		check(int(lab._widgets[pair[0]].value) == int(pair[1]),
			"opening the Lab displays actual " + str(pair[0]) + " without clipping")
	check(not lab._widgets["sample_wake"].button_pressed,
		"opening the Lab reflects the existing worker wake setting")
	check(Engine.max_fps == 600 and Engine.physics_ticks_per_second == 300 \
		and controller.render_snapshot_hz == 480 \
		and int(controller.simulation_worker.engine_lab_pixel_pacing().target_hz) == 360,
		"mounting the controls does not mutate live session rates")
	lab._widgets["advanced"].button_pressed = false
	check(Engine.max_fps == 240 and Engine.physics_ticks_per_second == 240,
		"explicit ordinary range applies supported ordinary rates")
	lab.reset_baseline()
	check(lab._widgets["advanced"].button_pressed,
		"restoring an advanced entry baseline restores its display range")
	check(int(lab._widgets["fps"].value) == Engine.max_fps and Engine.max_fps == 600,
		"restored FPS control agrees with the actual entry baseline")
	check(int(lab._widgets["rapier"].value) == Engine.physics_ticks_per_second \
		and Engine.physics_ticks_per_second == 300,
		"restored physics control agrees with the actual entry baseline")
	check(Preferences.read_saved(-1) == 4,
		"restoring the session baseline preserves the saved worker request")
	controller.queue_free()
	await process_frame
	await process_frame
	Engine.max_fps = fps_before
	Engine.physics_ticks_per_second = physics_before

func _action_feedback() -> void:
	var controller := LabHost.new()
	var bench := EmptyWorkbench.new()
	root.add_child(controller)
	controller.add_child(bench)
	var lab := EngineLab.new()
	controller.add_child(lab)
	lab.mount(controller, bench)
	var refresh_timer: Timer
	for child: Node in lab.get_children():
		if child is Timer and is_equal_approx(child.wait_time, 0.5):
			refresh_timer = child
	check(refresh_timer != null, "mounted Engine Lab owns its existing periodic display Timer")
	if refresh_timer == null:
		controller.queue_free()
		return
	check(lab._status.text == "Ready.", "initial action feedback survives initial counter refresh")
	lab._widgets["workers"].value = 4
	lab._save_workers()
	var saved: String = lab._status.text
	check(saved.begins_with("Native workers saved."), "explicit Save reports its committed worker preference")
	controller.latest_snapshot = {"tick_index":123}
	await refresh_timer.timeout
	check(lab._status.text == saved, "periodic live counters preserve the last Save outcome")
	var live_counter_visible := false
	for label: Node in lab.find_children("*", "Label", true, false):
		if label.text.begins_with("FPS ") and "native tick 123" in label.text:
			live_counter_visible = true
	check(live_counter_visible, "live native counters still update while the Save result is retained")
	lab.start_benchmark(false)
	var refused: String = lab._status.text
	check(not lab._capturing and refused == "Start Play before capturing an active session.",
		"ordinary capture refusal explains the recovery action")
	await refresh_timer.timeout
	check(lab._status.text == refused, "periodic counter refresh preserves the refused action and recovery guidance")
	lab.reset_baseline()
	var restored: String = lab._status.text
	check(restored.begins_with("Baseline rates, coupling and ACK restored."),
		"the next explicit action replaces the previous refusal")
	await refresh_timer.timeout
	check(lab._status.text == restored, "periodic counter refresh preserves the baseline-restoration outcome")
	var publication: OptionButton = lab._widgets["publication"]
	controller.publication_admitted = false
	publication.select(2)
	publication.item_selected.emit(2)
	var refused_mode: String = lab._status.text
	check(refused_mode.begins_with("Texture mode could not be changed;"),
		"refused texture request reports retention of the current material history")
	await refresh_timer.timeout
	check(lab._status.text == refused_mode, "live counters preserve a refused texture request")
	controller.publication_admitted = true
	publication.select(1)
	publication.item_selected.emit(1)
	var accepted_mode: String = lab._status.text
	check(accepted_mode == "Texture mode request accepted. Requested and Active modes are shown above.",
		"successful ordinary texture retry replaces its obsolete refusal")
	await refresh_timer.timeout
	check(lab._status.text == accepted_mode, "live counters preserve the accepted texture request outcome")
	check(Preferences.read_saved(-1) == 4 and controller.simulation_worker._native_worker_request == 2,
		"feedback and counter refresh retain the saved request and active worker")
	controller.queue_free()
	await process_frame
	await process_frame

func _run() -> void:
	var phase := OS.get_environment("WB_SESSION_PREFERENCES_PHASE")
	var previous: Variant = ProjectSettings.get_setting(Preferences.SETTING, null)
	var existed := FileAccess.file_exists(Preferences.PATH)
	var original := FileAccess.get_file_as_bytes(Preferences.PATH) if existed else PackedByteArray()
	set_meta("cybersand_launch_args_consumed", true)
	ProjectSettings.set_setting(Preferences.SETTING, 2)
	if phase == "read":
		check(existed and Preferences.read_saved(-1) == 32,
			"fresh process reopens the prior process's saved worker request")
		await _mount_lab(32)
		await _open_launcher(32)
	elif phase in ["", "write"]:
		await _write_and_check()
		if phase.is_empty():
			await _invalid_profiles()
			await _advanced_rate_controls()
			await _action_feedback()
	else:
		check(false, "unknown fixture phase")
	var saved_at_end := Preferences.read_saved(-1)
	if phase.is_empty():
		if existed:
			var file := FileAccess.open(Preferences.PATH, FileAccess.WRITE)
			check(file != null, "previous profile can be restored")
			if file != null:
				check(file.store_buffer(original), "previous profile bytes restored")
				file.close()
		elif FileAccess.file_exists(Preferences.PATH):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(Preferences.PATH)) == OK,
				"temporary fixture profile removed")
	ProjectSettings.set_setting(Preferences.SETTING, previous)
	print("WORKBENCH_SESSION_PREFERENCES_RESULT ", JSON.stringify({
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"phase":phase if not phase.is_empty() else "unit",
		"assertions":assertions, "ok":failures.is_empty(), "failures":failures, "saved_native_threads":saved_at_end,
		"scope":"Real Engine Lab controls, profile, launcher and worker construction; no native World stepping"}))
	quit(0 if failures.is_empty() else 1)
