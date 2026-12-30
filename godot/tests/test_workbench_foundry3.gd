extends "res://tests/test_workbench_foundry.gd"
## Exercise a reopened stock start. Only cut and undo touch Play.
## Read gates and lamps from the published image and matter through PAINT.
const LEAD := Rect2i(822,784,12,16)
const TRAYS := Rect2i(1089,1426,628,54)
const TICKS := [650,1980,2090,4300,7440,8175,10000,13200,15800,19200]
const ADD_FRAME := [228,164,191,164,228]
const LOAD_FRAME := [80,200,69,67,231]
const HALT_FRAME := [255,49,241,49,255]


func high(x: int, y: int) -> int:
	return int(host.image.get_pixel(x,y).g8>=240)


func bits(x: int, y: int, pitch: int, count := 4) -> int:
	var value := 0
	for i in count:
		value |= high(x+i*pitch,y)<<i
	return value


func face() -> Array:
	var rows := []
	for r in 5:
		var value := 0
		for c in 8:
			if host.image.get_pixel(692+26*c,1259+40*r).g8>=48:
				value |= 128>>c
		rows.append(value)
	return rows


func checkpoint(label: String, target: int) -> Dictionary:
	if not check(ui.toggle_pause(),"Run to "+label): return {}
	while native_tick()<target:
		var next := mini(target,native_tick()+1000)
		if not await until(func()->bool: return native_tick()>=next,label+" "+str(next)): return {}
	if not check(ui.toggle_pause(),"Pause at "+label) or not await until(still,"Paused "+label): return {}
	var tray := await sample(TRAYS)
	if tray.is_empty(): return {}
	var ram := []
	var immediate := 0
	for i in 4:
		ram.append(bits(816,480+80*i,136))
		immediate |= high(767,816+8*i)<<i
	var receipt := {"phase":label,"tick":native_tick(),"pc":bits(148,246,64,2),
		"selected":bits(240,300,78),"ram":ram,"read":bits(828,783,136),"immediate":immediate,
		"mode":high(767,864)+2*high(767,880),"run":high(599,924),"q":bits(848,1119,136),
		"carry":high(1375,956),"odd":high(1375,992),"zero":high(1375,1006),
		"oil":tray.count(16),"brine":tray.count(24),"tar":tray.count(95),"copper":tray.count(54),
		"rust":tray.count(29),"mesh":tray.count(316),"matrix":face()}
	receipts.append(receipt)
	print("FOUNDRY_III ",JSON.stringify(receipt))
	return receipt


