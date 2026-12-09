extends SceneTree

# Uses only the pre-existing public Workbench/launcher calls so the identical
# fixture can compare accepted main and the maintenance candidate.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Launcher = preload("res://feature_launcher.tscn")
const WaterScenes = preload("res://scripts/workbench_water_comparison_scenes.gd")
var checks := 0
var failures := 0
var observations: Dictionary = {}


func _initialize() -> void:
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures += 1
		push_error("WORKBENCH_NAVIGATION_STATUS: " + label)
	return value


func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("main_ack_seconds")
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return check(predicate.call(),label)


func installed() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://main.tscn" \
		and current_scene.shared_workbench != null \
		and not current_scene.shared_workbench.applied.is_empty() \
		and current_scene.pending_microscenario_apply.is_empty() \
		and not current_scene.shared_workbench.busy()


func is_launcher() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn"


func exercise() -> void:
	set_meta("cybersand_launch_args_consumed",true)
	var launcher: Control = Launcher.instantiate()
	root.add_child(launcher)
	current_scene = launcher
	launcher.launch("shared_workbench")
	if not await until(installed,"normal Workbench launch completes"): return
	var desktop: Control = current_scene
	var panel = desktop.shared_workbench
	var before := Time.get_ticks_usec()
	if not check(panel.load_water_comparison("interference"),"Water comparison request accepted"): return
	if not await until(installed,"Water comparison installation completes"): return
	observations["water_install_usec"] = Time.get_ticks_usec()-before
	observations["water_status"] = panel.message
	var description: Dictionary = WaterScenes.description("interference")
	check(panel.message.contains(description.label) and panel.message.contains(description.help),
		"installed Water scene presents its own label and use instructions")
	var layout = panel.workspace_layout
	var menu_button: MenuButton = layout.workspace_menu
	if not check(menu_button.is_visible_in_tree() and menu_button.get_popup().get_item_index(layout.MENU_LAUNCHER) >= 0,
		"ordinary visible Workspace menu exposes Feature launcher"): return
	before = Time.get_ticks_usec()
	menu_button.get_popup().id_pressed.emit(layout.MENU_LAUNCHER)
	if not check(layout.exit_dialog.visible and current_scene == desktop,
		"ordinary Menu retains the Workbench until confirmed"): return
	layout.exit_dialog.get_ok_button().pressed.emit()
	if not await until(is_launcher,"confirmed visible Menu returns to launcher"): return
	observations["menu_return_usec"] = Time.get_ticks_usec()-before
	observations["session_selection_present_after_menu"] = has_meta("cybersand_feature")
	check(not has_meta("cybersand_feature"),"Menu clears the completed session selection like F2")


func run() -> void:
	await exercise()
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	print("WORKBENCH_NAVIGATION_STATUS_RESULT ",JSON.stringify({"checks":checks,"ok":failures == 0, "failures":failures,
		"observations":observations,"real_native_workbench":true,"physical_input_qualified":false}))
	print("WORKBENCH_NAVIGATION_STATUS: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
