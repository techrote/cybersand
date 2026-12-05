extends RefCounted

# Conservative opt-in one-promotion/one-demotion policy. These are provisional
# scheduling heuristics, NOT measured thresholds or physical GPU admission.
# Main retains complete CPU history and owns all actual resource changes.
const MAX_PIXELS: int = 4194304
const SPARSE_RUN: int = 48
const NONSPARSE_RUN: int = 4
const MAX_REGIONS: int = 8
const MAX_SPARSE_TILES: int = 8
const STRIDE: int = 6

var phase: String = "compact_probe"
var sparse_run: int = 0
var nonsparse_run: int = 0
var promotions: int = 0
var demotions: int = 0
var refusals: int = 0
var reason: String = ""
var last_coverage: Dictionary = {}


func reset() -> void:
	phase = "compact_probe"
	sparse_run = 0
	nonsparse_run = 0
	promotions = 0
	demotions = 0
	refusals = 0
	reason = ""
	last_coverage = {}


func lock_full(why: String) -> void:
	phase = "compact_locked"
	reason = why


func choose(extent: Vector2i, rectangles: PackedInt32Array, supported: bool, active_blit: bool) -> String:
	if phase == "compact_locked" or phase == "sparse_locked":
		return ""
	if phase == "sparse" and not active_blit:
		lock_full("drawable backend already recovered")
		return ""
	if not supported or extent.x <= 0 or extent.y <= 0 or extent.x * extent.y > MAX_PIXELS:
		lock_full("unsupported driver or adaptive residency cap")
		return ""
	var coverage: Dictionary = classify(extent, rectangles)
	last_coverage = coverage
	var sparse: bool = bool(coverage.get("sparse", false))
	if phase == "compact_probe":
		sparse_run = sparse_run + 1 if sparse else 0
		if sparse_run >= SPARSE_RUN:
			return "promote"
	elif phase == "sparse":
		nonsparse_run = 0 if sparse else nonsparse_run + 1
		if bool(coverage.get("dense", true)) or nonsparse_run >= NONSPARSE_RUN:
			return "demote"
	return ""


func complete(action: String, success: bool) -> void:
	if action == "promote":
		if success:
			phase = "sparse"
			promotions += 1
			nonsparse_run = 0
			reason = "sustained sparse coverage"
		else:
			refusals += 1
			lock_full("promotion refused; retain compact backend")
	elif action == "demote":
		if success:
			demotions += 1
			lock_full("dense or sustained nonsparse coverage")
		else:
			refusals += 1
			phase = "sparse_locked"
			reason = "compact reconstruction refused; retain drawable backend"


static func classify(extent: Vector2i, rectangles: PackedInt32Array) -> Dictionary:
	var area: int = extent.x * extent.y
	if extent.x <= 0 or extent.y <= 0 or rectangles.is_empty() or rectangles.size() % STRIDE != 0:
		return {"sparse":false, "dense":true}
	var tile_side: int = 64
	while ceili(float(extent.x)/tile_side) * ceili(float(extent.y)/tile_side) > 256:
		tile_side *= 2
	var total_tiles: int = ceili(float(extent.x)/tile_side) * ceili(float(extent.y)/tile_side)
	var pixels: int = 0
	var tiles: int = 0
	for offset: int in range(0, rectangles.size(), STRIDE):
		var rect := Rect2i(rectangles[offset], rectangles[offset+1], rectangles[offset+2], rectangles[offset+3])
		if not rect.has_area() or not Rect2i(Vector2i.ZERO, extent).encloses(rect):
			return {"sparse":false, "dense":true}
		pixels += rect.get_area()
		var first: Vector2i = rect.position / tile_side
		var last: Vector2i = (rect.end - Vector2i.ONE) / tile_side
		tiles += (last.x-first.x+1)*(last.y-first.y+1)
	# Conservative upper bounds, not a claim of exact unique dirty coverage.
	var dense: bool = pixels*4 >= area or tiles*4 >= total_tiles
	return {"pixels_upper":pixels, "tiles_upper":tiles, "total_tiles":total_tiles,
		"sparse":not dense and rectangles.size() <= MAX_REGIONS*STRIDE and pixels*16 <= area and tiles <= MAX_SPARSE_TILES,
		"dense":dense}


func status() -> Dictionary:
	return {"phase":phase, "sparse_run":sparse_run, "nonsparse_run":nonsparse_run,
		"promotions":promotions, "demotions":demotions, "refusals":refusals,
		"reason":reason, "coverage":last_coverage.duplicate(),
		"residency_pixel_cap":MAX_PIXELS}
