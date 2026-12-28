extends RefCounted

# Independent expected native domain, including the eraser and excluding
# reserved slot 10. Return a fresh array to isolate caller mutations.
static func expected_paint_palette() -> PackedInt32Array:
	var ids := PackedInt32Array(range(329))
	ids.remove_at(10)
	return ids
