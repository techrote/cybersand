extends RefCounted

## Value-only observations from PAINT's paused art_context_capture callback.
## A survey measures stored materials. It never opens a World or writes a cell.
const Setup = preload("res://scripts/workbench_setup.gd")
const SOURCE_KEYS := ["generation","authoring_generation","tick","revision"]


static func fields(box: Rect2i) -> Array:
	if not box.has_area(): return []
	return [box.position.x,box.position.y,box.size.x,box.size.y]


static func rect(values: Array) -> Rect2i:
	if not Setup.valid_finish_region(values,Vector2i.ONE * Setup.MAX_CANVAS_SIDE): return Rect2i()
	return Rect2i(int(values[0]),int(values[1]),int(values[2]),int(values[3]))


static func _error(message: String) -> Dictionary:
	return {"ok":false,"error":message,"passed":false}


static func _valid_source(source: Variant) -> bool:
	if not Setup._keys(source,SOURCE_KEYS): return false
	for key: String in SOURCE_KEYS:
		if not source[key] is int or source[key] < 0: return false
	return source.generation > 0 and source.authoring_generation > 0


static func count(row: Dictionary, receipt: Dictionary) -> Dictionary:
	if receipt.get("status") != "completed":
		var reason: Variant = receipt.get("reason")
		return _error(reason if reason is String and not reason.is_empty() else "Survey capture did not complete.")
	if receipt.get("kind") != "capture" or receipt.get("backend") != "CyberNativeCellWorld" \
			or receipt.get("termination") != "completed" or receipt.get("reason") != "" \
			or receipt.get("applied") != 0 or receipt.get("changed") != 0 \
			or not receipt.get("operation_id") is int or receipt.operation_id < 1:
		return _error("A complete native material capture is required.")
	if not receipt.get("extent") is Vector2i or not Setup.CanvasLimits.valid(receipt.extent):
		return _error("The capture has no valid Workbench canvas.")
	var problem := Setup.survey_error(row,receipt.extent)
	if not problem.is_empty(): return _error(problem)
	var region := rect(row.region)
	var area := region.get_area()
	if not receipt.get("region") is Rect2i or receipt.region != region \
			or receipt.get("requested_cells") != area or receipt.get("checked") != area \
			or not receipt.get("materials") is PackedInt32Array or receipt.materials.size() != area:
		return _error("The capture must cover exactly the survey region.")
	if not _valid_source(receipt.get("source")) or receipt.get("observed_generation") != receipt.source.generation:
		return _error("The capture has no matching World identity.")
	var source: Dictionary = receipt.source
	for key: String in SOURCE_KEYS:
		if not receipt.get(key) is int or receipt[key] != source[key]:
			return _error("The native source changed during capture.")
	var material := int(row.material)
	var observed := {}
	var total := 0
	for id: int in receipt.materials:
		if not observed.has(id):
			if not Setup._stamp_material(id): return _error("The capture contains an unknown material.")
			observed[id] = true
		if id == material: total += 1
	# Keep only the count and its provenance. The caller may release the plane.
	return {"ok":true,"error":"","count":total,"tick":source.tick,"source":source.duplicate(),
		"extent":receipt.extent,"region":region,"material":material,"row":row.duplicate(true),
		"operation_id":receipt.operation_id}


static func _matches(sample: Dictionary, row: Dictionary, region: Rect2i) -> bool:
	return sample.get("ok") == true and sample.get("row") == row \
		and sample.get("region") == region and sample.get("material") == row.material \
		and sample.get("count") is int and sample.count >= 0 and sample.count <= region.get_area() \
		and sample.get("tick") is int and _valid_source(sample.get("source")) and sample.tick == sample.source.tick \
		and sample.get("operation_id") is int and sample.operation_id > 0


static func compare(row: Dictionary, before: Dictionary, after: Dictionary) -> Dictionary:
	if not before.get("extent") is Vector2i or not Setup.CanvasLimits.valid(before.extent) \
			or after.get("extent") != before.extent:
		return _error("Both captures must come from the same canvas.")
	var problem := Setup.survey_error(row,before.extent)
	if not problem.is_empty(): return _error(problem)
	var region := rect(row.region)
	if not _matches(before,row,region) or not _matches(after,row,region):
		return _error("Take two complete samples of this survey.")
	# Revision may advance during simulation. Replacement of either the World
	# or its authored baseline invalidates the experiment.
	if before.source.generation != after.source.generation \
			or before.source.authoring_generation != after.source.authoring_generation:
		return _error("The World or its authored baseline changed. Start this survey again.")
	if after.tick <= before.tick or after.operation_id <= before.operation_id:
		return _error("Run the simulation, pause and take a new sample.")
	var delta := int(after.count) - int(before.count)
	var required := int(row.change)
	return {"ok":true,"error":"","passed":delta >= required if required > 0 else delta <= required,
		"before":before.count,"after":after.count,"required":required,"delta":delta,
		"steps":int(after.tick) - int(before.tick)}
