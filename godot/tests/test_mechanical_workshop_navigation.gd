extends SceneTree
## Ordinary menu transitions retain no former scene or mechanical lease.

const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"
var checks: int = 0
var failures: Array[String] = []
var transitions: Array[Dictionary] = []
var captures: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_WORKSHOP_NAVIGATION: " + label)
	return value

func settle() -> void:
	for _frame: int in range(8):
		await process_frame

func capture(label: String) -> void:
	var directory: String = OS.get_environment("CYBERSAND_PRODUCTION_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("mechanical-navigation-%s.png" % label)
	var rendered: Image = root.get_texture().get_image()
	var saved: bool = rendered != null and rendered.save_png(path) == OK
	check(saved, "actual ordinary menu capture: " + label)
	captures.append({"scene": label, "path": path, "saved": saved,
		"width": rendered.get_width() if rendered != null else 0,
		"height": rendered.get_height() if rendered != null else 0})

func run() -> void:
	root.size = Vector2i(1920, 1080)
	for target: Array in [
		["Vehicle mechanics", "res://mechanical_consumer_workshop.tscn"],
		["Destructible matter + segments", "res://object_shard_workshop.tscn"]]:
		if not check(ResourceLoader.exists(target[1]), "consumer scene is shipped: " + target[1]):
			continue
		if not check(change_scene_to_file("res://rapier_synthesis.tscn") == OK, "ordinary workshop scene entry"):
			continue
		await settle()
		if not check(current_scene != null and current_scene.has_method("_tick"), "ordinary workshop finished scripted admission"):
			continue
		current_scene._paused = true
		var old: WeakRef = weakref(current_scene)
		var button: Button
		var visible_bounds := Rect2(Vector2.ZERO, Vector2(root.size))
		for node: Node in current_scene.find_children("*", "Button", true, false):
			if node.is_visible_in_tree():
				check(visible_bounds.encloses(node.get_global_rect()), "visible control fits 1920x1080: " + node.text)
			if node.text == target[0]:
				button = node
		if not check(button != null, "discoverable menu button: " + target[0]):
			continue
		await capture("physics-workshop-" + target[0].validate_filename())
		button.pressed.emit()
		button = null
		await settle()
		check(current_scene != null and current_scene.scene_file_path == target[1], "menu opens requested consumer")
		check(old.get_ref() == null, "former workshop scene retires")
		var consumer: WeakRef = weakref(current_scene)
		transitions.append({"button": target[0], "scene": target[1],
			"active_leases": (get_meta(LEASES_META, {}) as Dictionary).size()})
		await capture(target[0].validate_filename())
		root.get_node("FeatureNavigation").return_to_launcher()
		await settle()
		check(current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn", "ordinary return to launcher")
		check(consumer.get_ref() == null, "consumer scene retires after navigation")
		check((get_meta(LEASES_META, {}) as Dictionary).is_empty(), "consumer leaves no mechanical lease")
	print("MECHANICAL_WORKSHOP_NAVIGATION ", JSON.stringify({"ok": failures.is_empty(),
		"checks": checks, "failures": failures, "transitions": transitions, "captures": captures,
		"display": DisplayServer.get_name(),
		"scope": "Actual ordinary menu buttons, 1920x1080 control bounds, scene retirement and natural process completion"}))
	quit(0 if failures.is_empty() else 1)
