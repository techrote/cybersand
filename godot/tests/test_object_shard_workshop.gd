extends SceneTree


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size = Vector2i(1920,1080)
	var packed: PackedScene = load("res://object_shard_workshop.tscn")
	if packed == null:
		print("OBJECT_SHARD_WORKSHOP_SMOKE ",JSON.stringify({"ok":false,"failures":["ordinary workshop scene load"]}))
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	scene._run_smoke()
