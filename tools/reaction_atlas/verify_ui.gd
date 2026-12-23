extends "verify.gd"
# Workbench behaviour of the guide: window sizes, folded panel, wheel and click isolation,
# save under another name and reopen, and (grid 1A) the effect of switching the Water law in Water Lab.
func run() -> void:
	ran_empty = true
	await super.run()
	var out := OS.get_environment("REACTION_ATLAS_OUT")
	var whole := Rect2i(0,0,guide.width,guide.height)
	var start := await dump(whole,out.path_join("ui-start.cells"))
	for size: Vector2i in [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]:
		root.size = size
		for i: int in 20: await process_frame
		show_pocket(3)
		for i: int in 10: await process_frame
		var p: Array = guide.pockets[3].frame
		var unit: Vector2 = host.view_content_rect().size/Vector2(host.current_view_size)
		var on := Rect2(host.view_content_rect().position+(Vector2(p[0],p[1])-host.camera_origin)*unit,Vector2(p[2],p[3])*unit)
		print("RA UI pocket hidden by guide ",on.intersection(Rect2(panel.position,panel.size)).get_area() > on.get_area()*0.02)
		for i: int in 10: await process_frame
		var inside: bool = Rect2(Vector2.ZERO,host.world_view.size).encloses(Rect2(panel.position,panel.size))
		print("RA UI size ",size," view ",host.world_view.size," panel ",panel.size," inside ",inside," covers ",snappedf(panel.size.x*panel.size.y/(host.world_view.size.x*host.world_view.size.y),0.01))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("ui-%dx%d.png" % [size.x,size.y]))
	var over := panel.get_global_rect().get_center()
	var c: Rect2 = host.view_content_rect()
	var clear: Vector2 = host.world_view.get_global_rect().position+c.position+c.size*Vector2(0.7 if left else 0.25,0.7)
	for at_point: Vector2 in [over,clear]:
		var before: Vector2i = host.current_view_size
		await click(at_point,MOUSE_BUTTON_WHEEL_UP)
		print("RA UI wheel over ","guide" if at_point==over else "canvas"," changed view ",before != host.current_view_size)
	await click(over,MOUSE_BUTTON_LEFT)
	await settle(20)
	var after := await dump(whole,out.path_join("ui-click.cells"))
	print("RA UI click on guide painted ",FileAccess.get_sha256(start.file) != FileAccess.get_sha256(after.file))
	fold.pressed.emit()
	for i: int in 5: await process_frame
	print("RA UI folded panel ",panel.size)
	wb._name.text = "Atlas-Check"
	print("RA UI save ",wb.save_setup()," ",wb.message)
	await settle(30)
	print("RA UI reopen ",wb.load_setup()," ",wb.message.left(80))
	await settle(60)
	var again := await dump(whole,out.path_join("ui-reopen.cells"))
	print("RA UI reopened cells equal ",FileAccess.get_sha256(start.file) == FileAccess.get_sha256(again.file)," tick ",again.tick," surveys ",wb.fieldwork.rows.size())
	if OS.get_environment("REACTION_ATLAS_GRID").contains("Contact-Wet"):
		wb.water_spray._choose_studio_solver(0)
		print("RA UI law apply ",wb.water_spray._apply_wave())
		await settle(120)
		await playing(true)
		while int(host.latest_snapshot.tick_index) < 60: await process_frame
		await playing(false)
		await settle(5)
		var wet := await dump(whole,out.path_join("ui-law.cells"))
		print("RA UI law tick ",wet.tick," ",wb.message.left(120))
	print("RA VERIFY DONE")
	quit(0)
func click(point: Vector2, which: MouseButton) -> void:
	for down: bool in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point; e.global_position = point; e.button_index = which; e.pressed = down; e.factor = 1.0
		root.push_input(e,true)
		await process_frame
	for i: int in 5: await process_frame
