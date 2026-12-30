extends "res://tests/test_foundry_controls.gd"
## Real radius-two Oil strokes on the running Foundry II. The only native
## readbacks are the published image and a paused read through PAINT.
const AUTOMATIC := Vector2i(113,686)
const RECIPE := Vector2i(170,878)


func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	var complete := false
	if await until(func()->bool: return host.shared_workbench!=null,"Workbench opens"):
		ui = host.shared_workbench
		if await until(installed,"Blank canvas"): complete = await exercise()
	check(complete,"Foundry II controls complete")
	print("FOUNDRY2_CONTROLS ",JSON.stringify({"checks":checks,"failures":failures,
			"native":_native_sha256,"revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"godot":Engine.get_version_info().hash,"display":DisplayServer.get_name(),
			"receipts":receipts,"input":"Oil brush, live World mouse gestures, P and Restore Start"}))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func socket_at(at: Vector2i) -> Rect2i:
	return Rect2i(at-Vector2i(4,4),Vector2i(9,9))


func view_at(top: int) -> void:
	ui.set_camera(0)
	ui._set_view(Vector2(0,top),Vector2i(576,448))
	for i in 6: await process_frame


func play() -> bool:
	var start := native_tick()
	await tap(KEY_P)
	return await until(func()->bool: return not host.paused and native_tick()>start and not ui.busy(),"P resumed")


func pause_after(ticks: int) -> bool:
	var goal := native_tick()+ticks
	if not await until(func()->bool: return native_tick()>=goal,"Live edit settling"): return false
	await tap(KEY_P)
	return await until(still,"Paused PAINT snapshot available")


func stroke(at: Vector2i, wet: bool) -> bool:
	var area: Rect2 = host.view_content_rect()
	var origin := Vector2(host.presentation_camera_origin())
	var pos := area.position+(Vector2(at)+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
	if not check(area.has_point(pos) and host.world_cell_from_pointer_position(pos,true)==at,"Camera resolves "+str(at)): return false
	if not check(not host.paused and not ui.busy() and ui.paint_editor.radius()==2,"Live radius 2"): return false
	var edits: int = ui.applied.edits.size()
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT if wet else MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.position = pos
		ui._world_input(event)
	var stamp := [at.x,at.y,2,16 if wet else 0]
	receipts.append({"tick":native_tick(),"stamp":stamp,"playing":not host.paused})
	if not check(ui.applied.edits.size()==edits+1 and ui.applied.edits.back()==stamp,
			"Workbench accepted "+str(stamp)+" / "+str(ui.message)): return false
	for i in 3: await process_frame
	return true


func verify_socket(at: Vector2i, before: PackedInt32Array, wet: bool) -> bool:
	var after := await sample(socket_at(at))
	if not check(before.size()==81 and after.size()==81,"Whole socket"): return false
	for i in 81:
		var offset := Vector2i(i%9,i/9)-Vector2i(4,4)
		var inside := offset.length_squared()<=4
		if inside and not check(before[i]==(0 if wet else 16),"Previous socket content"): return false
		var expected := (16 if wet else 0) if inside else before[i]
		if after[i]!=expected:
			return check(false,"%s wanted %d got %d"%[at+offset,expected,after[i]])
	receipts.append({"tick":native_tick(),"at":str(at),"oil":after.count(16),"outside_unchanged":68})
	return true


func verify_alu(wet: bool) -> bool:
	var lead: Color = host.image.get_pixel(214,141)
	var result: Color = host.image.get_pixel(214,390)
	receipts.append({"tick":native_tick(),"B0":lead.g8,"Q0":result.g8,
			"world_generation":host.last_uploaded_world_generation})
	return check((lead.r8 | (lead.b8<<8))==297 and (result.r8 | (result.b8<<8))==297,
			"Published B0 and Q0 Odd Gates") and check((lead.g8>=240)==wet and (result.g8>=240)!=wet,
			"With A0 high in ADD, B0 drives inverse Q0")


func exercise() -> bool:
	var opened := Maps._install(ui,"foundry2","")
	if not check(opened,"Install Foundry II / "+str(ui.message)): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry2","Foundry II paused"): return false
	var generation: int = host.last_uploaded_world_generation
	var editor: Control = ui.paint_editor
	if not check(editor.paint_mode_active() and editor.radius()==2 and editor.material_id==16 and
			ui.applied.brush==2 and ui._material.get_selected_id()==16,"Live Oil at radius two"): return false
	await view_at(0)
	var dry := await sample(SOCKET)
	if not await play() or not await pause_after(340) or not verify_alu(false): return false
	if not await play() or not await stroke(CENTRE,true) or not await pause_after(340): return false
	if not await verify_socket(CENTRE,dry,true) or not verify_alu(true): return false
	var wet := await sample(SOCKET)
	if not await play() or not await stroke(CENTRE,false) or not await pause_after(340): return false
	if not await verify_socket(CENTRE,wet,false) or not verify_alu(false): return false
	await view_at(540)
	var auto_before := await sample(socket_at(AUTOMATIC))
	var recipe_before := await sample(socket_at(RECIPE))
	if not await play() or not await stroke(AUTOMATIC,false) or not await stroke(RECIPE,true): return false
	if not await pause_after(64): return false
	if not await verify_socket(AUTOMATIC,auto_before,false) or not await verify_socket(RECIPE,recipe_before,true): return false
	var run: Color = host.image.get_pixel(113,691)
	var select: Color = host.image.get_pixel(170,883)
	receipts.append({"tick":native_tick(),"auto":run.g8,"recipe":select.g8})
	if not check(run.g8==0 and select.g8>=240,"AUTO cleared and first recipe switched"): return false
	if not check(host.last_uploaded_world_generation==generation,"Live edits stayed in one World"): return false
	if not check(ui.restore_start(),"Restore authored start"): return false
	if not await until(func()->bool: return still() and host.last_uploaded_world_generation!=generation,"Restored"): return false
	return check(native_tick()==0,"Fresh simulation") and await verify_socket(AUTOMATIC,auto_before,false) \
		and await verify_socket(RECIPE,recipe_before,true)
