extends SceneTree

const Probe = preload("res://scripts/web_native_probe.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Probe.material_should_yield(0, 4, 0, 0))
	assert(not Probe.material_should_yield(1, 4, 0, 7999))
	assert(Probe.material_should_yield(1, 4, 0, 8000))
	assert(Probe.material_should_yield(4, 4, 0, 100))
	assert(Probe.material_should_yield(1, 1, 0, 100))
	assert(Probe.material_should_yield(1, 0, 0, 100))
	assert(Probe.material_should_yield(4, 99, 0, 100))
	var report: Dictionary = await Probe.run(self)
	print("WEB_NATIVE_PROBE ", JSON.stringify(report))
	quit(0 if bool(report.get("ok",false)) else 1)
