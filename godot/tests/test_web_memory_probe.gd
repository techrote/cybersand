extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var result: Dictionary = await preload("res://scripts/web_memory_probe.gd").run(self)
	print("WEB_MEMORY_PROBE "+JSON.stringify(result))
	quit(0 if result.get("ok",false) else 1)
