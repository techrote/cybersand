extends "look.gd"
## Starts the program the way a launcher does and photographs what comes up. START_PICTURE=OUT.png -- --map=ID --worldsmith …
func run() -> void:
	var launcher: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(launcher)
	current_scene = launcher
	var until := Time.get_ticks_msec()+60000
	var wb: Control
	while Time.get_ticks_msec() < until:
		await process_frame
		wb = current_scene.get("shared_workbench") if is_instance_valid(current_scene) else null
		if wb != null and is_instance_valid(wb.worldsmith) and wb.worldsmith.opened: break
	await frames(60)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("START_PICTURE"))
	print("START map ",wb._name.text if wb != null else ""," page ",wb.worldsmith.page if wb != null and is_instance_valid(wb.worldsmith) else "-"," pieces ",wb.worldsmith.library.entries.size() if wb != null and is_instance_valid(wb.worldsmith) else 0)
	quit(0)
