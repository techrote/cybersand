class_name CyberWorkbenchCanvasLimits
extends RefCounted

# Shared finite-workspace admission, dimensions internally width x height.
const MIN_SIDE := 512
const MAX_SIDE := 8192
const ALIGNMENT := 64
const MAX_CELLS := 8388608
const MATERIAL_BYTES := MAX_CELLS*3

const WEB_SIDE := 2048
const WEB_CELLS := 2097152

static func maximum_side() -> int:
	return WEB_SIDE if OS.has_feature("web") else MAX_SIDE


static func valid(extent: Vector2i) -> bool:
	return fits(extent,OS.has_feature("web"))


static func fits(extent: Vector2i, browser: bool) -> bool:
	var side := WEB_SIDE if browser else MAX_SIDE
	return extent.x >= MIN_SIDE and extent.y >= MIN_SIDE \
		and extent.x <= side and extent.y <= side \
		and extent.x % ALIGNMENT == 0 and extent.y % ALIGNMENT == 0 \
		and extent.x*extent.y <= (WEB_CELLS if browser else MAX_CELLS)

static func error(extent: Vector2i) -> String:
	if valid(extent): return ""
	if OS.has_feature("web"): return "Browser canvas sides must be 512–2048 in multiples of 64, at most 2,097,152 cells."
	return "Canvas sides must be 512–8192 in multiples of 64, at most 8,388,608 cells."

static func label(extent: Vector2i) -> String:
	return "%d × %d" % [extent.y,extent.x]
