extends RefCounted
## Deterministic static proving ground. No cell or terramechanics authority.
const MATERIALS: Dictionary = {"rock": 0.90, "gravel": 0.65, "sand": 0.50, "mud": 0.28, "snow": 0.32, "clay": 0.52, "wet_sediment": 0.22}
const COURSES: Array[String] = ["flat", "gentle_slope", "steep_slope", "stairs", "step", "ditch", "ridge", "rubble", "bumps", "ledge", "small_drop", "drop", "wall", "wide_gap"]

static func definition(id: String) -> Dictionary:
	var result: Dictionary = {"id": id, "spawn": Vector2(80, 140), "goal_x": 420.0, "floor_y": 180.0, "polygons": [], "expected": "traversal", "seed": 1001}
	var shapes: Array = result.polygons
	if id == "ditch" or id == "wide_gap":
		var gap: float = 32.0 if id == "ditch" else 78.0
		shapes.append(_rect(-500, 180, 680, 180))
		shapes.append(_rect(180 + gap, 180, 2400, 180))
		shapes.append(_rect(180, 232, gap, 128))
	elif id == "ledge":
		shapes.append(_rect(-500, 180, 680, 180))
		shapes.append(_rect(206, 180, 16, 180))
		shapes.append(_rect(248, 180, 2400, 180))
		shapes.append(_rect(180, 260, 68, 100))
	elif id in ["small_drop","drop"]:
		var top: float = 156.0 if id == "small_drop" else 120.0
		shapes.append(_rect(-500, top, 700, 360-top))
		shapes.append(_rect(200, 180, 2400, 180))
		result.spawn = Vector2(80, top-40)
	else:
		shapes.append(_rect(-500, 180, 3500, 180))
		match id:
			"gentle_slope", "steep_slope":
				var rise: float = 24.0 if id == "gentle_slope" else 100.0
				shapes.append(PackedVector2Array([Vector2(160,180),Vector2(360,180-rise),Vector2(360,180)]))
				shapes.append(_rect(360, 180-rise, 2100, rise))
				result["slope_degrees"] = rad_to_deg(atan2(rise, 200.0))
				if id == "steep_slope": result.expected = "bounded_engine_limited_challenge"
			"stairs":
				for index: int in range(6): shapes.append(_rect(180+index*30,176-index*4,30,4+index*4))
				shapes.append(_rect(360,156,2100,24))
			"step":
				shapes.append(_rect(180,172,80,8))
				shapes.append(_rect(260,164,80,16))
				shapes.append(_rect(340,156,2100,24))
			"ridge": shapes.append(PackedVector2Array([Vector2(180,180),Vector2(205,168),Vector2(230,180)]))
			"rubble":
				var heights: Array[float] = [4,9,3,12,6,8,5,10]
				for index: int in range(heights.size()):
					var x: float = 175 + index * 25
					var h: float = heights[index]
					shapes.append(PackedVector2Array([Vector2(x,180),Vector2(x+4,180-h),Vector2(x+12,182-h),Vector2(x+19,180)]))
			"bumps":
				for index: int in range(12):
					var x: float = 170 + index * 18
					var h: float = 3.0 if index % 2 == 0 else 6.0
					shapes.append(PackedVector2Array([Vector2(x,180),Vector2(x+5,180-h),Vector2(x+10,180)]))
			"wall":
				shapes.append(_rect(180,-100,24,280))
				result.expected = "must_not_climb_wall"
	return result

static func install(host: Node2D, course: Dictionary, coefficient: float) -> Array[StaticBody2D]:
	var bodies: Array[StaticBody2D] = []
	for polygon: PackedVector2Array in course.polygons:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 6
		var material := PhysicsMaterial.new()
		material.friction = coefficient
		material.bounce = 0.0
		body.physics_material_override = material
		var collision := CollisionPolygon2D.new()
		collision.polygon = polygon
		body.add_child(collision)
		host.add_child(body)
		bodies.append(body)
	return bodies

static func _rect(x: float, y: float, width: float, height: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x,y),Vector2(x+width,y),Vector2(x+width,y+height),Vector2(x,y+height)])
