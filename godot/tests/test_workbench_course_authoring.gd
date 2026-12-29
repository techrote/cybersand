extends "res://tests/test_workbench_goal.gd"

func score() -> void:
	if not await _select(): return
	if not check(ui.actions.invoke("course.edit"),"open editor from Commands"): return
	await process_frame
	var view: Window = ui.route.editor
	if not check(view.visible and view.actor.get_selected_id()==0,"pilot selector"): return
	view.label_field.text = "Fly here"
	if not check(view.add_event(),"create at PAINT selection / "+str(view.feedback.text)): return
	view.label_field.text = "Switch to skipper"
	view.action.select(2)
	view.target.select(view.target.get_item_index(1))
	if not check(view.add_event(),"pilot action / "+str(view.feedback.text)): return
	if not check(view.move_event(-1) and ui.applied.route_events[0].action=="pilot","stable reordering"): return
	view.label_field.text = "Helm takes over"
	if not check(view.update_event() and ui.applied.route_events[0].label=="Helm takes over","rename"): return
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var file := output.path_join("editor.png")
		check(view.get_texture().get_image().save_png(file)==OK,"window capture")
	view.select_event(1)
	if not check(view.delete_event() and ui.applied.route_events.size()==1,"delete one"): return
	var wanted: Array = ui.applied.route_events.duplicate(true)
	if not check(view.clear_events() and not ui.applied.has("route_events"),"remove course"): return
	if not check(ui.route.replace(wanted) and not view.clear_events() and ui.applied.route_events==wanted,
			"stale editor refuses"): return
	view.hide()
	ui._name.text = "edited-course"
	if not check(ui.save_setup(),"save course / "+str(ui.message)): return
	if not check(ui.route.replace([]) and ui.load_setup(),"clear then load"): return
	if not await until(installed,"course reopens"): return
	completed = check(ui.applied.get("route_events",[])==wanted and ui.route.progress==0 and ui.route.receipts.is_empty(),
		"only ordered recipe persists")
