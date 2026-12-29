extends "res://tests/test_workbench_studio.gd"

func _read(layers: Node, region: Rect2i) -> PackedInt32Array:
	var data: Dictionary = layers.layer_owner.capture_region("background",region)
	check(data.get("ok",false),"read back " + str(region))
	return data.get("materials",PackedInt32Array())

func studio_case() -> void:
	if not check(ui.actions.invoke("workspace.studio"),"Open Studio"): return
	ui._camera.select(2)
	ui.set_camera(2)
	await settle()
	var layers: Node = ui.ensure_strata()
	if not check(layers.set_presentation({"enabled":true,"active":"background"}),"Start stack"): return
	var editor: Control = ui.paint_editor
	var rail: Control = ui.workspace_layout.studio
	var original: Dictionary = ui.applied.duplicate(true)
	var tick := native_tick()
	var target := Rect2i(427,198,2,3)
	var marker := PackedInt32Array([411,190,58,413,190,7,412,191,3])
	for y: int in 3:
		for x: int in 2: marker.append_array([427+x,198+y,28])
	if not check(layers.edit_cells("background",marker),"paint shape beside contrasting backing"): return
	layers.selection = Rect2i(411,190,3,2)
	if not check(layers.copy_selection(),"native stamp clipboard"): return
	await settle()
	check(layers.clipboard.materials == PackedInt32Array([58,0,7,0,3,0]),"native ordered source")
	editor._transparent_paste.button_pressed = true
	rail.buttons["Rotate 90"].pressed.emit()
	await settle()
	check(editor.tool_name()=="Rotate 90","decorative transform via Studio")
	var before: Dictionary = layers.document()
	var view: Dictionary = ui.camera_navigation.current_view()
	check(ui.actions.invoke("studio.isolate"),"isolate Play through Commands")
	await settle()
	check(layers.presenter.play_preview and layers.presenter.effective_visible("play") and not layers.presenter.effective_visible("background"),"view-only isolation")
	check(not layers.paste_at(target.position,"Rotate 90") and not layers.play_edit_reason().is_empty(),"no writes under inspection")
	await capture("play-only")
	rail.compare.pressed.emit()
	await settle()
	check(layers.document()==before and layers.selection.size==Vector2i(3,2) and view==ui.camera_navigation.current_view() and layers.presenter.effective_visible("background"),"same composition, camera, selection and visibility")
	check(not layers.paste_at(Vector2i(767,511),"Rotate 90") and layers.document()==before,"crossing edge is atomic refusal")
	var point: Vector2 = layers.presenter.layer_to_screen(Vector2(target.position)+Vector2(0.5,0.5),"background")
	var screen: Vector2 = host.world_view.get_global_transform_with_canvas()*point
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	motion.global_position = screen
	root.push_input(motion,true)
	await settle()
	check(layers.cursor==target.position and layers._overlay._size==target.size,"preview at exact native destination")
	await capture("stack-stamp")
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=screen
		e.global_position=screen
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(e,true)
		await process_frame
	var turned := PackedInt32Array([28,58,3,28,28,7])
	check(_read(layers,target)==turned,"rotated holes keep underlying cells")
	check(layers.undo_layer() and _read(layers,target)==PackedInt32Array([28,28,28,28,28,28]),"undo exact")
	check(layers.redo_layer() and _read(layers,target)==turned,"redo exact")
	editor._transparent_paste.button_pressed=false
	for row: Array in [["Flip H",[7,0,58,0,3,0]],["Flip V",[0,3,0,58,0,7]],["Paste",[58,0,7,0,3,0]]]:
		check(layers.paste_at(target.position,row[0]) and _read(layers,Rect2i(target.position,Vector2i(3,2)))==PackedInt32Array(row[1]),"opaque "+str(row[0]))
	editor.procedural_options.scale=2
	check(layers.paste_at(target.position,"Repeat Stamp") and _read(layers,Rect2i(target.position,Vector2i(6,1)))==PackedInt32Array([58,0,7,58,0,7]),"repeat")
	check(layers.set_layer_option("background","locked",true) and not layers.paste_at(target.position,"Flip V"),"locked plane stays protected")
	check(native_tick()==tick and ui.applied==original and editor.clipboard.is_empty(),"Play never changed")
	completed=true
