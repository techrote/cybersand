extends Node

var _browser_return: Button

func _ready() -> void:
	if not OS.has_feature("web") or bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	var overlay := CanvasLayer.new()
	overlay.layer = 80
	add_child(overlay)
	_browser_return = Button.new()
	_browser_return.text = "Launcher [F2]"
	_browser_return.tooltip_text = "Close this session and return to the feature launcher. Save your authored start first."
	if preload("res://goblin/web_goblin_profile.gd").requested():
		_browser_return.tooltip_text = "Close the disposable Goblin instance and reload the ordinary Workbench. Download experiment evidence first."
	_browser_return.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_browser_return.offset_left = -156
	_browser_return.offset_top = -42
	_browser_return.offset_right = -12
	_browser_return.offset_bottom = -10
	_browser_return.pressed.connect(return_to_launcher)
	overlay.add_child(_browser_return)

func _process(_delta: float) -> void:
	if _browser_return == null: return
	var scene := get_tree().current_scene
	_browser_return.visible = scene != null and scene.scene_file_path != "res://feature_launcher.tscn"

func _input(event: InputEvent) -> void:
	handle_navigation_input(event, get_viewport())


func handle_navigation_input(event: InputEvent, viewport: Viewport) -> void:
	if bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		viewport.set_input_as_handled()
		return_to_launcher()


func return_to_launcher() -> void:
	if bool(ProjectSettings.get_setting("cybersand/web_demo", false)): return
	if preload("res://goblin/web_goblin_profile.gd").requested():
		preload("res://goblin/web_goblin_profile.gd").return_to_product()
		return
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
		if scene != null and scene.has_method("cancel_playable_session_recovery"):
			scene.cancel_playable_session_recovery()
		if tree.has_meta("cybersand_playable_recovery"):
			tree.remove_meta("cybersand_playable_recovery")
		if tree.has_meta("cybersand_feature"): tree.remove_meta("cybersand_feature")
		tree.change_scene_to_file.call_deferred("res://feature_launcher.tscn")
