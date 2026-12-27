extends SceneTree
## The Windows display routes mouse events through embedded windows.
## A headless renderer reports 1 × 1 child viewports, so use control signals there.
const Mount = preload("res://scripts/workbench_art_mount.gd")
var sheet := Sheet.new()
var pins := Mount.new()
var failures := []
var count := 0


class Sheet:
	extends Window
	var area := Rect2i(17,9,80,52)
	var cut := area.grow(1)
	var clear_rows := SpinBox.new()
	var role := OptionButton.new()
	var inbox := {"edge":OptionButton.new(),"proposal":null}
	var current := PackedInt32Array()
	var frozen := [[35,31,13,20],[33,21,4,15]]
	var source := {}
	var last_mode := ""
	var _fresh := false
	var changes := 0
	var current_selection := true
	func _check() -> bool: return current_selection
	func _edited() -> void: changes += 1
	func put(x: int, y: int, w: int, h: int, id: int) -> void:
		for j: int in range(y,y+h):
			for i: int in range(x,x+w): current[(j+1)*cut.size.x+i+1] = id


func _initialize() -> void:
	drive.call_deferred()


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures.append(label)
		push_error(label)


func click(view: Window, position: Vector2, index := MOUSE_BUTTON_LEFT) -> void:
	if DisplayServer.get_name()=="headless":
		for button: Button in [pins.button,pins.auto,pins.dialog.get_ok_button(),pins.dialog.get_cancel_button()]:
			if view==button.get_window() and button.get_global_rect().has_point(position):
				if not button.disabled: button.pressed.emit()
				await process_frame
				return
		var direct := InputEventMouseButton.new()
		direct.position = position-pins.canvas.global_position
		direct.pressed = true
		direct.button_index = index
		pins.canvas.gui_input.emit(direct)
		await process_frame
		return
	if view.is_embedded():
		position = root.get_screen_transform().affine_inverse()*view.get_screen_transform()*position
		view = root
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	view.push_input(motion,true)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and index==MOUSE_BUTTON_LEFT else 0
		event.pressed = down
		event.button_index = index
		view.push_input(event,true)
	await process_frame


func at(x: int, y: int) -> Vector2:
	return pins.canvas.global_position+pins._origin+Vector2(x+.5,y+.5)*pins._step


func centre(item: Control) -> Vector2:
	return item.global_position+item.size*.5


func drive() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(950,650)
	root.gui_embed_subwindows = true
	sheet.size = Vector2i(738,460)
	root.add_child(sheet)
	sheet.theme = Theme.new()
	sheet.theme.default_font_size = 14
	var row := HBoxContainer.new()
	sheet.add_child(row)
	for option: String in ["Floor","Ceiling","Left","Right","Opposite sides","Free"]: sheet.inbox.edge.add_item(option)
	for role: String in ["Flywheel","Condenser","Rail portal"]: sheet.role.add_item(role)
	row.add_child(sheet.role)
	row.add_child(sheet.inbox.edge)
	row.add_child(sheet.clear_rows)
	sheet.clear_rows.value = 4
	sheet.current.resize(sheet.cut.get_area())
	sheet.put(-1,24,1,12,62)
	sheet.put(80,20,1,3,63)
	sheet.put(0,48,80,5,58)
	sheet.put(5,10,16,5,256|(81<<16))
	sheet.put(8,15,4,17,114)
	sheet.put(4,31,11,5,62)
	sheet.put(6,36,7,12,52)
	sheet.put(69,10,12,3,65)
	sheet.put(72,13,2,10,114)
	sheet.put(70,20,10,3,63)
	var before := sheet.current.duplicate()
	pins.mount(sheet,row)
	sheet.popup_centered()
	await process_frame
	await process_frame
	var expected := [[[13,47],[66,47]],[[13,0],[66,0]],[[0,11],[0,36]],[[79,11],[79,36]],[[0,24],[79,22]],[]]
	for edge: int in expected.size(): check(Mount.automatic(sheet,edge)==expected[edge],"Automatic edge %d"%edge)
	await click(sheet,centre(pins.button))
	await process_frame
	check(pins.button.size.x<=65 and pins.dialog.visible,"Open compact Pins from the actual button")
	if not pins.dialog.visible:
		quit(1)
		return
	check(pins.draft==expected[0] and pins.sockets.is_empty(),"Initial automatic floor")
	check(pins._surface().get_pixel(6,11).to_rgba32()==CyberMaterialFinish.ROWS[80][6],"Coated 16-bit stock retains its midtone")
	await click(pins.dialog,at(13,47))
	await click(pins.dialog,at(32,47))
	check(pins.draft==[[66,47],[32,47]],"Place and remove pins at selection coordinates")
	await click(pins.dialog,at(20,27))
	await click(pins.dialog,at(32,48))
	await click(pins.dialog,at(-1,24))
	check(pins.draft==[[66,47],[32,47]],"Locked cells, bottom clearance and rim stay read-only")
	pins.variation.text = "  Service lights, cable thickness  "
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			pins.dialog.get_texture().get_image().save_png(arg.trim_prefix("--capture="))
	var old: float = pins._step
	await click(pins.dialog,at(34,37),MOUSE_BUTTON_WHEEL_UP)
	check(pins._step>old,"Zoom at cursor")
	await click(pins.dialog,at(34,37))
	check([34,37] in pins.draft,"Target a cell after zoom")
	await click(pins.dialog,centre(pins.dialog.get_ok_button()))
	check(sheet.changes==1 and pins.vary=="Service lights, cable thickness" and pins.sockets==[[66,47],[32,47],[34,37]],"Accept exact custom brief once")
	await click(sheet,centre(pins.button))
	await click(pins.dialog,centre(pins.auto))
	check(pins.draft==expected[0],"Restore the edge preset")
	await click(pins.dialog,centre(pins.dialog.get_cancel_button()))
	check(sheet.changes==1 and pins.sockets.size()==3,"Cancel leaves existing pins alone")
	pins.reset()
	sheet.last_mode = "repair"
	sheet.source = {"brief":{"sockets":[[1,3]],"vary":"Coupling","protect":[[4,2,2,3]]}}
	sheet._fresh = true
	await click(sheet,centre(pins.button))
	await click(pins.dialog,at(1,3))
	check(pins.draft==[[1,3]] and not pins.variation.editable,"Repair preserves source pins and variation")
	await click(pins.dialog,centre(pins.dialog.get_ok_button()))
	check(sheet.changes==1 and sheet.current==before and pins.sockets.is_empty(),"No mutation of source, proposal or material plane")
	sheet._fresh = false
	sheet.role.select(2)
	sheet.inbox.edge.select(5)
	await click(sheet,centre(pins.button))
	await click(pins.dialog,at(37,32))
	check(pins.draft.is_empty(),"A portal opening is protected without a hand lock")
	await click(pins.dialog,at(39,1))
	check(pins.draft==[[39,1]],"Free mount allows arbitrary attachment")
	sheet.current_selection = false
	await click(pins.dialog,centre(pins.dialog.get_ok_button()))
	check(sheet.changes==1 and pins.sockets.is_empty(),"Stale capture cannot edit the brief")
	print("WORKBENCH_ART_MOUNT ",JSON.stringify({"checks":count,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
