extends RefCounted

## A local, single-plane proposal. Only motif references and placement values
## cross the clipboard. Selection, protection, revision and Apply stay local.
const Plan = preload("res://scripts/depth/workbench_pattern_plan.gd")
const Module = preload("res://scripts/depth/strata_native_module.gd")
const MAX_OPERATIONS := 32
const MAX_BYTES := 16 * 1024
const MAX_PHASE := 8192
const MAX_ASSETS := 128
const OPTIONAL := ["b","quarter","flip","phase","local"]

# Godot accepts decimal JSON numbers, trailing commas and repeated object keys.
# Check the original token structure too, before a rounded value can become a
# valid coordinate. In this schema every key belongs to the root or a placement.
static var _quoted := RegEx.create_from_string('"(?:[^"\\\\\\x00-\\x1f]++|\\\\.)*+"')
static var _bad_token := RegEx.create_from_string("[^0-9\\[\\]{},:\\r\\n\\t -]|,\\s*[\\]}]|\\b0[0-9]|-(?![0-9])")
static var _bad_title := RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]|\\A\\p{Zs}|\\p{Zs}\\z")


static func _error(reason: String) -> Dictionary:
	var operations: Array[Dictionary] = []
	return {"ok":false, "error":reason, "cells":PackedInt32Array(), "bounds":Rect2i(),
		"masked":0, "transparent":0, "overwritten":0, "title":"", "operations":operations}


static func _context(assets: Array, layer: String, extent: Vector2i, masks: Array) -> Dictionary:
	if layer not in ["background","effects","scripted"]:
		return _error("Choose a decorative plane for the proposal.")
	if extent.x <= 0 or extent.y <= 0 or extent.x > Plan.Setup.MAX_CANVAS_SIDE or extent.y > Plan.Setup.MAX_CANVAS_SIDE:
		return _error("Invalid pattern canvas.")
	if masks.size() > Plan.MAX_MASKS: return _error("Too many protected rectangles.")
	for rect: Variant in masks:
		if not rect is Rect2i or rect.size.x < 0 or rect.size.y < 0:
			return _error("Invalid protected rectangle.")
	if assets.is_empty() or assets.size() > MAX_ASSETS:
		return _error("Supply 1–128 available patterns.")
	var book := {}
	for asset: Variant in assets:
		if not asset is Dictionary or not Module.identifier(asset.get("id")) or book.has(asset.id) \
				or not asset.get("size") is Vector2i or not asset.get("ids") is PackedInt32Array:
			return _error("Expected distinct local pattern IDs and material tiles.")
		var size: Vector2i = asset["size"]
		if size.x <= 0 or size.y <= 0 or size.x * size.y > Plan.MAX_CELLS or size.x * size.y != asset.ids.size():
			return _error("A local pattern has invalid dimensions.")
		book[asset.id] = asset
	return {"ok":true, "book":book}


static func instructions(assets: Array, layer: String, extent: Vector2i, protected_regions: Array) -> String:
	var context := _context(assets, layer, extent, protected_regions)
	if not context.ok: return context.error
	var sizes := {}
	var sample := ""
	for id: String in context.book:
		var size: Vector2i = context.book[id]["size"]
		sizes[id] = [size.x, size.y]
		if sample.is_empty() and size.x <= extent.x and size.y <= extent.y: sample = id
	if sample.is_empty(): sample = str(sizes.keys()[0])
	var masks := []
	for rect: Rect2i in protected_regions:
		masks.append([rect.position.x, rect.position.y, rect.size.x, rect.size.y])
	var example := {"title":"Quayside", "layer":layer, "operations":[{"id":sample, "style":"stamp", "a":[0,0]}]}
	return "\n".join(PackedStringArray([
		"Propose a CyberSand decorative composition. Return one JSON object only. Example syntax",
		JSON.stringify(example,"",false),
		"Keep layer %s. Use a printable title of 1–64 characters and 1–32 ordered operations." % layer,
		"Use integer [x,y] cells from [0,0] to [%d,%d]. Right and down are positive." % [extent.x-1,extent.y-1],
		"Available local pattern IDs with [width,height]",
		JSON.stringify(sizes),
		"Each operation requires id, style and a. stamp starts at a (top left), with no b.",
		"tile also requires b (opposite corner, inclusive). ribbon requires b (end of centreline) and repeats along a to b.",
		"Optional flip mirrors horizontally before quarter clockwise turns (0–3). phase [dx,dy] advances the sample, ±8192.",
		"Use local true to start repeats at the selection instead of canvas phase. Defaults are false, 0, [0,0], false.",
		"Protected [x,y,width,height] rectangles in this plane",
		JSON.stringify(masks),
		"Keep complete footprints inside the canvas. Each placement must leave visible ink. Later ink wins. Holes and protected cells preserve prior work.",
		"At most 16384 addressed cells in total, including holes, masks, overlaps and elbows on single-row diagonal ribbons.",
		"Use integer literals and JSON booleans. No other fields, duplicate keys, trailing commas or code fences. Limit 16 KiB."
	]))


