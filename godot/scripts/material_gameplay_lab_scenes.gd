extends RefCounted

# A small catalogue over ordinary authored starts. The existing Workbench owns
# installation, authoring, history, Water settings and all native simulation.
const Physical = preload("res://scripts/material_gameplay_physical_scenes.gd")
const Reactive = preload("res://scripts/material_gameplay_reactive_scenes.gd")
const Living = preload("res://scripts/material_gameplay_living_scenes.gd")
const PROVIDERS := [Physical,Reactive,Living]
const MAX_INTERVENTION_CELLS := 65536

static func descriptions() -> Array:
	var result: Array = []
	for provider: Script in PROVIDERS:
		result.append_array(provider.descriptions())
	return result

static func _provider(id: String) -> Variant:
	for provider: Script in PROVIDERS:
		if provider.has_scene(id): return provider
	return null

static func has_scene(id: String) -> bool:
	return _provider(id) != null

static func create(id: String,policy: PackedInt32Array) -> Dictionary:
	var provider: Variant = _provider(id)
	return provider.create(id,policy) if provider != null else {}

static func metadata(id: String) -> Dictionary:
	var provider: Variant = _provider(id)
	return provider.metadata(id).duplicate(true) if provider != null else {}

static func interventions(id: String) -> Array:
	var provider: Variant = _provider(id)
	return provider.interventions(id).duplicate(true) if provider != null else []

static func intervention_cells(id: String,index: int,extent: Vector2i) -> Dictionary:
	var entries := interventions(id)
	if index < 0 or index >= entries.size(): return {"ok":false,"error":"Choose a laboratory intervention."}
	var edits: Variant = entries[index].get("edits",[])
	if not edits is Array or edits.is_empty() or edits.size() > 1024:
		return {"ok":false,"error":"Invalid intervention rectangle inventory."}
	var total := 0
	var values: Dictionary = {}
	for row: Variant in edits:
		if not row is Array or row.size() != 5: return {"ok":false,"error":"Invalid intervention rectangle."}
		for value: Variant in row:
			if not value is int: return {"ok":false,"error":"Intervention coordinates and materials must be integers."}
		var region := Rect2i(row[0],row[1],row[2],row[3])
		if not region.has_area() or not Rect2i(Vector2i.ZERO,extent).encloses(region) or row[4] < 0 or row[4] > 234 or row[4] == 10:
			return {"ok":false,"error":"Intervention is outside this native canvas or material catalogue."}
		total += region.get_area()
		if total > MAX_INTERVENTION_CELLS:
			return {"ok":false,"error":"Intervention exceeds its bounded 65536-cell authoring budget."}
		for y: int in range(region.position.y,region.end.y):
			for x: int in range(region.position.x,region.end.x):
				values[y*extent.x+x] = row[4]
	var keys: Array = values.keys()
	keys.sort()
	var cells := PackedInt32Array()
	cells.resize(keys.size()*3)
	for i: int in range(keys.size()):
		var key: int = int(keys[i])
		cells[i*3] = key % extent.x
		cells[i*3+1] = key / extent.x
		cells[i*3+2] = int(values[key])
	return {"ok":true,"cells":cells,"intervention":entries[index].duplicate(true)}
