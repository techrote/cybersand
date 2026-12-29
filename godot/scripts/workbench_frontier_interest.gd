extends RefCounted
# Pure resident-page scheduling. A request may be discarded up to offer().
# Once offered, the owner alone reports completion, refusal or partial writes.
const Format = preload("res://scripts/workbench_frontier_format.gd")
var first := 0
var last := -1
var low := 0
var high := -1
var _centre := -1
var _east := true

func observe(origin: float, width: int, pad: int, all_pages: bool) -> void:
	# Include the partially visible page at either edge of a fractional pan.
	var begin := clampi(floori(origin),0,Format.EXTENT.x-1)
	var end := clampi(ceili(origin+width),begin+1,Format.EXTENT.x)
	var centre := begin+end
	if _centre >= 0 and _centre != centre: _east = centre>_centre
	_centre = centre
	first = floori(float(begin)/Format.WIDTH)
	last = floori(float(end-1)/Format.WIDTH)
	low = 0 if all_pages else maxi(0,floori(float(begin-pad)/Format.WIDTH))
	high = Format.COUNT-1 if all_pages else mini(Format.COUNT-1,floori(float(end-1+pad)/Format.WIDTH))

func wants(index: int) -> bool:
	return index>=low and index<=high

func select(seen: Dictionary) -> int:
	# Explicit view, then nearest margin. Pan direction resolves equal distances.
	for i: int in range(first,last+1):
		if not seen.has(i): return i
	for distance: int in range(1,1+maxi(first-low,high-last)):
		var a := last+distance if _east else first-distance
		var b := first-distance if _east else last+distance
		if wants(a) and not seen.has(a): return a
		if wants(b) and not seen.has(b): return b
	return -1
