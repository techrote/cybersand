extends SceneTree
## Headed compatibility-renderer layout check; not owner hardware acceptance.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var output: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-output="):
			output = argument.substr(17)
	if output.is_empty():
		push_error("capture output is required")
		quit(2)
		return
	var scene: Node = load("res://rapier_synthesis.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.0).timeout
	scene.set_physics_process(false)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var ok: bool = image != null and not image.is_empty()
	if ok:
		ok = image.save_png(output) == OK
	print("RAPIER_SYNTHESIS_WORKSHOP_CAPTURE ", JSON.stringify({"ok":ok,
		"width":image.get_width() if image != null else 0,
		"height":image.get_height() if image != null else 0,
		"renderer":RenderingServer.get_video_adapter_name(),
		"hardware_acceptance":false}))
	quit(0 if ok else 1)
