extends RefCounted

## Value-only decorative paint. Preview and commit use the same complete
## footprint. Empty material and protected areas leave the destination intact.
const Setup = preload("res://scripts/workbench_setup.gd")
const MAX_CELLS := 16384
const MAX_MASKS := 32


static func _error(reason: String) -> Dictionary:
	return {"ok":false, "error":reason, "cells":PackedInt32Array(),
		"bounds":Rect2i(), "masked":0, "transparent":0}


# One sampler for all three placements. Coordinates address the transformed
# tile. Undo clockwise rotation before undoing the source's horizontal flip.
class Raster:
	var source: Vector2i
	var tile: Vector2i
	var ids: PackedInt32Array
	var quarter: int
	var flip: bool
	var phase: Vector2i
	var protect: Array
	var width: int
	var masked := 0
	var transparent := 0
	var writes := PackedInt64Array()

	func put(cell: Vector2i, u: int, v: int) -> void:
		for rect: Rect2i in protect:
			if rect.has_point(cell):
				masked += 1
				return
		var x := posmod(u + phase.x, tile.x)
		var y := posmod(v + phase.y, tile.y)
		var sx := x
		var sy := y
		match quarter:
			1:
				sx = y
				sy = source.y - 1 - x
			2:
				sx = source.x - 1 - x
				sy = source.y - 1 - y
			3:
				sx = source.x - 1 - y
				sy = x
		if flip: sx = source.x - 1 - sx
		var material := ids[sy * source.x + sx]
		if material == 0:
			transparent += 1
			return
		# A linear cell address and a validated paint value. This keeps a
		# long diagonal sparse even when its bounding box spans the canvas.
		writes.append(((cell.y * width + cell.x) << 24) | material)

	func result(bounds: Rect2i, ribbon: bool) -> Dictionary:
		# PaintHistory requires strictly increasing row-major addresses.
		if ribbon: writes.sort()
		var cells := PackedInt32Array()
		cells.resize(writes.size() * 3)
		for i: int in writes.size():
			var index := writes[i] >> 24
			cells[3*i] = index % width
			@warning_ignore("integer_division")
			cells[3*i + 1] = index / width
			cells[3*i + 2] = writes[i] & 0xffffff
		return {"ok":not cells.is_empty(), "error":"Only protected or transparent cells." if cells.is_empty() else "",
			"cells":cells, "bounds":bounds, "masked":masked, "transparent":transparent}


