extends "bench.gd"
# The Lighting panel through its own controls: off, on, night, reload state. Prints what the host really runs.
func run() -> void:
	root.size = Vector2i(1600,900)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	current_scene = host
	while not ready_now():
		await process_frame
		wb = host.shared_workbench
	await pause(true)
	var p: PopupPanel = wb.lighting
	print("PANEL start on ",p.values.on," node ",is_instance_valid(host.material_relief)," | ",p._state.text)
	p.open()
	p._on.button_pressed = true
	for i: int in 30: await process_frame
	print("PANEL on node ",is_instance_valid(host.material_relief)," visible ",is_instance_valid(host.material_relief) and host.material_relief.visible," | ",p._state.text)
	p._sliders.ambient[0].value = 0.4
	for i: int in 5: await process_frame
	print("PANEL ambient ",host.material_relief.settings.ambient if is_instance_valid(host.material_relief) else -1.0)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT").path_join("panel.png"))
	p._on.button_pressed = false
	for i: int in 5: await process_frame
	print("PANEL off node ",is_instance_valid(host.material_relief)," file ",FileAccess.get_file_as_string(p.FILE))
	print("BENCH {}")
	quit(0)
