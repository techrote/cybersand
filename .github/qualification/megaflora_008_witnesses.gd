extends RefCounted

# Capture helpers append non-scene rows. Bind only an unambiguous authored
# scene and its actual completed cut receipt, so JSON filtering keeps it.
static func bind_capture_receipt(rows: Array, scene_id: String) -> int:
	var matches: Array[int] = []
	for index: int in range(rows.size()):
		if str(rows[index].get("scene", "")) == scene_id:
			matches.append(index)
	if matches.size() != 1 or rows.is_empty(): return -1
	var receipt: Dictionary = rows.back()
	if not receipt.has("ordinary_eraser_cut") or not bool(receipt.get("authored_save_reopen", false)):
		return -1
	var scene_index: int = matches[0]
	for key: String in ["ordinary_eraser_cut", "authored_save_reopen", "exact_live_state_continuation_claimed"]:
		if not receipt.has(key): return -1
	for key: String in ["ordinary_eraser_cut", "authored_save_reopen", "exact_live_state_continuation_claimed"]:
		rows[scene_index][key] = receipt[key]
	return scene_index
