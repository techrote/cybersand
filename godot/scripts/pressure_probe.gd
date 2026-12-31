extends RefCounted

# Called on the exclusive simulation owner. Return only a few detached
# material observations. No cell references or inferred liquid volumes.
static func sample(world: Object, points: Array, centre: Vector2, extent: Vector2i) -> Dictionary:
	var cells := PackedInt32Array()
	for p: Vector2i in points:
		cells.append(world.material_at(p.x,p.y))
	var around := PackedInt32Array()
	var bounds := Rect2i(Vector2i.ZERO,extent)
	for offset: Vector2i in [Vector2i(0,-6),Vector2i(-4,-3),Vector2i(4,-3),Vector2i(0,7),Vector2i(-5,1),Vector2i(5,1)]:
		var p := Vector2i(centre.floor())+offset
		around.append(world.material_at(p.x,p.y) if bounds.has_point(p) else -1)
	return {"cells":cells,"around":around}
