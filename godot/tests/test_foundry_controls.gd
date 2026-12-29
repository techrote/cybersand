extends "res://tests/test_workbench_foundry.gd"
## Exercise only Foundry's ordinary Workbench controls. Use the real material
## dropdown callback and camera-relative World events. PAINT reads the stock.
## Main's copied RGBA8 image supplies the visible condition of the B0 and Q0
## leads. No native cell writes or direct access to the worker's World.
const SOCKET := Rect2i(210,127,9,9)
const CENTRE := Vector2i(214,131)


func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var complete := false
	if await until(func()->bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Blank canvas"): complete = await exercise()
	check(complete,"Foundry controls complete")
	print("FOUNDRY_CONTROLS ",JSON.stringify({"checks":checks,"failures":failures,
			"native":_native_sha256,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"godot":Engine.get_version_info().hash,"display":DisplayServer.get_name(),
			"receipts":receipts,"input":"Material dropdown, key events and World mouse gestures"}))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func click(button: MouseButton, fine := false) -> void:
	var area: Rect2 = host.view_content_rect()
	var origin := Vector2(host.presentation_camera_origin())
	var point := area.position+(Vector2(CENTRE)+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.shift_pressed = fine
		event.position = point
		ui._world_input(event)
	for i in 3: await process_frame


func tap(code: Key, ctrl := false) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		Input.parse_input_event(event)
	for i in 3: await process_frame


func run_and_pause(ticks: int) -> bool:
	var target := native_tick()+ticks
	await tap(KEY_P)
	if not await until(func()->bool: return native_tick()>=target,"P resumes Foundry"): return false
	await tap(KEY_P)
	return await until(still,"P pauses Foundry")


func verify_effect(wet: bool, expected: PackedInt32Array) -> bool:
	if not await run_and_pause(340): return false
	var observed := await sample(SOCKET)
	var lead: Color = host.image.get_pixel(214,141)
	var lamp: Color = host.image.get_pixel(221,138)
	var result: Color = host.image.get_pixel(214,390)
	receipts.append({"tick":native_tick(),"brine":observed.count(24),"B0":lead.g8,
			"B0_lamp":lamp.g8,"Q0":result.g8,"world_generation":host.last_uploaded_world_generation})
	return check(observed==expected,"Socket retained after resume") \
		and check((lead.r8 | (lead.b8<<8))==297 and (result.r8 | (result.b8<<8))==297 and lamp.r8==231,
			"Published Odd Gate leads and B0 lens") \
		and check((lead.g8>=240)==wet and (lamp.g8>=48)==wet and (result.g8>=240)!=wet,
			"B0 drives inverse Q0 with A0 high and ADD selected")


func exercise() -> bool:
	if not check(Maps._install(ui,"foundry",""),"Install Foundry"): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry","Foundry paused"): return false
	var generation: int = host.last_uploaded_world_generation
	var editor: Control = ui.paint_editor
	if not check(editor.paint_mode_active() and editor.radius()==2,"Paint cursor and radius 2"): return false
	var index: int = ui._material.get_item_index(24)
	if not check(index>=0,"Brine in material dropdown"): return false
	if not check(ui._material.selected==index and editor.material_id==24,"Open with the paused Brine brush"): return false
	ui._material.select(index)
	ui._material.item_selected.emit(index)
	if not check(editor.material_id==24,"Select Brine"): return false
	await tap(KEY_E)
	if not check(editor.tool_name()=="Eraser","E selects Eraser"): return false
	await tap(KEY_B)
	if not check(editor.tool_name()=="Brush","B selects Brush"): return false
	for i in 2: await tap(KEY_BRACKETLEFT)
	if not check(editor.radius()==0,"Paused precision edits reach radius 0"): return false
	for i in 2: await tap(KEY_BRACKETRIGHT)
	if not check(editor.radius()==2 and ui.applied.brush==2,"Restore pad radius"): return false
	for i in 3: await click(MOUSE_BUTTON_WHEEL_UP)
	var width: int = host.current_view_size.x
	for i in 3: await click(MOUSE_BUTTON_WHEEL_UP,true)
	if not check(host.current_view_size.x<width,"Shift+wheel zoom over B0"): return false
	var dry := await sample(SOCKET)
	if not check(dry.count(0)==13 and dry.count(287)==5,"B0 has 13 empty cells and 5 probes"): return false
	await click(MOUSE_BUTTON_LEFT)
	if not await until(still,"Fill B0"): return false
	var wet := await sample(SOCKET)
	if not check(wet.count(24)==13 and wet.count(287)==5,"Brush fills the disc and keeps the probes"): return false
	await click(MOUSE_BUTTON_RIGHT)
	if not await until(still,"Clear B0"): return false
	if not check(await sample(SOCKET)==dry,"Right-click restores the 81-cell socket"): return false
	await tap(KEY_P)
	if not await until(func()->bool: return native_tick()>=24 and not ui.busy(),"Play started"): return false
	# Observe the current live Brine policy independently from the safe paused
	# workflow. If a future live brush accepts the stock, reset the socket.
	await click(MOUSE_BUTTON_LEFT)
	if not await until(func()->bool: return native_tick()>=110,"First settling period"): return false
	await tap(KEY_P)
	if not await until(still,"Pause after live edit"): return false
	var after_live := await sample(SOCKET)
	receipts.append({"tick":native_tick(),"live_brine":after_live.count(24),"view":str(host.current_view_size)})
	if not check(after_live==dry or after_live==wet,"Live attempt leaves an intact socket"): return false
	if after_live==wet:
		await click(MOUSE_BUTTON_RIGHT)
		if not await until(still,"Return to dry"): return false
	var paused_at := native_tick()
	await click(MOUSE_BUTTON_LEFT)
	if not await until(still,"Paused refill"): return false
	if not check(await sample(SOCKET)==wet,"Refill after Play"): return false
	await tap(KEY_Z,true)
	if not await until(still,"Undo complete"): return false
	if not check(await sample(SOCKET)==dry,"Ctrl+Z undoes only the paused stroke"): return false
	await click(MOUSE_BUTTON_LEFT)
	if not await until(still,"Refill after Undo"): return false
	if not check(native_tick()==paused_at,"Refill kept the paused tick"): return false
	if not await verify_effect(true,wet): return false
	paused_at = native_tick()
	await click(MOUSE_BUTTON_RIGHT)
	if not await until(still,"Erase after resume"): return false
	if not check(native_tick()==paused_at,"Erase kept the paused tick"): return false
	if not await verify_effect(false,dry): return false
	return check(generation==host.last_uploaded_world_generation,"One native World throughout")
