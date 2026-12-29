extends "res://tests/test_workbench_mixed_inlet.gd"

func run() -> void:
	root.size = Vector2i(1280,720)
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench != null,"Workbench opens"):
		ui = host.shared_workbench
		host.world_view.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton: _paint_events += 1)
		if await until(installed,"inlet ready"): await studio_case()
	check(completed,"Studio case completed")
	print("STUDIO_RESULT ",JSON.stringify({"checks":checks,"failures":failures}))
	await finish()

func settle() -> void:
	for i: int in 6: await process_frame

func studio_case() -> void:
	var frame: Control = host.get_node("Layout")
	var before := Vector2(frame.offset_left,frame.offset_right)
	var original: Dictionary = ui.applied.duplicate(true)
	var layout: Node = ui.workspace_layout
	ui.set_flight_view(false)
	ui.pixelboats.set_pilot_view(false)
	if not check(ui.actions.invoke("workspace.studio"),"Studio via Ctrl+K registry"): return
	await settle()
	var rail: Control = layout.studio
	check(layout.collapsed and rail.visible,"compact frame visible")
	check(rail.palette.item_count>100,"unfiltered material swatches")
	check(not ui.pixelboats.strip.visible and not ui._performance.visible,"instruments hidden in Studio")
	rail.meters.button_pressed = true
	rail.meters.pressed.emit()
	await settle()
	if not await until(func() -> bool: return ui.pixelboats.strip.visible and ui._performance.visible,"instruments accessible in Studio"): return
	rail.meters.button_pressed = false
	rail.meters.pressed.emit()

	for name: String in ui.paint_editor.TOOLS:
		check(ui.actions.entries.has("paint."+name.to_lower().replace(" ","_")) and rail.buttons.has(name),name+" discoverable")
	for id: String in rail.COMMANDS.values(): check(ui.actions.entries.has("tools."+id),"linked action "+id)
	ui._camera.select(2)
	ui.set_camera(2)
	for size: Vector2i in [Vector2i(960,640),Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size = size
		await settle()
		var view: Rect2 = host.world_view.get_global_rect()
		print("STUDIO_LAYOUT ",root.size," ",view," ",rail.left.size," ",rail.right.size)
		check(view.size.x > size.x*0.55 and view.size.y > size.y*0.43 and view.end.y <= size.y,"usable canvas at "+str(size))
		check(not view.intersects(rail.left.get_global_rect()) and (not rail.right.is_visible_in_tree() or not view.intersects(rail.right.get_global_rect())),"no rail over the World")
		await capture("studio-"+str(size.x))
	layout.set_text_scale(150)
	await settle()
	check(host.world_view.size.y>=180 and frame.get_global_rect().end.x <= root.size.x,"scaled layout")
	layout.set_text_scale(100)
	await settle()
	rail.tools.pressed.emit()
	await settle()
	check(not rail.visible and not rail.is_processing() and Vector2(frame.offset_left,frame.offset_right)==before,"release all space")
	rail.tools.pressed.emit()
	await settle()
	rail.buttons["Taper Line"].pressed.emit()
	check(ui.paint_editor.tool_name()=="Taper Line","tool via side rail")
	rail.buttons["Brush"].pressed.emit()
	rail.secondary.pressed.emit()
	rail.search.text = "sand"
	rail.search.text_changed.emit("sand")
	rail.search.grab_focus()
	key(KEY_P,true)
	await process_frame
	key(KEY_P,false)
	check(host.physical_actor_session._suspended,"typing in filter does not unpause")
	rail.palette.item_selected.emit(0)
	check(int(ui.paint_editor.procedural_options.secondary)==Setup.SAND,"secondary through filtered swatch")
	rail.primary.pressed.emit()
	rail.search.text = str(Setup.WALL)
	rail.search.text_changed.emit(rail.search.text)
	check(rail.palette.item_count>=1 and rail.palette.get_item_metadata(0)==Setup.WALL,"exact material ID comes first")
	for row: int in rail.palette.item_count:
		check((int(rail.palette.get_item_metadata(row)) & 0xffff)==Setup.WALL,"ID filter offers only that stock and its finishes")
	rail.palette.item_selected.emit(0)
	check(ui.paint_editor.material_id==Setup.WALL,"primary through filtered swatch")
	check(original==ui.applied,"interface changes do not edit the authored scene")
	var count := int(ui.applied.edits.size())
	if not await _click_canvas(Vector2i(460,218)): return
	if not await until(func() -> bool: return ui.applied.edits.size()>count and not ui.busy(),"real paint across changed viewport"): return
	await settle()
	var s: Node = ui.ensure_strata()
	if not check(s.set_presentation({"enabled":true}),"enable layered view / "+str(ui.message)): return
	await settle()
	rail.layers.background[0].pressed.emit()
	check(s.active_layer()=="background","switch to decorative layer")
	rail.layers.background[2].pressed.emit()
	check(not s.layer_owner.can_edit("background"),"protect decorative plane")
	rail.layers.background[2].pressed.emit()
	check(s.layer_owner.can_edit("background"),"unlock")
	rail.layers.background[1].pressed.emit()
	check(not s.presenter.effective_visible("background"),"visibility")
	rail.layers.background[1].pressed.emit()
	rail.layers.play[0].pressed.emit()
	await settle()
	await capture("studio-stack")
	check(s.active_layer()=="play","return to physics plane")
	var prefs: Dictionary = layout.preferences()
	check(layout.apply_preset("Classic"),"return to Classic")
	await settle()
	check(not rail.visible and Vector2(frame.offset_left,frame.offset_right)==before,"restore initial horizontal space")
	layout.apply_preferences(prefs)
	await settle()
	check(rail.visible and layout.preset=="Studio","preferences round trip")
	completed = true
