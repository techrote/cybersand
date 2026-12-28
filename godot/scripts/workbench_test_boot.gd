extends Node

## Keep the headless profile launcher independent of Workbench and its
## authoring dependencies. It only needs the transport and window geometry.
const Placement = preload("res://scripts/window_placement.gd")
const READY := "ready.json"
const LOADING := "loading"
const WORKBENCH := "workbench"
const CANCELLED := 10
const SPLASH := &"workbench_test_loading"
const DECODING := "decoding"
const CLIENT := Vector2i(1280,720)
const META := &"cybersand_test_play"
const BOOT := "--workbench-test-boot="
const GAME := "--workbench-test-child="
const FOLDER := "workbench-test-play"
const KINDS := ["ordinary","layered","generated","baseline"]
const START := "authored.start"
const ACK := "accepted.json"
const RESULT := "result.json"
const CLOSE := "return.request"
const PROGRESS := "startup.json"
# Wire limits match the bounded Strata envelope and survey array. The
# receiving Workbench also validates the actual document and survey index.
const MAX_START := 52 + 8 * 1024 * 1024 + preload("res://scripts/workbench_canvas_limits.gd").MATERIAL_BYTES
const MAX_SURVEYS := 16
const Panorama = preload("res://scripts/depth/workbench_panorama.gd")
# How the editor shows the start: renderer, light and Breakable. Presentation and one switch
# only; the start itself is the digest-checked copy beside it.
const LOOK := "look.json"
const RENDERERS := {"vulkan":["forward_plus","mobile"],"d3d12":["forward_plus","mobile"],"opengl3":["gl_compatibility"],"opengl3_angle":["gl_compatibility"]}


static func _project() -> String:
	return ProjectSettings.globalize_path("res://").trim_suffix("/")


static func _process_args(log_path: String) -> PackedStringArray:
	# The source runner needs a project directory. The release template
	# resolves its adjacent project and rejects path overrides before boot.
	var args := PackedStringArray()
	if OS.has_feature("editor"):
		args.append_array(PackedStringArray(["--path",_project()]))
	args.append_array(PackedStringArray(["--log-file",log_path]))
	return args


static func _folder(token: String) -> String:
	return OS.get_user_data_dir().path_join(FOLDER).path_join(token)


static func _match(path: String, digest: String) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() <= 0 or file.get_length() > MAX_START: return false
	file.close()
	return FileAccess.get_sha256(path) == digest


static func _valid(parts: PackedStringArray) -> bool:
	if parts.size() not in [4,6]: return false
	if parts.size()==6 and (not parts[4].is_valid_int() or str(int(parts[4]))!=parts[4] or int(parts[4])<0 \
			or int(parts[4])>=MAX_SURVEYS or parts[5] not in ["60","180","360","720"]): return false
	return _hex(parts[0],32) and _hex(parts[1],64) \
		and parts[2] in KINDS and parts[3] in ["play","verify"]


static func _hex(value: String, length: int) -> bool:
	if value.length() != length: return false
	for digit: String in value:
		if digit not in "0123456789abcdef": return false
	return true


static func _look(root: String) -> Dictionary:
	var file := FileAccess.open(root.path_join(LOOK),FileAccess.READ)
	if file == null or file.get_length() > 16384: return {}
	var look: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not look is Dictionary or not RENDERERS.has(look.get("driver")) or look.get("method") not in RENDERERS[look.driver] \
			or not look.get("light") is Dictionary or not look.get("breakable") is bool: return {}
	return look


static func _guest_folder(token: String) -> String:
	# Verify where this engine actually resolved user:// before any Workbench
	# settings are opened. Reject platforms ignoring the private profile.
	var path := OS.get_user_data_dir().replace("\\","/").simplify_path()
	for depth: int in 6:
		if path.get_file() == "profile":
			var session := path.get_base_dir()
			if session.get_file() == token and session.get_base_dir().get_file() == FOLDER:
				return session
		path = path.get_base_dir()
	return ""


