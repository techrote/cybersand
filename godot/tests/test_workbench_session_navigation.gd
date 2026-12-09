extends SceneTree

const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Launcher = preload("res://feature_launcher.tscn")
const WaterScenes = preload("res://scripts/workbench_water_comparison_scenes.gd")

# Ordinary error-return controls exercise application rollback without making
# an invalid engine/resource state. Successful routes below use real scenes.
class RefusingLauncher:
	extends "res://scripts/feature_launcher.gd"
	var requests := 0
	func _request_scene_change(_scene: String) -> Error:
		requests += 1
		return ERR_CANT_CREATE

class RefusingNavigation:
	extends "res://scripts/feature_navigation.gd"
	var requests := 0
	func _request_launcher_scene() -> Error:
		requests += 1
		return ERR_CANT_CREATE

# Navigation-only negative control. Actual query retirement is qualified by
# test_cumulative_mechanical_callback_exit; no native/solver state is fabricated.
class RetirementRefusalSession:
	extends Control
	var cancelled := false
	var refused_notifications := 0
	func cancel_playable_session_recovery() -> void:
		cancelled = true
	func retire_workbench_mechanics_before_exit() -> bool:
		return false
	func workbench_navigation_refused() -> void:
		cancelled = false
		refused_notifications += 1

class PersistentSession:
	extends Control
	var requested: Array[String] = []
	func request_persistent_exit(destination: String) -> void:
		requested.append(destination)

var checks := 0
var failures := 0
var launcher_entries := 0
var workbench_entries := 0
var refusal_notices: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("WORKBENCH_SESSION_NAVIGATION: " + label)
	return value


func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("main_ack_seconds")
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return check(predicate.call(),label)


func observe_scene(node: Node) -> void:
	if node.scene_file_path == "res://feature_launcher.tscn": launcher_entries += 1
	if node.scene_file_path == "res://main.tscn": workbench_entries += 1


func is_launcher() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn"


func is_workbench() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://main.tscn" \
		and current_scene.shared_workbench != null \
		and not current_scene.shared_workbench.applied.is_empty() \
		and current_scene.pending_microscenario_apply.is_empty() \
		and not current_scene.shared_workbench.busy()


func close_current() -> void:
	if current_scene != null:
		var closing := current_scene
		current_scene = null
		closing.queue_free()
	await process_frame
	await process_frame


func check_refusal_controls() -> void:
	var menu := RefusingLauncher.new()
	root.add_child(menu)
	current_scene = menu
	set_meta("cybersand_feature","previous-selection")
	check(not menu.launch("unknown-feature") and menu.requests == 0,
		"unknown selection is refused before requesting a replacement")
	check(current_scene == menu and get_meta("cybersand_feature") == "previous-selection",
		"unknown selection preserves the active menu and prior selection")
	check(menu._launch_status.visible and menu.launch_error.contains("Unknown feature"),
		"unknown selection has visible recovery guidance")
	check(not menu.launch("shared_workbench") and menu.requests == 1,
		"supported scene-change refusal is returned to the caller")
	check(current_scene == menu and get_meta("cybersand_feature") == "previous-selection" \
		and not menu._launch_pending and menu._launch_status.visible,
		"refused admission restores prior selection and leaves the menu available")
	remove_meta("cybersand_feature")
	check(not menu.launch("play_session") and menu.requests == 2 \
		and not has_meta("cybersand_feature"),
		"a retry is allowed and rollback preserves an originally absent selection")
	await close_current()
	menu = null

	var session := Control.new()
	root.add_child(session)
	current_scene = session
	set_meta("cybersand_feature","shared_workbench")
	var navigation := RefusingNavigation.new()
	root.add_child(navigation)
	navigation.navigation_failed.connect(func(reason: String) -> void: refusal_notices.append(reason))
	navigation.return_to_launcher()
	navigation.return_to_launcher()
	await process_frame
	check(navigation.requests == 1 and refusal_notices.size() == 1,
		"duplicate Menu/F2 requests share one deferred scene admission")
	check(current_scene == session and get_meta("cybersand_feature") == "shared_workbench" \
		and not navigation._launcher_change_pending and navigation.last_error.contains("remains open"),
		"refused launcher admission preserves active session and publishes retry guidance")
	navigation.return_to_launcher()
	await process_frame
	check(navigation.requests == 2 and refusal_notices.size() == 2,
		"launcher retry is explicit and available after refusal")
	await close_current()
	session = null

	var persistent := PersistentSession.new()
	root.add_child(persistent)
	current_scene = persistent
	navigation.return_to_launcher()
	check(persistent.requested == ["launcher"] and navigation.requests == 2,
		"persistent owner retains its existing publication-before-navigation authority")
	await close_current()
	persistent = null
	var retained := RetirementRefusalSession.new()
	root.add_child(retained)
	current_scene = retained
	navigation.return_to_launcher()
	await process_frame
	check(current_scene == retained and navigation.requests == 2 and not navigation._launcher_change_pending,
		"pending retirement preserves the current scene without requesting the launcher")
	check(not retained.cancelled and retained.refused_notifications == 1,
		"pending retirement allows a new explicit Restore after cancelling the old envelope")
	check(get_meta("cybersand_feature") == "shared_workbench",
		"pending retirement preserves the selected ordinary feature")
	await close_current()
	retained = null
	navigation.queue_free()
	await process_frame
	navigation = null
	remove_meta("cybersand_feature")


