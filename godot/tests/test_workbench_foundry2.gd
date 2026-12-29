extends "res://tests/test_workbench_foundry.gd"
## Exercise the integrated Workbench. Only the paused cut and its undo edit
## Play. All selection, receipt and display state comes from the simulation.
const TRAYS := Rect2i(881,1123,563,51)
const COUNT_ONE := [68,192,81,81,238]
const COUNT_TWO := [224,36,241,145,238]
const COUNT_FOUR := [160,160,241,53,46]


func bits(x: int, y: int, pitch: int, threshold := 240) -> int:
	var value := 0
	for i in 8:
		if host.image.get_pixel(x+pitch*i,y).g8 >= threshold:
			value |= 1<<i
	return value


func face() -> Array:
	var rows := []
	for r in 5:
		var value := 0
		for c in 8:
			if host.image.get_pixel(602+26*c,1042+40*r).g8 >= 48:
				value |= 128>>c
		rows.append(value)
	return rows


func bath_selected() -> bool:
	return bits(136,788,53)==1 and bits(152,864,53)==2 and host.image.get_pixel(580,901).g8>=240


func checkpoint(label: String, target: int, early := Callable()) -> Dictionary:
	if not check(ui.toggle_pause(),"Run to "+label): return {}
	while native_tick()<target:
		var next := mini(target,native_tick()+1000)
		var reached := func()->bool:
			return native_tick()>=next or (early.is_valid() and early.call())
		if not await until(reached,label+" "+str(next)): return {}
		if early.is_valid() and early.call(): break
	if not check(ui.toggle_pause(),"Pause at "+label) or not await until(still,"Paused "+label): return {}
	var tray := await sample(TRAYS)
	if tray.is_empty(): return {}
	var price := []
	var heat := []
	for i in 4:
		price.append(bits(200+28*i,1377+70*i,58))
		heat.append(bits(930+28*i,1377+70*i,58))
	var receipt := {"phase":label,"tick":native_tick(),"count_bits":bits(136,788,53),
		"address_bits":bits(152,864,53),"recipe":int(host.image.get_pixel(580,901).g8>=240),
		"permit":int(host.image.get_pixel(586,836).g8>=240),
		"run_lit":host.image.get_pixel(594,840).g8>=48,"halt_lit":host.image.get_pixel(611,863).g8>=48,
		"mix_lamps":bits(182,880,53,48),"limit_lamps":bits(177,818,53,48),
		"oil":tray.count(16),"brine":tray.count(24),"tar":tray.count(95),"copper":tray.count(54),
		"matrix":face(),"price":price,"heat":heat,"alu":bits(214,390,136)}
	receipts.append(receipt)
	print("FOUNDRY_II ",JSON.stringify(receipt))
	return receipt


func arrival_view(label: String, x: int, deadline: int) -> bool:
	# The green receiver stays visible longer than the eight-tick receipt.
	# Delivered material is tested separately even if a frame was skipped.
	if not check(ui.toggle_pause(),"Watch "+label): return false
	var seen := func()->bool:
		return host.image.get_pixel(x+210,1083).g8>=48 or native_tick()>=deadline
	if not await until(seen,label): return false
	var lit: bool = host.image.get_pixel(x+210,1083).g8>=48
	print("FOUNDRY_II_PRESS ",label," tick ",native_tick()," observed arrival ",lit)
	if not check(ui.toggle_pause(),"Pause at "+label) or not await until(still,"Paused "+label): return false
	await frame_view(label,"arrival" if lit else "watch",Vector2i(768,856))
	return true


