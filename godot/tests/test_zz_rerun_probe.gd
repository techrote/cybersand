extends SceneTree

# Scratch only, never merged: fails on the first workflow attempt and passes on a rerun.
func _initialize() -> void:
	if OS.get_environment("GITHUB_RUN_ATTEMPT") == "1":
		push_error("RERUN PROBE: first attempt fails on purpose")
		quit(1)
	else:
		print("RERUN PROBE ok")
		quit(0)
