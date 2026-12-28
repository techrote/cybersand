extends "res://tests/run_art_owner_evaluator.gd"

# Execute the actual optional owner observer, including its ordinary launcher
# admission and close handler. No provider request or native edit is initiated.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const WorkerPreferences = preload("res://scripts/workbench_worker_preferences.gd")
var checks := 0
var failures := 0
var retired_workers := 0
var observed_hosts: Array[int] = []
var preference_existed := false
var preference_bytes := PackedByteArray()
var previous_worker_request: Variant
var previous_evaluator_environment := ""
var previous_smoke_environment := ""
var previous_report_environment := ""
var fixture_report := ""


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("ART_OWNER_EVALUATOR_SESSIONS: " + label)
	return value


func _initialize() -> void:
	previous_worker_request = ProjectSettings.get_setting(WorkerPreferences.SETTING, 0)
	preference_existed = FileAccess.file_exists(WorkerPreferences.PATH)
	if preference_existed:
		var original := FileAccess.open(WorkerPreferences.PATH, FileAccess.READ)
		if original != null:
			preference_bytes = original.get_buffer(original.get_length())
			original.close()
		else:
			check(false, "existing isolated worker preference can be preserved")
			print("ART_OWNER_EVALUATOR_SESSIONS: %d checks, %d failures" % [checks, failures])
			quit(1)
			return
	previous_evaluator_environment = OS.get_environment("WB_WORKBENCH_EVALUATOR")
	previous_smoke_environment = OS.get_environment("WB_ART_EVALUATOR_SMOKE_SECONDS")
	previous_report_environment = OS.get_environment("WB_ART_DIAGNOSTIC_PATH")
	fixture_report = "user://art-owner-evaluator-sessions-%d.json" % OS.get_process_id()
	OS.set_environment("WB_WORKBENCH_EVALUATOR", "1")
	OS.set_environment("WB_ART_EVALUATOR_SMOKE_SECONDS", "")
	OS.set_environment("WB_ART_DIAGNOSTIC_PATH", fixture_report)
	ProjectSettings.set_setting(WorkerPreferences.SETTING, 0)
	if not check(WorkerPreferences.save_request(2).ok, "isolated valid next-session worker preference is saved"):
		restore_fixture_profile()
		print("ART_OWNER_EVALUATOR_SESSIONS: %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	super._initialize()
	run.call_deferred()


func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("main_ack_seconds")
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return check(predicate.call(), label)


func observer_ready() -> bool:
	# Do not include current_scene in this predicate: the original observer
	# must reach its real Main before the missing-ownership assertion fails.
	return is_instance_valid(host) and is_instance_valid(panel) \
		and is_instance_valid(host.shared_workbench) \
		and not host.shared_workbench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() \
		and not host.shared_workbench.busy()


func is_launcher() -> bool:
	return is_instance_valid(current_scene) and current_scene.scene_file_path == "res://feature_launcher.tscn"


func check_host(label: String) -> void:
	check(current_scene == host, label + ": observer follows the ordinary current_scene")
	check(host.simulation_worker._native_worker_request == 2,
		label + ": launcher applies the saved request before constructing the native worker")
	check(host.simulation_worker._thread.is_started(), label + ": real native worker is running")
	check(not panel.visible and not panel.provider.active and not panel.executor.active,
		label + ": ordinary evaluator opens no Art tool or automatic request")
	var identity: int = host.get_instance_id()
	check(not observed_hosts.has(identity), label + ": each admitted Workbench has a new scene identity")
	observed_hosts.append(identity)


func return_to_observed_launcher(route: String) -> bool:
	var desktop: Control = host
	var worker = desktop.simulation_worker
	var layout: Node = desktop.shared_workbench.workspace_layout
	var navigation: Node = root.get_node("FeatureNavigation")
	# A first desktop launch opens the modal map chooser after installation.
	await process_frame
	var chooser: Window = desktop.shared_workbench.playbook
	if is_instance_valid(chooser) and chooser.visible:
		chooser.close_requested.emit()
		await process_frame
		if not check(not chooser.visible, "closing Playbook returns control to the workspace"): return false
	if route == "menu":
		# Compact Desk builds its actions when opened. Resolve the visible item
		# by label, since saved layouts can move it to a different index.
		var desk: Node = desktop.shared_workbench.navigator
		var button: MenuButton = desk.home if desk.compact else layout.workspace_menu
		if not check(button.is_visible_in_tree() and not button.disabled, "active workspace menu is reachable"): return false
		button.show_popup()
		await process_frame
		var popup := button.get_popup()
		var item := -1
		for index in popup.item_count:
			if popup.get_item_text(index).begins_with("Feature launcher"):
				item = index
				break
		if not check(popup.visible and item >= 0 and not popup.is_item_disabled(item), "Feature launcher is offered in the open menu"): return false
		var action := popup.get_item_id(item)
		popup.hide()
		popup.id_pressed.emit(action)
		popup.id_pressed.emit(action)
	else:
		var event := InputEventKey.new()
		event.keycode = KEY_F2
		event.pressed = true
		navigation.handle_navigation_input(event, root)
		navigation.handle_navigation_input(event, root)
	if not await until(func() -> bool: return layout.exit_dialog.visible,
		route + ": actual Q5 deliberate-exit confirmation appears"): return false
	check(current_scene == desktop and worker._thread.is_started(),
		route + ": duplicate requests preserve the native owner before confirmation")
	layout.exit_dialog.hide()
	layout.exit_dialog.confirmed.emit()
	if not await until(is_launcher, route + ": confirmation reaches the ordinary launcher"): return false
	await process_frame
	check(not finishing and not is_instance_valid(host) and not is_instance_valid(panel),
		route + ": evaluator remains alive and releases observations of the retired session")
	check(not is_instance_valid(desktop) and not worker._thread.is_started(),
		route + ": normal scene retirement joins the actual worker")
	if not worker._thread.is_started(): retired_workers += 1
	return true


func return_and_reopen(route: String) -> bool:
	if not await return_to_observed_launcher(route): return false
	var menu: Control = current_scene
	check(menu.launch("shared_workbench"), route + ": ordinary launcher admits the next Workbench")
	check(not menu.launch("sandbox") and get_meta("cybersand_feature") == "shared_workbench",
		route + ": duplicate launch cannot replace the admitted feature")
	if not await until(observer_ready, route + ": observer attaches to the replacement Workbench"): return false
	check_host(route + " replacement")
	return true


func restore_fixture_profile() -> void:
	if preference_existed:
		var original := FileAccess.open(WorkerPreferences.PATH, FileAccess.WRITE)
		if check(original != null, "isolated original worker preference can be restored"):
			original.store_buffer(preference_bytes)
			original.close()
	else:
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(WorkerPreferences.PATH)) == OK,
			"fixture removes only its temporary worker preference")
	ProjectSettings.set_setting(WorkerPreferences.SETTING, previous_worker_request)
	OS.set_environment("WB_WORKBENCH_EVALUATOR", previous_evaluator_environment)
	OS.set_environment("WB_ART_EVALUATOR_SMOKE_SECONDS", previous_smoke_environment)
	OS.set_environment("WB_ART_DIAGNOSTIC_PATH", previous_report_environment)


