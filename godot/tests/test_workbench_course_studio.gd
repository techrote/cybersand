extends "res://tests/test_workbench_session_lifetime.gd"

func draw_zone(start: Vector2i, end: Vector2i) -> void:
	var area: Rect2 = host.view_content_rect()
	for pressed: bool in [true,false]:
		var cell := start if pressed else end
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = area.position + (Vector2(cell)+Vector2(0.5,0.5)-host.presentation_camera_origin()) * area.size / Vector2(host.current_view_size)
		ui._world_input(event)

func pick(picker: OptionButton, id: int, by_index := false) -> void:
	picker.select(id if by_index else picker.get_item_index(id))
	picker.item_selected.emit(picker.selected)

func exercise() -> bool:
	if not check(ui.yard.create("dispatch"),"Open shift · "+str(ui.message)) or not await until(paused_publication,"Ready"): return false
	var before := identity()
	if not ui.route.design(): return false
	await process_frame
	await process_frame
	var d: Control = ui.scene_composer.designer
	d.select_event(1)
	await capture("order-book")
	if not check(d.events.item_count==4 and d.actor.get_selected_id()==2 and d.target.get_selected_id()==1 and d.new_step(),"Read four stage course · "+str(d.feedback.text)): return false
	draw_zone(Vector2i(128,226),Vector2i(315,318))
	d.label_field.text = "Home port"
	pick(d.action,Setup.ROUTE_ACTIONS.find("carry"),true)
	pick(d.actor,1)
	pick(d.target,2)
	await capture("draw-on-map")
	if not check(d.region==[128,226,188,93] and d.submit(),"Draw & add · "+str(d.feedback.text)+" "+str(d.region)): return false
	if not d.arm_move(): return false
	draw_zone(Vector2i(180,250),Vector2i(188,248))
	if not check(d.region==[136,224,188,93] and d.submit() and d.move_event(-1),"Move, apply and reorder"): return false
	var row: Dictionary = ui.applied.route_events[3]
	check(row.actor==1 and row.target==2 and row.action=="carry" and row.region==d.region,"Actor-specific order persisted")
	evidence.append({"map":ui.applied.route_events.duplicate(true)})
	if not check(d.delete_event() and ui.applied.route_events.size()==4,"Remove fifth step"): return false
	d._try_course()
	await process_frame
	return check(ui.scene_composer.driving and not d.is_visible_in_tree() and identity()==before,"Back to same four-stage start in Drive")
