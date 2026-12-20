extends RefCounted

# Routed through the normal six-tick pilot lease. Return only live inputs so
# that a held attachment key cannot bypass neutral rearming after a handoff.
const KEYS := {"tool":KEY_M, "dump":KEY_N, "winch":KEY_V, "anchor":KEY_B,
	"outriggers":KEY_G, "brace":KEY_SHIFT, "unweight":KEY_U, "pump":KEY_SPACE,
	"terrain_assist":KEY_T, "latch":KEY_H}

static func sample(key: Callable) -> Dictionary:
	var value := {}
	for id: String in KEYS:
		if key.call(KEYS[id]): value[id] = true
	var axes := Vector3(float(key.call(KEY_I))-float(key.call(KEY_K)),
		float(key.call(KEY_L))-float(key.call(KEY_J)),float(key.call(KEY_O))-float(key.call(KEY_Y)))
	if axes != Vector3.ZERO: value["equipment_axis"] = axes
	var height := float(key.call(KEY_E))-float(key.call(KEY_Q))
	if height != 0.0: value["ride"] = height
	return value

static func valid(value: Variant) -> bool:
	if not value is Dictionary or value.size()>KEYS.size()+2: return false
	for key: Variant in value:
		if not key is String: return false
		var item: Variant = value[key]
		if key in KEYS:
			if not item is bool: return false
		elif key == "equipment_axis":
			if not item is Vector3 or not item.is_finite() or item.abs()[item.abs().max_axis_index()] > 1.0: return false
		elif key == "ride":
			if not (item is float or item is int) or not is_finite(item) or absf(item)>1.0: return false
		else: return false
	return true
