extends "open.gd"
# Opens a save the way its launcher does, plays it in the real Workbench and stores
# exact native cells at paused ticks (tile dumps) plus native captures. verify.py compares them with the lab.
# REACTION_ATLAS_JOB = {"grid":label,"law":-1,"runs":[{"pocket":index or -1,"name":"K1A","ticks":[..],"shots":true}]}
var got := {}
var last_cells := PackedByteArray()
var ran_empty := false   # verify_ui.gd only wants the opened Workbench
func run() -> void:
	await super.run()
	if panel == null or ran_empty: return
	var out := OS.get_environment("REACTION_ATLAS_OUT")
	var job: Dictionary = JSON.parse_string(OS.get_environment("REACTION_ATLAS_JOB"))
	var log := []
	if int(job.law) >= 0:
		wb.water_spray._choose_studio_solver(int(job.law))
		wb.water_spray._apply_wave()
		await settle(120)
		print("RA LAW ",wb.water_spray._studio_solver.text," | ",wb.message)
	fold.pressed.emit()
	for r: Dictionary in job.runs:
		var k := int(r.pocket)
		show_pocket(maxi(k,0))
		if k < 0: frame(Rect2(0,0,guide.width,guide.height))
		await settle(10)
		if r.shots: await shot(out.path_join("%s-t0000.png" % r.name))
		var area := Rect2i(0,0,guide.width,guide.height)
		if k >= 0:
			var f: Array = guide.pockets[k].frame
			area = Rect2i(f[0],f[1],f[2],f[3])
			wb.fieldwork.show_strip(true)
			wb.fieldwork.choose(k,false)
			wb.fieldwork.duration.select(wb.fieldwork.duration.get_item_index(0))
			if not wb.fieldwork.begin(true): fail("Paint + run refused: "+wb.message); return
			while not wb.fieldwork._phase in ["","running"]: await process_frame
			if wb.fieldwork._phase != "running": fail("Paint + run stopped: "+wb.fieldwork.status.text); return
			show_pocket(k)
		else: await playing(true)
		for t: float in r.ticks:
			await playing(true)
			while int(host.latest_snapshot.tick_index) < int(t): await process_frame
			await playing(false)
			await settle(3)
			while not wb.fieldwork._phase in ["",]: await process_frame
			var d := await dump(area,out.path_join("%s-%d.cells" % [r.name,int(t)]))
			d.name = r.name; log.append(d)
			wb.fieldwork.show_strip(false)
			await settle(8)
			if r.shots: await shot(out.path_join("%s-t%04d.png" % [r.name,d.tick]))
		while not wb.load_setup(): await process_frame
		await settle(30)
		var z := await dump(area,out.path_join("%s-reset.cells" % r.name))
		z.name = r.name; z.reset = true; log.append(z)
	FileAccess.open(out.path_join("log-%s.json" % OS.get_environment("REACTION_ATLAS_TAG")),FileAccess.WRITE).store_string(JSON.stringify(log))
	print("RA VERIFY DONE ",log.size())
	quit(0)
func playing(on: bool) -> void:
	# Play / Pause is refused while an edit or capture is settling; press again like a person would.
	while host.paused == on:
		wb.toggle_pause()
		await process_frame
func settle(frames: int) -> void:
	for i: int in frames: await process_frame
	while wb.busy(true) or not host.latest_snapshot.paused or not wb.paint_editor.art_context_state().paused: await process_frame
func dump(area: Rect2i, path: String) -> Dictionary:
	# A native capture holds at most 65,536 cells and 2,048 a side, so read tiles of 512 x 128.
	var tick := -1
	var all := PackedByteArray()
	all.resize(area.get_area())
	for y: int in range(area.position.y,area.end.y,128):
		for x: int in range(area.position.x,area.end.x,512):
			var tile := Rect2i(x,y,512,128).intersection(area)
			got = {}
			var refused := 0
			while not wb.paint_editor.art_context_capture(tile,func(r: Dictionary) -> void: got = r).ok:
				refused += 1
				if refused > 600: printerr("RA CAPTURE refused ",wb.message); quit(1); return {}
				await process_frame
			while got.is_empty(): await process_frame
			if got.get("status") != "completed" or (tick >= 0 and tick != int(got.source.tick)):
				printerr("RA CAPTURE failed ",got.get("status")," ",got.get("reason")); quit(1); return {}
			tick = int(got.source.tick)
			for row: int in tile.size.y:
				var to := (y-area.position.y+row)*area.size.x+x-area.position.x
				for k: int in tile.size.x: all[to+k] = got.materials[row*tile.size.x+k]
	last_cells = all
	FileAccess.open(path,FileAccess.WRITE).store_buffer(all)
	return {"tick":tick,"area":[area.position.x,area.position.y,area.size.x,area.size.y],"file":path}
func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var c: Rect2 = host.view_content_rect()
	var s: Transform2D = host._world_view_screen_transform()
	root.get_texture().get_image().get_region(Rect2i(Rect2(s*c.position,c.size*s.get_scale()))).save_png(path)
