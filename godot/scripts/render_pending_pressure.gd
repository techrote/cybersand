extends RefCounted

# Pressure-only, exact-overwrite compaction for the worker journal. No native
# state, ACK retirement, serial, generation or texture ownership is changed.
# Keep the complete baseline (if present) and chronological order of survivors.
const STRIDE: int = 6


static func compact(old_rects: PackedInt32Array, old_cells: PackedByteArray,
		new_rects: PackedInt32Array, new_cells: PackedByteArray,
		extent: Vector2i, channels: int, baseline_bytes: int,
		dirty_budget: int, patch_limit: int) -> Dictionary:
	if extent.x <= 0 or extent.y <= 0 or channels not in [1,2] or dirty_budget <= 0 or patch_limit <= 0:
		return {}
	if baseline_bytes < 0 or old_cells.size() > baseline_bytes + dirty_budget or new_cells.size() > dirty_budget:
		return {}
	if old_rects.size() > (patch_limit+1)*STRIDE or new_rects.size() > patch_limit*STRIDE:
		return {}
	if baseline_bytes > 0 and (baseline_bytes != extent.x*extent.y*channels or old_rects.size() < STRIDE \
			or old_rects.slice(0, STRIDE) != PackedInt32Array([0,0,extent.x,extent.y,0,extent.x*channels])):
		return {}
	var seen: Dictionary = {}
	var retained: Array[Dictionary] = []
	var dirty_bytes: int = 0
	var dirty_count: int = 0
	var removed: int = 0
	for group: int in [1,0]:
		var rects: PackedInt32Array = new_rects if group == 1 else old_rects
		var cells: PackedByteArray = new_cells if group == 1 else old_cells
		if rects.size() % STRIDE != 0:
			return {}
		for offset: int in range(rects.size()-STRIDE,-1,-STRIDE):
			var rect := Rect2i(rects[offset],rects[offset+1],rects[offset+2],rects[offset+3])
			var start: int = rects[offset+4]
			var stride: int = rects[offset+5]
			var row_bytes: int = rect.size.x*channels
			if not rect.has_area() or not Rect2i(Vector2i.ZERO,extent).encloses(rect) \
					or start < 0 or stride < row_bytes or start+(rect.size.y-1)*stride+row_bytes > cells.size():
				return {}
			var baseline: bool = group == 0 and offset == 0 and baseline_bytes > 0
			if not baseline and seen.has(rect):
				removed += 1
				continue
			seen[rect] = true
			if not baseline:
				dirty_count += 1
				dirty_bytes += row_bytes*rect.size.y
				if dirty_count > patch_limit or dirty_bytes > dirty_budget:
					return {}
			retained.append({"group":group,"rect":rect,"start":start,"stride":stride})
	if retained.is_empty():
		return {}
	retained.reverse()
	var metadata := PackedInt32Array()
	var payload := PackedByteArray()
	for entry: Dictionary in retained:
		var rect: Rect2i = entry.rect
		var cells: PackedByteArray = new_cells if int(entry.group) == 1 else old_cells
		var start: int = entry.start
		var stride: int = entry.stride
		var row_bytes: int = rect.size.x*channels
		metadata.append_array(PackedInt32Array([rect.position.x,rect.position.y,rect.size.x,rect.size.y,payload.size(),row_bytes]))
		if stride == row_bytes:
			payload.append_array(cells.slice(start,start+row_bytes*rect.size.y))
		else:
			for row: int in range(rect.size.y):
				payload.append_array(cells.slice(start+row*stride,start+row*stride+row_bytes))
	return {"rectangles":metadata,"cells":payload,"removed_rectangles":removed}