static func _placement(item: Variant, book: Dictionary, extent: Vector2i) -> Dictionary:
	if not Module.keys(item, ["id","style","a"], OPTIONAL) or not item.id is String or not book.has(item.id):
		return _error("Use a known pattern ID and only placement fields.")
	if not item.style is String or item.style not in ["stamp","tile","ribbon"]:
		return _error("Use stamp, tile or ribbon.")
	if item.has("b") != (item.style != "stamp"):
		return _error("Supply b for tile and ribbon only.")
	for key: String in ["a","b"]:
		if key == "b" and not item.has(key): continue
		var point: Variant = item[key]
		if not Module.pair(point,0,maxi(extent.x,extent.y)-1) or point[0] >= extent.x or point[1] >= extent.y:
			return _error("Use whole [x,y] coordinates inside this canvas.")
	var phase: Variant = item.get("phase",[0,0])
	if not Module.pair(phase,-MAX_PHASE,MAX_PHASE) or not Module.integer(item.get("quarter",0),0,3) \
			or not item.get("flip",false) is bool or not item.get("local",false) is bool:
		return _error("Check quarter, phase and boolean flip/local options.")
	var a := Vector2i(int(item.a[0]), int(item.a[1]))
	var b := Vector2i(int(item.b[0]), int(item.b[1])) if item.has("b") else a
	var options := {"flip":item.get("flip",false), "local":item.get("local",false),
		"quarter":int(item.get("quarter",0)), "phase":Vector2i(int(phase[0]), int(phase[1]))}
	# Reserve the complete addressed cost before any raster work. A long
	# diagonal uses its strip, never the area of its bounding rectangle.
	var size: Vector2i = book[item.id]["size"]
	var delta := (b-a).abs()
	var cost := size.x * size.y
	if item.style == "tile": cost = (delta.x + 1) * (delta.y + 1)
	if item.style == "ribbon":
		var height := size.x if options.quarter % 2 == 1 else size.y
		cost = (maxi(delta.x, delta.y) + 1) * height
		if height == 1: cost += mini(delta.x, delta.y)
	return {"ok":true, "id":item.id, "style":item.style, "a":a, "b":b, "options":options, "cost":cost}


static func parse(text: String, assets: Array, layer: String, extent: Vector2i, protected_regions: Array) -> Dictionary:
	if text.is_empty() or text.length() > MAX_BYTES or text.to_utf8_buffer().size() > MAX_BYTES:
		return _error("Provide a proposal of up to 16 KiB.")
	var context := _context(assets, layer, extent, protected_regions)
	if not context.ok: return context
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return _error("Invalid proposal JSON near line %d." % parser.get_error_line())
	var data: Variant = parser.data
	if not Module.keys(data, ["title","layer","operations"]) or not data.layer is String or data.layer != layer:
		return _error("Use only title, layer and operations for the selected decorative plane.")
	if not data.title is String or data.title.is_empty() or data.title.length() > 64 or _bad_title.search(data.title) != null:
		return _error("Use 1–64 printable title characters without outer spaces.")
	if not data.operations is Array or data.operations.is_empty() or data.operations.size() > MAX_OPERATIONS:
		return _error("Supply 1–32 operations.")
	var structure := _quoted.sub(text," ",true).replace("true"," ").replace("false"," ")
	if _bad_token.search(structure) != null:
		return _error("Use integer JSON literals and no trailing commas.")
	var placements: Array[Dictionary] = []
	var fields := 3
	var total := 0
	for item: Variant in data.operations:
		var op := _placement(item, context.book, extent)
		if not op.ok: return _error("Operation %d · %s" % [placements.size()+1, op.error])
		fields += item.size()
		total += op.cost
		if total > Plan.MAX_CELLS: return _error("Proposal exceeds 16384 addressed cells.")
		op.options.protect = protected_regions
		placements.append(op)
	if structure.count(":") != fields: return _error("Every JSON field must be unique.")
	var writes := {}
	var bounds := Rect2i()
	var masked := 0
	var transparent := 0
	var overwritten := 0
	var operations: Array[Dictionary] = []
	for op: Dictionary in placements:
		var result := Plan.plan(context.book[op.id], op.style, op.a, op.b, extent, op.options)
		if not result.ok: return _error("Operation %d · %s" % [operations.size()+1, result.error])
		var cells: PackedInt32Array = result.cells
		@warning_ignore("integer_division")
		var count := cells.size() / 3
		if count + result.masked + result.transparent != op.cost:
			return _error("Pattern footprint changed. Review the proposal again.")
		masked += result.masked
		transparent += result.transparent
		bounds = result.bounds if operations.is_empty() else bounds.merge(result.bounds)
		operations.append({"id":op.id, "bounds":result.bounds, "count":count})
		for i: int in range(0,cells.size(),3):
			var index := cells[i+1] * extent.x + cells[i]
			if writes.has(index): overwritten += 1
			writes[index] = cells[i+2]
	var ordered := PackedInt32Array(writes.keys())
	ordered.sort()
	var output := PackedInt32Array()
	output.resize(ordered.size()*3)
	for i: int in ordered.size():
		var index := ordered[i]
		output[i*3] = index % extent.x
		@warning_ignore("integer_division")
		output[i*3+1] = index / extent.x
		output[i*3+2] = writes[index]
	return {"ok":true, "error":"", "title":data.title, "bounds":bounds, "cells":output,
		"masked":masked, "transparent":transparent, "overwritten":overwritten, "operations":operations}
