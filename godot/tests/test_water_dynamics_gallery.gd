extends SceneTree

const Gallery = preload("res://scripts/workbench_water_comparison_scenes.gd")
const Renaissance = preload("res://scripts/workbench_water_renaissance_scenes.gd")
const Character = preload("res://scripts/workbench_water_character_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Original = preload("res://scripts/workbench_water_original_fixture.gd")

func _initialize() -> void:
	var errors: Array[String] = []
	var ids := {}
	# Structural authored-recipe test only; no native solver acceptance implied.
	for entry: Dictionary in Gallery.SCENES:
		if ids.has(entry.id): errors.append("duplicate "+str(entry.id))
		ids[entry.id] = true
		if not Renaissance.STARTS.has(entry.id) and not Character.STARTS.has(entry.id) and entry.id != Original.ID: continue
		var data := Gallery.create(entry.id,PackedInt32Array([1]))
		var problem := Setup.validate(data)
		if not problem.is_empty(): errors.append(str(entry.id)+": "+problem)
		var again := Gallery.create(entry.id,PackedInt32Array([1]))
		if data != again: errors.append("unstable start "+str(entry.id))
		if data.edits.is_empty(): errors.append("empty start "+str(entry.id))
	if Renaissance.STARTS.size() != 11 or Character.STARTS.size() != 6 or ids.size() != 23: errors.append("wrong gallery population")
	for id in Character.STARTS:
		if not ids.has(id): errors.append("missing character scene "+str(id))
	var original := Gallery.create(Original.ID,PackedInt32Array([1]))
	if original.get("extent",[]) != [1280,1024] or original.get("edits",[]).size() != 1530:
		errors.append("original owner canvas was not recovered exactly")
	for error: String in errors: push_error(error)
	print("Water dynamics gallery errors=",errors.size())
	quit(0 if errors.is_empty() else 1)
