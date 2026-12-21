extends "res://tests/test_workbench_maintenance_layout.gd"

# Production startup, real native fixture and input dispatch. Preferences are
# isolated by the qualification driver's per-case user profile. Assertions are
# engineering evidence, never a claim of human usability certification.
const Preferences = preload("res://scripts/workbench_workspace_preferences.gd")
const Transaction = preload("res://scripts/workbench_file_transaction.gd")

class TruncatedIO extends Transaction.FileOperations:
	func store(file: FileAccess, bytes: PackedByteArray) -> bool:
		return file.store_buffer(bytes.slice(0, 16))

class RefuseReplaceIO extends Transaction.FileOperations:
	func replace(_bridge: Object, _staging: String, _target: String) -> Dictionary:
		return {"ok": false, "error": "Injected replacement refusal."}


func exercise_layout() -> void:
	var layout: Node = bench.workspace_layout
	var authored: Dictionary = bench.applied.duplicate(true)
	var state: Dictionary = host.simulation_worker.paint_state()
	var camera: Vector2 = host.camera_origin
	var view: Vector2i = host.current_view_size
	var tool_id: int = bench._tool.get_instance_id()
	var material_id: int = bench._material.get_instance_id()
	check(layout.preset == "Classic" and layout.density == "classic" and layout.text_scale == 100,
		"fresh source starts with familiar Classic interface and unchanged text size")
	check(not layout.blueprint.enabled and observer_controls_absent(), "new source keeps guides off and diagnostics absent")
	check(layout.commands_button.is_visible_in_tree(), "command search remains visible beside the restore strip")
	# Select Creative using the actual menu and keyboard activation. Setting the
	# highlighted item only removes OS mouse-hover timing from this UI witness.
	await pointer(layout.workspace_menu)
	var menu: PopupMenu = layout.workspace_menu.get_popup()
	check(menu.visible, "actual Workspace click opens its menu")
	var ids: Dictionary = {}
	for index: int in menu.item_count: ids[menu.get_item_id(index)] = true
	check(ids.size() == menu.item_count, "every root menu item has a unique action, submenu or separator identity")
	var root_actions := {layout.MENU_BLUEPRINT: "Blueprint backdrop (optional)",
		layout.MENU_LAUNCHER: "Feature launcher… [F2]",
		layout.MENU_SAVE_PREFERENCES: "Save interface preferences", layout.MENU_RELOAD_PREFERENCES: "Reload saved interface preferences",
		layout.MENU_RESTORE_DEFAULTS: "Restore default interface"}
	for id: int in root_actions:
		check(menu.get_item_text(menu.get_item_index(id)) == root_actions[id],
			"retained root action resolves to its own visible command: " + root_actions[id])
	menu.set_focused_item(0)
	await key(KEY_RIGHT)
	var preset_menu: PopupMenu = menu.get_node("Presets")
	if check(preset_menu.visible, "keyboard opens actual preset submenu"):
		preset_menu.set_focused_item(1)
		await key(KEY_ENTER)
	else:
		menu.hide()
	check(layout.preset == "Creative" and layout.collapsed, "actual preset action selects Creative and reclaims canvas")
	check(bench._tool.is_visible_in_tree() and bench._material.is_visible_in_tree() and bench._brush.is_visible_in_tree(),
		"Creative keeps tool, material and brush directly available with shelf collapsed")
	check(bench._tool.get_instance_id() == tool_id and bench._material.get_instance_id() == material_id,
		"preset retains original control objects and callbacks")
	await capture("professional-creative")
	for preset: String in Preferences.PRESETS:
		check(layout.apply_preset(preset), "preset admitted: " + preset)
		await frames(6)
		check(layout.collapse_button.is_visible_in_tree() and layout.stop_button.is_visible_in_tree(), "escape controls retained: " + preset)
		check(host.camera_origin == camera and host.current_view_size == view, "camera unchanged by presentation: " + preset)
		check(bench._tool.get_instance_id() == tool_id and bench._material.get_instance_id() == material_id, "same controls retained: " + preset)
		check(menu.is_item_checked(menu.get_item_index(layout.MENU_BLUEPRINT)) == layout.blueprint.enabled,
			"actual Blueprint menu checkmark matches the presentation: " + preset)
		check(observer_controls_absent(), "preset cannot activate or expose omitted diagnostics: " + preset)
		if preset == "Diagnostics": await frames(80)
		if preset in ["Architecture", "Diagnostics"]: await capture("professional-" + preset.to_lower())
	layout.apply_preset("Architecture")
	await frames(5)
	for expected_value: bool in [false, true]:
		# Opening by pointer is covered above. After reflow Godot may consume
		# the first synthetic click before it reaches MenuButton.gui_input.
		# Open through the same MenuButton and activate Blueprint by keyboard.
		layout.workspace_menu.show_popup()
		await frames(3)
		check(menu.visible, "Workspace opens after Architecture reflow")
		menu.set_focused_item(menu.get_item_index(layout.MENU_BLUEPRINT))
		await key(KEY_ENTER)
		check(not menu.visible and layout.blueprint.enabled == expected_value \
			and menu.is_item_checked(menu.get_item_index(layout.MENU_BLUEPRINT)) == expected_value,
			"actual Blueprint menu activation and checkmark agree: " + str(expected_value))
	check(observer_controls_absent(), "no expanded-graph command or observer is present")
	layout.apply_preset("Architecture")
	await frames(5)
	check(layout.blueprint.coordinates and layout.blueprint.boundaries, "Architecture opts into coordinate and boundary references")
	for spacing: int in Preferences.SPACING:
		layout.blueprint.configure({"spacing": spacing})
		await frames(3)
		var observed: Dictionary = layout.blueprint.statistics()
		check(observed.minimum_grid_spacing == spacing and observed.effective_grid_spacing >= spacing,
			"adaptive guide respects chosen minimum spacing %d" % spacing)
		check(observed.line_count <= 256 and observed.coordinate_labels <= 32 and not observed.snapping,
			"bounded grid/labels explicitly separate from snapping %d" % spacing)
	layout.blueprint.configure({"spacing": 32})
	var scale_before: float = root.content_scale_factor
	for window: Vector2i in [Vector2i(1920,1080), Vector2i(1280,720), Vector2i(960,640)]:
		root.size = window
		for scale: int in [100, 130, 150]:
			layout.set_text_scale(scale)
			await frames(8)
			check(root.content_scale_factor == scale_before and root.content_scale_size == Vector2i.ZERO,
				"text scale preserves operating-system/window scale at %s/%d" % [window, scale])
			check(host.camera_origin == camera and host.current_view_size == view,
				"text scale preserves native view at %s/%d" % [window, scale])
			check(layout.collapse_button.get_global_rect().end.x <= root.get_visible_rect().size.x \
				and layout.workspace_menu.get_global_rect().end.x <= root.get_visible_rect().size.x \
				and host.world_view.size.y >= 180.0,
				"recoverable toolbar and useful canvas at %s/%d" % [window, scale])
		layout.set_text_scale(100)
		await frames(6)
		await capture("professional-architecture-%d" % window.x)
	root.size = Vector2i(1280,720)
	layout.apply_preset("Engineering")
	layout.set_text_scale(115)
	await frames(10)
	var chosen: Dictionary = layout.preferences()
	check(layout.save_preferences(), "explicit Save verifies closed settings and installs them")
	check(Preferences.read().value == chosen, "saved versioned interface settings round-trip exactly")
	preference_faults(chosen)
	layout.restore_defaults()
	check(layout.preset == "Classic" and observer_controls_absent() and not layout.blueprint.enabled,
		"default recovery immediately restores familiar optional-off interface")
	check(layout.reload_preferences() and layout.preferences() == chosen, "saved interface can be restored explicitly")
	var saved_bytes: String = FileAccess.get_file_as_string(Preferences.PATH)
	var invalid := chosen.duplicate(true)
	invalid.version = 999
	var file := FileAccess.open(Preferences.PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(invalid))
	file.close()
	var malformed := FileAccess.get_file_as_string(Preferences.PATH)
	check(not layout.reload_preferences() and layout.preferences() == chosen,
		"unknown future settings version refuses without changing current controls")
	check(FileAccess.get_file_as_string(Preferences.PATH) == malformed, "rejected file preserved for recovery instead of silently overwritten")
	file = FileAccess.open(Preferences.PATH, FileAccess.WRITE)
	file.store_string(saved_bytes)
	file.close()
	for field: String in ["preset", "netgraph_mode", "grid_spacing", "text_scale", "tab"]:
		invalid = chosen.duplicate(true)
		invalid[field] = -123
		check(not Preferences.validate(invalid).is_empty(), "unsupported preference rejected: " + field)
	invalid = chosen.duplicate(true)
	invalid.navigation.pan_sensitivity = 10000
	check(not Preferences.validate(invalid).is_empty(), "unbounded camera preference rejected")
	invalid = chosen.duplicate(true)
	invalid.authoritative_world = {"extent": [2048,2048]}
	check(not Preferences.validate(invalid).is_empty(), "settings schema refuses foreign authored World fields")
	bench._flatten_confirmation.popup_centered(Vector2i(550,190))
	await frames(3)
	check(not layout.apply_preset("Play") and layout.preferences() == chosen,
		"preset APIs cannot act through protected modal ownership")
	bench._flatten_confirmation.hide()
	check(layout.request_launcher_exit(), "explicit launcher confirmation opens for preference ownership check")
	await frames(3)
	check(not layout.apply_preset("Play") and not layout.apply_preferences(Preferences.defaults()) and not layout.save_preferences(),
		"launcher confirmation also protects direct workspace preference operations")
	check(layout.preferences() == chosen, "protected launcher leaves saved arrangement unchanged")
	layout.exit_dialog.hide()
	layout.restore_defaults()
	bench._name.grab_focus()
	await key(KEY_F1, true)
	check(not layout.collapsed, "Ctrl+F1 does not interfere with focused text editing")
	await key(KEY_F1,true,true)
	check(not layout.canvas_only and not layout.collapsed,"text editing suppresses the Canvas chord")
	bench._name.release_focus()
	await key(KEY_F1,true,true)
	check(layout.canvas_only and layout.collapsed and not layout.shelf.visible and not layout.show_instruments(),
		"Canvas folds tools through Ctrl+Shift+F1")
	check(layout.stop_button.is_visible_in_tree() and layout.commands_button.is_visible_in_tree() and layout.canvas_button.is_visible_in_tree(),
		"Canvas keeps recovery and stop controls")
	check(not layout.preferences().collapsed,"temporary Canvas mode does not overwrite the previous layout")
	await key(KEY_F1,true,true)
	check(not layout.canvas_only and not layout.collapsed,"repeat restores prior shelf")
	for group: String in Preferences.SURFACES:
		layout.toggle_group(group)
		check(not layout.group_visible(group),"hide "+group)
	check(layout.save_preferences(),"persist hidden groups")
	layout.restore_defaults()
	check(layout.hidden.is_empty() and layout.reload_preferences() and layout.hidden==Preferences.SURFACES,
		"hidden groups survive atomic reload independently")
	for unknown: Variant in [["camera","camera"],["stop"],"camera",[4]]:
		var bad_groups: Dictionary = layout.preferences()
		bad_groups.hidden = unknown
		check(not Preferences.validate(bad_groups).is_empty(),"invalid hidden group rejected")
	layout.restore_defaults()
	check(bench.applied == authored, "all workspace and settings operations preserve authored World fields")
	var after: Dictionary = host.simulation_worker.paint_state()
	for field: String in ["generation", "revision", "tick"]:
		check(state.get(field) == after.get(field), "workspace preferences preserve paused native " + field)
	var before_calls: int = layout.blueprint.statistics().process_calls
	await frames(12)
	check(layout.blueprint.statistics().process_calls == before_calls and not layout.blueprint.is_processing(),
		"disabled guides perform no recurring observation")
	# Keep the remainder of the predecessor regression's exact fixture and
	# expected visual dimensions; it verifies actual launcher/modals/lifetime.
	root.size = Vector2i(1440,900)
	await frames(12)
	metrics["after_normal"] = layout_metrics()
	await super.exercise_layout()


func preference_faults(original: Dictionary) -> void:
	# Qualification runs in a fresh disposable profile; never overwrite an owner file.
	var path := "user://maintenance-preference-fault.json"
	if not check(not FileAccess.file_exists(path), "isolated preference fault specimen is absent"): return
	if not check(Preferences.save(original, path).ok, "fault specimen baseline installed"): return
	var original_hash := FileAccess.get_sha256(path)
	var changed := original.duplicate(true)
	changed.text_scale = 150
	if changed.text_scale == original.text_scale: changed.text_scale = 100
	for io: Transaction.FileOperations in [TruncatedIO.new(), RefuseReplaceIO.new()]:
		var result := Preferences.save(changed, path, io)
		check(not result.ok and not result.message.is_empty(), "preference transaction reports explicit refusal")
		check(FileAccess.get_sha256(path) == original_hash, "refused preference replacement preserves original bytes")
		var retained := Preferences.read(path)
		check(retained.ok and retained.value == original, "refused preference replacement preserves reloadable settings")
	check(Preferences.save(changed, path).ok, "preference retry succeeds")
	check(FileAccess.get_sha256(path) != original_hash and Preferences.read(path).value == changed, "retry installs requested preferences")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "disposable specimen cleanup succeeds")
