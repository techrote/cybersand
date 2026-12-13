extends RefCounted

# Finite experimental authored starts. Ordinary Workbench/native World owns all
# motion and interactions; there is no second simulator or replenisher here.
const Setup = preload("res://scripts/workbench_setup.gd")
const DIRECTORIES := ["res://data/material_renaissance002/artistic", "res://data/material_renaissance002/living"]
static var _recipes: Dictionary = {}
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	for directory: String in DIRECTORIES:
		var folder := DirAccess.open(directory)
		if folder == null: continue
		var names := folder.get_files()
		names.sort()
		for filename: String in names:
			if not filename.ends_with(".json"): continue
			var recipe: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(filename)))
			var error := validate_recipe(recipe)
			if not error.is_empty():
				push_error("Material laboratory recipe %s: %s" % [filename,error])
				continue
			var id: String = recipe.id
			if _recipes.has(id):
				push_error("Duplicate material laboratory recipe: " + id)
				continue
			_recipes[id] = recipe

static func validate_recipe(value: Variant) -> String:
	if not value is Dictionary: return "Expected an authored recipe object."
	for key: String in ["id","title","help","width","height","selected_material","brush","edits"]:
		if not value.has(key): return "Missing " + key
	if not value.id is String or not value.id.begins_with("mr002-"): return "Expected an mr002 scene identity."
	if not value.title is String or value.title.is_empty() or not value.help is String: return "Missing gallery labels."
	for key: String in ["width","height","selected_material","brush"]:
		if not (value[key] is int or value[key] is float) or not is_finite(float(value[key])) or int(value[key]) != value[key]:
			return "Gallery dimensions, selection and brush must be finite integers."
	if int(value.width) not in [512,1024] or int(value.height) != 512: return "Expected a bounded 512/1024 by 512 canvas."
	if value.selected_material < 161 or value.selected_material > 166 or int(value.selected_material) != value.selected_material:
		return "Expected an experimental starting material."
	if value.brush < 0 or value.brush > 3 or int(value.brush) != value.brush: return "Expected a fine laboratory brush."
	if not value.edits is Array or value.edits.is_empty() or value.edits.size() > Setup.MAX_RUNS: return "Invalid rectangle count."
	for edit: Variant in value.edits:
		if not edit is Array or edit.size() != 5: return "Expected five-value authored rectangles."
		for scalar: Variant in edit:
			if not (scalar is int or scalar is float) or not is_finite(float(scalar)) or int(scalar) != scalar: return "Rectangle coordinates and IDs must be finite integers."
		if edit[0] < 0 or edit[1] < 0 or edit[2] <= 0 or edit[3] <= 0 or edit[0]+edit[2] > value.width or edit[1]+edit[3] > value.height:
			return "Rectangle outside gallery extent."
		if edit[4] < 0 or edit[4] > 166 or edit[4] == 10: return "Invalid native material identity."
	return ""

static func descriptions() -> Array:
	_load()
	var result: Array = []
	for id: String in _recipes:
		var recipe: Dictionary = _recipes[id]
		result.append({"id":id,"label":"Experimental · " + str(recipe.title),"help":recipe.help,
			"selected_material":int(recipe.selected_material),"brush":int(recipe.brush)})
	return result

static func has_scene(id: String) -> bool:
	_load()
	return _recipes.has(id)

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	_load()
	if not _recipes.has(id): return {}
	var recipe: Dictionary = _recipes[id]
	var data := Setup.fresh(policy,Vector2i(int(recipe.width),int(recipe.height)))
	# Setup's legacy selected-brush field stays in its original small palette.
	# The mounted PAINT controller applies the broader native selection on load.
	data.brush = maxi(2,int(recipe.brush))
	for row: Array in recipe.edits:
		data.edits.append([int(row[0]),int(row[1]),int(row[2]),int(row[3]),int(row[4])])
	return data
