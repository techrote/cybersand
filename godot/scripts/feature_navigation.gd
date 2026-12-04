extends Node

signal navigation_failed(reason: String)

var _launcher_change_pending := false
var last_error := ""

func _input(event: InputEvent) -> void:
	handle_navigation_input(event, get_viewport())


func handle_navigation_input(event: InputEvent, viewport: Viewport) -> void:
	if OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		viewport.set_input_as_handled()
		return_to_launcher()


func return_to_launcher() -> void:
	if OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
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


func complete_workbench_exit(workbench: Control) -> void:
	if not is_instance_valid(workbench) or not is_instance_valid(workbench.host): return
	_complete_workbench_exit.call_deferred(workbench.get_instance_id(), workbench.host.get_instance_id())


func _complete_workbench_exit(workbench_id: int, host_id: int) -> void:
	# Confirmation is bound to one live scene and one authored request serial.
	# Recheck after the deferred boundary, then consume the one-shot permission.
	var scene: Node = get_tree().current_scene
	if not is_instance_valid(scene) or scene.get_instance_id() != host_id: return
	var workbench: Variant = scene.get("shared_workbench")
	if not is_instance_valid(workbench) or workbench.get_instance_id() != workbench_id: return
	var layout: Variant = workbench.get("workspace_layout")
	if not is_instance_valid(layout) or not layout.consume_exit_permission(scene): return
	_leave_scene(get_tree(), scene, true)


func _leave_scene(tree: SceneTree, scene: Node, already_deferred: bool = false) -> void:
	# A failed-session reload may have removed old Main but not yet entered
	# its replacement. Navigation must cancel that pending recovery as well.
	if (scene != null and scene.scene_file_path != "res://feature_launcher.tscn") \
		or tree.has_meta("cybersand_playable_recovery"):
		_launcher_change_pending = true
		last_error = ""
		if scene != null and scene.has_method("cancel_playable_session_recovery"):
			scene.cancel_playable_session_recovery()
		if tree.has_meta("cybersand_playable_recovery"):
			tree.remove_meta("cybersand_playable_recovery")
		if already_deferred:
			# Consume the confirmed Workbench permission and retire its scene in
			# this same turn; a second deferred gap could admit another edit.
			_change_to_launcher()
		else:
			_change_to_launcher.call_deferred()


func _request_launcher_scene() -> Error:
	return get_tree().change_scene_to_file("res://feature_launcher.tscn")


func _change_to_launcher() -> void:
	var tree: SceneTree = get_tree()
	var had_feature := tree.has_meta("cybersand_feature")
	var previous_feature: Variant = tree.get_meta("cybersand_feature") if had_feature else null
	if had_feature: tree.remove_meta("cybersand_feature")
	var error := _request_launcher_scene()
	_launcher_change_pending = false
	if error == OK: return
	# A refused change keeps the ordinary active scene and its selection.
	# Recovery intent was deliberately cancelled as soon as Menu/F2 was used.
	if had_feature: tree.set_meta("cybersand_feature",previous_feature)
	last_error = "Could not return to the launcher (%s). The current session remains open; use Menu or F2 to retry." % error_string(error)
	navigation_failed.emit(last_error)