static func plan(asset: Dictionary, style: String, a: Vector2i, b: Vector2i,
		extent: Vector2i, options: Dictionary = {}) -> Dictionary:
	if style not in ["stamp", "tile", "ribbon"]: return _error("Unknown pattern placement.")
	if extent.x <= 0 or extent.y <= 0 or extent.x > Setup.MAX_CANVAS_SIDE or extent.y > Setup.MAX_CANVAS_SIDE:
		return _error("Invalid pattern canvas.")
	var canvas := Rect2i(Vector2i.ZERO, extent)
	if not canvas.has_point(a) or (style != "stamp" and not canvas.has_point(b)):
		return _error("The entire pattern must fit on the plane.")
	if not asset.get("size") is Vector2i or not asset.get("ids") is PackedInt32Array:
		return _error("Expected a material tile with size and row-major IDs.")
	var raster := Raster.new()
	raster.width = extent.x
	raster.source = asset["size"]
	raster.ids = asset.ids
	var count := raster.source.x * raster.source.y
	if raster.source.x <= 0 or raster.source.y <= 0 or count > MAX_CELLS or count != raster.ids.size():
		return _error("Tile dimensions must match 1–16384 material IDs.")
	if not options.get("quarter", 0) is int or not options.get("flip", false) is bool \
			or not options.get("local", false) is bool or not options.get("phase", Vector2i.ZERO) is Vector2i:
		return _error("Invalid pattern orientation or phase.")
	raster.quarter = options.get("quarter", 0)
	if raster.quarter < 0 or raster.quarter > 3: return _error("Choose a rotation from 0 to 3 quarter turns.")
	raster.flip = options.get("flip", false)
	raster.phase = options.get("phase", Vector2i.ZERO)
	raster.tile = Vector2i(raster.source.y, raster.source.x) if raster.quarter % 2 == 1 else raster.source
	if not options.get("protect", []) is Array or options.get("protect", []).size() > MAX_MASKS:
		return _error("Provide at most 32 protected rectangles.")
	raster.protect = options.get("protect", [])
	for mask: Variant in raster.protect:
		if not mask is Rect2i or mask.size.x < 0 or mask.size.y < 0:
			return _error("Invalid protected rectangle.")
	# Validate the entire source, including cells hidden by masks or phase.
	# This is the same material admission used by decorative history.
	var checked := {}
	for id: int in raster.ids:
		if checked.has(id): continue
		if not Setup._stamp_material(id): return _error("Unsupported material ID %d." % id)
		checked[id] = true
	var local: bool = options.get("local", false)
	if style == "ribbon": return _ribbon(raster, a, b, canvas, local)
	var bounds := Rect2i(a, raster.tile)
	if style == "tile": bounds = Rect2i(a.min(b), (b-a).abs() + Vector2i.ONE)
	if not canvas.encloses(bounds): return _error("The entire pattern must fit on the plane.")
	if bounds.get_area() > MAX_CELLS: return _error("A pattern addresses at most 16384 cells.")
	# A stamp always starts at the anchor. Global tile phase is independent of
	# drag direction and adjoining selections, including negative phase shifts.
	var origin := bounds.position if style == "stamp" or local else Vector2i.ZERO
	for y: int in range(bounds.position.y, bounds.end.y):
		for x: int in range(bounds.position.x, bounds.end.x):
			raster.put(Vector2i(x,y), x - origin.x, y - origin.y)
	return raster.result(bounds, false)


# A directed strip, one complete tile column at each dominant-axis cell.
# Adjacent columns move at most one row. A single-row ribbon also needs one
# elbow at each diagonal step to stay edge-connected. Every cell is unique.
static func _ribbon(raster: Raster, a: Vector2i, b: Vector2i, canvas: Rect2i, local: bool) -> Dictionary:
	var delta := (b-a).abs()
	var axis := 1 if delta.y > delta.x else 0
	var side := 1 - axis
	var run: int = delta[axis]
	var height := raster.tile.y
	var addressed: int = (run + 1) * height + (delta[side] if height == 1 else 0)
	if addressed > MAX_CELLS: return _error("A pattern addresses at most 16384 cells.")
	var direction := -1 if b[axis] < a[axis] else 1
	var normal := direction if axis == 0 else -direction
	var half := height >> 1
	var corner := a.min(b)
	corner[side] -= half if normal > 0 else height - 1 - half
	var size := delta + Vector2i.ONE
	size[side] += height - 1
	var bounds := Rect2i(corner, size)
	if not canvas.encloses(bounds): return _error("The full ribbon width must fit on the plane.")
	var previous: int = a[side]
	for step: int in range(run + 1):
		var cell := a
		cell[axis] += direction * step
		var u: int = step if local else direction * cell[axis]
		# Nearest cell, ties to the larger canvas coordinate in both directions.
		var center := previous
		if run > 0:
			@warning_ignore("integer_division")
			center = (a[side] * (run-step) + b[side] * step + (run >> 1)) / run
		if height == 1 and center != previous:
			var elbow := cell
			elbow[side] = previous if direction > 0 else center
			if direction < 0: elbow[axis] += 1
			raster.put(elbow, u if direction > 0 else u - 1, 0)
		for row: int in height:
			cell[side] = center + normal * (row - half)
			raster.put(cell, u, row)
		previous = center
	return raster.result(bounds, true)