# Give the engine client coordinates from the outset. Recheck against the
# guest's own decorations (fullscreen editors and mixed DPI can differ).
static func _window_plan(window: Window, screen: int = -1) -> Dictionary:
	if screen < 0 or screen >= DisplayServer.get_screen_count(): screen = window.current_screen
	var room := DisplayServer.screen_get_usable_rect(screen)
	if not room.has_area(): return {}
	var outer := Rect2i(window.get_position_with_decorations(),window.get_size_with_decorations())
	var client := Rect2i(window.position,window.size)
	var frame := outer.size - client.size
	if window.mode != Window.MODE_WINDOWED or frame == Vector2i.ZERO:
		frame = Vector2i(24,64)
		outer = Rect2i(client.position-Vector2i(12,52),client.size+frame)
	var placement := Placement.plan(CLIENT + frame,[room],0)
	if placement.is_empty(): return {}
	var plan := Placement.client_plan(outer,client,placement.rect)
	if plan.is_empty(): return {}
	var rect: Rect2i = plan.rect
	return {"screen":screen,"x":rect.position.x,"y":rect.position.y,"w":rect.size.x,"h":rect.size.y}


static func _window_args(look: Dictionary) -> PackedStringArray:
	var plan: Variant = look.get("window")
	if plan is Dictionary:
		for key: String in ["x","y","w","h","screen"]:
			if not (plan.get(key) is float or plan.get(key) is int) or absf(plan[key]) > 100000:
				return PackedStringArray(["--resolution","1280x720"])
		if plan.w >= 1 and plan.h >= 1 and plan.w <= CLIENT.x and plan.h <= CLIENT.y:
			return PackedStringArray(["--resolution","%dx%d" % [plan.w,plan.h],"--position","%d,%d" % [plan.x,plan.y]])
	return PackedStringArray(["--resolution","1280x720"])


static func _mark(root: String, stage: String) -> void:
	var file := FileAccess.open(root.path_join(stage),FileAccess.WRITE)
	if file != null: file.close()


static func _boot(key: String, parts: PackedStringArray) -> int:
	# Only this short-lived, headless launcher changes its own environment.
	# The editor has other live workers and must never redirect their files.
	if DisplayServer.get_name() != "headless": return 2
	var root := _folder(parts[0])
	if not _match(root.path_join(START),parts[1]) or FileAccess.file_exists(root.path_join(CLOSE)): return 2
	var profile := root.path_join("profile")
	if DirAccess.make_dir_absolute(profile) != OK: return 2
	for variable: String in ["APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"]:
		OS.set_environment(variable,profile)
		if OS.get_environment(variable) != profile: return 2
	# A launch being recorded must never let its test guest overwrite the
	# original application's ready or qualification receipt.
	for variable: String in ["CYBERSAND_PLAYABILITY_OWNER_RECEIPT","CYBERSAND_LAUNCH_READY_RECEIPT",
			"CYBERSAND_LAUNCH_QUIT_AFTER_READY","MAT_AUDITION_LAUNCHER_RECEIPT"]:
		OS.unset_environment(variable)
	var args := _process_args(root.path_join("play.log"))
	if parts[3] == "verify": args.append("--headless")
	else:
		var look := _look(root)
		args.append_array(PackedStringArray(["--rendering-method",look.get("method","gl_compatibility"),"--rendering-driver",look.get("driver","opengl3"),
			"--windowed","--single-window"]))
		args.append_array(_window_args(look))
	args.append_array(PackedStringArray(["--",GAME+key]))
	if Panorama.enabled(): args.append("--panorama")

	# Wait here, never on the editor's UI or simulation owner. The parent can
	# retire the profile only once the guest has released its runtime handles.
	return OS.execute(OS.get_executable_path(),args)


