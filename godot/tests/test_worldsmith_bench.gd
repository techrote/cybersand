extends "res://tests/test_worldsmith_slice.gd"
## The same work by hand: the rail's buttons, the pointer over the map and the keyboard.
var smith: Control


func exercise() -> bool:
	current_scene = host
	take(host)
	if not host.paused: ui.toggle_pause()
	if not await open(first_map(),"the first map"): return false
	if not check(ui.actions.invoke("studio.worldsmith"),"the rail opens / "+str(ui.message)): return false
	smith = ui.worldsmith
	await frames(3)
	check(smith.active() and smith.page == "select" and not ui.workspace_layout.studio._operations.visible,"in place of the drawing tools")
	# Touch takes the carrier's tie, header and everything they hold.
	show(Rect2i(bay.position-Vector2i(70,34),Vector2i(320,180)))
	await frames(6)
	smith._ui.touch.pressed.emit()
	click(bay.position+Vector2i(50,8))
	check(smith.selection.area.encloses(Rect2i(bay.position+Vector2i(27,5),Vector2i(78,56))),"touch follows the ties to the carrier / %s" % smith.selection.area)
	smith._ui.box.pressed.emit()
	drag_over(bay.position,bay.end-Vector2i.ONE)
	check(smith.selection.area == bay,"a dragged box / %s" % smith.selection.area)
	key(KEY_ENTER)
	check(smith.page == "piece" and smith.draft.structures.joins.size() == 2,"looking inside")
	smith._ui.mark_socket.pressed.emit()
	click(bay.position+Vector2i(10,8))
	click(bay.position+Vector2i(121,8))
	check(smith.draft.sockets.map(func(s: Dictionary) -> String: return s.facing) == ["left","right"],"sockets face out / %s" % [smith.draft.sockets])
	smith._ui.mark_protect.pressed.emit()
	drag_over(bay.position+Vector2i(0,84),bay.position+Vector2i(5,91))
	check(smith.draft.protect == [[0,84,6,8]],"a protected corner / %s" % [smith.draft.protect])
	smith._ui.title.text = "Carrier bay"
	smith._ui.category.text = "Industry"
	smith._ui.tags.text = "hoist, repair"
	smith._ui.keep.pressed.emit()
	await frames(4)
	check("Kept" in smith._note.text,"kept / "+smith._note.text)
	# Into another map, found on the shelf by what it can join.
	if not await open(Maps.make(Maps.read("greenglass"),ui._liquids.bridge.default_liquid_policy()),"Greenglass"): return false
	await frames(3)
	check(not smith.selection.area.has_area() and smith.draft.is_empty(),"nothing points into the old map")
	smith._tabs.shelf.pressed.emit()
	smith._ui.find.text = "hoist edge carrier bay"
	smith._ui.find.text_changed.emit("hoist edge carrier bay")
	if not check(smith._ui.items.item_count == 1,"found / %d" % smith._ui.items.item_count): return false
	smith._ui.items.select(0)
	smith._describe_entry()
	smith._ui.use.pressed.emit()
	check(smith.page == "place" and smith.piece.size == [130,92],"in hand")
	planes = smith.planes
	var corner := room(Vector2i(130,92))
	show(Rect2i(corner-Vector2i(90,40),Vector2i(480,270)))
	await frames(6)
	var start := state()
	move(corner+Vector2i(65,46))
	await frames(3)
	check(smith.corner == corner and smith.found.conflicts.is_empty(),"it would fit here / %s %s" % [smith.corner,smith.found.get("conflicts")])
	key(KEY_RIGHT)
	key(KEY_LEFT)
	key(KEY_M)
	check(smith.mirror and smith.piece.structures.joins[0].a[0] == 129-int(smith.source.structures.joins[0].a[0]),"mirrored with its ties")
	key(KEY_M)
	key(KEY_R)
	check(smith.turns == 1 and smith.piece.size == [92,130],"turned")
	smith.turn(-1)
	move(corner+Vector2i(65,46))
	click(corner+Vector2i(65,46))
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"placed"): return false
	await frames(2)
	check("Placed" in smith._note.text and landed(Library.read(smith.library.path_of("Carrier bay")).asset,corner),"placed by a click / "+smith._note.text)
	check(smith.page == "select" and smith.selection.area == Rect2i(corner,Vector2i(130,92)),"and selected, to go on with")
	# A second one meets the first by its socket.
	smith._tabs.shelf.pressed.emit()
	smith.place_entry()
	move(corner+Vector2i(65+118,46+5))
	check(not smith.meeting.is_empty() and smith.meeting.why.is_empty() and smith.corner == corner+Vector2i(112,0),"sockets meet / %s from %s" % [smith.corner,corner])
	key(KEY_ESCAPE)
	# Out again, and back.
	var placed := state()
	smith.select_last()
	key(KEY_DELETE)
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"cleared"): return false
	check(state().structures.get("joins",[]).is_empty() and state().lights == start.lights,"clearing takes the lamp and ties along / "+smith._note.text)
	if not await step("undo",placed): return false
	if not await step("undo",start): return false
	# From a rear layer, its Undo takes the whole piece back.
	if not await step("redo",placed): return false
	check(ui.strata.select_layer("scripted") and ui.paint_editor.undo(),"undo from the layer behind / "+str(ui.message))
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"undone"): return false
	same(start,"whole piece from a rear layer")
	# Two versions, and taking one over.
	smith._tabs.try.pressed.emit()
	smith.variants.pin("A")
	if not await step("redo",placed): return false
	smith.variants.pin("B")
	var told: Dictionary = smith.variants.differences(smith.variants.slots.A,smith.variants.slots.B)
	check(told.has_all(["play","background","scripted","lights","structures"]),"what differs / %s" % [told])
	smith.variants.wanted.play = false
	smith.variants.wanted.structures = false
	smith.variants.adopt("A")
	if not await until(func() -> bool: return not ui.paint_editor.busy(),"taken over"): return false
	check(state().lights == start.lights and state().play == placed.play and state().structures == placed.structures,"only what was ticked / "+smith._note.text)
	if not await step("undo",placed): return false
	smith._tabs.try.pressed.emit()
	smith.variants.attempt("B")
	if not await until(func() -> bool: return not ui.test_play.running(),"the copy came back"): return false
	await frames(3)
	check(smith.variants.slots.B.seen.get("ok",false) and same(placed,"after a try"),"tried, and the map is as it was / %s %s" % [smith.variants.slots.B.seen,ui.test_play.last_result])
	check(Assembly.problem(Library.read(smith.library.path_of("Carrier bay")).asset).is_empty(),"the shelf too")
	smith.close()
	return check(ui.workspace_layout.studio._operations.visible and not smith.overlay.visible,"back to drawing")


func frames(n: int) -> void: for i: int in n: await process_frame


func show(area: Rect2i) -> void:
	ui._select_camera_mode(0)
	ui._set_view(Vector2(area.position),area.size)


func _mouse(event: InputEventMouse, cell: Vector2i) -> void:
	event.position = smith.overlay.to_screen(Vector2(cell)+Vector2(0.5,0.5))
	ui._world_input(event)


func move(cell: Vector2i) -> void:
	_mouse(InputEventMouseMotion.new(),cell)
	smith._process(0.01)


func press(cell: Vector2i, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_mouse(event,cell)


func click(cell: Vector2i) -> void:
	press(cell,true)
	press(cell,false)


func drag_over(a: Vector2i, b: Vector2i) -> void:
	press(a,true)
	move(b)
	press(b,false)


func key(code: int, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	ui._input(event)
