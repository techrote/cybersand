extends SceneTree
## Headed compatibility-renderer layout check; not owner hardware acceptance.
const CASES: Array[String] = ["bodies", "terrain", "fragments", "mechanism", "vehicle", "breakup"]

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
	scene.set_physics_process(false)
	var images: Array[Dictionary] = []
	var failures: Array[String] = []
	for key: String in CASES:
		if not scene.select_specimen(key):
			failures.append("Cannot select " + key)
			break
		for step: int in range(180):
			if step == 60 and key == "terrain": scene.request_support_removal()
			if step == 60 and key == "breakup": scene.request_breakup()
			scene._tick()
		scene._publish_cells()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path: String = output if key == "bodies" else output.get_basename() + "-" + key + ".png"
		var ok: bool = image != null and not image.is_empty()
		if ok: ok = image.save_png(path) == OK
		if not ok: failures.append("Cannot capture " + key)
		images.append({"specimen":key, "path":path.get_file(), "ok":ok,
			"sha256":FileAccess.get_sha256(path) if ok else "",
			"width":image.get_width() if image != null else 0,
			"height":image.get_height() if image != null else 0})
		if not scene.evaluation_status().failures.is_empty():
			failures.append("Evaluator stopped in " + key)
	print("RAPIER_SYNTHESIS_WORKSHOP_CAPTURE ", JSON.stringify({"ok":failures.is_empty() and images.size() == CASES.size(),
		"width":images[0].width if not images.is_empty() else 0,
		"height":images[0].height if not images.is_empty() else 0, "images":images, "failures":failures,
		"renderer":RenderingServer.get_video_adapter_name(), "hardware_acceptance":false,
		"scope":"Layout corpus after bounded manual stepping; captured frame timings are not performance acceptance"}))
	quit(0 if failures.is_empty() and images.size() == CASES.size() else 1)
