extends SceneTree

const Gallery = preload("res://scripts/workbench_water_comparison_scenes.gd")
const Renaissance = preload("res://scripts/workbench_water_renaissance_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")

func _initialize() -> void:
	var errors: Array[String] = []
	var ids := {}
	# Structural authored-recipe test only; no native solver acceptance implied.
	for entry: Dictionary in Gallery.SCENES:
		if ids.has(entry.id): errors.append("duplicate "+str(entry.id))
		ids[entry.id] = true
		if not Renaissance.STARTS.has(entry.id): continue
		var data := Gallery.create(entry.id,PackedInt32Array([1]))
		var problem := Setup.validate(data)
		if not problem.is_empty(): errors.append(str(entry.id)+": "+problem)
		var again := Gallery.create(entry.id,PackedInt32Array([1]))
		if data != again: errors.append("unstable start "+str(entry.id))
		if data.edits.is_empty(): errors.append("empty start "+str(entry.id))
	if Renaissance.STARTS.size() != 10 or ids.size() != 14: errors.append("wrong gallery population")
	for error: String in errors: push_error(error)
	print("Water dynamics gallery errors=",errors.size())
	quit(0 if errors.is_empty() else 1)
