extends RefCounted

## Bounded transport-only velocity cache. Aircraft queries use Wind directly.
const MAX_SAMPLES: int = 4096
var last_error: String = ""
var bounds := Rect2()
var pitch: float = 64.0
var width: int = 0
var height: int = 0
var tick: int = -1
var rebuilds: int = 0
var samples_built: int = 0
var queries: int = 0
var outside_queries: int = 0
var values := PackedVector2Array()
var _fallback: Callable

func configure(extent: Vector2, spacing: float, callback: Callable) -> bool:
	if not extent.is_finite() or extent.x <= 0.0 or extent.y <= 0.0 \
			or not is_finite(spacing) or spacing < 8.0 or not callback.is_valid():
		return _refuse("finite positive extent, pitch >= 8 and velocity callback required")
	var rx: float = extent.x / spacing
	var ry: float = extent.y / spacing
	# Bound floating-point ratios before integer conversion, including huge finite input.
	if not is_finite(rx) or not is_finite(ry) or rx > MAX_SAMPLES - 3 or ry > MAX_SAMPLES - 3:
		return _refuse("velocity cache capacity exceeded")
	var w: int = ceili(rx) + 3
	var h: int = ceili(ry) + 3
	if w < 4 or h < 4 or w * h > MAX_SAMPLES:
		return _refuse("velocity cache capacity exceeded")
	var fresh := PackedVector2Array()
	fresh.resize(w * h)
	values = fresh
	width = w
	height = h
	pitch = spacing
	_fallback = callback
	bounds = Rect2(Vector2.ZERO, Vector2(w - 1, h - 1) * pitch)
	tick = -1
	rebuilds = 0
	samples_built = 0
	queries = 0
	outside_queries = 0
	last_error = ""
	return true

func _origin(center: Vector2) -> Vector2:
	var half: Vector2 = Vector2(width - 3, height - 3) * pitch * 0.5
	return ((center - half) / pitch).floor() * pitch - Vector2.ONE * pitch

func needs_focus(center: Vector2) -> bool:
	return tick < 0 or not center.is_finite() or _origin(center) != bounds.position

func rebuild(center: Vector2, at_tick: int) -> bool:
	if width == 0 or not center.is_finite() or at_tick < 0 or not _fallback.is_valid():
		return _refuse("configured cache, finite focus and nonnegative tick required")
	var origin: Vector2 = _origin(center)
	var fresh := PackedVector2Array()
	fresh.resize(width * height)
	for y: int in range(height):
		for x: int in range(width):
			var result: Variant = _fallback.call(origin + Vector2(x, y) * pitch, at_tick)
			if not result is Vector2 or not result.is_finite():
				return _refuse("velocity callback returned a non-finite vector")
			fresh[y * width + x] = result
	values = fresh
	bounds.position = origin
	tick = at_tick
	rebuilds += 1
	samples_built += values.size()
	last_error = ""
	return true

func velocity(position: Vector2, at_tick: int) -> Vector2:
	queries += 1
	if not position.is_finite() or not _fallback.is_valid(): return Vector2.ZERO
	if tick < 0 or not bounds.has_point(position):
		outside_queries += 1
		var result: Variant = _fallback.call(position, at_tick)
		return result if result is Vector2 and result.is_finite() else Vector2.ZERO
	var local: Vector2 = (position - bounds.position) / pitch
	var x: int = clampi(floori(local.x), 0, width - 2)
	var y: int = clampi(floori(local.y), 0, height - 2)
	var f: Vector2 = local - Vector2(x, y)
	var top: Vector2 = values[y * width + x].lerp(values[y * width + x + 1], f.x)
	var bottom: Vector2 = values[(y + 1) * width + x].lerp(values[(y + 1) * width + x + 1], f.x)
	return top.lerp(bottom, f.y)

func diagnostics() -> Dictionary:
	return {"tick": tick, "pitch": pitch, "width": width, "height": height,
		"samples": values.size(), "capacity": MAX_SAMPLES, "packed_bytes": values.to_byte_array().size(),
		"bounds": bounds, "rebuilds": rebuilds, "samples_built": samples_built,
		"queries": queries, "outside_queries": outside_queries}

func _refuse(reason: String) -> bool:
	last_error = reason
	return false
