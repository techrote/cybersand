extends "res://tests/test_workbench_course_studio.gd"

# The course, ordinary Save and Test play must agree on the same recipe,
# even if the designer is hidden. Use a private test profile.
func _blocked(d: Control, digest: String, label: String) -> bool:
	if not check(d.has_pending_draft() and not ui.save_setup(),label+" · Save refuses"): return false
	if not check(not ui.load_setup() and not ui.restore_start(),label+" · no blind Load or Restore"): return false
	var reason: String = ui.test_play.reason()
	return check("course" in ui.message.to_lower() and "course" in reason.to_lower() \
		and FileAccess.get_sha256(saved_path)==digest,label+" · both explain the draft and preserve the file")


func exercise() -> bool:
	if not ui.yard.create("dispatch") or not await until(paused_publication,"Dispatch installed"): return false
	if not ui.route.design(): return false
	await process_frame
	await process_frame
	var d: Control = ui.scene_composer.designer
	var owner := identity()
	var orders: Array = ui.applied.route_events.duplicate(true)
	saved_name = "dispatch-draft-"+str(Time.get_ticks_usec())
	saved_path = Setup._path(saved_name)
	ui._name.text = saved_name
	if not check(not d.has_pending_draft() and not FileAccess.file_exists(saved_path) and ui.save_setup(),
			"Clean course can save"): return false
	var digest := FileAccess.get_sha256(saved_path)
	if not check(digest.length()==64 and ui.test_play.reason().is_empty(),"Clean start can be tested"): return false
	d.select_event(1)
	if not d.arm_draw(): return false
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = host.view_content_rect().get_center()
	ui._world_input(press)
	if not _blocked(d,digest,"Drag before release"): return false
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	if not check(d.key_input(escape) and not d.has_pending_draft() and d.region==orders[1].region,
			"Esc cancels an unfinished drag without changing the box"): return false
	d._nudge(Vector2i.RIGHT)
	if not _blocked(d,digest,"Moved box"): return false
	d._revert()
	if not check(not d.has_pending_draft() and d.region==orders[1].region,"Revert restores the box"): return false
	d.label_field.text = "Board the night ferry"
	d.label_field.text_changed.emit(d.label_field.text)
	if not d.arm_draw(): return false
	ui._world_input(press)
	if not check(d.key_input(escape) and d.has_pending_draft(),"Esc keeps the earlier label edit"): return false
	ui.scene_composer.studio.set_scene_mode(true)
	if not check(not d.is_visible_in_tree(),"Hide the course editor"): return false
	if not _blocked(d,digest,"Hidden draft"): return false
	if not ui.route.design(): return false
	await process_frame
	if not check(d.label_field.text=="Board the night ferry" and ui.applied.route_events==orders and d.submit(),
			"Return to Course and apply retained edit"): return false
	orders[1].label = "Board the night ferry"
	if not check(not d.has_pending_draft() and ui.applied.route_events==orders and ui.save_setup() \
			and Setup.read_named(saved_name).setup.route_events==orders and ui.test_play.reason().is_empty(),
			"Only the applied edit reaches the saved course"): return false
	if not check(d.new_step() and not d.has_pending_draft(),"Arming a fresh tool alone is clean"): return false
	d.label_field.text = "New gate"
	if not _blocked(d,FileAccess.get_sha256(saved_path),"Label on an undrawn step"): return false
	d._revert()
	return check(not d.has_pending_draft() and ui.test_play.reason().is_empty() and identity()==owner \
		and ui.applied.route_events==orders,"Discard a proposed step without changing ownership or published orders")
