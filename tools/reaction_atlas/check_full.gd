extends "open_full.gd"
# Presses Run and Reset in the real Workbench for the pockets in CHECK_POCKETS and stores what is on the canvas.
func run() -> void:
	await super.run()
	var out := OS.get_environment("REACTION_ATLAS_OUT")
	var log := []
	for k: int in guide.pockets.size():
		if not guide.pockets[k].pocket in OS.get_environment("CHECK_POCKETS").split(","): continue
		show_pocket(k)
		await process_frame
		var p: Dictionary = guide.pockets[k]
		var area := Rect2i(p.box[0],p.box[1],p.box[2],p.box[3])
		for n: int in 2:
			run_button.pressed.emit()
			while not state.text.begins_with("Stopped") and not "refused" in state.text: await process_frame
			var said := state.text
			for i: int in 10: await process_frame
			await RenderingServer.frame_post_draw
			if n == 0: root.get_texture().get_image().save_png(out.path_join("full-%s.png" % p.pocket.replace(" ","-")))
			log.append({"pocket":p.pocket,"run":n,"said":said,"cells":await grab(area),"healthy":not host.simulation_worker.has_failed()})
			reset_button.pressed.emit()
			while not state.text.begins_with("Reset.") and not "refused" in state.text: await process_frame
			var back := await grab(area)
			var want := saved(area,[])
			var wrong := 0
			for i: int in want.size(): wrong += int(back[i] != want[i] & 255)
			log.append({"pocket":p.pocket,"run":n,"reset_wrong":wrong})
	FileAccess.open(out.path_join("check.json"),FileAccess.WRITE).store_string(JSON.stringify(log))
	print("FULL DONE ",log.size())
	quit(0)
func grab(area: Rect2i) -> Array:
	var all := []
	all.resize(area.get_area())
	await settled()
	for y: int in range(area.position.y,area.end.y,128):
		var tile := Rect2i(area.position.x,y,area.size.x,128).intersection(area)
		var got: Array = [{}]
		while not wb.paint_editor.art_context_capture(tile,func(r: Dictionary) -> void: got[0] = r).ok: await process_frame
		while got[0].is_empty(): await process_frame
		for i: int in tile.get_area(): all[(y-area.position.y)*area.size.x+i] = int(got[0].materials[i])
	return all
