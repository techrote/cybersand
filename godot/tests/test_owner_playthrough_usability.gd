extends SceneTree

var checks := 0
var failures: Array[String] = []
var captures: Array[Dictionary] = []
var inputs: Array[Dictionary] = []
var baseline := false
const M5 := "res://object_shard_m5_destruction.tscn"
const LAUNCHER := "res://feature_launcher.tscn"

func _initialize() -> void:
	baseline = "--baseline-observe" in OS.get_cmdline_user_args()
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("OWNER_PLAYTHROUGH_USABILITY: " + label)
	return value

func settle(frames: int = 8) -> void:
	for _frame: int in frames: await process_frame

func button(parent: Node, caption: String) -> Button:
	for child: Node in parent.find_children("*", "Button", true, false):
		if child.text.begins_with(caption): return child
	return null

func press(control: Button) -> void:
	inputs.append({"action":"button", "label":control.text, "frame":Engine.get_process_frames()})
	control.pressed.emit()

func capture(label: String) -> void:
	var directory := OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(directory)
	var image := root.get_texture().get_image()
	var path := directory.path_join(label + ".png")
	var saved := image != null and not image.is_empty() and image.save_png(path) == OK
	check(saved, "real graphical capture " + label)
	captures.append({"path":path, "saved":saved, "scene":current_scene.scene_file_path,
		"width":image.get_width() if image != null else 0, "height":image.get_height() if image != null else 0})

func location(notice: Control, path: String) -> void:
	var actions: Variant = notice.get_meta("cybersand_export_path_actions", null)
	if not check(is_instance_valid(actions), "completed save has a persistent path control"): return
	check(actions.path_field.text == ProjectSettings.globalize_path(path).simplify_path(), "path is complete and absolute")
	check(not actions.path_field.editable and actions.path_field.selecting_enabled, "path is read-only and selectable")
	check(FileAccess.file_exists(path), "path identifies the completed file")
	check(actions.containing_folder() == ProjectSettings.globalize_path(path).get_base_dir(), "folder action targets the containing folder")
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		press(actions.copy_button)
		check(DisplayServer.clipboard_get() == actions.path_field.text, "Copy path writes exactly the visible path")

func until_scene(path: String) -> bool:
	for _frame: int in 180:
		if current_scene != null and current_scene.scene_file_path == path:
			await settle()
			return true
		await process_frame
	return false

func run() -> void:
	root.size = Vector2i(1920,1080)
	check(change_scene_to_file(LAUNCHER) == OK, "ordinary launcher opens")
	await settle()
	await capture("launcher")
	var entry := button(current_scene,"Destruction Workshop (Experimental)")
	if baseline:
		inputs.append({"action":"baseline_direct_scene", "reason":"ordinary launcher lacks workshop entry"})
		change_scene_to_file(M5)
	else:
		if not check(entry != null, "launcher exposes Destruction Workshop (Experimental)"): return finish()
		press(entry)
	if not check(await until_scene(M5), "Destruction Workshop opens"): return finish()
	var lab: Node = current_scene
	check(is_instance_valid(lab._owner), "actual destruction owner constructed")
	lab._export_renaissance_diagnostics()
	await settle()
	if not baseline: location(lab._notice,str(lab._last_diagnostic_export.path))
	await capture("destruction-export")
	var old: WeakRef = weakref(lab)
	lab = null
	root.get_node("FeatureNavigation").return_to_launcher()
	check(await until_scene(LAUNCHER), "workshop returns through ordinary F2 owner")
	check(old.get_ref() == null, "destruction owner retires on navigation")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(), "no mechanical lease remains")
	if baseline: return finish()
	press(button(current_scene,"Development workbench"))
	if not check(await until_scene("res://main.tscn"), "ordinary Workbench opens"): return finish()
	var wb: Control = current_scene.shared_workbench
	for _frame: int in 900:
		if not wb.applied.is_empty() and current_scene.pending_microscenario_apply.is_empty() and not wb.busy(): break
		await process_frame
	check(not wb.applied.is_empty(), "Workbench acknowledges authored start")
	wb._name.text = "owner-playthrough-paths"
	if check(wb.save_setup(), "ordinary Save start succeeds"):
		location(wb._status,"user://workbench/setup-owner-playthrough-paths.json")
	wb.workspace_layout.tabs.current_tab = 2
	await settle()
	entry = button(wb,"Destruction Workshop (Experimental)")
	if not check(entry != null and entry.is_visible_in_tree(), "Tools & settings / Labs directly exposes workshop"): return finish()
	await capture("workbench-tools-path")
	press(entry)
	check(wb.workspace_layout.exit_dialog.visible, "existing unsaved-work confirmation protects direct workshop entry")
	check(current_scene.scene_file_path == "res://main.tscn", "opening confirmation retains current Workbench")
	wb.workspace_layout.exit_dialog.hide()
	await settle()
	check(current_scene.scene_file_path == "res://main.tscn", "Stay/cancel keeps current Workbench")
	press(entry)
	wb.workspace_layout.exit_dialog.hide()
	wb.workspace_layout.exit_dialog.confirmed.emit()
	wb = null
	check(await until_scene(M5), "confirmed Workbench route opens workshop after retirement")
	await capture("workbench-to-destruction")
	root.get_node("FeatureNavigation").return_to_launcher()
	check(await until_scene(LAUNCHER), "second workshop retirement succeeds")
	finish()

func finish() -> void:
	print("OWNER_PLAYTHROUGH_USABILITY ",JSON.stringify({"ok":failures.is_empty(),"baseline_observation":baseline,
		"checks":checks,"failures":failures,"captures":captures,"inputs":inputs,"engine":Engine.get_version_info().string,
		"display":DisplayServer.get_name(),"scope":"Actual launcher, destruction diagnostics, selectable file paths, clipboard and fenced Workbench navigation. File manager opening requires a desktop shell."}))
	quit(0 if failures.is_empty() else 1)
