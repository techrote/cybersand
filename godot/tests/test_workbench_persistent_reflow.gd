extends SceneTree

# A real opt-in persistent host uses the same Workbench presentation owner.
# Its native profile and durable exit remain owned by the existing controller.
var host: Control
var checks := 0
var errors: Array[String] = []
var output := ""
var previous_size: Vector2i
var previous_mode: int
var previous_factor: float


func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads", 1)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): output = argument.trim_prefix("--wb-evidence=")
	run.call_deferred()


func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		errors.append(label)
		push_error("WB_PERSISTENT_REFLOW: " + label)
	return value


func until(predicate: Callable, label: String, limit: int = 180000) -> bool:
	var end := Time.get_ticks_msec() + limit
	while not predicate.call() and Time.get_ticks_msec() < end: await process_frame
	return check(predicate.call(), label)


func run() -> void:
	var isolated := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--persistent-profile=") and not argument.trim_prefix("--persistent-profile=").is_empty():
			isolated = true
	if not check(isolated and "--persistent-start-paused" in OS.get_cmdline_user_args(),
			"explicit isolated persistent profile and paused startup are supplied"):
		finish(); return
	previous_size = root.content_scale_size
	previous_mode = root.content_scale_mode
	previous_factor = root.content_scale_factor
	root.size = Vector2i(1280, 720)
	host = load("res://persistent_areas.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await until(func() -> bool: return is_instance_valid(host.persistent_areas) \
		and host.persistent_areas.active_ready and not host.persistent_areas.busy,
		"actual native persistent profile reaches its acknowledged ready state"):
		finish(); return
	var bench: Control = host.shared_workbench
	check(host.paused and not host.simulation_worker.has_failed(), "persistent native owner is healthy and paused")
	check(root.content_scale_size == Vector2i.ZERO and root.get_visible_rect().size == Vector2(root.size),
		"persistent Workbench uses production window reflow at 1280 without a fixture override")
	check(root.content_scale_mode == previous_mode and root.content_scale_factor == previous_factor,
		"persistent Workbench preserves scale mode and UI factor")
	root.size = Vector2i(960, 640)
	for index: int in 12: await process_frame
	bench.workspace_layout.set_collapsed(true)
	for index: int in 8: await process_frame
	check(root.get_visible_rect().size == Vector2(root.size) \
		and bench.workspace_layout.collapse_button.get_global_rect().end.x <= root.size.x \
		and host.world_view.size.y > 100,
		"compact persistent window retains native-size restore control and usable canvas")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(output)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output.path_join("persistent-reflow-compact.png")) == OK,
			"actual persistent compact framebuffer captured")
	var navigation: Node = root.get_node("FeatureNavigation")
	navigation.return_to_launcher()
	check(not bench.workspace_layout.exit_dialog.visible,
		"persistent launcher request stays with the existing durable exit owner")
	if await until(func() -> bool: return is_instance_valid(current_scene) \
		and current_scene.scene_file_path == "res://feature_launcher.tscn", "persistent durable exit reaches launcher", 60000):
		check(root.content_scale_size == previous_size,
			"durable persistent exit restores the launcher's previous canvas size")
		check(root.content_scale_mode == previous_mode and root.content_scale_factor == previous_factor,
			"persistent exit preserves unrelated scaling settings")
	finish()


func finish() -> void:
	var result := {"schema":1, "checks":checks, "failures":errors.size(), "errors":errors,
		"graphical":DisplayServer.get_name() != "headless", "display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string}
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("persistent-reflow.json"), FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result, "  "))
	print("WB_PERSISTENT_REFLOW ", JSON.stringify(result))
	quit(0 if errors.is_empty() else 1)
