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
	# navigation itself. Ordinary scenes retain the existing immediate route.
	if scene != null and scene.has_method("request_persistent_exit"):
		scene.request_persistent_exit("launcher")
		return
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