func edit_and_save() -> bool:
	var original := await sample(LEAD)
	if original.is_empty(): return false
	var editor: Control = ui.paint_editor
	if not check(editor.commit_cells(PackedInt32Array([828,792,0]),"Cut A0"),"Sever A0"): return false
	if not await until(still,"Cut accepted"): return false
	var cut := await sample(LEAD)
	check(cut.count(297)==original.count(297)-1,"One missing Odd Gate")
	if not check(editor.undo(),"Restore A0") or not await until(still,"Undo settled"): return false
	if not check(await sample(LEAD)==original,"Original circuit restored"): return false
	ui._name.text = "Foundry-III-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save layered start - "+ui.message): return false
	if ui._status.has_meta("cybersand_export_path_actions"):
		ui._status.get_meta("cybersand_export_path_actions").hide()
	if not output.is_empty():
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join("Logic Foundry III.cysstrat"))==OK,"Export start")
	var generation: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"Reopen - "+ui.message): return false
	if not await until(func()->bool: return still() and generation!=host.last_uploaded_world_generation,"Reopened"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return check(native_tick()==0 and await sample(LEAD)==original,"A0 link survived reopen")


func exercise() -> bool:
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	if not check(Maps._install(ui,"foundry3",""),"Install Foundry III - "+ui.message): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry3","Layered start installed"): return false
	check(native_tick()==0 and ui.applied.actors.is_empty(),"Unpiloted paused canvas")
	await capture("00-workbench")
	if not await edit_and_save(): return false
	if "--presentation" in OS.get_cmdline_user_args(): return await presentation()
	var before := await sample(TRAYS)
	if before.is_empty(): return false
	check(before.count(16)==0 and before.count(24)==0 and before.count(316)>0,"Dry trays and intact corrosion bed")
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	await frame_view("01","overview")
	var start := await checkpoint("Decode word zero",TICKS[0])
	if start.is_empty(): return false
	check(start.pc==0 and start.selected==1 and start.ram==[0,0,0,0],"Cold PC and four clear words")
	await frame_view("02","program",Vector2i(0,100))
	await frame_view("03","immediates",Vector2i(0,372))
	var first := await checkpoint("Add one",TICKS[1])
	if first.is_empty(): return false
	check(first.run==1 and first.read==0 and first.immediate==1 and first.mode==0 and first.q==1,"R0 + 1 = 1")
	check(first.odd==1 and first.carry==0 and first.zero==0,"Odd result requests Brine")
	check(first.matrix==ADD_FRAME,"PC display shows zero and plus")
	await frame_view("04","alu",Vector2i(685,752))
	await frame_view("05","pc-display",Vector2i(144,1096))
	if (await checkpoint("Bath stroke",TICKS[2])).is_empty(): return false
	await frame_view("06","brine",Vector2i(980,1110))
	var bath := await checkpoint("Bath delivery",TICKS[3])
	if bath.is_empty(): return false
	check(bath.brine>0 and bath.copper>0 and bath.oil==0 and bath.tar==0,"Only Brine reached the trays")
	check(bath.ram==[1,0,0,0],"First return stores one in R0")
	await frame_view("07","writeback",Vector2i(588,337))
	await frame_view("08","branch",Vector2i(178,1344))
	var load_b := await checkpoint("Load six",TICKS[4])
	if load_b.is_empty(): return false
	check(load_b.pc==1 and load_b.selected==2 and load_b.mode==3 and load_b.immediate==6 and load_b.q==6,"Bath selected LOAD 6")
	check(load_b.matrix==LOAD_FRAME,"PC display shows one and arrow")
	await frame_view("09","decode",Vector2i(0,106))
	await frame_view("10","targets",Vector2i(0,701))
	await frame_view("11","pc-display",Vector2i(144,1096))
	if (await checkpoint("Oil stroke",TICKS[5])).is_empty(): return false
	await frame_view("12","oil",Vector2i(980,1110))
	var oil := await checkpoint("Oil delivery",TICKS[6])
	if oil.is_empty(): return false
	check(oil.ram==[1,6,0,0] and oil.read==6,"R1 stores six without disturbing R0")
	check(oil.oil>0 and oil.tar>0,"Oil press delivered Tar")
	await frame_view("13","ram",Vector2i(588,337))
	var again := await checkpoint("Add again",TICKS[7])
	if again.is_empty(): return false
	check(again.pc==0 and again.selected==1 and again.read==1 and again.immediate==1 and again.q==2 and again.odd==0,"Returned to R0, even result requests Oil")
	check(again.matrix==ADD_FRAME,"PC display back to zero")
	await frame_view("14","alu",Vector2i(685,752))
	var second := await checkpoint("Second Oil delivery",TICKS[8])
	if second.is_empty(): return false
	check(second.ram==[2,6,0,0] and second.oil>oil.oil,"R0 bit one set and bit zero cleared after second Oil delivery")
	await frame_view("15","products",Vector2i(980,1110))
	var halt := await checkpoint("Halt",TICKS[9])
	if halt.is_empty(): return false
	check(halt.pc==3 and halt.selected==8 and halt.run==0,"Second Oil receipt selected HALT")
	check(halt.matrix==HALT_FRAME,"PC display shows three and stop")
	check(halt.ram==[2,6,0,0] and halt.read==0 and halt.q==0 and halt.zero==1,"No write in HALT")
	await frame_view("16","halt",Vector2i(0,100))
	await frame_view("17","ram",Vector2i(588,337))
	await frame_view("18","pc-display",Vector2i(144,1096))
	await frame_view("19","overview")
	var old: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore start"): return false
	if not await until(func()->bool: return still() and old!=host.last_uploaded_world_generation,"Restored"): return false
	return check(native_tick()==0 and await sample(TRAYS)==before,"Restore unspent trays")


func presentation() -> bool:
	var panel: Control=ui._foundry_meters
	if not check(is_instance_valid(panel),"Foundry instrument panel admitted"): return false
	for i in 10: await process_frame
	check(host.current_view_size==Vector2i(1856,1856) and Vector2i(host.camera_origin)==Vector2i.ZERO,
			"Freshly reopened overview")
	check(ui.paint_editor.material_id==16 and ui.paint_editor.radius()==2 and
			ui.paint_editor.paint_mode_active(),"Reopened with Oil radius 2")
	check(panel.mouse_filter==Control.MOUSE_FILTER_IGNORE and panel.wide,"Gutters leave Play interactive")
	root.size=Vector2i(1280,720)
	for i in 12: await process_frame
	check(panel.wide and panel.bar.get_global_rect().end.x<=1280,"Compact 720p fit")
	await capture("01-reopened-720p")
	root.size=Vector2i(1600,900)
	for i in 12: await process_frame
	var first := await checkpoint("Live ALU",1980)
	if first.is_empty(): return false
	for i in 8: await process_frame
	check(panel.pc==first.pc and panel.words==first.ram and panel.output==first.q and not panel.cold,
			"Meters reflect the published ALU and Seals")
	await capture("02-live")
	var n := 3
	for title: String in ["Controls","Program","ALU","Presses","Return","RAM","Overview"]:
		var button: Button=panel.bar.get_child(panel.VIEWS.keys().find(title))
		button.pressed.emit()
		for i in 8: await process_frame
		var box: Rect2i=panel.VIEWS[title]
		check(host.current_view_size==box.size and Vector2i(host.camera_origin)==box.position,"Framed "+title)
		await capture("%02d-%s"%[n,title.to_lower()])
		n+=1
	panel.meters.button_pressed=false
	for i in 8: await process_frame
	check(not panel.wide,"Bare canvas on request")
	await capture("10-unassisted")
	panel.meters.button_pressed=true
	var written := await checkpoint("Stored result",4340)
	if written.is_empty(): return false
	for i in 8: await process_frame
	check(panel.wide and panel.words==written.ram and panel.output==written.q and written.ram[0]==1,
			"Stored result is separate from live output")
	await capture("11-stored")
	if not check(Maps._install(ui,"foundry2",""),"Switch away from Foundry edition"): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry2","Other map ready"): return false
	return check(not is_instance_valid(ui._foundry_meters),"No meters on other maps")
