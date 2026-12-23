extends "res://tests/test_workbench_studio.gd"

# Use the exact play and decorative picking routines as independent consumers
# of the visible geometry. A ruler drawn from camera_origin alone drifts here.
func check_mapping(rail: Control, plane: String) -> void:
	var guide: Control = rail.rulers
	var view: Control = host.world_view
	var local_to_guide := guide.get_global_transform().affine_inverse() * view.get_global_transform()
	var content: Rect2 = host.view_content_rect()
	check(guide.visible and guide.is_processing() and guide.layer == plane, "Follows "+plane)
	check(guide.mouse_filter == Control.MOUSE_FILTER_IGNORE and guide.focus_mode == Control.FOCUS_NONE,
		"Passive guides")
	check(guide.get_global_rect().end.y <= view.get_global_rect().position.y + 0.01,
		"Horizontal guide outside editable viewport")
	var panel: Control = rail.left.get_parent().get_parent().get_parent()
	check(panel.get_global_rect().end.x + guide.gutter <= view.get_global_rect().position.x,
		"Vertical guide has its own gutter")
	for fraction: Vector2 in [Vector2(0.21,0.32),Vector2(0.5,0.5),Vector2(0.78,0.61)]:
		var local := content.position + content.size * fraction
		var point: Vector2 = host.world_position_from_local_point(local) if plane == "play" \
			else ui.strata.presenter.screen_to_layer(local,plane)
		var error: float = (guide.mapping * point).distance_to(local_to_guide * local)
		check(error < 0.01, "%s tick agrees with picking to 0.01 UI pixel, error %s" % [plane,error])


func studio_case() -> void:
	var original: Dictionary = ui.applied.duplicate(true)
	var generation: int = host.last_uploaded_world_generation
	var workspace: Node = ui.workspace_layout
	if not check(ui.actions.invoke("workspace.studio"),"Enter Studio"): return
	await settle()
	var rail: Control = workspace.studio
	check_mapping(rail,"play")
	ui.camera_navigation._restore({"origin":Vector2(137.7,105.2),"size":Vector2i(431,243)})
	await settle()
	check_mapping(rail,"play")
	root.size = Vector2i(960,640)
	await settle()
	check(rail.palette_tab.is_visible_in_tree() and rail.tools_tab.button_pressed, "Narrow rail switcher")
	rail.palette_tab.pressed.emit()
	await settle()
	check(rail.search.is_visible_in_tree() and not rail.buttons.Brush.is_visible_in_tree(), "Palette without scrolling through tools")
	rail.search.grab_focus()
	rail.tools_tab.pressed.emit()
	await settle()
	check(not rail.search.has_focus() and rail.buttons.Brush.is_visible_in_tree(), "Leaving palette releases typing focus")
	var width: float = host.world_view.size.x
	rail.set_rulers(false)
	await settle()
	check(not rail.rulers.visible and not rail.rulers.is_processing() and host.world_view.size.x > width,
		"Hide rulers releases space and processing")
	rail.set_rulers(true)
	await settle()
	check_mapping(rail,"play")
	check(ui.applied == original and host.last_uploaded_world_generation == generation,
		"Studio navigation retained native World and authored start")
	root.size = Vector2i(1600,900)
	workspace.set_text_scale(150)
	await settle()
	check_mapping(rail,"play")
	workspace.set_text_scale(100)
	await settle()
	var strata: Node = ui.ensure_strata()
	if not check(strata.set_presentation({"enabled":true}), "Enable STRATA"): return
	await settle()
	for plane: String in ["background","effects","scripted","play"]:
		rail.layers[plane][0].pressed.emit()
		await settle()
		check_mapping(rail,plane)
	rail.show_tools(false)
	await settle()
	check(not rail.rulers.visible and not rail.rulers.is_processing(), "Hide Studio parks rulers")
	rail.show_tools(true)
	await settle()
	check_mapping(rail,"play")
	check(workspace.apply_preset("Classic"),"Leave Studio")
	await settle()
	check(not rail.rulers.visible and not rail.rulers.is_processing(), "No background guide after leaving Studio")
	completed = true
