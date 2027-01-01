extends Node

signal navigation_failed(reason: String)

const LAUNCHER_SCENE := "res://feature_launcher.tscn"
const DESTRUCTION_SCENE := "res://object_shard_m5_destruction.tscn"
var _launcher_change_pending := false
var last_error := ""
var _browser_return: Button

# Windows shows the native window before the first scene or script runs.
# Start without activation, restore ordinary launches immediately and let a
# Test guest become focusable on its first deliberate click.
var _waiting_for_click := false


func _enter_tree() -> void:
	# A desktop can open a feature scene directly, before the menu has run.
	# A later scene-driven return must stay on that menu. Leave explicit
	# command routing to the launcher and navigation's confirmed exits.
	if OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		get_tree().scene_changed.connect(_remember_entry, CONNECT_ONE_SHOT)
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless": return
	var args := OS.get_cmdline_user_args()
	_waiting_for_click = not args.is_empty() and args[0].begins_with("--workbench-test-child=")
	if not _waiting_for_click:
		get_window().unfocusable = false
		# Clearing NO_FOCUS only changes the style; it does not activate
		# an ordinary Windows launch. Native popup menus need a focused owner.
		get_window().grab_focus.call_deferred()


func _remember_entry() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path != LAUNCHER_SCENE:
		get_tree().set_meta("cybersand_launch_args_consumed",true)


func _input(event: InputEvent) -> void:
	if _waiting_for_click and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_waiting_for_click = false
		get_window().unfocusable = false
	handle_navigation_input(event, get_viewport())


func handle_navigation_input(event: InputEvent, viewport: Viewport) -> void:
	if bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		viewport.set_input_as_handled()
		return_to_launcher()


func return_to_launcher() -> void:
	if bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if _launcher_change_pending: return
	var tree: SceneTree = get_tree()
	var scene: Node = tree.current_scene
	# The opt-in persistent-area host must publish its last authoritative state
	# before leaving. Its controller owns retry/cancel and performs the eventual
	# navigation itself. The ordinary Workbench has its own deliberate exit
	# confirmation and native/tool transaction fences; other scenes retain
	# their established immediate route.
	if scene != null and scene.has_method("request_persistent_exit"):
		scene.request_persistent_exit("launcher")
		return
	var workbench: Variant = scene.get("shared_workbench") if scene != null else null
	if is_instance_valid(workbench):
		var layout: Variant = workbench.get("workspace_layout")
		if is_instance_valid(layout): layout.request_launcher_exit()
		return
	_leave_scene(tree, scene)


func complete_workbench_exit(workbench: Control, destination: String = "") -> void:
	if not is_instance_valid(workbench) or not is_instance_valid(workbench.host): return
	if destination not in ["", "destruction_workshop"]: return
	_complete_workbench_exit.call_deferred(workbench.get_instance_id(), workbench.host.get_instance_id(), destination)


func _complete_workbench_exit(workbench_id: int, host_id: int, destination: String = "") -> void:
	# Confirmation is bound to one live scene and one authored request serial.
	# Recheck after the deferred boundary, then consume the one-shot permission.
	if _launcher_change_pending: return
	var scene: Node = get_tree().current_scene
	if not is_instance_valid(scene) or scene.get_instance_id() != host_id: return
	var workbench: Variant = scene.get("shared_workbench")
	if not is_instance_valid(workbench) or workbench.get_instance_id() != workbench_id: return
	var layout: Variant = workbench.get("workspace_layout")
	if not is_instance_valid(layout) or not layout.consume_exit_permission(scene): return
	_leave_scene(get_tree(), scene, true, DESTRUCTION_SCENE if destination == "destruction_workshop" else LAUNCHER_SCENE)


