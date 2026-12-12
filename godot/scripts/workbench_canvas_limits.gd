class_name CyberWorkbenchCanvasLimits
extends RefCounted

# Shared finite-workspace admission, dimensions internally width x height.
const MIN_SIDE := 512
const MAX_SIDE := 8192
const ALIGNMENT := 64
const MAX_CELLS := 8388608
const MATERIAL_BYTES := MAX_CELLS*2

static func valid(extent: Vector2i) -> bool:
	return extent.x >= MIN_SIDE and extent.y >= MIN_SIDE \
		and extent.x <= MAX_SIDE and extent.y <= MAX_SIDE \
		and extent.x % ALIGNMENT == 0 and extent.y % ALIGNMENT == 0 \
		and extent.x*extent.y <= MAX_CELLS

static func error(extent: Vector2i) -> String:
	return "" if valid(extent) else "Canvas sides must be 512–8192 in multiples of 64, at most 8,388,608 cells."

static func label(extent: Vector2i) -> String:
	return "%d × %d" % [extent.y,extent.x]