static func route(launcher: Control) -> bool:
	var tree := launcher.get_tree()
	if tree.has_meta(META):
		tree.quit()
		return true
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not (args[0].begins_with(BOOT) or args[0].begins_with(GAME)): return false
	var boot := args[0].begins_with(BOOT)
	var key := args[0].trim_prefix(BOOT if boot else GAME)
	var parts := key.split(".")
	if not (args.size()==1 or (args.size()==2 and args[1]=="--panorama" and Panorama.enabled())) or not _valid(parts):
		tree.quit(2)
	elif boot:
		tree.quit(_boot(key,parts))
	else:
		var root := _guest_folder(parts[0])
		if root.is_empty() or (DisplayServer.get_name() == "headless") != (parts[3] == "verify") \
				or FileAccess.file_exists(root.path_join(CLOSE)) or not _match(root.path_join(START),parts[1]):
			tree.quit(2)
			return true
		tree.set_meta(META,key)
		print("WORKBENCH_TEST_PLAY_STAGE isolated")
		if parts[3] == "play":
			_fit(launcher.get_window(),_look(root))
			_load_window.call_deferred(launcher,root)
		else:
			launcher.launch.call_deferred("shared_workbench")
	return true


static func _fit(window: Window, look: Dictionary) -> void:
	var saved: Variant = look.get("window")
	var screen := window.current_screen
	if saved is Dictionary and (saved.get("screen") is float or saved.get("screen") is int):
		screen = int(saved.screen)
	var plan := _window_plan(window,screen)
	if plan.is_empty(): return
	var size := Vector2i(plan.w,plan.h)
	var position := Vector2i(plan.x,plan.y)
	if window.size != size: window.size = size
	if window.position != position: window.position = position


# The guest can obscure the editor's dialog. Give that window its own Cancel
# surface and pump input between synchronous script loads. Rapier registration
# must stay on the main thread. Keep references until Main mounts the bench.
class LoadingScreen extends CanvasLayer:
	var status := Label.new()
	var resources: Array[Resource] = []

	func _ready() -> void:
		layer = 100
		var shade := ColorRect.new()
		shade.color = Color("090f18")
		add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var center := CenterContainer.new()
		shade.add_child(center)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation",16)
		center.add_child(box)
		var title := Label.new()
		title.text = "DISPOSABLE TEST    /    EDITOR PAUSED"
		title.add_theme_color_override("font_color",Color("5ce2d4"))
		title.add_theme_font_size_override("font_size",18)
		box.add_child(title)
		status.add_theme_font_size_override("font_size",28)
		status.custom_minimum_size.x = 570
		box.add_child(status)
		var cancel := Button.new()
		cancel.text = "Cancel  ·  Esc"
		cancel.custom_minimum_size = Vector2(172,48)
		cancel.add_theme_font_size_override("font_size",21)
		cancel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cancel.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		cancel.pressed.connect(func() -> void: get_tree().quit(CANCELLED))
		box.add_child(cancel)

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			get_tree().quit(CANCELLED)


static func _load_window(launcher: Control, root: String) -> void:
	var tree := launcher.get_tree()
	var window := launcher.get_window()
	# Match the Workbench reflow from the first frame so Cancel never moves.
	window.content_scale_size = Vector2i.ZERO
	window.title = "CyberSand · Opening disposable Test"
	var splash := LoadingScreen.new()
	window.add_child(splash)
	tree.set_meta(SPLASH,splash)
	_mark(root,LOADING)
	for step: Array in [["Loading the simulation","res://main.tscn"],
			["Loading Workbench","res://scripts/shared_workbench.gd"],
			["Opening the authored start",""]]:
		if splash.resources.size() == 1: _mark(root,WORKBENCH)
		splash.status.text = step[0] + "…"
		await RenderingServer.frame_post_draw
		await tree.process_frame
		if FileAccess.file_exists(root.path_join(CLOSE)):
			tree.quit(CANCELLED)
			return
		if not step[1].is_empty():
			var resource := load(step[1])
			if resource == null:
				tree.quit(2)
				return
			splash.resources.append(resource)
	if not launcher.launch("shared_workbench"): tree.quit(2)
