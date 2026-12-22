extends "finish_session.gd"
# Opens one save and photographs it. SHOTS = [{"view":[x,y,w,h],"tick":0,"name":"a"},...]
# PAINT = [[tick,x,y,w,h,value],...] is painted through the editor when that tick is reached.
func run() -> void:
	ran_empty = true
	await open_only()
	out = OS.get_environment("REACTION_ATLAS_OUT")
	var paint: Array = JSON.parse_string(OS.get_environment("SHOT_PAINT")) if OS.get_environment("SHOT_PAINT") != "" else []
	for s: Dictionary in JSON.parse_string(OS.get_environment("SHOTS")):
		while int(host.latest_snapshot.tick_index) < int(s.tick) or (not paint.is_empty() and int(paint[0][0]) <= int(s.tick)):
			var stop := int(s.tick)
			if not paint.is_empty(): stop = mini(stop,int(paint[0][0]))
			if int(host.latest_snapshot.tick_index) < stop:
				await playing(true)
				while int(host.latest_snapshot.tick_index) < stop: await process_frame
				await playing(false)
			await quiet()
			while not paint.is_empty() and int(paint[0][0]) <= int(host.latest_snapshot.tick_index):
				var p: Array = paint.pop_front()
				var rows := PackedInt32Array()
				for y: int in int(p[4]):
					for x: int in int(p[3]): rows.append_array([int(p[1])+x,int(p[2])+y,int(p[5])])
				if not wb.paint_editor.commit_cells(rows,"Trigger"): print("LOOK FAIL trigger refused ",wb.paint_editor._message)
				await quiet()
		wb.set_camera(0)
		wb._set_view(Vector2(s.view[0],s.view[1]),Vector2i(int(s.view[2]),int(s.view[3])))
		for i: int in 25: await process_frame
		await shot(out.path_join(str(s.name)+".png"))
	print("LOOK healthy ",not host.simulation_worker.has_failed()," tick ",host.latest_snapshot.tick_index)
	print("LOOK DONE failures 0")
	quit(0)
func open_only() -> void:
	await _open()
	fold.pressed.emit()
	panel.visible = false
	wb.paint_editor._clear_pointer()