func check_water_status(desktop: Control) -> void:
	var panel = desktop.shared_workbench
	check(panel.load_water_comparison("interference"),"ordinary Water scene request is accepted")
	if not await until(is_workbench,"Water scene installation completes"): return
	var description: Dictionary = WaterScenes.description("interference")
	check(panel.message.contains(description.label) and panel.message.contains(description.help),
		"completed Water scene retains its scene-specific controls instead of generic placement text")
	check(panel._name.text == "water-interference" and panel._camera.selected == 2,
		"Water selection, authored label and overview agree after installation")
	var accepted: Dictionary = panel.applied.duplicate(true)
	var generation: int = desktop.latest_snapshot.render_world_generation
	check(not panel.load_water_comparison("unknown-scene") and panel.applied == accepted \
		and desktop.latest_snapshot.render_world_generation == generation \
		and desktop.pending_microscenario_apply.is_empty(),
		"ordinary unknown scene refusal preserves the acknowledged World and authored setup")


func ordinary_session(route: String) -> bool:
	var menu: Control = Launcher.instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var started := Time.get_ticks_usec()
	var hosts_before := workbench_entries
	check(menu.launch("shared_workbench"),route + ": Workbench launch accepted")
	check(not menu.launch("sandbox") and get_meta("cybersand_feature") == "shared_workbench",
		route + ": repeated click cannot replace the accepted feature selection")
	if not await until(is_workbench,route + ": native Workbench is installed"): return false
	var launch_usec := Time.get_ticks_usec() - started
	var desktop: Control = current_scene
	var worker = desktop.simulation_worker
	check(workbench_entries == hosts_before + 1 and desktop.paused,
		route + ": exactly one normal paused Workbench enters the tree")
	if route == "menu": await check_water_status(desktop)
	var launcher_before := launcher_entries
	started = Time.get_ticks_usec()
	var navigation: Node = root.get_node("FeatureNavigation")
	var layout = desktop.shared_workbench.workspace_layout
	if route == "menu":
		var menu_button: MenuButton = layout.workspace_menu
		if not check(menu_button.is_visible_in_tree() and menu_button.get_popup().get_item_index(layout.MENU_LAUNCHER) >= 0,
			"visible Workbench Workspace menu exposes launcher entry"): return false
		menu_button.get_popup().id_pressed.emit(layout.MENU_LAUNCHER)
		menu_button.get_popup().id_pressed.emit(layout.MENU_LAUNCHER)
	else:
		var event := InputEventKey.new()
		event.keycode = KEY_F2
		event.pressed = true
		navigation.handle_navigation_input(event,root)
		navigation.handle_navigation_input(event,root)
	check(layout.exit_dialog.visible and current_scene == desktop,
		route + ": duplicate requests retain one deliberate exit confirmation")
	layout.exit_dialog.get_cancel_button().pressed.emit()
	if not await until(func() -> bool: return not layout.exit_dialog.visible,
		route + ": Stay acknowledges closing the confirmation"): return false
	check(not layout.exit_dialog.visible and current_scene == desktop and worker._thread.is_started(),
		route + ": Stay preserves the current native owner")
	navigation.return_to_launcher()
	check(layout.exit_dialog.visible,route + ": exit can be requested again after Stay")
	layout.exit_dialog.get_ok_button().pressed.emit()
	if not await until(is_launcher,route + ": normal return reaches the launcher"): return false
	check(launcher_entries == launcher_before + 1 and not has_meta("cybersand_feature"),
		route + ": duplicate returns create one launcher and clear session selection")
	check(not is_instance_valid(desktop) and not worker._thread.is_started(),
		route + ": normal scene change completes its existing worker retirement")
	rows.append({"route":route,"launch_usec":launch_usec,
		"return_usec":Time.get_ticks_usec()-started,"workbench_entries":workbench_entries-hosts_before,
		"launcher_entries":launcher_entries-launcher_before,"worker_joined":not worker._thread.is_started()})
	worker = null
	desktop = null
	menu = null
	await close_current()
	return true


func run() -> void:
	# Direct-launch arguments are consumed by the application, not replayed by
	# each intentionally constructed menu in this ordinary regression fixture.
	set_meta("cybersand_launch_args_consumed",true)
	node_added.connect(observe_scene)
	await check_refusal_controls()
	for route: String in ["menu","f2"]:
		if not await ordinary_session(route): break
	check(rows.size() == 2,"both visible Menu and F2 routes completed ordinary sessions")
	await close_current()
	print("WORKBENCH_SESSION_NAVIGATION_RESULT ",JSON.stringify({"checks":checks,"ok":failures == 0, "failures":failures,
		"rows":rows,"scene_refusal_controls":"ordinary Error return overrides",
		"real_native_workbench":true,"physical_input_qualified":false}))
	print("WORKBENCH_SESSION_NAVIGATION: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
