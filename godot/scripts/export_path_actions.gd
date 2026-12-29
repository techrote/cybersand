extends VBoxContainer

# A file receipt is presentation only. Call this after the writer has closed
# and accepted the destination; this control never writes or relocates a file.
const META := "cybersand_export_path_actions"
var path_field := LineEdit.new()
var copy_button := Button.new()
var folder_button := Button.new()
var action_status := Label.new()
var absolute_path := ""
var directory := false


func _init() -> void:
	name = "ExportPathActions"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = "Last saved / exported location"
	add_child(heading)
	path_field.name = "ExportPath"
	path_field.editable = false
	path_field.selecting_enabled = true
	path_field.context_menu_enabled = true
	path_field.add_theme_color_override("font_uneditable_color", Color(0.84, 0.9, 0.92))
	path_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_field.tooltip_text = "Select and copy the complete path, or use Copy path."
	add_child(path_field)
	var actions := HFlowContainer.new()
	add_child(actions)
	copy_button.name = "CopyPath"
	copy_button.text = "Copy path"
	copy_button.pressed.connect(copy_path)
	actions.add_child(copy_button)
	folder_button.name = "OpenContainingFolder"
	folder_button.text = "Open containing folder"
	folder_button.pressed.connect(open_containing_folder)
	actions.add_child(folder_button)
	var fold := Button.new()
	fold.text = "Hide"
	fold.tooltip_text = "Hide this receipt. The next save or export shows it again."
	fold.pressed.connect(hide)
	actions.add_child(fold)

	action_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_status.hide()
	add_child(action_status)
	hide()


static func show_for(notice: Control, path: String, is_directory: bool = false) -> Control:
	if not is_instance_valid(notice) or notice.get_parent() == null: return null
	var existing: Variant = notice.get_meta(META) if notice.has_meta(META) else null
	if not is_instance_valid(existing):
		existing = load("res://scripts/export_path_actions.gd").new()
		var parent := notice.get_parent()
		parent.add_child(existing)
		parent.move_child(existing, notice.get_index() + 1)
		notice.set_meta(META, existing)
	existing.set_path(path, is_directory)
	return existing


func set_path(path: String, is_directory: bool = false) -> void:
	absolute_path = ProjectSettings.globalize_path(path).simplify_path() if not path.is_empty() else ""
	directory = is_directory
	path_field.text = absolute_path
	path_field.tooltip_text = absolute_path
	path_field.caret_column = 0
	copy_button.disabled = absolute_path.is_empty() or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)
	folder_button.disabled = absolute_path.is_empty() or OS.has_feature("web") or DisplayServer.get_name() == "headless" or not OS.get_name() in ["Windows", "Linux", "macOS", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]
	folder_button.tooltip_text = "Open the saved location in your file manager." if not folder_button.disabled else "Folder opening is unavailable on this platform. Select or copy the path instead."
	action_status.hide()
	visible = not absolute_path.is_empty()


func copy_path() -> bool:
	if absolute_path.is_empty() or not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD): return false
	DisplayServer.clipboard_set(absolute_path)
	action_status.text = "Path copied."
	action_status.show()
	return true


func containing_folder() -> String:
	return absolute_path if directory else absolute_path.get_base_dir()


func open_containing_folder() -> bool:
	if folder_button.disabled: return false
	var folder := containing_folder()
	if not DirAccess.dir_exists_absolute(folder):
		action_status.text = "The folder is no longer available. You can still copy the path."
		action_status.show()
		return false
	var result := OS.shell_show_in_file_manager(folder, true)
	if result != OK:
		action_status.text = "Could not open the folder (%s). Copy the path to open it manually." % error_string(result)
		action_status.show()
	return result == OK
