extends "res://tests/test_workbench_session_lifetime.gd"

func settle() -> void:
	for i: int in 7: await process_frame

func click(c: Control) -> void:
	var p: Vector2 = c.get_global_transform_with_canvas()*(c.size*0.5)
	for pressed: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(e,true)
	await settle()

func audit(tag: String) -> void:
	var nav: Control = ui.navigator
	var visible := root.get_visible_rect().grow(2)
	var canvas: Rect2 = host.view_content_rect()
	var buttons := 0
	for row: Container in [nav.bar,nav.strip]:
		for item: Control in row.get_children():
			if not item.is_visible_in_tree(): continue
			buttons += 1
			var box: Rect2 = item.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,item.size)
			check(visible.encloses(box),tag+" · reachable "+item.text+" "+str(box))
	evidence.append({"tag":tag,"buttons":buttons,"canvas":canvas,"desk":nav.size,
		"current":nav._current(),"single":ui.workspace_layout.studio._single})
	check(canvas.size.x>=300 and canvas.size.y>=200,tag+" usable canvas "+str(canvas))

func exercise() -> bool:
	if not ui.yard.create("dispatch") or not await until(paused_publication,"Night Shift"): return false
	var before := identity()
	var doc: Dictionary = ui.applied.duplicate(true)
	var nav: Control = ui.navigator
	var layout: Node = ui.workspace_layout
	if not check(not nav.compact and nav.switcher.is_visible_in_tree(),"Opt-in bar"): return false
	await click(nav.switcher)
	if not check(nav.compact and not layout.quick_actions.visible,"Use Desk button"): return false
	if not nav.goto("drive"): return false
	await settle()
	audit("drive")
	await capture("desk")
	await click(nav.navigation.course)
	if not check(nav._current()=="course","Click Course"): return false
	if not check(ui.layouts.save_slot("Dispatch") and "Dispatch" in ui.layouts.names(),"Save named layout · "+str(ui.message)): return false
	await click(nav.navigation.paint)
	if not check(nav._current()=="paint","Click Paint"): return false
	await capture("paint")
	layout.set_text_scale(150)
	root.size = Vector2i(1280,720)
	await settle()
	audit("medium")
	if not nav.goto("layers"): return false
	await settle()
	await capture("layers")
	root.size = Vector2i(960,640)
	if not nav.goto("cast"): return false
	await settle()
	audit("single")
	await capture("small")
	check(layout.studio.composer.inspector.is_visible_in_tree(),"Open Cast on the narrow rail")
	layout.toggle_canvas()
	await settle()
	check(not nav.strip.visible and nav._isolate.visible,"Canvas recovery remains")
	if not nav.goto("kits"): return false
	await settle()
	check(not layout.canvas_only and nav._current()=="kits" and layout.studio.composer.kits.is_visible_in_tree(),"Recover Kits from focus")
	root.size = Vector2i(1600,900)
	if not check(ui.layouts.load_slot("Dispatch"),"Load layout · "+str(ui.message)): return false
	await settle()
	check(nav._current()=="course" and layout.text_scale==100 and nav.compact and nav.context,"Restore saved studio layout")
	await capture("course")
	if not ui.layouts.open(): return false
	await settle()
	await capture("layouts",ui.layouts.dialog)
	ui.layouts.dialog.hide()
	await settle()
	await click(nav.labs)
	check(nav.labs.get_popup().visible and nav.labs.get_popup().item_count>=12,"Reach labs")
	nav.labs.get_popup().hide()
	await settle()
	if not ui.actions.open_controls("brake"): return false
	await settle()
	await capture("find",ui.actions.palette)
	# A navigable feature inventory of this fixture. Keep it outside the authored map.
	var controls: Array = []
	var index: RefCounted = ui.actions.control_index
	for id: String in index.rows:
		var row: Dictionary = index.rows[id]
		controls.append({"caption":row.caption,"path":row.path,"details":index.describe(row)})
	evidence.append({"controls":controls.size()})
	if not output.is_empty():
		var inventory := FileAccess.open(output.path_join("controls.json"),FileAccess.WRITE)
		if inventory:
			inventory.store_string(JSON.stringify(controls,"  "))
			inventory.close()

	check(ui.actions.results.item_count>0,"Brake search reaches pilot guidance")
	ui.actions.palette.hide()
	await settle()
	nav.set_compact(false)
	await settle()
	return check(identity()==before and doc==ui.applied and physical_tick()==0 and layout.quick_actions.visible,"Full toolbar restored without touching start")
