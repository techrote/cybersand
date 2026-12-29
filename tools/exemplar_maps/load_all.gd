# Loads every script for real. An editor import does not notice a script that fails to compile.
extends SceneTree
func _initialize() -> void:
	var n := 0; var bad := 0
	for f: String in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"): continue
		n += 1
		var s: Variant = load("res://scripts/"+f)
		if not s is GDScript or not s.can_instantiate() and not s.is_abstract(): bad += 1; print("BAD ",f)
	print("LOADED ",n," scripts, ",bad," bad")
	quit(int(bad > 0))
