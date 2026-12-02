extends SceneTree

const Probe = preload("res://scripts/web_native_probe.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var report: Dictionary = await Probe.run(self)
	print("WEB_NATIVE_PROBE ", JSON.stringify(report))
	quit(0 if bool(report.get("ok",false)) else 1)
