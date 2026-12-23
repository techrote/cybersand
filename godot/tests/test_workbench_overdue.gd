extends "res://tests/test_workbench_dispatch.gd"

func exercise() -> bool:
	if not await until(paused_publication,"initial"): return false
	if not await until(func() -> bool: return is_instance_valid(ui.playbook) and ui.playbook.visible,"Playbook"): return false
	var book: Window = ui.playbook
	if not check(book.select_map("overdue"),"Select night post"): return false
	await capture("postal",book)
	if not check(book.launch(),"Open itinerary"): return false
	ui.wideworld.confirm.hide()
	ui.wideworld.confirm.confirmed.emit()
	print("REPLACE ",ui.message)
	if not await until(func() -> bool: return paused_publication() and ui.route._rows.size()==12,"Install "+str(ui.message)): return false
	await process_frame
	if not check(ui.route.radio.is_visible_in_tree(),"Radio on the map"): return false
	if not await _drive(1,KEY_D): return false
	if not await _drive(1,KEY_D,true): return false
	if not await _sample(1,1370,333): return false
	if not await _sample(3): return false
	if not await _drive(2,KEY_W): return false
	if not await _drive(3,KEY_W): return false
	if not await _sample(8): return false
	if not await _drive(3,KEY_W): return false
	if not await _sample(4): return false
	if not await _sample(5): return false
	if not await _sample(6,6595,252): return false
	if not await _sample(7): return false
	await process_frame
	await capture("signed")
	ui.route.radio.go.pressed.emit()
	await process_frame
	await capture("results")
	return check(ui.route.progress==12,"The mail arrived")

func _drive(id: int, code: Key, toll: bool=false) -> bool:
	var at: int = ui.route.progress
	var name := "pilot%d-%d"%[id,at]
	if not check(ui.route.radio.focus_job() and ui.pilot_id()==id,"Take "+name+" · "+str(ui.message)): return false
	for i: int in 6: await process_frame
	await capture(name)
	if toll and not await _erase(601,272,316): return false
	if not check(ui.toggle_pause(),"Start "+name): return false
	if not await advance(name+" coast",10): return false
	key(code,true)
	var limit := physical_tick()+1800
	var next := physical_tick()+30
	while ui.route.progress==at and physical_tick()<limit and not host.paused:
		if not await until(func() -> bool: return physical_tick()>=next or host.paused,name): return false
		print("DRIVE ",name," ",physical_tick()," ",pose(id)," ",ui.route.status())
		if next==limit-1770:
			var s: Node = host.physical_actor_session
			print("PILOT ",s._commands[ui.pilot_slot]," deadline ",s._deadlines[ui.pilot_slot]," modal ",ui.modal_input_blocked()," ",root.gui_get_focus_owner()," producer ",s._definitions[ui.pilot_slot].producer)
		next+=30
	key(code,false)
	evidence.append({"at":physical_tick(),"id":id,"pose":pose(id),"status":ui.route.status()})
	await capture(name+"-arrival")
	if not check(ui.route.progress==at+1 and host.paused and ui.route.receipts.back().evidence.power.accepted,"Delivery under power "+name): return false
	evidence.append(ui.route.receipts.back())
	return await until(paused_publication,"stamp")

func _sample(index: int,x: int=0,y: int=0) -> bool:
	var at: int = ui.route.progress
	var field: Control = ui.fieldwork
	if not check(ui.route.radio.focus_job() and field.current==index,"Visit "+str(index)+" / "+str(ui.message)): return false
	for i: int in 5: await process_frame
	await capture("desk"+str(index))
	if x and not await _erase(x,y-11,y+11): return false
	if not check(field.begin(x==0),"Run "+str(field.status.text)): return false
	if not await until(func() -> bool: return field._phase.is_empty() and paused_publication(),"Measure"): return false
	print("READ ",field.status.text," · ",ui.route.status()," ",pose(2)," ",pose(3))
	evidence.append({"field":field.results.get(index,{}),"stage":ui.route.progress})
	await capture("read"+str(index))
	if index==7 and not check(field.results[index].before==0,"Sealed Orrery until delivery"): return false
	return check(at+1==ui.route.progress,"Survey · "+str(field.status.text))


func _point(x: int,y: int) -> Vector2:
	var area: Rect2 = host.view_content_rect()
	return area.position+(Vector2(x+0.5,y+0.5)-Vector2(host.presentation_camera_origin()))*area.size/Vector2(host.current_view_size)

func _erase(x: int,top: int,bottom: int) -> bool:
	var press := InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_RIGHT
	press.pressed=true
	press.position=_point(x,top)
	ui._world_input(press)
	var move := InputEventMouseMotion.new()
	move.position=_point(x,bottom)
	move.relative=move.position-press.position
	move.button_mask=MOUSE_BUTTON_MASK_RIGHT
	ui._world_input(move)
	press.pressed=false
	press.position=move.position
	ui._world_input(press)
	await process_frame
	if not await until(func() -> bool: return paused_publication() and not ui.paint_editor.art_context_state().busy,"Paint"): return false
	await capture("cut"+str(x))
	return true