func exercise() -> bool:
	if not check(RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan","Vulkan Forward+"): return false
	if not check(Maps._install(ui,"foundry2",""),"Install Foundry II - "+ui.message): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry2","Layered start installed"): return false
	check(native_tick()==0 and ui.applied.actors.is_empty(),"Unpiloted paused canvas")
	var editor: Control = ui.paint_editor
	check(editor.material_id==16 and editor.radius()==2,"Oil brush prepared")
	await capture("00-workbench")
	var original := await sample(MILL)
	if original.is_empty(): return false
	check(original.count(16)==13,"One Oil socket charged")
	if not check(editor.commit_cells(PackedInt32Array([214,384,0]),"Cut Q0"),"Sever Q0") or not await until(still,"Cut accepted"): return false
	var cut := await sample(MILL)
	check(cut.count(297)==original.count(297)-1,"One missing Odd Gate")
	if not check(editor.undo(),"Restore Q0") or not await until(still,"Undo settled"): return false
	check(await sample(MILL)==original,"Original circuit restored")
	ui._name.text = "Foundry-II-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save layered start - "+ui.message): return false
	if ui._status.has_meta("cybersand_export_path_actions"):
		ui._status.get_meta("cybersand_export_path_actions").hide()
	if not output.is_empty():
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join("Logic Foundry II.cysstrat"))==OK,"Export start")
	var generation: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"Reopen - "+ui.message): return false
	if not await until(func()->bool: return still() and generation!=host.last_uploaded_world_generation,"Reopened"): return false
	check(await sample(MILL)==original and ui.applied.has(Setup.EQUIPMENT_KEY),"Cells and equipment reopened")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var before := await sample(TRAYS)
	check(before.count(16)==0 and before.count(24)==0,"Fresh trays")
	ui.navigator.set_compact(true)
	if not ui.workspace_layout.canvas_only: ui.workspace_layout.toggle_canvas()
	await frame_view("01","overview")
	var start := await checkpoint("Oil selected",650)
	if start.is_empty(): return false
	check(start.alu==171 and start.address_bits==1 and start.recipe==0 and start.count_bits==0,"93 + 78 permits address one")
	check(start.mix_lamps==166 and start.limit_lamps==8,"MIX OBBOOBOB and LIMIT four")
	check(start.run_lit and not start.halt_lit,"RUN indicator alone")
	ui.set_camera(0)
	ui._set_view(Vector2.ZERO,Vector2i(1536,832))
	for i in 8: await process_frame
	await capture("01b-eight-bit")
	await frame_view("02","ALU")
	await frame_view("03","decoder",Vector2i(768,0))
	await frame_view("04","order",Vector2i(0,530))
	if not await arrival_view("04b-oil",818,1500): return false
	var first := await checkpoint("Oil delivered",1700)
	if first.is_empty(): return false
	check(first.oil>0 and first.tar>0 and first.brine==0 and first.copper==0,"Only Tar press delivered")
	await frame_view("05","tar",Vector2i(768,850))
	await frame_view("06","recovery",Vector2i(768,422))
	var second := await checkpoint("Brine selected",3450,bath_selected)
	if second.is_empty(): return false
	check(second.address_bits==2 and second.recipe==1 and second.count_bits==1,"One receipt selects address two")
	await frame_view("07","control",Vector2i(0,530))
	if not await arrival_view("07b-brine",1154,4200): return false
	var bath := await checkpoint("Brine delivered",4400)
	if bath.is_empty(): return false
	check(bath.brine>0 and bath.copper>0 and bath.oil==first.oil,"Copper bath delivered after Oil")
	check(bath.count_bits==1 and bath.matrix==COUNT_ONE,"First receipt appears on the 8x5 matrix")
	await frame_view("08","bath",Vector2i(768,850))
	await frame_view("09","display",Vector2i(40,850))
	var stored := await checkpoint("Two receipts",6350)
	if stored.is_empty(): return false
	check(stored.count_bits==3 and stored.matrix==COUNT_TWO,"Two retained receipts drive the matrix")
	check(stored.price==[46,105,0,0] and stored.heat==[16,0,0,0],"Two PRICE additions and one HEAT addition")
	await frame_view("10","display",Vector2i(40,850))
	var third := await checkpoint("Third return",8500)
	if third.is_empty(): return false
	await frame_view("11","control",Vector2i(0,530))
	var last := await checkpoint("Four receipts",11600)
	if last.is_empty(): return false
	check(last.count_bits==15 and last.matrix==COUNT_FOUR and last.permit==0,"Four receipts stop the order")
	check(last.halt_lit and not last.run_lit,"LIMIT indicator alone")
	check(last.price==[46,105,163,230] and last.heat==[16,37,0,0],"Four PRICE additions and two HEAT additions")
	check(last.oil>first.oil and last.brine>bath.brine,"Both presses delivered twice")
	await frame_view("12","display",Vector2i(40,850))
	await frame_view("13","price",Vector2i(0,1216))
	await frame_view("14","heat",Vector2i(768,1216))
	await frame_view("15","overview")
	var old: int = host.last_uploaded_world_generation
	if not check(ui.restore_start(),"Restore start"): return false
	if not await until(func()->bool: return still() and old!=host.last_uploaded_world_generation,"Restored"): return false
	return check(native_tick()==0 and await sample(TRAYS)==before,"Restore unspent trays")
