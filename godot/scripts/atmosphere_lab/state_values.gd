extends RefCounted

## JSON changes integer-looking numbers and StringName keys without changing
## their values. Compare bounded copied weather values semantically; this does
## not relax each component's shape/range/integer/capacity validation.
static func equivalent(a: Variant, b: Variant, depth: int = 0) -> bool:
	if depth > 8: return false
	if (a is int or a is float) and (b is int or b is float):
		return is_finite(float(a)) and is_finite(float(b)) and float(a) == float(b)
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size() or a.size() > 256: return false
		for key: Variant in a:
			if not b.has(key) or not equivalent(a[key],b[key],depth+1): return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size() or a.size() > 8192: return false
		for index: int in a.size():
			if not equivalent(a[index],b[index],depth+1): return false
		return true
	if (a is String or a is StringName) and (b is String or b is StringName): return str(a) == str(b)
	return typeof(a) == typeof(b) and a == b
