extends RefCounted
## Passive, ordinary Workbench machinery; no motor or artificial fluid force.
const WATERWHEEL: StringName = &"salva_waterwheel"

static func waterwheel() -> Dictionary:
	var rectangles: Array = [
		{"center": Vector2.ZERO, "size": Vector2(72, 8)},
		{"center": Vector2(0, -20), "size": Vector2(8, 32)},
		{"center": Vector2(0, 20), "size": Vector2(8, 32)}]
	var area := 1088.0
	var mass := 20.0
	var inertia := 0.0
	for rect: Dictionary in rectangles:
		var contribution: float = mass * rect.size.x * rect.size.y / area
		inertia += contribution * (rect.size.length_squared() / 12.0 + rect.center.length_squared())
	return {"id": WATERWHEEL, "name": "Waterwheel (passive)", "equipment_preparation": "none",
		"representation": "articulated-rapier", "version": 1, "experimental": true,
		"parts": [{"id": "paddles", "offset": Vector2.ZERO, "size": Vector2(72, 72),
			"shape": "rectangle_union", "collision_rects": rectangles, "mass": mass, "inertia": inertia,
			"angle": 0.0, "friction": 0.4, "bounce": 0.0, "color": Color("#d0ab67")}],
		"joints": [], "mounts": [], "script": {}, "fixed_world_pin": true,
		"profile": {"gravity": 156.0, "air_drag": 0.0, "angular_drag": 0.02},
		"bounds": Rect2(-36, -36, 72, 72), "body_size": Vector2(72, 72),
		"description": "Three nonoverlapping native/collider rectangles form one pinned paddle body. Liquid and contact can turn it; it has no motor."}
