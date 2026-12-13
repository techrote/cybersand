extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var result: Dictionary = await preload("res://scripts/web_residency_probe.gd").new().run(self)
	print("WEB_RESIDENCY_PROBE "+JSON.stringify(result))
	quit(0 if result.get("ok",false) else 1)