func run() -> void:
	root.size = Vector2i(1920, 1080)
	if await until(observer_ready, "actual evaluator installs its first native Workbench"):
		check_host("initial")
		# Preserve the original adverse result without spending a watchdog on
		# navigation that cannot work when the original observer owns no scene.
		if current_scene == host:
			for route: String in ["menu", "f2"]:
				if not await return_and_reopen(route): break
	check(observed_hosts.size() == 3, "initial, Menu replacement and F2 replacement all executed")
	var closing: Control = host if is_instance_valid(host) else null
	var worker = closing.simulation_worker if closing != null else null
	await _finish()
	check(current_scene == null and not is_instance_valid(closing), "actual owner close retires its current scene")
	check(worker != null and not worker._thread.is_started(), "actual owner close joins its native worker")
	if worker != null and not worker._thread.is_started(): retired_workers += 1
	check(retired_workers == 3, "all three real native workers retired naturally")
	var report: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture_report))
	check(report is Dictionary and report.get("teardown_completed", false) \
		and not report.get("automatic_requests", true) and not report.get("contains_provider_config", true),
		"original diagnostic receipt records completed teardown without provider configuration or automatic requests")
	restore_fixture_profile()
	if FileAccess.file_exists(fixture_report):
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_report)) == OK,
			"fixture removes only its own diagnostic file")
	print("ART_OWNER_EVALUATOR_SESSIONS_RESULT ", JSON.stringify({"checks":checks, "failures":failures,
		"workbench_instances":observed_hosts.size(), "native_workers_retired":retired_workers,
		"owner_observer":"actual", "routes":["menu","f2"], "physical_input_qualified":false}))
	print("ART_OWNER_EVALUATOR_SESSIONS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
