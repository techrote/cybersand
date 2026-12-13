extends RefCounted

# Window screen mapping includes centered keep-aspect bars; the captured
# viewport texture excludes them. Derive translation from geometry, never
# from a search of changed pixels.
static func viewport_texture_offset(window: Window, size: Vector2i) -> Vector2:
	var padding: Vector2i = window.size - size
	if size.x <= 0 or size.y <= 0 or padding.x < 0 or padding.y < 0:
		return Vector2.INF
	if padding == Vector2i.ZERO: return Vector2.ZERO
	if window.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_KEEP:
		return Vector2.INF
	if padding.x > 0 and padding.y > 0:
		return Vector2.INF
	return (Vector2(padding) * 0.5).floor()

static func in_texture(mapping: Transform2D, offset: Vector2) -> Transform2D:
	var local: Transform2D = mapping
	local.origin -= offset
	return local