func _leave_scene(tree: SceneTree, scene: Node, already_deferred: bool = false, destination: String = LAUNCHER_SCENE) -> void:
	if _launcher_change_pending: return
	# A failed-session reload may have removed old Main but not yet entered
	# its replacement. Navigation must cancel that pending recovery as well.
	if (scene != null and scene.scene_file_path != "res://feature_launcher.tscn") \
		or tree.has_meta("cybersand_playable_recovery"):
		# R5 destruction lab must retire actual native and mechanical custody before exit.
		# Refusal leaves the pending-navigation latch clear and the scene usable.
		if scene != null and scene.has_method("prepare_feature_navigation_exit"):
			if not scene.prepare_feature_navigation_exit():
				return
		_launcher_change_pending = true
		last_error = ""
		if scene != null and scene.has_method("cancel_playable_session_recovery"):
			scene.cancel_playable_session_recovery()
		if tree.has_meta("cybersand_playable_recovery"):
			tree.remove_meta("cybersand_playable_recovery")
		var scene_id: int = scene.get_instance_id() if scene != null else 0
		if already_deferred:
			# The confirmed Workbench check and retirement share one Main turn.
			# Do not leave a second deferred gap for a new edit to enter.
			_change_to_launcher(scene_id, destination)
		else:
			_change_to_launcher.call_deferred(scene_id, destination)


func _request_launcher_scene() -> Error:
	return get_tree().change_scene_to_file("res://feature_launcher.tscn")


func _change_to_launcher(expected_scene_id: int, destination: String = LAUNCHER_SCENE) -> void:
	var tree: SceneTree = get_tree()
	var scene: Node = tree.current_scene
	if expected_scene_id != 0 and (scene == null or scene.get_instance_id() != expected_scene_id):
		_launcher_change_pending = false
		last_error = "The session changed before navigation completed. Use Menu or F2 to retry."
		navigation_failed.emit(last_error)
		return
	var mechanical_retired: bool = scene != null and scene.has_method("workbench_mechanical_active") \
		and scene.workbench_mechanical_active()
	if scene != null and scene.has_method("retire_workbench_mechanics_before_exit") \
			and not scene.retire_workbench_mechanics_before_exit():
		_launcher_change_pending = false
		# Pending retirement kept this scene alive. The old restart envelope
		# remains epoch-fenced, but a new explicit Restore must remain usable.
		if scene.has_method("workbench_navigation_refused"):
			scene.workbench_navigation_refused()
		return
	var had_feature: bool = tree.has_meta("cybersand_feature")
	var previous_feature: Variant = tree.get_meta("cybersand_feature") if had_feature else null
	if had_feature: tree.remove_meta("cybersand_feature")
	var error: Error = _request_launcher_scene() if destination == LAUNCHER_SCENE else tree.change_scene_to_file(destination)
	_launcher_change_pending = false
	if error == OK:
		# F2 can come from a project opened straight on Main, before the
		# launcher has ever run. A confirmed return is never a fresh boot.
		if destination == LAUNCHER_SCENE: tree.set_meta("cybersand_launch_args_consumed",true)
		return
	if had_feature: tree.set_meta("cybersand_feature",previous_feature)
	if is_instance_valid(scene) and scene.has_method("workbench_navigation_refused"):
		scene.workbench_navigation_refused()
	last_error = "Could not open %s (%s). The current session remains open; use Menu or F2 to retry." % ["the launcher" if destination == LAUNCHER_SCENE else "Destruction Workshop", error_string(error)]
	if mechanical_retired:
		last_error += " Structures has retired; Restore start before continuing simulation."
	navigation_failed.emit(last_error)


func _ready() -> void:
	if not OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	var overlay := CanvasLayer.new()
	overlay.layer = 80
	add_child(overlay)
	_browser_return = Button.new()
	_browser_return.text = "Launcher [F2]"
	_browser_return.tooltip_text = "Close this session and return to the feature launcher. Save your authored start first."
	_browser_return.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_browser_return.offset_left = -156
	_browser_return.offset_top = -42
	_browser_return.offset_right = -12
	_browser_return.offset_bottom = -10
	_browser_return.pressed.connect(return_to_launcher)
	_browser_return.hide()
	overlay.add_child(_browser_return)

func _process(_delta: float) -> void:
	if _browser_return == null: return
	var scene := get_tree().current_scene
	_browser_return.visible = scene != null and scene.scene_file_path not in [LAUNCHER_SCENE,"res://main.tscn"]
