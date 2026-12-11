extends "res://tests/test_workbench_wave.gd"
# Supplemental extracted-product UI availability witness only.
# Reuses the unchanged original Water Lab UI predicates; does not run or replace
# the full original Wave/physics campaign, apply a solver, or measure performance.

var recovery_tabs: Array[Dictionary] = []
var recovery_toolbar_found := false
var recovery_opened := false
var recovery_closed := false
var recovery_workspace: Dictionary = {}

func run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1920,1080)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	if "--workbench" not in OS.get_cmdline_user_args():
		current_scene.launch("shared_workbench")
	await scene_changed
	host = current_scene
	panel = host.shared_workbench
	if not await until(idle,"ordinary Workbench installed for Water UI availability"):
		await recovery_finish()
		return
	# The exact original assertions inspect the live mounted control owners.
	water_lab_ui()
	if not failures.is_empty():
		await recovery_finish()
		return
	var entries: Array[Button] = []
	for node: Node in panel.find_children("*","Button",true,false):
		if node.text == "Water Lab…":
			entries.append(node)
	require(entries.size() == 1,"one permanent Water Lab toolbar entry")
	if entries.size() != 1:
		await recovery_finish()
		return
	var entry: Button = entries[0]
	# The current ordinary Workbench reparents this same action into the
	# Tools & settings shelf. Navigate that real UI before testing reachability.
	var workspace: Node = panel.workspace_layout
	if not require(workspace != null and workspace.tabs != null and workspace.shelf != null,
		"ordinary Workbench control shelf is available"):
		await recovery_finish()
		return
	var groups: TabContainer = workspace.tabs
	var tools_index := -1
	for index: int in groups.get_tab_count():
		if groups.get_tab_title(index) == "Tools & settings":
			tools_index = index
	recovery_workspace = {"initial_tab":groups.current_tab,
		"initial_tab_title":groups.get_tab_title(groups.current_tab),
		"initial_collapsed":workspace.collapsed,
		"initial_entry_visible":entry.is_visible_in_tree(),"initial_entry_disabled":entry.disabled,
		"entry_path":str(entry.get_path()),
		"owner_route":"Controls (expand if hidden) > Tools & settings > Labs > Water Lab"}
	if not require(tools_index >= 0,"Tools & settings group contains the ordinary Water Lab route"):
		await recovery_finish()
		return
	require(groups.get_tab_control(tools_index).is_ancestor_of(entry),
		"the preserved Water Lab button belongs to Tools & settings")
	# Existing public presentation controls, as used by the original Wave test.
	workspace.set_collapsed(false)
	groups.current_tab = tools_index
	await process_frame
	await process_frame
	workspace.shelf.ensure_control_visible(entry)
	await process_frame
	recovery_workspace["selected_tab"] = groups.current_tab
	recovery_workspace["selected_tab_title"] = groups.get_tab_title(groups.current_tab)
	recovery_workspace["controls_expanded"] = not workspace.collapsed
	recovery_workspace["entry_visible_after_navigation"] = entry.is_visible_in_tree()
	recovery_workspace["entry_disabled_after_navigation"] = entry.disabled
	recovery_toolbar_found = entry.is_visible_in_tree() and not entry.disabled
	require(recovery_toolbar_found,"Water Lab entry is visible and enabled after ordinary Tools & settings navigation")
	require(entry.get_global_rect().size.x > 0.0 and entry.get_global_rect().size.y > 0.0,
		"Water Lab toolbar entry has actual layout geometry")
	# Invoke the actual connected toolbar action; this is not a mouse-device test.
	entry.pressed.emit()
	await process_frame
	await process_frame
	var lab: RefCounted = panel.water_lab
	recovery_opened = lab.window.visible
	require(recovery_opened,"ordinary toolbar action opens the actual Water Lab")
	require(not lab.window.exclusive,"Water Lab is non-modal")
	for index: int in lab.tabs.get_tab_count():
		lab.select_tab(index)
		await process_frame
		var status_visible: bool = panel.water_spray._wave_status.is_visible_in_tree()
		var selected: bool = lab.tabs.current_tab == index
		require(selected,"Water Lab tab selects: "+lab.tabs.get_tab_title(index))
		require(status_visible,"native applied/readback control remains visible in tab: "+lab.tabs.get_tab_title(index))
		recovery_tabs.append({"index":index,"title":lab.tabs.get_tab_title(index),
			"selected":selected,"native_status_visible":status_visible})
	require(lab_button("Apply solver / tuning") != null,"Apply solver / tuning remains reachable")
	require(lab_button("Close Water Lab") != null,"Close Water Lab remains reachable")
	lab.select_tab(0)
	await process_frame
	if RenderingServer.get_current_rendering_driver_name() != "headless":
		await RenderingServer.frame_post_draw
	var output := OS.get_environment("CYBERSAND_007_WATER_UI_OUTPUT")
	if not output.is_empty():
		var png_error := root.get_texture().get_image().save_png(output.path_join("water-controls.png"))
		require(png_error == OK,"Water Lab screenshot retained")
	var close_button: Button = lab_button("Close Water Lab")
	if close_button != null:
		close_button.pressed.emit()
		await process_frame
	recovery_closed = not lab.window.visible
	require(recovery_closed,"ordinary close action hides Water Lab")
	await recovery_finish()

func recovery_finish() -> void:
	var record := {"schema":"cybersand007.water-ui-availability.v1",
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"arm":OS.get_environment("CYBERSAND_007_ARM"),
		"profile":OS.get_environment("CYBERSAND_007_PROFILE"),
		"original_test":"res://tests/test_workbench_wave.gd",
		"original_test_sha256":FileAccess.get_sha256("res://tests/test_workbench_wave.gd"),
		"assertions":checks,"failure_details":failures.duplicate(),
		"toolbar_visible_enabled":recovery_toolbar_found,
		"workspace_navigation":recovery_workspace,
		"window_opened":recovery_opened,"window_closed":recovery_closed,
		"tabs":recovery_tabs,"window_size":[root.size.x,root.size.y],
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"rendering_method":RenderingServer.get_current_rendering_method(),
		"adapter":RenderingServer.get_video_adapter_name(),
		"scope":"Actual ordinary Workbench Water controls availability and navigation; no solver Apply, physical pointer input, performance or original formal qualification",
		"physical_acceptance":false,"merge_authorized":false}
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	record.ok = failures.is_empty()
	var output := OS.get_environment("CYBERSAND_007_WATER_UI_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("water-controls.json"),FileAccess.WRITE)
		if file == null:
			failures.append("Cannot write Water UI receipt")
			record.ok = false
			record.failure_details = failures.duplicate()
		else:
			file.store_string(JSON.stringify(record,"\t")+"\n")
			file.close()
	print("WATER_UI_AVAILABILITY ",JSON.stringify(record))
	quit(0 if failures.is_empty() else 1)
