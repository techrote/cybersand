extends "res://tests/test_art_collaborative_native.gd"

## Reuse all nine accepted native Art fixtures and their independent readback
## controls with the browser owner policy. The atlas requires the original
## 2048 extent, so this wrapper does not install the usual 512 recovery canvas.
## This is a native integration prerequisite, not browser qualification.
func run() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	ProjectSettings.set_setting("cybersand/web_force_synchronous_owner",true)
	ProjectSettings.set_setting("cybersand/web_force_inline_jobs",true)
	print("WEB_ART_OWNER_CONTROL: original nine-fixture native atlas, synchronous owner and inline preparation")
	await super.run()
