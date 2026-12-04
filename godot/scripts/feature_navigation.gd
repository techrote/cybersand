extends Node

func _input(event: InputEvent) -> void:
	handle_navigation_input(event, get_viewport())


func handle_navigation_input(event: InputEvent, viewport: Viewport) -> void:
	if OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		viewport.set_input_as_handled()
		return_to_launcher()


func return_to_launcher() -> void:
	if OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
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
	if scene != null and scene.has_method("retire_workbench_mechanics_before_exit") \
			and not scene.retire_workbench_mechanics_before_exit():
		return
	# A failed-session reload may have removed old Main but not yet entered
	# its replacement. Navigation must cancel that pending recovery as well.
	if (scene != null and scene.scene_file_path != "res://feature_launcher.tscn") \
		or tree.has_meta("cybersand_playable_recovery"):
		if scene != null and scene.has_method("cancel_playable_session_recovery"):
			scene.cancel_playable_session_recovery()
		if tree.has_meta("cybersand_playable_recovery"):
			tree.remove_meta("cybersand_playable_recovery")
		if tree.has_meta("cybersand_feature"): tree.remove_meta("cybersand_feature")
		if already_deferred:
			# The confirmed Workbench check and retirement share one Main turn.
			# Do not leave a second deferred gap for a new edit to enter.
			tree.change_scene_to_file("res://feature_launcher.tscn")
		else:
			tree.change_scene_to_file.call_deferred("res://feature_launcher.tscn")
