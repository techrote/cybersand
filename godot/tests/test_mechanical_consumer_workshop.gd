extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1920,1080)
	if change_scene_to_file("res://mechanical_consumer_workshop.tscn") != OK:
		push_error("Consumer workshop ordinary admission failed")
		quit(1)
		return
	await process_frame
	await process_frame
	if current_scene == null or not current_scene.has_method("_run_smoke"):
		push_error("Consumer workshop smoke interface missing")
		quit(1)
		return
	# The real scene returns to the ordinary launcher. Its exit witness waits
	# for scene/physics retirement and terminates naturally, without quit-after.
	current_scene._run_smoke.call_deferred()
