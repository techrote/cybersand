extends "res://tests/test_workbench_foundry2.gd"
## Reprogram through the paused Workbench, save, reopen and run to the new target.
const SOCKETS := [Vector2i(170,878),Vector2i(163,815)]


func exercise() -> bool:
	if not check(Maps._install(ui,"foundry2",""),"Open Foundry II"): return false
	if not await until(func()->bool: return still() and ui._name.text=="foundry2","Paused"): return false
	check(ui.paint_editor.material_id==16 and ui.paint_editor.radius()==2,"Oil brush")
	ui.set_camera(0)
	ui._set_view(Vector2(0,550),Vector2i(576,448))
	for i in 6: await process_frame
	for at: Vector2i in SOCKETS:
		var area: Rect2 = host.view_content_rect()
		var origin := Vector2(host.presentation_camera_origin())
		var pos := area.position+(Vector2(at)+Vector2(0.5,0.5)-origin)*area.size/Vector2(host.current_view_size)
		if not check(host.world_cell_from_pointer_position(pos,true)==at,"Resolve "+str(at)): return false
		for down in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = pos
			event.pressed = down
			ui._world_input(event)
		if not await until(still,"Paint socket"): return false
		check((await sample(Rect2i(at-Vector2i(4,4),Vector2i(9,9)))).count(16)==13,"Paint "+str(at))
	ui._name.text = "One-bath-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var path := Setup._path(ui._name.text)
	if not check(not FileAccess.file_exists(path) and ui.save_setup(),"Save custom order"): return false
	if ui._status.has_meta("cybersand_export_path_actions"):
		ui._status.get_meta("cybersand_export_path_actions").hide()
	if not output.is_empty():
		check(DirAccess.copy_absolute(ProjectSettings.globalize_path(path),output.path_join("One Bath.cysstrat"))==OK,"Export custom order")
	var old: int = host.last_uploaded_world_generation
	if not check(ui.load_setup(),"Open custom order"): return false
	if not await until(func()->bool: return still() and old!=host.last_uploaded_world_generation,"Reopened"): return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(native_tick()==0,"At authored start")
	for at: Vector2i in SOCKETS:
		check((await sample(Rect2i(at-Vector2i(4,4),Vector2i(9,9)))).count(16)==13,"Reopened "+str(at))
	var end := await checkpoint("One Bath",4500)
	if end.is_empty(): return false
	check(end.limit_lamps==9 and end.mix_lamps==167,"Both new bits active")
	check(end.count_bits==1 and end.matrix==COUNT_ONE and end.halt_lit and not end.run_lit,"Stop at one")
	check(end.brine>0 and end.copper>0 and end.oil==0 and end.tar==0,"Bath only")
	return check(end.price==[46,0,0,0] and end.heat==[16,0,0,0],"One line in each ledger")
